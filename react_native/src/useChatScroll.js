import { useCallback, useContext, useLayoutEffect, useMemo, useRef, useState } from "react";

import { Platform } from "react-native";
import { Motion } from "./motion";

const viewabilityConfig = { viewAreaCoveragePercentThreshold: 0 };

export default function useChatScroll(entries, live, enabled) {
  const list = useRef(null);
  const metrics = useRef({ content: 0, viewport: 0, offset: 0 }).current;
  const [showLatest, setShowLatest] = useState(false);

  // Changes above the viewport would push the passage being read even with anchoring off.
  // Lay out those revisions when the reader scrolls back to the affected messages.
  const [firstVisibleId, setFirstVisibleId] = useState(null);
  const lastLayout = useRef(new Map());
  const displayedEntries = useMemo(() => {
    const first = entries.findIndex(entry => entry.id === firstVisibleId);
    if (first <= 0) return entries;
    return entries.map((entry, i) => i < first ? lastLayout.current.get(entry.id) ?? entry : entry);
  }, [entries, firstVisibleId]);
  useLayoutEffect(() => {
    lastLayout.current = new Map(displayedEntries.map(entry => [entry.id, entry]));
  }, [displayedEntries]);
  const onViewableItemsChanged = useCallback(({ viewableItems }) => {
    if (viewableItems.length) setFirstVisibleId(viewableItems[0].key);
  }, []);

  const motion = useContext(Motion);
  const follow = useRef({ frame:null, paused:false, touching:false, growth:false }).current;
  const tail = entries[entries.length - 1];
  const previous = useRef(null);
  useLayoutEffect(() => {
    const current = {first:entries[0]?.id, id:tail?.id, text:tail?.text, live};
    const old = previous.current;
    previous.current = current;
    // Ignore the initial history snapshot and pages inserted above the reader.
    if (!old || (old.first && old.first !== current.first) || !enabled || !(live || old.live)) {
      follow.growth = false;
    } else if (old.id !== current.id || old.text !== current.text) {
      follow.growth = true;
    }
  }, [entries, tail, live, enabled, follow]);

  function stopAnimation() {
    if (follow.frame !== null) cancelAnimationFrame(follow.frame);
    follow.frame = null;
  }
  useLayoutEffect(() => {
    if (!enabled) stopAnimation();
    return stopAnimation;
  }, [enabled]);

  const distance = () => metrics.content - metrics.viewport - metrics.offset;
  function updateButton() {
    setShowLatest(metrics.viewport > 0 && distance() > 2 && follow.frame === null);
  }
  function pause() {
    stopAnimation();
    follow.paused = true;
    updateButton();
  }

  function followGrowth() {
    if (follow.frame !== null) return;
    let position = metrics.offset;
    let lastFrame;
    function advance(now) {
      const end = Math.max(0, metrics.content - metrics.viewport);
      const elapsed = lastFrame === undefined ? 16 : Math.max(1, now - lastFrame);
      lastFrame = now;
      // Retarget the same animation as tokens arrive, including very frequent deltas.
      const fraction = motion.reduced ? 1 : 1 - Math.exp(-4 * elapsed / motion.duration);
      position += (end - position) * fraction;
      const finished = Math.abs(end - position) < 1;
      list.current?.getScrollResponder()?.scrollTo({ y:finished ? end : position, animated:false });
      follow.frame = finished ? null : requestAnimationFrame(advance);
    }
    follow.frame = requestAnimationFrame(advance);
  }
  const scrollProps = {
    ref: list,
    viewabilityConfig,
    onViewableItemsChanged,
    scrollEventThrottle: 16,
    onScroll: ({ nativeEvent }) => {
      const old = metrics.offset;
      metrics.offset = nativeEvent.contentOffset.y;
      if (metrics.offset < old - 0.5 && distance() > 2) pause();
      else if (metrics.offset > old && distance() <= 2) follow.paused = false;
      updateButton();
    },
    onTouchStart: () => { follow.touching = true; stopAnimation(); },
    onTouchEnd: () => { follow.touching = false; },
    onTouchCancel: () => { follow.touching = false; },
    onScrollBeginDrag: pause,
    ...(Platform.OS === "web" && { onWheel: event => { if (event.deltaY < 0) pause(); } }),
    onLayout: ({ nativeEvent }) => {
      metrics.viewport = nativeEvent.layout.height;
      updateButton();
    },
    onContentSizeChange: (_, height) => {
      const wasAtEnd = metrics.content > 0 && metrics.viewport > 0 && distance() <= 2;
      const growing = height > metrics.content;
      metrics.content = height;
      if (enabled && follow.growth && growing && !follow.paused && !follow.touching &&
          (wasAtEnd || follow.frame !== null)) followGrowth();
      follow.growth = false;
      updateButton();
    },
  };

  function jumpToLatest() {
    stopAnimation();
    follow.paused = false;
    list.current?.getScrollResponder()?.scrollToEnd({ animated: false });
  }
  return { displayedEntries, scrollProps, showLatest, jumpToLatest };
}

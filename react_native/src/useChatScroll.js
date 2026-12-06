import { useCallback, useLayoutEffect, useMemo, useRef, useState } from "react";

const viewabilityConfig = { viewAreaCoveragePercentThreshold: 0 };

export default function useChatScroll(entries) {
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

  function updateButton() {
    setShowLatest(metrics.viewport > 0 && metrics.content - metrics.viewport - metrics.offset > 2);
  }

  const scrollProps = {
    ref: list,
    viewabilityConfig,
    onViewableItemsChanged,
    scrollEventThrottle: 16,
    onScroll: ({ nativeEvent }) => {
      metrics.offset = nativeEvent.contentOffset.y;
      updateButton();
    },
    onLayout: ({ nativeEvent }) => {
      metrics.viewport = nativeEvent.layout.height;
      updateButton();
    },
    onContentSizeChange: (_, height) => {
      metrics.content = height;
      updateButton();
    },
  };

  function jumpToLatest() {
    list.current?.getScrollResponder()?.scrollToEnd({ animated: false });
  }
  return { displayedEntries, scrollProps, showLatest, jumpToLatest };
}

import React, { useContext, useEffect, useRef } from "react";
import { Animated, Easing, Image, Platform } from "react-native";
import { Motion } from "./motion";

const source = { uri: Platform.OS === "web" ? "/codex-mark.png" : "codex_mark" };

export default function BrandMark({ size }) {
  return (
    <Image
      source={source}
      accessible={false}
      resizeMode="contain"
      style={{ width: size, height: size }}
    />
  );
}

export function LoadingMark({ size = 28, label, style }) {
  const { duration, reduced } = useContext(Motion);
  const phase = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    phase.setValue(0);
    if (reduced) return;
    const pulse = Animated.loop(Animated.timing(phase, {
      toValue: 1,
      duration: 840 + duration * 2,
      easing: Easing.linear,
      useNativeDriver: Platform.OS !== "web",
      isInteraction: false,
    }));
    pulse.start();
    return () => pulse.stop();
  }, [phase, duration, reduced]);
  const scale = phase.interpolate({
    inputRange: [0, 0.25, 0.5, 0.75, 1],
    outputRange: [1, 0.94, 0.88, 0.94, 1],
  });
  return (
    <Animated.View
      accessible={!!label}
      accessibilityRole={label ? "progressbar" : undefined}
      accessibilityLabel={label}
      importantForAccessibility={label ? "yes" : "no-hide-descendants"}
      style={[{ width: size, height: size, alignSelf: "center" }, style,
        !reduced && { transform: [{ scale }] }]}
    >
      <BrandMark size={size} />
    </Animated.View>
  );
}

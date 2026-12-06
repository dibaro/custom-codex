import BrandMark from "./BrandMark";
import React from "react";
import { Pressable, ScrollView, View, useWindowDimensions } from "react-native";
import { Label, useColors } from "./ui";

const codingStarters = [
  ["＋", "Build something", "Help me build "],
  ["↗", "Fix a problem", "Help me investigate and fix "],
  [
    "‹›",
    "Review code",
    "Review this project for bugs and explain the most important findings.",
  ],
  [
    "⌕",
    "Explore a project",
    "Explore this project and explain its structure and how to run it.",
  ],
];
const chatStarters = [
  ["✧", "Explore an idea", "Help me think through an idea: "],
  ["?", "Explain something", "Explain this step by step: "],
  ["☷", "Make a plan", "Help me make a plan for "],
  ["✎", "Write something", "Help me write "],
];

export default function NewChat({ mode, hasAttachments, onChoose, children }) {
  const c = useColors();
  const { width, fontScale } = useWindowDimensions();
  const compact = width < 700;
  const showWelcome = !compact || !hasAttachments;
  const chat = mode === "chat";
  return (
    <ScrollView
      keyboardShouldPersistTaps="handled"
      keyboardDismissMode="on-drag"
      contentContainerStyle={{
        flexGrow: 1,
        justifyContent: "center",
        alignItems: "center",
        paddingHorizontal: compact ? 18 : 36,
        paddingVertical: compact ? 22 : 42,
      }}
    >
      <View style={{ width: "100%", maxWidth: 700, gap: compact ? 18 : 24 }}>
        {showWelcome && <View style={{ alignItems: "center", gap: 16 }}>
          <BrandMark size={48} />
          <Label
            accessibilityRole="header"
            style={{
              fontWeight: "600",
              textAlign: "center",
              letterSpacing: -1,
              fontSize: compact ? 29 : 38,
              lineHeight: compact ? 36 : 46,
            }}
          >
            {chat ? "What’s on your mind?" : "What would you like to build?"}
          </Label>
        </View>}
        {children}
        {showWelcome && <View
          style={{
            flexDirection: "row",
            flexWrap: "wrap",
            gap: 8,
            justifyContent: "center",
          }}
        >
          {(chat ? chatStarters : codingStarters).map(
            ([icon, label, prompt]) => (
              <Pressable
                key={label}
                accessibilityRole="button"
                accessibilityLabel={label}
                onPress={() => onChoose(prompt)}
                style={({ pressed, hovered }) => ({
                  flexBasis: compact || fontScale > 1.25 ? "46%" : "22%",
                  flexGrow: 1,
                  borderRadius: 12,
                  minHeight: 48,
                  paddingHorizontal: 10,
                  paddingVertical: 8,
                  justifyContent: "center",
                  alignItems: "center",
                  flexDirection: "row",
                  gap: 7,
                  backgroundColor: pressed || hovered ? c.border : c.surface,
                })}
              >
                <Label
                  style={{ color: c.accent, fontWeight: "600", fontSize: 18 }}
                >
                  {icon}
                </Label>
                <Label
                  style={{
                    fontSize: 13,
                    lineHeight: 18,
                    fontWeight: "500",
                    flexShrink: 1,
                  }}
                >
                  {label}
                </Label>
              </Pressable>
            ),
          )}
        </View>}
      </View>
    </ScrollView>
  );
}

import React, { useContext } from "react";
import { ActivityIndicator, View } from "react-native";
import { Motion } from "./motion";
import { useColors } from "./ui";

export function chatStatusLabel(chat) {
  return [
    chat.running ? "Working" : chat.unread ? "New response" : null,
    chat.pending && "Input requested",
    chat.pinned && "Pinned",
  ].filter(Boolean).join(", ");
}

export default function SidebarChatStatus({ chat }) {
  const colors = useColors();
  const { reduced } = useContext(Motion);
  const blue = colors.dark ? "#69aaff" : "#1769c5";

  return (
    <View
      aria-hidden
      importantForAccessibility="no-hide-descendants"
      style={{ width: 16, alignItems: "center", justifyContent: "center" }}
    >
      {chat.running ? (
        <View testID="chat-working-indicator">
          {reduced ? (
            <View style={{ width: 14, height: 14, borderWidth: 2, borderRadius: 7,
              borderColor: blue, borderEndColor: "transparent" }} />
          ) : (
            <ActivityIndicator size="small" color={blue} style={{ width: 16, height: 16 }} />
          )}
        </View>
      ) : chat.unread ? (
        <View testID="chat-unread-indicator" style={{ width: 8, height: 8, borderRadius: 4,
          backgroundColor: blue }} />
      ) : null}
    </View>
  );
}

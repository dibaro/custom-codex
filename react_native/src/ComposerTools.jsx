import React, { useState } from "react";
import { Image, Pressable, ScrollView, View } from "react-native";
import { LoadingMark } from "./BrandMark";
import { composerIcon } from "./composerIcons";
import { Button, Label, Sheet, useColors } from "./ui";

function Icon({ name, color, size = 20 }) {
  return <Image accessible={false} source={composerIcon(name)} style={{ width: size, height: size, tintColor: color }} />;
}

export function ToolButton({ icon, title, label, onPress, disabled, busy, primary, flexible }) {
  const c = useColors();
  const color = primary ? c.onAccent : c.ink;
  return (
    <Pressable accessibilityRole="button" accessibilityLabel={label} disabled={disabled}
      accessibilityState={{ disabled: !!disabled, busy: !!busy }} onPress={onPress}
      style={({ pressed, hovered }) => ({
        flexDirection: "row", alignItems: "center", justifyContent: "center", gap: 7,
        borderRadius: 22, minHeight: 44, minWidth: 44, paddingHorizontal: title ? 12 : 0,
        maxWidth: "100%", flexShrink: flexible ? 1 : 0,
        backgroundColor: primary ? c.accent : pressed || hovered ? c.border : "transparent",
        opacity: disabled && !busy ? 0.46 : pressed ? 0.77 : 1,
      })}>
      {busy ? <LoadingMark size={20} label={label} /> : <Icon name={icon} color={color} />}
      {!!title && <Label numberOfLines={2} style={{ color, fontSize: 13, lineHeight: 17, fontWeight: "600", flexShrink: 1 }}>{title}</Label>}
    </Pressable>
  );
}

export function AttachmentStrip({ files, preview, remove }) {
  const c = useColors();
  return (
    <ScrollView horizontal keyboardShouldPersistTaps="always" showsHorizontalScrollIndicator={false}
      contentContainerStyle={{ gap: 7 }}>
      {files.map((file, i) => (
        <View key={file.id || i} style={{ flexDirection: "row", alignItems: "center", borderRadius: 12, backgroundColor: c.panel }}>
          <Pressable accessibilityRole="button" accessibilityLabel={file.name} onPress={() => preview(file.name, { index: i })}
            style={{ flexDirection: "row", minHeight: 44, gap: 7, alignItems: "center", paddingLeft: 12, maxWidth: 200 }}>
            <Icon name={file.mime?.startsWith("image/") ? "gallery" : "files"} color={c.accent} size={18} />
            <Label numberOfLines={1} style={{ fontSize: 13, flexShrink: 1 }}>{file.name}</Label>
          </Pressable>
          <Button quiet style={{ minWidth: 44, minHeight: 44 }} label={"Remove " + file.name} onPress={() => remove(i)}>×</Button>
        </View>
      ))}
    </ScrollView>
  );
}

const sources = [["files", "Files"], ["gallery", "Gallery"], ["camera", "Camera"], ["clipboard", "Paste image"]];
export function AttachmentPicker({ close, choose, maxBytes }) {
  const c = useColors();
  return (
    <Sheet title="Add an attachment" close={close} dock>
      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 8 }}>
        {sources.map(([id, title]) => (
          <Pressable key={id} accessibilityRole="button" accessibilityLabel={title} onPress={() => choose(id)}
            style={({ pressed, hovered }) => ({
              minWidth: 110, flexBasis: "45%", flexGrow: 1, gap: 10, padding: 14, minHeight: 84,
              alignItems: "flex-start", justifyContent: "space-between", borderRadius: 14,
              backgroundColor: pressed || hovered ? c.border : c.panel,
            })}>
            <Icon name={id} color={c.accent} size={23} />
            <Label style={{ fontWeight: "600" }}>{title}</Label>
          </Pressable>
        ))}
      </View>
      <Label variant="muted">Up to {Math.round(maxBytes / (1024 * 1024))} MB per file</Label>
    </Sheet>
  );
}

export function ConversationOptions({ s, models, close, apply }) {
  const c = useColors(), [section, setSection] = useState(null);
  const fields = [
    { id: "model", title: "Model", items: [["", "Default"], ...models], enabled: s.canModel },
    { id: "effort", title: "Reasoning effort", items: [["", "Default"], ...s.efforts.map(v => [v, v])], enabled: s.canModel },
    { id: "mode", title: "Mode", items: [["codex", "Codex"], ["chat", "Chat"]], enabled: s.canMode },
    { id: "access", title: "Access", items: s.accessModes.map(v => [v, v]), enabled: s.canMode && s.mode !== "chat" },
  ];
  const current = fields.find(f => f.id === section);
  const rows = current ? current.items.map(([id, title]) => ({
    id, title, selected: s[section] === id, enabled: current.enabled,
    activate: () => { apply(section, { value: id }); setSection(null); },
  })) : fields.map(f => ({
    id: f.id, title: f.title, enabled: f.enabled,
    detail: f.items.find(([id]) => id === s[f.id])?.[1] || s[f.id] || "Default",
    activate: () => setSection(f.id),
  }));
  return (
    <Sheet title={current?.title || "Conversation options"} close={close} dock back={current ? () => setSection(null) : undefined}>
      <View style={{ borderRadius: 14, backgroundColor: c.panel, overflow: "hidden" }}>
        {rows.map(({ id, title, detail, selected, enabled, activate }) => (
          <Pressable key={id} accessibilityRole="button" accessibilityLabel={detail ? title + ", " + detail : title}
            accessibilityState={{ disabled: !enabled, ...(current && { selected }) }} disabled={!enabled} onPress={activate}
            style={({ pressed, hovered }) => ({
              flexDirection: "row", alignItems: "center", gap: 10, minHeight: 52, paddingHorizontal: 15, paddingVertical: 10,
              opacity: enabled ? 1 : 0.5,
              backgroundColor: pressed || hovered ? c.border : "transparent",
            })}>
            <Label style={{ flex: 1, fontWeight: selected ? "700" : "500" }}>{title}</Label>
            {detail && <Label variant="muted" style={{ maxWidth: "55%", textAlign: "right" }}>{detail}</Label>}
            <Label style={{ color: selected ? c.accent : c.muted, fontSize: 18 }}>{current ? (selected ? "✓" : "") : "›"}</Label>
          </Pressable>
        ))}
      </View>
    </Sheet>
  );
}

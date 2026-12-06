import React, { useState } from "react";
import { Image, Pressable, ScrollView, View } from "react-native";
import { LoadingMark } from "./BrandMark";
import { composerIcon } from "./composerIcons";
import { Button, Label, Sheet, useColors } from "./ui";

function Icon({ name, color, size = 20 }) {
  return <Image accessible={false} source={composerIcon(name)} style={{ width: size, height: size, tintColor: color }} />;
}

const accessLabels = { host:"Host policy", ask:"Ask for approval", "read-only":"Read only", full:"Full access" };

export function ComposerToolbar({ s, model, effort, attach, picking, options, access, submit, stop, sendEnabled }) {
  const c = useColors();
  const policy = accessLabels[s.access] || s.access || accessLabels.host;
  const policyColor = s.access === "full" ? (c.dark ? "#ff954f" : "#9e4109") : c.muted;
  const action = s.active ? "Stop" : "Send";
  const busy = s.active ? s.stopping : s.sending;
  const disabled = s.active ? s.stopping || !s.connected : !sendEnabled;
  const hit = { minHeight:44, alignItems:"center", justifyContent:"center", borderRadius:14 };
  const highlight = ({ pressed, hovered }) => pressed || hovered ? c.border : "transparent";
  return <View style={{flexDirection:"row", alignItems:"center"}}>
    <Pressable accessibilityRole="button" accessibilityLabel="Attach a file"
      disabled={picking || s.uploading || s.sending} onPress={attach}
      style={state => [hit,{width:44, backgroundColor:highlight(state)}]}>
      {picking || s.uploading ? <LoadingMark label="Attaching file" size={18}/> : <Icon name="plus" color={c.ink} size={18}/>}
    </Pressable>
    <Pressable accessibilityRole="button" accessibilityLabel={"Access, " + policy}
      disabled={!s.canMode || s.mode === "chat"} onPress={access}
      style={state => [hit,{flexDirection:"row", maxWidth:"36%", flexShrink:1, gap:4, paddingHorizontal:4, backgroundColor:highlight(state)}]}>
      <Icon name="shield" color={policyColor} size={14}/>
      <Label numberOfLines={1} style={{color:policyColor, fontSize:12, flexShrink:1}}>{policy}</Label>
    </Pressable>
    <View style={{flex:1, minWidth:0, alignItems:"flex-end"}}>
      <Pressable accessibilityRole="button" accessibilityLabel="Options" accessibilityHint={[model, effort].filter(Boolean).join(" ")}
        onPress={options} style={state => [hit,{flexDirection:"row", maxWidth:"100%", gap:5, paddingHorizontal:6, backgroundColor:highlight(state)}]}>
        <Label numberOfLines={1} style={{fontSize:13, flexShrink:1}}>{model}</Label>
        {!!effort && <Label numberOfLines={1} style={{fontSize:13, color:c.muted, flexShrink:1}}>{effort}</Label>}
        <View style={{width:5,height:5,marginHorizontal:3,marginTop:-2,borderRightWidth:1,borderBottomWidth:1,borderColor:c.muted,transform:[{rotate:"45deg"}]}}/>
      </Pressable>
    </View>
    <Pressable accessibilityRole="button" accessibilityLabel={action} accessibilityState={{disabled:!!disabled,busy:!!busy}}
      disabled={disabled} onPress={s.active ? stop : submit} style={({pressed}) => [hit,{width:44,opacity:disabled && !busy ? 0.45 : pressed ? 0.7 : 1}]}>
      <View style={{width:28,height:28,borderRadius:14,alignItems:"center",justifyContent:"center",backgroundColor:c.dark ? "#dedede" : "#303030"}}>
        {busy ? <LoadingMark label={action} size={18}/> : s.active ?
          <View style={{width:9,height:9,borderRadius:1.5,backgroundColor:c.dark ? "#333333" : "#ffffff"}}/> :
          <Icon name="up" size={17} color={c.dark ? "#333333" : "#ffffff"}/>}
      </View>
    </Pressable>
  </View>;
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

export function ConversationOptions({ s, models, close, apply, initialSection = null }) {
  const c = useColors(), [section, setSection] = useState(initialSection);
  const fields = [
    { id: "model", title: "Model", items: [["", "Default"], ...models], enabled: s.canModel },
    { id: "effort", title: "Reasoning effort", items: [["", "Default"], ...s.efforts.map(v => [v, v])], enabled: s.canModel },
    { id: "mode", title: "Mode", items: [["codex", "Codex"], ["chat", "Chat"]], enabled: s.canMode },
    { id: "access", title: "Access", items: s.accessModes.map(v => [v, accessLabels[v] || v]), enabled: s.canMode && s.mode !== "chat" },
  ];
  const current = fields.find(f => f.id === section);
  const rows = current ? current.items.map(([id, title]) => ({
    id, title, selected: s[section] === id, enabled: current.enabled,
    activate: () => { apply(section, { value: id }); if (initialSection) close(); else setSection(null); },
  })) : fields.map(f => ({
    id: f.id, title: f.title, enabled: f.enabled,
    detail: f.items.find(([id]) => id === s[f.id])?.[1] || s[f.id] || "Default",
    activate: () => setSection(f.id),
  }));
  return (
    <Sheet title={current?.title || "Conversation options"} close={close} dock back={current && !initialSection ? () => setSection(null) : undefined}>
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

import React, { useState } from "react";
import { Image, Pressable, ScrollView, View, useWindowDimensions } from "react-native";
import { composerIcon } from "./composerIcons";
import { Button, Label, Sheet, useColors } from "./ui";

function QueueAction({ label, onPress, disabled, children }) {
  const c = useColors();
  return <Pressable accessibilityRole="button" accessibilityLabel={label} accessibilityState={{disabled:!!disabled}}
    disabled={disabled} onPress={onPress} style={({pressed,hovered}) => ({
      minWidth:38, minHeight:42, paddingHorizontal:5, alignItems:"center", justifyContent:"center",
      borderRadius:9, opacity:disabled ? 0.45 : 1, backgroundColor:pressed || hovered ? c.border : "transparent",
    })}>{children}</Pressable>;
}

export default function QueueTray({ messages, canSteer, steer, update }) {
  const c = useColors(), {height} = useWindowDimensions();
  const [detailId, setDetailId] = useState(null);
  const detail = messages.find(q => q.id === detailId);
  function status(q) {
    if (q.inFlight) return "Sending";
    return {waiting:"Queued", paused:"Paused", uncertain:"Check delivery", sending:"Check delivery"}[q.state] || q.state;
  }
  return <View testID="queue-tray" style={{alignSelf:"center",width:"100%",maxWidth:760,paddingHorizontal:12}}>
    <View style={{backgroundColor:c.dark ? "#2b2b2b" : c.panel,borderTopLeftRadius:17,borderTopRightRadius:17,
      overflow:"hidden", paddingBottom:13, marginBottom:-13}}>
      <ScrollView keyboardShouldPersistTaps="always" nestedScrollEnabled style={{maxHeight:Math.max(52, Math.min(178,height*0.23))}}>
        {messages.map(q => <View key={q.id} style={{flexDirection:"row",alignItems:"center",paddingHorizontal:6}}>
          <Label variant="muted" style={{marginHorizontal:5}}>↳</Label>
          <Pressable accessibilityRole="button" accessibilityLabel={"View queued message: " + q.text}
            onPress={() => setDetailId(q.id)} style={{flex:1,minHeight:42,justifyContent:"center",paddingEnd:4}}>
            <Label numberOfLines={1} style={{fontSize:14}}>{q.text}</Label>
            {q.state !== "waiting" && <Label variant="muted" numberOfLines={1}>{status(q)}</Label>}
          </Pressable>
          {q.state === "waiting" && <QueueAction label="Steer queued message" disabled={!canSteer} onPress={() => steer(q.id)}>
            <Label variant="muted">↪ Steer</Label>
          </QueueAction>}
          <QueueAction label="Remove queued message" disabled={q.inFlight} onPress={() => update(q.id)}>
            <Image accessible={false} source={composerIcon("trash")} style={{width:16,height:16,tintColor:c.muted}} />
          </QueueAction>
          <QueueAction label="Queued message options" onPress={() => setDetailId(q.id)}>
            <Label variant="muted" style={{fontSize:18}}>⋯</Label>
          </QueueAction>
        </View>)}
      </ScrollView>
    </View>
    {detail && <Sheet title="Queued message" dock close={() => setDetailId(null)}>
      <Label selectable>{detail.text}</Label>
      <Label variant="muted">{[status(detail),detail.detail].filter(Boolean).join(" · ")}</Label>
      {detail.state !== "waiting" && !detail.inFlight && <Button onPress={() => {
        setDetailId(null); update(detail.id, true);
      }}>Retry</Button>}
      <Button disabled={detail.inFlight} onPress={() => {setDetailId(null); update(detail.id);}}>Remove</Button>
    </Sheet>}
  </View>;
}

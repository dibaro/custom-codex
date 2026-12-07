import React, { useEffect, useRef, useState } from "react";
import { DeviceEventEmitter, Switch, View } from "react-native";
import { dispatch } from "./connection";
import { Button, Label, Row } from "./ui";

export default function ResponseNotificationSettings({ sound, soundEnabled }) {
  const [status, setStatus] = useState(null), [busy, setBusy] = useState(false), [error, setError] = useState("");
  const mounted = useRef(true);
  useEffect(() => {
    mounted.current = true;
    const update = value => {
      try { if (mounted.current) setStatus(typeof value === "string" ? JSON.parse(value) : value); }
      catch { /* A later status refresh can recover. */ }
    };
    const subscription = DeviceEventEmitter.addListener("responseNotificationStatus", update);
    dispatch("responseNotificationStatus").then(update).catch(() => {});
    return () => { mounted.current = false; subscription.remove(); };
  }, []);
  useEffect(() => {
    dispatch("responseNotificationStatus").then(value => { if (mounted.current) setStatus(value); }).catch(() => {});
  }, [sound, soundEnabled]);
  async function perform(op, params = {}) {
    if (busy) return;
    setBusy(true); setError("");
    try {
      const value = await dispatch(op, params);
      if (mounted.current && value) setStatus(value);
    } catch (e) { if (mounted.current) setError(e.message || "Could not update notifications."); }
    finally { if (mounted.current) setBusy(false); }
  }
  if (!status?.supported) return null;
  return <View style={{ gap: 8 }}>
    <Row style={{ justifyContent: "space-between" }}>
      <Label>Pop-up when a response finishes</Label>
      <Switch accessibilityLabel="Pop-up when a response finishes" disabled={busy}
        value={!!status.requested} onValueChange={enabled => perform("setResponseNotifications", { enabled })} />
    </Row>
    <Label variant="small">Tap an alert to open its chat. The quiet monitoring notification keeps alerts available in the background.</Label>
    {status.requested && !status.enabled && <Label variant="error">Allow notifications in Android settings to see response alerts.</Label>}
    {status.requested && status.enabled && status.headsUpAllowed === false && <Label variant="muted">Enable “Pop on screen” for the selected response sound in Android notification settings.</Label>}
    {!!error && <Label variant="error">{error}</Label>}
    <Row>
      <Button quiet disabled={busy || !status.enabled} onPress={() => perform("previewResponseNotification")}>Test pop-up</Button>
      <Button quiet disabled={busy} onPress={() => perform("responseNotificationSettings")}>Android notification settings</Button>
    </Row>
  </View>;
}

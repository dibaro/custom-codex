import { LoadingMark } from "./BrandMark";
import React, { useEffect, useRef, useState } from "react";
import { View } from "react-native";
import { Button, Label, Row, useColors } from "./ui";

// Browsers save the verified file through their own download UI. The Android
// client enters its native updater before opening this sheet.
export default function ApkDownload({ manifest }) {
  const c = useColors();
  const active = useRef(null);
  const [progress, setProgress] = useState(null);
  const [status, setStatus] = useState("");
  useEffect(() => () => active.current?.abort(), []);

  async function download() {
    if (active.current) return;
    const controller = new AbortController();
    active.current = controller;
    setProgress(0);
    setStatus("");
    try {
      const response = await fetch("/downloads/" + manifest.sha256 + ".apk", {
        signal: controller.signal,
        redirect: "error",
      });
      if (!response.ok || !response.body)
        throw Error("Couldn’t download the update.");
      const reader = response.body.getReader();
      const bytes = new Uint8Array(manifest.size);
      let received = 0;
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        if (received + value.length > bytes.length)
          throw Error("Unexpected APK size.");
        bytes.set(value, received);
        received += value.length;
        setProgress(Math.floor((100 * received) / bytes.length));
      }
      if (received !== bytes.length)
        throw Error("Download incomplete. Try again.");
      setStatus("Verifying update…");
      const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
      if (
        Array.from(hash, (b) => b.toString(16).padStart(2, "0")).join("") !==
        manifest.sha256
      )
        throw Error("The APK checksum did not match. Try again.");
      if (controller.signal.aborted) return;
      const link = document.createElement("a");
      link.href = URL.createObjectURL(
        new Blob([bytes], { type: "application/vnd.android.package-archive" }),
      );
      link.download = "Custom-Codex-" + manifest.versionName + ".apk";
      document.body.appendChild(link);
      link.click();
      link.remove();
      setTimeout(() => URL.revokeObjectURL(link.href), 60000);
      setStatus(
        "Download ready. Open the APK from your downloads to install it.",
      );
    } catch (error) {
      if (!controller.signal.aborted) setStatus(error.message);
    } finally {
      if (!controller.signal.aborted) setProgress(null);
      controller.abort();
      active.current = null;
    }
  }

  return (
    <>
      {progress === null ? (
        <Button primary onPress={download}>
          Download {manifest.versionName}
        </Button>
      ) : (
        <View style={{ gap: 8 }}>
          <Row>
            <LoadingMark size={24} />
            <Label>{progress}% downloaded</Label>
          </Row>
          <View
            accessibilityRole="progressbar"
            accessibilityLabel="APK download"
            aria-valuemin={0}
            aria-valuemax={100}
            aria-valuenow={progress}
            style={{
              height: 8,
              backgroundColor: c.border,
              borderRadius: 4,
              overflow: "hidden",
            }}
          >
            <View
              style={{
                height: "100%",
                width: progress + "%",
                backgroundColor: c.accent,
              }}
            />
          </View>
        </View>
      )}
      {!!status && <Label>{status}</Label>}
    </>
  );
}

import React, { useEffect, useState } from "react";
import { version } from "../package.json";
import { Button, Label, Sheet } from "./ui";

// The site and Android feed are activated together by the release script.
function newer(candidate) {
  if (!/^\d+\.\d+\.\d+$/.test(candidate)) return false;
  const installed = version.split(".").map(Number);
  for (const [i, part] of candidate.split(".").map(Number).entries()) {
    if (part !== installed[i]) return part > installed[i];
  }
  return false;
}

export default function BrowserUpdate() {
  const [available, setAvailable] = useState(null);
  useEffect(() => {
    let snoozed = "",
      next = 0,
      pending = false;
    const controller = new AbortController();
    async function check() {
      if (document.hidden || pending || Date.now() < next) return;
      pending = true;
      next = Date.now() + 60000;
      try {
        const response = await fetch("/downloads/web.json", {
          cache: "no-store",
          signal: controller.signal,
          redirect: "error",
        });
        if (!response.ok) return;
        const m = await response.json();
        if (
          m.applicationId === "dev.nulltogeek.codexremote.web" &&
          newer(m.versionName) &&
          m.versionName !== snoozed &&
          !controller.signal.aborted
        ) {
          snoozed = m.versionName;
          setAvailable(m.versionName);
        }
      } catch {
      } finally {
        pending = false;
      }
    }
    check();
    const timer = setInterval(check, 5 * 60000);
    document.addEventListener("visibilitychange", check);
    return () => {
      controller.abort();
      clearInterval(timer);
      document.removeEventListener("visibilitychange", check);
    };
  }, []);
  if (!available) return null;
  return (
    <Sheet title="Update available" close={() => setAvailable(null)}>
      <Label>
        Custom Codex {available} is available. Reload to use the new version.
      </Label>
      <Button primary onPress={() => window.location.reload()}>
        Update now
      </Button>
      <Button onPress={() => setAvailable(null)}>Later</Button>
    </Sheet>
  );
}

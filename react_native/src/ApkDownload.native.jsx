import React from "react";
import { Linking } from "react-native";
import { Button } from "./ui";

// Non-Android native clients can still open the published Android package.
export default function ApkDownload({ manifest }) {
  return (
    <Button
      onPress={() =>
        Linking.openURL(
          "https://codex.geeksun.ir/downloads/" + manifest.sha256 + ".apk",
        )
      }
    >
      Download {manifest.versionName}
    </Button>
  );
}

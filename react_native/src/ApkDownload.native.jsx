import React from "react";
import { Linking } from "react-native";
import { Button } from "./ui";
import { apkDownloadUrl } from "./apkDownloadUrl";

// Non-Android native clients can still open the published Android package.
export default function ApkDownload({ manifest, serverOrigin }) {
  const url = apkDownloadUrl(serverOrigin, manifest?.sha256);
  return (
    <Button
      disabled={!url}
      onPress={() => url && Linking.openURL(url)}
    >
      Download {manifest?.versionName}
    </Button>
  );
}

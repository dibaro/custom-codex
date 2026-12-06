const { getDefaultConfig } = require("@react-native/metro-config");
const path = require("node:path");
const config = getDefaultConfig(__dirname);
config.watchFolders = [...config.watchFolders, path.resolve(__dirname, "../bridge")];
module.exports = config;

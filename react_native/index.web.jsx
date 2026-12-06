import React from "react";
import { createRoot } from "react-dom/client";
import "./src/notificationAudio.web";
import App from "./src/App";
window.history.scrollRestoration = "manual";
createRoot(document.getElementById("root")).render(<App />);

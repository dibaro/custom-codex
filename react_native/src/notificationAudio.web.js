import chime from "../android/src/main/res/raw/chime.wav";
import bell from "../android/src/main/res/raw/bell.wav";
import ripple from "../android/src/main/res/raw/ripple.wav";
import marimba from "../android/src/main/res/raw/marimba.wav";
import spark from "../android/src/main/res/raw/spark.wav";

const sounds = { chime, bell, ripple, marimba, spark };
const decoded = new Map();
let context, current, generation = 0;

// Browsers require a user gesture before an asynchronous response can play audio.
function unlock() {
  const Audio = window.AudioContext || window.webkitAudioContext;
  if (!Audio) return;
  context ??= new Audio();
  if (context.state !== "running") context.resume().catch(() => {});
}
for (const event of ["pointerup", "keydown", "click"]) {
  window.addEventListener(event, unlock, { capture: true, passive: true });
}

window.addEventListener("workspace-sound", async ({ detail: name }) => {
  if (!context || context.state !== "running" || !Object.hasOwn(sounds, name)) return;
  const request = ++generation;
  try {
    if (!decoded.has(name)) decoded.set(name, context.decodeAudioData(sounds[name].slice().buffer));
    const buffer = await decoded.get(name);
    if (request !== generation || context.state !== "running") return;
    current?.stop();
    const source = context.createBufferSource();
    source.buffer = buffer;
    source.connect(context.destination);
    source.onended = () => {
      source.disconnect();
      if (current === source) current = null;
    };
    current = source;
    source.start();
  } catch {
    decoded.delete(name);
  }
});

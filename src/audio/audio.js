// ===================== AUDIO (wind & water) =====================
let audio = null;
function startAudio() {
  if (audio) return;
  try {
    const ac = new (window.AudioContext || window.webkitAudioContext)();
    const buf = ac.createBuffer(1, ac.sampleRate * 2, ac.sampleRate), d = buf.getChannelData(0);
    let last = 0; for (let i = 0; i < d.length; i++) { const w = Math.random() * 2 - 1; last = (last + 0.02 * w) / 1.02; d[i] = last * 3.5; }
    const mk = (type, f, q) => { const s = ac.createBufferSource(); s.buffer = buf; s.loop = true; const fl = ac.createBiquadFilter(); fl.type = type; fl.frequency.value = f; fl.Q.value = q; const g = ac.createGain(); g.gain.value = 0; s.connect(fl).connect(g).connect(ac.destination); s.start(); return { g, fl }; };
    audio = { ac, wind: mk('bandpass', 500, 0.6), water: mk('lowpass', 900, 0.5), on: true };
  } catch (e) { audio = { on: false }; }
}
$('soundBtn').onclick = () => {
  if (!audio) { startAudio(); } // first tap: switch the sound on (it was not started yet)
  else if (audio.ac) audio.on = !audio.on;
  $('soundBtn').textContent = audio && audio.ac && audio.on ? '🔊' : '🔇';
};
$('startBtn').onclick = () => { $('intro').classList.add('hidden'); startAudio(); };

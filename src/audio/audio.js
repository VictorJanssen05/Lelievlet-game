// ===================== AUDIO (wind, water, flapping sail, footsteps, splash) =====================
let audio = null;
function startAudio() {
  if (audio) return;
  try {
    const ac = new (window.AudioContext || window.webkitAudioContext)();
    const buf = ac.createBuffer(1, ac.sampleRate * 2, ac.sampleRate), d = buf.getChannelData(0);
    let last = 0; for (let i = 0; i < d.length; i++) { const w = Math.random() * 2 - 1; last = (last + 0.02 * w) / 1.02; d[i] = last * 3.5; }
    const mk = (type, f, q) => { const s = ac.createBufferSource(); s.buffer = buf; s.loop = true; const fl = ac.createBiquadFilter(); fl.type = type; fl.frequency.value = f; fl.Q.value = q; const g = ac.createGain(); g.gain.value = 0; s.connect(fl).connect(g).connect(ac.destination); s.start(); return { g, fl }; };
    // white noise for short sounds (footsteps, splash) and the flapping sail
    const wbuf = ac.createBuffer(1, ac.sampleRate, ac.sampleRate), wd = wbuf.getChannelData(0); for (let i = 0; i < wd.length; i++) wd[i] = Math.random() * 2 - 1;
    // flapping sail: band-passed noise, its volume is chopped by a fast LFO (the cloth snapping back and forth)
    const fs = ac.createBufferSource(); fs.buffer = wbuf; fs.loop = true;
    const ff = ac.createBiquadFilter(); ff.type = 'bandpass'; ff.frequency.value = 1300; ff.Q.value = 0.8;
    const fg = ac.createGain(); fg.gain.value = 0; const chop = ac.createGain(); chop.gain.value = 0.5;
    const lfo = ac.createOscillator(); lfo.type = 'square'; lfo.frequency.value = 9; const lg = ac.createGain(); lg.gain.value = 0.5; lfo.connect(lg).connect(chop.gain);
    fs.connect(ff).connect(chop).connect(fg).connect(ac.destination); fs.start(); lfo.start();
    const rs = ac.createBufferSource(); rs.buffer = wbuf; rs.loop = true; const rf = ac.createBiquadFilter(); rf.type = 'highpass'; rf.frequency.value = 2500; const rg = ac.createGain(); rg.gain.value = 0; rs.connect(rf).connect(rg).connect(ac.destination); rs.start();
    audio = { ac, wbuf, wind: mk('bandpass', 500, 0.6), water: mk('lowpass', 900, 0.5), flap: { g: fg, lfo }, rain: rg, on: true };
  } catch (e) { audio = { on: false }; }
}
// one short burst of filtered noise: footsteps (wood or grass) and splashes
function sfx(kind, vol = 1) {
  if (!audio || !audio.ac || !audio.on) return;
  const ac = audio.ac, t = ac.currentTime, s = ac.createBufferSource(); s.buffer = audio.wbuf;
  const f = ac.createBiquadFilter(), g = ac.createGain();
  const P = { wood: ['bandpass', 420, 2.5, 0.09, 0.18], grass: ['lowpass', 700, 0.7, 0.07, 0.06], splash: ['lowpass', 1400, 0.5, 0.7, 0.5], swim: ['bandpass', 600, 0.8, 0.25, 0.06] }[kind];
  f.type = P[0]; f.frequency.value = P[1] * (0.9 + Math.random() * 0.2); f.Q.value = P[2];
  g.gain.setValueAtTime(P[4] * vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + P[3]);
  s.connect(f).connect(g).connect(ac.destination); s.start(t, Math.random() * 0.5, P[3] + 0.05);
}
// a gull's call (falling, then rising) or a duck's quack, synthesised; quiet and rare (see loop.js)
function birdCall(kind, vol = 0.5) {
  if (!audio || !audio.ac || !audio.on) return;
  const ac = audio.ac, t = ac.currentTime, o = ac.createOscillator(), f = ac.createBiquadFilter(), g = ac.createGain();
  o.type = kind === 'gull' ? 'sawtooth' : 'square'; f.type = 'bandpass'; f.Q.value = kind === 'gull' ? 6 : 3;
  if (kind === 'gull') { o.frequency.setValueAtTime(1400, t); o.frequency.exponentialRampToValueAtTime(900, t + 0.18); o.frequency.exponentialRampToValueAtTime(1500, t + 0.42); f.frequency.setValueAtTime(1600, t); }
  else { o.frequency.setValueAtTime(330, t); o.frequency.exponentialRampToValueAtTime(240, t + 0.14); f.frequency.setValueAtTime(900, t); }
  const len = kind === 'gull' ? 0.45 : 0.16;
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.06 * vol, t + 0.03); g.gain.exponentialRampToValueAtTime(0.0001, t + len);
  o.connect(f).connect(g).connect(ac.destination); o.start(t); o.stop(t + len + 0.05);
}
$('soundBtn').onclick = () => {
  if (!audio) { startAudio(); } // first tap: switch the sound on (it was not started yet)
  else if (audio.ac) audio.on = !audio.on;
  $('soundBtn').textContent = audio && audio.ac && audio.on ? '🔊' : '🔇';
};
$('startBtn').onclick = () => { $('intro').classList.add('hidden'); startAudio(); };

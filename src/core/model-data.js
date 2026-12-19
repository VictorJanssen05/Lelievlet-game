// ===================== YOUR 3D MODEL (from the STL parts) =====================
async function loadModelData() {
  try {
    const r = await fetch('lelievlet.json'); if (!r.ok) throw new Error(r.status);
    const bin = Uint8Array.from(atob((await r.json()).b64), (c) => c.charCodeAt(0));
    const buf = bin.buffer, hl = new DataView(buf).getUint32(0, true);
    return { buf, base: 4 + hl, meta: JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 4, hl))) };
  } catch (e) { console.warn('model not loaded, using built-in hull', e); return null; }
}
const MODEL = await loadModelData();
// The traced hull stations have a spike at x = 0.55 m (sheer and rubbing strake ~3.5 cm too high): that made a kink
// in the yellow strake and the gunwale. Smooth single-station spikes in those two columns (2 = sheer, 5 = strake).
function smoothStations(st) {
  for (const k of [2, 5]) for (let i = 1; i < st.length - 1; i++) {
    const avg = (st[i - 1][k] + st[i + 1][k]) / 2;
    if (Math.abs(st[i][k] - avg) > 0.015) st[i][k] = avg;
  }
}
if (MODEL) smoothStations(MODEL.meta.stations);
if (MODEL) { BOAT.mastX = MODEL.meta.mastX; setHullPoints(MODEL.meta.stations); }

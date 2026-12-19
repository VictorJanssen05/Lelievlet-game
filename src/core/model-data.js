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
if (MODEL) { BOAT.mastX = MODEL.meta.mastX; setHullPoints(MODEL.meta.stations); }

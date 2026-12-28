// De treurwilg bij het Kralingseverlaat uit TreeGen Studio (https://github.com/SamG-Coder/ProcThreeTree, MIT), waar ook de andere bomen uit komen.
//   node treurwilg.mjs <map met ProcThreeTree-main> <uitmap> [zaad] [deel]     (vooraf in die map: npm install --ignore-scripts three@0.187.0)
// Daarna treurwilg.py: die maakt er Bron/boom_treurwilg.glb van.
import { mkdirSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
const [, , bron, uit, zaad = '334', deel = '0.2'] = process.argv
const { createTree, createMeshLOD } = await import(pathToFileURL(resolve(bron, 'src/index.js')))
const vol = createTree({ species: 'Weeping Willow', seed: Number(zaad), resolution: 512, organ: 'none' })
const boom = Number(deel) < 1 ? createMeshLOD(vol, Number(deel)) : vol
mkdirSync(uit, { recursive: true })
const kop = {}
const zet = (naam, a) => {
  kop[naam] = [a.constructor.name, a.length]
  writeFileSync(resolve(uit, naam + '.bin'), Buffer.from(a.buffer, a.byteOffset, a.byteLength))
}
boom.traverse(m => {
  if (!m.isMesh) return
  const d = m.name === 'leaf' ? 'blad' : 'schors'
  for (const a of ['position', 'normal', 'uv']) zet(`${d}_${a}`, m.geometry.attributes[a].array)
  zet(`${d}_index`, Uint32Array.from(m.geometry.index.array))
  for (const p of ['map', 'normalMap']) {
    const i = m.material[p].image
    zet(`${d}_${p}_${i.width}x${i.height}`, i.data)
  }
})
writeFileSync(resolve(uit, 'kop.json'), JSON.stringify(kop))

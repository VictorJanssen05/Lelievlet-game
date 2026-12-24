// Stap 1: kant-en-klare bomen uit TreeGen Studio (https://github.com/SamG-Coder/ProcThreeTree, MIT) als losse getallen en platen.
//   node treegen.mjs <map met ProcThreeTree-main> <uitmap>     (vooraf in die map: npm install --ignore-scripts three@0.187.0)
// Per soort versies: vol (alleen voor de foto's van verre bomen), en drie lichtere voor de bomen om je heen. Kruiden zijn zo al licht (6 driehoeken).
import { writeFileSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
const [, , bron, uit] = process.argv
const { createTree, createMeshLOD } = await import(pathToFileURL(resolve(bron, 'src/index.js')))
const SOORTEN = {
  eik: 'English Oak', beuk: 'European Beech', linde: 'Small-leaved Lime', els: 'Black Alder',
  berk: 'Silver Birch', wilg: 'White Willow', hazelaar: 'Common Hazel', vlier: 'Black Elder',
}
const TREDEN = [1, 0.2, 0.08, 0.028]
const LAAG = 0.006      // extra lichte versie van de struiken, voor de lage begroeiing onder de bomen
const PLANTEN = {
  adelaarsvaren: 'Bracken', wijfjesvaren: 'Lady Fern', fluitenkruid: 'Cow Parsley', boskortsteel: 'False Brome',
  kropaar: "Cock's-Foot", kattenstaart: 'Purple Loosestrife', margriet: 'Oxeye Daisy', lis: 'Yellow Flag Iris',
}
mkdirSync(uit, { recursive: true })
for (const [naam, soort] of [...Object.entries(SOORTEN), ...Object.entries(PLANTEN)]) {
  const plant = naam in PLANTEN
  const boom = createTree({ species: soort, seed: plant ? 3 : 334, resolution: 512, ...(plant ? {} : { organ: 'none' }) })
  const treden = plant ? [1] : naam === 'hazelaar' || naam === 'vlier' ? [...TREDEN, LAAG] : TREDEN
  const kop = { delen: {}, platen: {} }
  const stukken = []
  let plek = 0
  const zet = (k, a) => {
    const b = Buffer.from(a.buffer, a.byteOffset, a.byteLength)
    kop.delen[k] = [a.constructor.name, plek, b.length]
    stukken.push(b)
    plek += b.length
  }
  treden.forEach((deel, t) => {
    const model = deel === 1 ? boom : createMeshLOD(boom, deel)
    let n = 0
    model.traverse(m => {
      if (!m.isMesh) return
      const d = m.name === 'leaf' ? 'blad' : 'stam'
      for (const a of ['position', 'normal', 'uv', 'color', 'wind']) if (m.geometry.attributes[a]) zet(`${d}${t}_${a}`, m.geometry.attributes[a].array)
      zet(`${d}${t}_index`, Uint32Array.from(m.geometry.index.array))
      n += m.geometry.index.count / 3
      if (t === 0) for (const p of ['map', 'normalMap']) {
        const i = m.material[p].image
        kop.platen[`${d}_${p}`] = [i.width, i.height]
        zet(`${d}_${p}`, i.data)
      }
    })
    console.log(naam, deel, n)
  })
  writeFileSync(resolve(uit, naam + '.bin'), Buffer.concat(stukken))
  writeFileSync(resolve(uit, naam + '.json'), JSON.stringify(kop))
}

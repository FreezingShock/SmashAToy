// The Toy Cannons, a row per stage, each rarity big, and the upgrade board front and back:
// lune run tools/machines/cannons /tmp/cannons.json && node tools/machines/cannons.mjs /tmp/cannons.json <out folder>
import { mkdirSync, readFileSync } from 'node:fs'
import { open } from './stage.mjs'
const [file, out] = process.argv.slice(2)
mkdirSync(out, { recursive: true })
const { machines, signs } = JSON.parse(readFileSync(file))
const row = await open(1900, 760), one = await open(1100, 1100), trio = await open(1900, 900)
for (const stage of [1, 2, 3]) {
  const list = machines.filter(m => m.stage === stage)
  await row.save(list.map((m, i) => ({ parts: m.parts, x: (i - 1) * 17, turn: 0 })), { at: [0, 26, 70], look: [0, 10, 0], fov: 22 }, `${out}/stage${stage}.jpg`)
}
for (const id of ['cannon_covered', 'cannon_legendary_1', 'cannon_mythic_2', 'cannon_divine_3'])
  await one.save([{ parts: machines.find(m => m.name === id).parts, turn: 24 }], { at: [0, 17, 38], look: [0, 9.5, 0], fov: 36 }, `${out}/${id}.jpg`)
await one.save([{ parts: machines.find(m => m.name === 'cannon_legendary_2').parts }], { at: [0, 11.4, 9.4], look: [0, 2.5, -0.7], fov: 60 }, `${out}/playing.jpg`)
await trio.save(signs.map((s, i) => ({ parts: s.parts, x: (i - 1.5) * 9.5 })), { at: [0, 9, 46], look: [0, 7.6, 0], fov: 24 }, `${out}/signs.jpg`)
await trio.save(signs.map((s, i) => ({ parts: s.parts, x: (i - 1.5) * 9.5, turn: 180 })), { at: [0, 9, 46], look: [0, 7.6, 0], fov: 24 }, `${out}/signs-back.jpg`)
await row.close(); await one.close(); await trio.close()

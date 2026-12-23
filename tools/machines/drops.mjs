// The Toy Drop machines, a row per stage, one big, and the upgrade board front and back:
// lune run tools/machines/drops /tmp/drops.json && node tools/machines/drops.mjs /tmp/drops.json <out folder>
import { mkdirSync, readFileSync } from 'node:fs'
import { open } from './stage.mjs'
const [file, out] = process.argv.slice(2)
mkdirSync(out, { recursive: true })
const { machines, signs } = JSON.parse(readFileSync(file))
const row = await open(2400, 620), one = await open(1100, 1300), trio = await open(1500, 900)
for (const stage of [1, 2, 3]) {
  const list = machines.filter(m => m.stage === stage)
  await row.save(list.map((m, i) => ({ parts: m.parts, x: (i - 3) * 16.5 })), { at: [0, 13, 118], look: [0, 11, 0], fov: 14.5 }, `${out}/stage${stage}.jpg`)
}
for (const id of ['drop_common_1', 'drop_legendary_3', 'drop_divine_3'])
  await one.save([{ parts: machines.find(m => m.name === id).parts, turn: 14 }], { at: [0, 13, 40], look: [0, 11.3, 0], fov: 36 }, `${out}/${id}.jpg`)
await trio.save(signs.map((s, i) => ({ parts: s.parts, x: (i - 1) * 9.5 })), { at: [0, 9, 40], look: [0, 7.4, 0], fov: 24 }, `${out}/signs.jpg`)
await trio.save(signs.map((s, i) => ({ parts: s.parts, x: (i - 1) * 9.5, turn: 180 })), { at: [0, 9, 40], look: [0, 7.4, 0], fov: 24 }, `${out}/signs-back.jpg`)
await row.close(); await one.close(); await trio.close()

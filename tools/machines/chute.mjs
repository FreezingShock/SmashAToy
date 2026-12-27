// The Worker Chute from the front and from the side:
// lune run tools/machines/chute /tmp/chute.json && node tools/machines/chute.mjs /tmp/chute.json <out folder>
import { mkdirSync, readFileSync } from 'node:fs'
import { open } from './stage.mjs'
const [file, out] = process.argv.slice(2)
mkdirSync(out, { recursive: true })
const parts = JSON.parse(readFileSync(file))
const one = await open(1000, 1300, 2)
await one.save([{ parts }], { at: [0, 12, 40], look: [0, 11.2, 0], fov: 35 }, `${out}/front.jpg`)
await one.save([{ parts, turn: 28 }], { at: [0, 9, 40], look: [0, 11, 0], fov: 35 }, `${out}/side.jpg`)
await one.close()

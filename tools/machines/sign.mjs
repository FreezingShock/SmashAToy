// The claw upgrade board alone (front and back) and beside its machine:
// lune run tools/machines/sign /tmp/sign.json && node tools/machines/sign.mjs /tmp/sign.json <out folder>
import { mkdirSync, readFileSync } from 'node:fs'
import { open } from './stage.mjs'
const [file, out] = process.argv.slice(2)
mkdirSync(out, { recursive: true })
// the coin the game puts beside the price, from the icon sheet's picture if one is given
const coin = process.env.COIN && 'data:image/png;base64,' + readFileSync(process.env.COIN).toString('base64')
const states = JSON.parse(readFileSync(file)), one = await open(900, 1200), pair = await open(1500, 1000)
const cam = { at: [0, 9, 34], look: [0, 7.1, 0], fov: 28 }
for (const s of states) {
  for (const p of s.sign) if (coin && p.name === 'Price' && s.name !== 'max') p.icon = coin
  await one.save([{ parts: s.sign }], cam, `${out}/${s.name}.jpg`)
  await one.save([{ parts: s.sign, turn: 180 }], cam, `${out}/${s.name}-back.jpg`)
  await pair.save([{ parts: s.claw, x: -7, turn: 8 }, { parts: s.sign, x: 7.5, turn: -12 }], { at: [0, 13, 50], look: [0, 8, 0], fov: 33 }, `${out}/${s.name}-room.jpg`)
}
const board = JSON.parse(readFileSync(file + '.board')), old = JSON.parse(readFileSync(file + '.oldboard'))
const front = { at: [0, 8, 33], look: [0, 6.2, 0], fov: 30 }
await pair.save([{ parts: old }], front, `${out}/board-before.jpg`)
await pair.save([{ parts: board }], front, `${out}/board-after.jpg`)
// side by side, as they hang in the Arcade: the claw's board and this one
await pair.save([{ parts: states[0].sign, x: -7.5, turn: 14 }, { parts: board, x: 6.5, turn: -8 }], { at: [0, 11, 44], look: [0, 7, 0], fov: 32 }, `${out}/both-boards.jpg`)
await one.close(); await pair.close()

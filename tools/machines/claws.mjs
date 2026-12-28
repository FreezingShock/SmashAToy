// The claw machines, three stages side by side, one picture per rarity:
// lune run tools/dump_models /tmp/models.json && node tools/machines/claws.mjs /tmp/models.json <out folder> [rarity,...] [ratio] [play|win]
// "win" has stars in their eyes. "play" looks down into the pit the way the game does, without the parts it hides.
import { mkdirSync, readFileSync } from 'node:fs'
import { open } from './stage.mjs'
const [file, out, list = '', ratio = '1', view] = process.argv.slice(2)
const shift = { joy: 1.35, look: -1.35 }, happy = p => view === 'win' && shift[p.anim?.kind] ? { ...p, pos: [p.pos[0], p.pos[1], p.pos[2] + shift[p.anim.kind]] } : p
const all = Object.fromEntries(JSON.parse(readFileSync(file)).map(m => [m.id, m])); mkdirSync(out, { recursive: true })
const names = (list || 'common,uncommon,rare,epic,legendary,mythic,divine').split(','), stage = await open(1600, 760, +ratio)
for (const name of names) {
  const row = [1, 2, 3].map(s => ({ parts: all[`claw_${name}_${s}`].parts.filter(p => view !== 'play' || !['Top', 'Front'].includes(p.group)).map(happy), x: (s - 2) * 23.5, turn: view === 'play' ? 0 : 12 }))
  const cam = view === 'play' ? { at: [0, 34, 40], look: [0, 4, 0], fov: 46 } : { at: [0, 15, 62], look: [0, 10.3, 0], fov: 32 }
  await stage.save(row, cam, `${out}/${name}${view ? '-' + view : ''}.jpg`)
}
await stage.close()

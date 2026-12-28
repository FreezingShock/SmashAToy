// Films the frames written by morph.luau:
// node tools/machines/video.mjs <frames.jsonl> <out.mp4> [fps] [only these frames, as pictures: 0,30,60]
import { spawn } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { open } from './stage.mjs'
const [file, out, fps = '24', only] = process.argv.slice(2)
const lines = readFileSync(file, 'utf8').split('\n'), stage = await open(1120, 630)
if (only) for (const i of only.split(',')) { const f = JSON.parse(lines[i]); await stage.save([f], f.cam, `${out}-${i}.jpg`) }
else {
  const film = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-r', fps, '-i', '-', '-c:v', 'libx264', '-crf', '20', '-pix_fmt', 'yuv420p', '-threads', '1', out], { stdio: ['pipe', 'inherit', 'inherit'] })
  for (const line of lines) { const f = JSON.parse(line); film.stdin.write(await stage.shot([f], f.cam)) }
  film.stdin.end(); await new Promise(done => film.on('close', done))
}
await stage.close()

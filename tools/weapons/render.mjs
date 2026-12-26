// NODE_MODULES=<folder with three> node tools/weapons/render.mjs <film.jsonl> <out.mp4 | out.jpg> [frames, like 10,20,40]
// Films what film.luau wrote; with frame numbers it draws those side by side as one picture. SIZE=1800x600 sets another size.
// A preview: the light and bloom are only close to Roblox's. BLOOM=.9,.7,.6 glows about as much as Studio does; look at bright colors with it.
import { createServer } from 'node:http'
import { readFileSync, writeFileSync, unlinkSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { createRequire } from 'node:module'
import path from 'node:path'
const { chromium } = createRequire(import.meta.url)('playwright')
const [json, out, only] = process.argv.slice(2), lines = readFileSync(json, 'utf8').split('\n')
const here = path.dirname(new URL(import.meta.url).pathname), sprites = path.join(here, '../../art/particles/png')
const [W, H] = process.env.SIZE ? process.env.SIZE.split('x').map(Number) : only ? [640, 480] : [960, 540]
const stack = process.env.SIZE ? 'vstack' : 'hstack' // wide pictures go under each other
const map = '<script type="importmap">{"imports":{"three":"/m/three/build/three.module.js","three/addons/":"/m/three/examples/jsm/"}}</script>'
const server = createServer((req, res) => {
  const url = req.url.split('?')[0]
  try {
    if (url === '/') return res.setHeader('content-type', 'text/html'), res.end(map + readFileSync(here + '/page.html', 'utf8'))
    if (url.startsWith('/s/')) return res.end(readFileSync(path.join(sprites, path.basename(url))))
    if (url.startsWith('/i/')) return res.end(readFileSync(path.join(here, '../../art/icons/sheets', path.basename(url))))
    if (url.endsWith('.js')) res.setHeader('content-type', 'text/javascript')
    res.end(readFileSync(path.join(process.env.NODE_MODULES, url.replace('/m/', ''))))
  } catch { res.statusCode = 404; res.end() }
}).listen(0)
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const page = await browser.newPage({ viewport: { width: W, height: H } })
page.on('pageerror', e => console.log(String(e)))
await page.goto(`http://localhost:${server.address().port}/?w=${W}&h=${H}&bloom=${process.env.BLOOM || ''}`)
await page.waitForFunction('window.ready', null, { timeout: 60000 })
const shot = async i => Buffer.from((await page.evaluate(f => window.draw(JSON.parse(f)), lines[i])).split(',')[1], 'base64')
const run = args => spawn('ffmpeg', ['-y', '-loglevel', 'error', ...args], { stdio: ['pipe', 'inherit', 'inherit'] })
let film
if (only) {
  const files = []
  for (const i of only.split(',')) { files.push(`${out}.${i}.jpg`); writeFileSync(files.at(-1), await shot(+i)) }
  film = run([...files.flatMap(f => ['-i', f]), '-filter_complex', files.length > 1 ? `${stack}=inputs=${files.length}` : 'null', '-q:v', '3', out])
  await new Promise(done => film.on('close', done)); files.forEach(f => unlinkSync(f))
} else {
  film = run(['-f', 'image2pipe', '-r', '30', '-i', '-', '-c:v', 'libx264', '-crf', '20', '-pix_fmt', 'yuv420p', out])
  for (let i = 0; i < lines.length; i++) film.stdin.write(await shot(i))
  film.stdin.end(); await new Promise(done => film.on('close', done))
}
await browser.close(); server.close()

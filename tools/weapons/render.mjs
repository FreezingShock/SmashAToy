// NODE_MODULES=<folder with three> node tools/weapons/render.mjs <film.json> <out.mp4 | out.jpg> [frame times, like 0.1,0.4]
// Films what film.luau wrote. With times it draws those moments side by side as one picture.
// A preview: the light is close to Roblox's, and the particles are a small copy of its emitters.
import { createServer } from 'node:http'
import { readFileSync, writeFileSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { createRequire } from 'node:module'
import path from 'node:path'
const { chromium } = createRequire(import.meta.url)('playwright')
const [json, out, times] = process.argv.slice(2)
const here = path.dirname(new URL(import.meta.url).pathname), sprites = path.join(here, '../../art/particles/png')
const [W, H] = times ? [480, 400] : [960, 540]
const map = '<script type="importmap">{"imports":{"three":"/m/three/build/three.module.js","three/addons/":"/m/three/examples/jsm/"}}</script>'
const server = createServer((req, res) => {
  const url = req.url.split('?')[0]
  try {
    if (url === '/') return res.setHeader('content-type', 'text/html'), res.end(map + readFileSync(here + '/page.html', 'utf8'))
    if (url === '/film') return res.end(readFileSync(json))
    if (url.startsWith('/s/')) return res.end(readFileSync(path.join(sprites, path.basename(url))))
    if (url.endsWith('.js')) res.setHeader('content-type', 'text/javascript')
    res.end(readFileSync(path.join(process.env.NODE_MODULES, url.replace('/m/', ''))))
  } catch { res.statusCode = 404; res.end() }
}).listen(0)
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const page = await browser.newPage({ viewport: { width: W, height: H } })
page.on('pageerror', e => console.log(String(e)))
await page.goto(`http://localhost:${server.address().port}/?w=${W}&h=${H}`)
await page.waitForFunction('window.ready', null, { timeout: 60000 })
const shot = async i => Buffer.from((await page.evaluate(i => window.draw(i), i)).split(',')[1], 'base64')
const count = await page.evaluate('window.count')
if (times) {
  const at = await page.evaluate(ts => ts.map(window.frameAt), times.split(',').map(Number)), files = []
  for (let i = 0; i <= Math.max(...at); i++) {
    const picture = at.includes(i) ? await shot(i) : (await page.evaluate(i => window.skip(i), i), null)
    if (picture) { files.push(`${out}.${i}.jpg`); writeFileSync(files.at(-1), picture) }
  }
  const run = spawn('ffmpeg', ['-y', '-loglevel', 'error', ...files.flatMap(f => ['-i', f]), '-filter_complex', files.length > 1 ? `hstack=inputs=${files.length}` : 'null', '-q:v', '3', out], { stdio: 'inherit' })
  await new Promise(done => run.on('close', done))
  const { unlinkSync } = await import('node:fs'); files.forEach(f => unlinkSync(f))
} else {
  const fps = String(await page.evaluate('window.fps'))
  const film = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-r', fps, '-i', '-', '-c:v', 'libx264', '-crf', '20', '-pix_fmt', 'yuv420p', out], { stdio: ['pipe', 'inherit', 'inherit'] })
  for (let i = 0; i < count; i++) film.stdin.write(await shot(i))
  film.stdin.end(); await new Promise(done => film.on('close', done))
}
await browser.close(); server.close()

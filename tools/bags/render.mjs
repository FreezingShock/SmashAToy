// NODE_MODULES=<folder with three> node tools/bags/render.mjs <bags.json> <out.jpg | out.mp4> [turn=28 lift=1.2 far=12 look=3.1 cols=5 w=480 h=480]
// Draws what tools/bags/export.luau wrote: a sheet with every scene and its name, or a film. A preview: light and glow are only close to Roblox's.
import { createServer } from 'node:http'
import { readFileSync, writeFileSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { createRequire } from 'node:module'
import path from 'node:path'
const { chromium } = createRequire(import.meta.url)('playwright')
const [json, out, ...rest] = process.argv.slice(2), scenes = JSON.parse(readFileSync(json, 'utf8')), here = path.dirname(new URL(import.meta.url).pathname)
const o = { turn: 28, lift: 1.2, far: 12, look: 3.1, cols: 5, w: 480, h: 480, names: 1, ...Object.fromEntries(rest.map(r => r.split('=')).map(([k, v]) => [k, +v])) }
const map = '<script type="importmap">{"imports":{"three":"/m/three/build/three.module.js","three/addons/":"/m/three/examples/jsm/"}}</script>'
const server = createServer((req, res) => {
  const url = req.url.split('?')[0]
  try {
    if (url === '/') return res.setHeader('content-type', 'text/html'), res.end(map + readFileSync(here + '/page.html', 'utf8'))
    if (url.endsWith('.js')) res.setHeader('content-type', 'text/javascript')
    res.end(readFileSync(path.join(process.env.NODE_MODULES, url.replace('/m/', ''))))
  } catch { res.statusCode = 404; res.end() }
}).listen(0)
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const page = await browser.newPage({ viewport: { width: o.w, height: o.h } })
page.on('pageerror', e => console.log(String(e)))
await page.goto(`http://localhost:${server.address().port}/?w=${o.w}&h=${o.h}`)
await page.waitForFunction('window.ready', null, { timeout: 60000 })
const film = out.endsWith('.mp4'), rows = Math.ceil(scenes.length / o.cols)
const args = film ? ['-f', 'image2pipe', '-r', '30', '-i', '-', '-c:v', 'libx264', '-crf', '18', '-pix_fmt', 'yuv420p', out]
  : ['-f', 'image2pipe', '-i', '-', '-frames:v', '1', '-vf', `tile=${Math.min(o.cols, scenes.length)}x${rows}`, '-q:v', '2', out]
const run = spawn('ffmpeg', ['-y', '-loglevel', 'error', ...args], { stdio: ['pipe', 'inherit', 'inherit'] })
for (const s of scenes) run.stdin.write(Buffer.from((await page.evaluate(([s, v]) => window.draw(s, v), [s, { ...o, title: o.names ? s.name : '' }])).split(',')[1], 'base64'))
run.stdin.end(); await new Promise(done => run.on('close', done))
await browser.close(); server.close()

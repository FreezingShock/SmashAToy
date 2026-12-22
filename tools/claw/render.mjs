// node tools/claw/render.mjs <film.json> <out folder> [frames: 10,250 or aim+20,carry+60] [ratio]
// Without a frame list it films everything to <out folder>/claw.mp4. Needs three, the @fontsource
// fonts, playwright and ffmpeg; NODE_MODULES says where the npm packages are.
import { createServer } from 'node:http'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { createRequire } from 'node:module'
import path from 'node:path'
const { chromium } = createRequire(import.meta.url)('playwright')
const [film, out, list = '', ratio = '1'] = process.argv.slice(2)
const modules = process.env.NODE_MODULES, here = path.dirname(new URL(import.meta.url).pathname)
const fonts = [['luckiest-guy', 'Luckiest Guy', 400], ['bangers', 'Bangers', 400], ['fredoka-one', 'Fredoka One', 400], ['press-start-2p', 'Press Start 2P', 400],
  ['nunito', 'Nunito', 700], ['monoton', 'Monoton', 400], ['bungee-inline', 'Bungee Inline', 400]]
const head = `<script type="importmap">{"imports":{"three":"/m/three/build/three.module.js","three/addons/":"/m/three/examples/jsm/"}}</script><style>` +
  fonts.map(([id, name, w]) => `@font-face{font-family:"${name}";font-weight:${w};src:url(/m/@fontsource/${id}/files/${id}-latin-${w}-normal.woff2)}`).join('') + '</style>'
const server = createServer((req, res) => {
  const url = req.url.split('?')[0]
  try {
    if (url === '/') return res.setHeader('content-type', 'text/html'), res.end(head + readFileSync(here + '/player.html', 'utf8'))
    if (url === '/film.json') return res.end(readFileSync(film))
    if (url.startsWith('/sheet/')) return res.setHeader('cache-control', 'max-age=999'), res.end(readFileSync(`${here}/../../art/icons/sheets/icons_${url.slice(7)}`))
    if (url.endsWith('.js')) res.setHeader('content-type', 'text/javascript')
    res.end(readFileSync(path.join(modules, url.replace('/m/', ''))))
  } catch { res.statusCode = 404; res.end() }
}).listen(0)
mkdirSync(out, { recursive: true })
const [width, height] = JSON.parse(readFileSync(film)).size
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: Number(ratio) })
page.on('console', m => m.type() === 'error' && console.log(m.text())); page.on('pageerror', e => console.log(String(e)))
await page.goto(`http://localhost:${server.address().port}/?ratio=${ratio}`)
await page.waitForFunction('window.ready', null, { timeout: 20000 })
const marks = await page.evaluate('window.marks'), count = await page.evaluate('window.count')
const shoot = async i => { await page.evaluate(n => window.show(n), i); return page.screenshot({ type: 'jpeg', quality: 92 }) }
if (list) {
  const wanted = list.split(',').map(s => { const [a, b] = s.split('+'); return marks[a] === undefined ? Number(a) : marks[a] + Number(b || 0) }).sort((a, b) => a - b)
  for (const i of wanted) writeFileSync(`${out}/${String(i).padStart(4, '0')}.jpg`, await shoot(Math.min(i, count - 1)))
} else {
  const ff = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-r', '30', '-i', '-', '-c:v', 'libx264', '-crf', '19', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', `${out}/claw.mp4`], { stdio: ['pipe', 'inherit', 'inherit'] })
  for (let i = 0; i < count; i++) if (!ff.stdin.write(await shoot(i))) await new Promise(r => ff.stdin.once('drain', r))
  ff.stdin.end(); await new Promise(r => ff.on('close', r))
}
console.log(count, 'frames', JSON.stringify(marks))
await browser.close(); server.close()

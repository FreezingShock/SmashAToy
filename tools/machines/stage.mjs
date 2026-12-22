// Opens page.html in a browser and returns { draw(models, cam, file), close() }.
// Needs three, @fontsource/fredoka-one and playwright; NODE_MODULES says where the npm packages are.
import { createServer } from 'node:http'
import { readFileSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import path from 'node:path'
const { chromium } = createRequire(import.meta.url)('playwright')
const here = path.dirname(new URL(import.meta.url).pathname), modules = process.env.NODE_MODULES
const head = '<script type="importmap">{"imports":{"three":"/m/three/build/three.module.js","three/addons/":"/m/three/examples/jsm/"}}</script>' +
  '<style>@font-face{font-family:"Fredoka One";src:url(/m/@fontsource/fredoka-one/files/fredoka-one-latin-400-normal.woff2)}' +
  '@font-face{font-family:"Bungee Inline";src:url(/m/@fontsource/bungee-inline/files/bungee-inline-latin-400-normal.woff2)}' +
  '@font-face{font-family:"Teko";font-weight:700;src:url(/m/@fontsource/teko/files/teko-latin-700-normal.woff2)}' +
  '@font-face{font-family:"Londrina Solid";font-weight:900;src:url(/m/@fontsource/londrina-solid/files/londrina-solid-latin-900-normal.woff2)}</style>'
export async function open(w, h, ratio = 1) {
  const server = createServer((req, res) => {
    const url = req.url.split('?')[0]
    try {
      if (url === '/') return res.setHeader('content-type', 'text/html'), res.end(head + readFileSync(here + '/page.html', 'utf8'))
      if (url.endsWith('.js')) res.setHeader('content-type', 'text/javascript')
      res.end(readFileSync(path.join(modules, url.replace('/m/', ''))))
    } catch { res.statusCode = 404; res.end() }
  }).listen(0)
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
  const page = await browser.newPage({ viewport: { width: w, height: h } })
  page.on('pageerror', e => console.log(String(e))); page.on('console', m => m.type() === 'error' && console.log(m.text()))
  await page.goto(`http://localhost:${server.address().port}/?w=${w}&h=${h}&ratio=${ratio}`)
  await page.waitForFunction('window.ready', null, { timeout: 30000 })
  return {
    async shot(models, cam) {
      const url = await page.evaluate(async ([m, c]) => { await window.load(m); window.draw(m, c); return document.querySelector('canvas').toDataURL('image/jpeg', .93) }, [models, cam])
      return Buffer.from(url.split(',')[1], 'base64')
    },
    async save(models, cam, file) { writeFileSync(file, await this.shot(models, cam)) },
    async close() { await browser.close(); server.close() },
  }
}

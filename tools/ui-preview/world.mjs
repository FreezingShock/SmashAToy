// node tools/ui-preview/world.mjs <world.json> <out folder> [frames per spot] [stop numbers, like 1,2]
// W=844 H=390 in front gives a phone's picture.
// Pictures of every stop on the title screen's camera tour. Needs three, esbuild and playwright (UI_FONTS is their node_modules).
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
const { build } = createRequire(process.env.UI_FONTS + '/')('esbuild');
const [json, out, frames = '1', only] = process.argv.slice(2);
const W = +(process.env.W || 1280), H = +(process.env.H || 720);
const here = path.dirname(new URL(import.meta.url).pathname), world = fs.readFileSync(json, 'utf8');
const js = await build({ entryPoints: [path.join(here, 'world.js')], bundle: true, write: false, format: 'iife', nodePaths: [process.env.UI_FONTS] });
fs.mkdirSync(out, { recursive: true });
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: W, height: H } });
page.on('pageerror', (e) => console.error(e.message));
const html = path.join(out, `.world${only || ''}.html`), font = `${process.env.UI_FONTS}/@fontsource/luckiest-guy/files/luckiest-guy-latin-400-normal.woff2`;
fs.writeFileSync(html, `<style>@font-face{font-family:"Luckiest Guy";src:url(${pathToFileURL(font)})}</style><body></body>`);
await page.goto(pathToFileURL(html).href);
await page.evaluate(() => document.fonts.load('20px "Luckiest Guy"'));
await page.addScriptTag({ content: js.outputFiles[0].text });
await page.evaluate(([d, w, h]) => window.setup(JSON.parse(d), w, h), [world, W, H]);
const { spots, lights } = JSON.parse(world), n = +frames;
if (lights) await page.evaluate((u) => window.glow(u), `data:image/png;base64,${fs.readFileSync(path.join(here, '../../art/particles/png/glow.png'), 'base64')}`);
for (let s = 0; s < spots.length; s++) if (!only || only.split(',').includes(String(s + 1))) { if (lights) await page.evaluate((l) => window.light(l.rays), lights[s]); for (let f = 0; f < n; f++) {
  const url = await page.evaluate(([a, b]) => window.look(a, b), [s, n === 1 ? 0.5 : f / (n - 1)]);
  fs.writeFileSync(path.join(out, spots[s].fov ? `${spots[s].name}.jpg` : `${s + 1}-${String(f).padStart(3, '0')}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
} }
await browser.close();
fs.unlinkSync(html);

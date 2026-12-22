// node tools/traits/render.mjs <toys.json> <out folder>   needs three, esbuild and playwright installed
import { build } from 'esbuild';
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
// packages are found beside the script or in NODE_PATH's folder
const { chromium } = createRequire(import.meta.url)('playwright');

const [json, out] = process.argv.slice(2);
const here = path.dirname(new URL(import.meta.url).pathname);
const js = await build({ entryPoints: [path.join(here, 'preview.js')], bundle: true, write: false, format: 'iife', nodePaths: [path.resolve('node_modules')] });
const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 1800, height: 2200 } });
page.on('pageerror', (e) => console.error(e.message));
await page.setContent(`<style>body{margin:0;background:#1a1430}canvas{display:block}
div{position:absolute;text-align:center;font-family:'Fredoka One','Baloo 2','Nunito',sans-serif;text-shadow:0 2px 4px #000}
b{display:block;font-size:28px}i{font-style:normal;color:#e8e0ff;font-size:17px}</style>`);
await page.addScriptTag({ content: js.outputFiles[0].text });
const sheets = JSON.parse(fs.readFileSync(json, 'utf8'));
for (const name of Object.keys(sheets)) {
  await page.evaluate(([s, n]) => window.draw(s, n), [sheets, name]);
  const box = await page.locator('canvas').boundingBox();
  await page.screenshot({ path: path.join(out, `traits-${name}.png`), clip: box });
}
await browser.close();

// node tools/arcade/shoot.mjs <folder of export> <out folder> <spot:stage,...>     W, H and D (sharpness) in front
// Pictures of the Arcade: `room:4` is the whole room in Crystal, `room:mix` every part at another stage.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const mods = process.env.NODE_MODULES || 'node_modules', here = path.dirname(new URL(import.meta.url).pathname);
const need = createRequire('/opt/node22/lib/node_modules/'), { build } = createRequire(path.resolve(mods) + '/')('esbuild');
const { chromium } = need('playwright');
const [from, out, list] = process.argv.slice(2), W = +(process.env.W || 1280), H = +(process.env.H || 720), D = +(process.env.D || 1);
fs.mkdirSync(out, { recursive: true });
const js = await build({ stdin: { contents: "import { createView, SPOTS } from './view.js'; Object.assign(window, { createView, SPOTS })", resolveDir: here }, bundle: true, write: false, nodePaths: [path.resolve(mods)] });
const data = JSON.parse(fs.readFileSync(`${from}/arcade.json`, 'utf8'), (_, v) => (v && typeof v === 'object' && !Object.keys(v).length ? [] : v)), pictures = {}; // an empty Luau table is written as {}
for (const { picture } of data.signs) { const f = `${from}/signs/${picture}.png`; if (fs.existsSync(f)) pictures[picture] = 'data:image/png;base64,' + fs.readFileSync(f, 'base64'); }
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }), page = await browser.newPage({ viewport: { width: W, height: H } });
page.on('pageerror', (e) => console.error(e.message)); page.on('console', (m) => m.type() === 'error' && console.error(m.text().slice(0, 600)));
await page.setContent('<body style="margin:0"><canvas id=c></canvas>'); await page.addScriptTag({ content: js.outputFiles[0].text });
await page.evaluate(async ([data, pictures, width, height, dpr]) => { window.v = await createView({ data, pictures, canvas: document.getElementById('c'), width, height, dpr }); }, [data, pictures, W, H, D]);
for (const shot of list.split(',')) {
  const [spot, stage] = shot.split(':');
  const url = await page.evaluate(([spot, stage]) => {
    Object.keys(v.stage).forEach((area, i) => v.set(area, stage === 'mix' ? [3, 2, 2, 3, 4, 5, 2, 3, 1, 4, 5][i] : +stage));
    v.look(SPOTS[spot][1], SPOTS[spot][2]); v.draw(); return document.getElementById('c').toDataURL('image/jpeg', 0.92);
  }, [spot, stage]);
  fs.writeFileSync(`${out}/${spot}_${stage}.jpg`, Buffer.from(url.split(',')[1], 'base64')); console.log(shot);
}
await browser.close();

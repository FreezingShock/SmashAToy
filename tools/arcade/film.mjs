// node tools/arcade/film.mjs <folder of live.luau> <folder of export> [frame,frame]     W and H in front
// Draws the films of tools/arcade/live: <part>_<stage>.mp4 each, or with a list only those frames as pictures.
// The export (tools/arcade/export, once) gives the writing on the signs.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const mods = process.env.NODE_MODULES || 'node_modules', here = path.dirname(new URL(import.meta.url).pathname);
const need = createRequire('/opt/node22/lib/node_modules/'), { build } = createRequire(path.resolve(mods) + '/')('esbuild');
const { chromium } = need('playwright');
const [dir, from, only] = process.argv.slice(2), W = +(process.env.W || 960), H = +(process.env.H || 540);
const js = await build({ stdin: { contents: "import { createView } from './view.js'; Object.assign(window, { createView })", resolveDir: here }, bundle: true, write: false, nodePaths: [path.resolve(mods)] });
const { rows, films, fps } = JSON.parse(fs.readFileSync(`${dir}/film.json`, 'utf8')), signs = JSON.parse(fs.readFileSync(`${from}/arcade.json`, 'utf8')).signs, pictures = {};
for (const { picture } of signs) { const f = `${from}/signs/${picture}.png`; if (fs.existsSync(f)) pictures[picture] = 'data:image/png;base64,' + fs.readFileSync(f, 'base64'); }
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }), page = await browser.newPage({ viewport: { width: W, height: H } });
page.on('pageerror', (e) => console.error(e.message));
await page.setContent('<body style="margin:0"><canvas id=c></canvas>'); await page.addScriptTag({ content: js.outputFiles[0].text });
const areas = Object.fromEntries(['floor', 'walls', 'roof', 'beams'].map((a) => [a, [[], [], [], [], []]]));
await page.evaluate(async ([data, pictures, width, height, rows]) => { window.rows = rows; window.v = await createView({ data, pictures, canvas: document.getElementById('c'), width, height }); }, [{ areas, fixed: [], signs }, pictures, W, H, rows]);
for (const [name, film] of Object.entries(films)) {
  await page.evaluate(([eye, look]) => v.look(eye, look), [film.eye, film.look]);
  const [x, , z] = film.stand, person = [[0, 3, 0, 2, 2, 1, '#3c78dc'], [-0.5, 1, 0, 0.95, 2, 1, '#28345a'], [0.5, 1, 0, 0.95, 2, 1, '#28345a'], [-1.5, 3, 0, 0.95, 2, 1, '#f0c8a0'], [1.5, 3, 0, 0.95, 2, 1, '#f0c8a0'], [0, 4.6, 0, 1.2, 1.2, 1.2, '#f0c8a0']]
    .map(([a, b, c, sx, sy, sz, color]) => [[x + a, b, z + c, 1, 0, 0, 0, 1, 0, 0, 0, 1], [sx, sy, sz], color, 'SmoothPlastic', 'Block', 0, 0]);
  const tmp = `${dir}/${name}`; fs.mkdirSync(tmp, { recursive: true });
  const list = only ? only.split(',').map(Number) : film.frames.keys();
  for (const i of list) {
    const url = await page.evaluate(([idx, person]) => { v.frame([...idx.map((k) => rows[k - 1]), ...person]); v.draw(); return document.getElementById('c').toDataURL('image/jpeg', 0.9); }, [film.frames[i], person]);
    fs.writeFileSync(`${tmp}/${String(i).padStart(3, '0')}.jpg`, Buffer.from(url.split(',')[1], 'base64'));
  }
  if (!only) execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(fps), '-i', `${tmp}/%03d.jpg`, '-pix_fmt', 'yuv420p', '-crf', '20', `${dir}/${name}.mp4`]);
  console.log(name);
}
await browser.close();

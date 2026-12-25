// node tools/ui-preview/teleport.mjs <folder written by teleport.luau> [frame,frame]
// Draws the film of the voxel teleport: the map and the cubes, the play screen, then the cover on top.
// Writes f-000.jpg and on into the folder. UI_FONTS as in world.mjs; first draw the play screen with
//   node tools/ui-preview/render.mjs <folder>/ui.json <folder> "" "" 1
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
const { chromium } = createRequire(import.meta.url)('playwright');
const { build } = createRequire(process.env.UI_FONTS + '/')('esbuild');
const [dir, only] = process.argv.slice(2);
const here = path.dirname(new URL(import.meta.url).pathname);
const { frames, view } = JSON.parse(fs.readFileSync(path.join(dir, 'film.json'), 'utf8')), [w, h] = view;
const js = await build({ entryPoints: [path.join(here, 'world.js')], bundle: true, write: false, format: 'iife', nodePaths: [process.env.UI_FONTS] });
const hud = `data:image/png;base64,${fs.readFileSync(path.join(dir, h < 500 ? 'hud-phone.png' : 'hud.png')).toString('base64')}`;
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: w, height: h } });
page.on('pageerror', (e) => console.error(e.message));
await page.setContent('<body></body>');
await page.addScriptTag({ content: js.outputFiles[0].text });
await page.evaluate(async ([world, hud, w, h]) => {
  window.setup(JSON.parse(world), w, h);
  window.sheet = Object.assign(document.createElement('canvas'), { width: w, height: h });
  window.hud = new Image(); window.hud.src = hud; await window.hud.decode();
}, [fs.readFileSync(path.join(dir, 'world.json'), 'utf8'), hud, w, h]);
const list = only ? only.split(',').map(Number) : frames.map((_, i) => i);
const many = (x) => Object.values(x); // an empty list comes out of Luau as {}
for (const i of list) {
  const f = frames[i];
  const url = await page.evaluate(([f, w, h]) => {
    window.frame({ parts: f.parts, camera: f.camera, view: [w, h] });
    const g = window.sheet.getContext('2d');
    g.drawImage(document.querySelector('canvas'), 0, 0, w, h);
    g.drawImage(window.hud, 0, 0, w, h);
    if (f.back) { g.fillStyle = 'rgb(23,14,46)'; g.fillRect(0, 0, w, h); }
    const box = ([x, y, s, turn, r, gr, b], bits) => {
      g.save(); g.translate(x, y); g.rotate((turn * Math.PI) / 180);
      for (const [from, to, k] of bits ? [[0, 1, 0.9]] : [[0, 0.125, 1], [0.125, 0.845, 0.89], [0.845, 1, 0.62]]) {
        g.fillStyle = `rgb(${r * k},${gr * k},${b * k})`; g.fillRect(-s / 2, -s / 2 + s * from, s, s * (to - from) + 0.5);
      }
      g.restore();
    };
    f.cells.forEach((c) => box(c, false)); f.bits.forEach((c) => box(c, true));
    return window.sheet.toDataURL('image/jpeg', 0.92);
  }, [{ ...f, parts: many(f.parts), cells: many(f.cells), bits: many(f.bits) }, w, h]);
  fs.writeFileSync(path.join(dir, `f-${String(i).padStart(3, '0')}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
}
await browser.close();

// node tools/ui-preview/trail.mjs <folder written by trail.luau> [frame,frame]
// Draws the film of the goal trail: f-000.jpg and on, and trail.mp4 when every frame is drawn (ffmpeg).
// A sign with a picture in signs/ (drawn by render.mjs) shows that. UI_FONTS as in world.mjs. The column of light over the goal is not drawn; neon is only close.
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
const { chromium } = createRequire(import.meta.url)('playwright');
const { build } = createRequire(process.env.UI_FONTS + '/')('esbuild');
const [dir, only] = process.argv.slice(2);
const here = path.dirname(new URL(import.meta.url).pathname);
const { frames, fps, view } = JSON.parse(fs.readFileSync(path.join(dir, 'film.json'), 'utf8')), [w, h] = view;
const js = await build({ entryPoints: [path.join(here, 'world.js')], bundle: true, write: false, format: 'iife', nodePaths: [process.env.UI_FONTS] });
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: w, height: h } });
page.on('pageerror', (e) => console.error(e.message));
await page.setContent('<body></body>');
await page.addScriptTag({ content: js.outputFiles[0].text });
const world = JSON.parse(fs.readFileSync(path.join(dir, 'world.json'), 'utf8'));
const drawn = world.parts.filter((p) => p.sign?.picture && fs.existsSync(path.join(dir, 'signs', p.sign.picture + '.png')));
for (const p of drawn) p.sign.image = `data:image/png;base64,${fs.readFileSync(path.join(dir, 'signs', p.sign.picture + '.png'), 'base64')}`;
await page.evaluate(([world, w, h]) => window.setup(world, w, h), [world, w, h]);
if (drawn.length) await page.waitForFunction(() => window.signsReady);
for (const i of only ? only.split(',').map(Number) : frames.keys()) {
  const url = await page.evaluate(([f, view, i]) => window.frame({ ...f, i, parts: Object.values(f.parts), view }), [frames[i], view, i]);
  fs.writeFileSync(path.join(dir, `f-${String(i).padStart(3, '0')}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
}
await browser.close();
if (!only) execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(fps), '-i', path.join(dir, 'f-%03d.jpg'), '-pix_fmt', 'yuv420p', '-crf', '20', path.join(dir, 'trail.mp4')]);

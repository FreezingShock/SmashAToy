// node tools/tycoon/film.mjs <data.json> <out folder> [clip,clip] [times]     (from the game folder)
// Films the builds of clips.json. `times` (such as 1.2,2.5) draws stills instead. UI_FONTS as in previews.md.
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
const { chromium } = createRequire(import.meta.url)('playwright');
const { build } = createRequire(process.env.UI_FONTS + '/')('esbuild');
const [json, out, only, times] = process.argv.slice(2), here = path.dirname(new URL(import.meta.url).pathname);
const clips = JSON.parse(fs.readFileSync(path.join(here, 'clips.json'), 'utf8')), [W, H, FPS] = [+(process.env.W || 1280), +(process.env.H || 720), 30];
const js = (await build({ entryPoints: [path.join(here, 'film.js')], bundle: true, write: false, format: 'iife', nodePaths: [process.env.UI_FONTS] })).outputFiles[0].text;
const data = fs.readFileSync(json, 'utf8'), names = only ? only.split(',') : Object.keys(clips);
fs.mkdirSync(out, { recursive: true });
const font = fs.readFileSync(path.join(process.env.UI_FONTS, '@fontsource/teko/files/teko-latin-700-normal.woff2'), 'base64');
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const queue = [...names];
async function work() {
  const page = await browser.newPage({ viewport: { width: W, height: H } }); page.on('pageerror', (e) => console.error(e.message)); page.on('console', (m) => m.type() === 'error' && console.error(m.text()));
  await page.setContent(`<style>@font-face{font-family:Teko;font-weight:700;src:url(data:font/woff2;base64,${font})}</style><body><span style="font:700 9px Teko">0</span></body>`);
  await page.evaluate(() => document.fonts.load('700 20px Teko')); await page.addScriptTag({ content: js });
  await page.evaluate(([d, w, h]) => window.start(JSON.parse(d), w, h), [data, W, H]);
  for (let name; (name = queue.shift());) {
    const c = clips[name]; c.wait ??= 0.9; const own = !!c.keys; c.seconds ??= c.wait + (await page.evaluate((id) => window.length(id), c.id)) + 0.5; await page.evaluate(([c, own]) => (own ? window.scene(c) : window.clip(c)), [c, own]);
    const total = Math.ceil(c.seconds * FPS), want = times ? times.split(',').map((t) => Math.round(+t * FPS)) : null, dir = path.join(out, name + '_frames'); fs.mkdirSync(dir, { recursive: true }); const began = Date.now();
    for (let i = 0; i < (want ? Math.max(...want) + 1 : total); i++) { const url = await page.evaluate(([i, f, d, own]) => (own ? window.sceneStep : window.step)(i, f, d), [i, FPS, !want || want.includes(i), own]); if (url) fs.writeFileSync(want ? path.join(out, `${name}-${(i / FPS).toFixed(1)}.jpg`) : path.join(dir, `${String(i).padStart(4, '0')}.jpg`), Buffer.from(url.split(',')[1], 'base64')); }
    fs.writeFileSync(path.join(out, name + '.json'), JSON.stringify({ seconds: c.seconds, log: await page.evaluate(() => window.stage.log) }));
    if (want) fs.rmSync(dir, { recursive: true }); else { execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(FPS), '-i', path.join(dir, '%04d.jpg'), '-pix_fmt', 'yuv420p', '-crf', '20', '-preset', 'medium', path.join(out, name + '.mp4')]); fs.rmSync(dir, { recursive: true }); }
    console.log(name, total, 'frames', ((Date.now() - began) / 1000).toFixed(0) + 's');
  }
}
await Promise.all(Array.from({ length: +(process.env.PAGES || 1) }, work));
await browser.close();

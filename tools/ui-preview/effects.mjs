// node tools/ui-preview/effects.mjs <out.mp4 or out.png> <film.json> [other film.json: shown left of it, as "before"] [only=a,b] [at=3,9,15]
// Draws what effects.luau filmed: every effect one after another as a video, or with `at` those frames as one picture.
import { createRequire } from 'node:module';
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
const { chromium } = createRequire(import.meta.url)('playwright');
const [out, ...rest] = process.argv.slice(2);
const option = (name) => rest.find((r) => r.startsWith(name + '='))?.split('=')[1].split(',');
const files = rest.filter((r) => r.endsWith('.json')), films = files.map((f) => JSON.parse(fs.readFileSync(f, 'utf8')));
const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..');
const names = option('only') || films[0].order, at = option('at')?.map(Number);
const sides = films.length === 2 ? [[films[1], 'BEFORE'], [films[0], 'AFTER']] : [[films[0], '']];
const W = 640, H = 560;
const art = Object.fromEntries(fs.readdirSync(path.join(root, 'art/particles/png')).map((f) => [f.slice(0, -4), 'data:image/png;base64,' + fs.readFileSync(path.join(root, 'art/particles/png', f)).toString('base64')]));
const browser = await chromium.launch(), page = await browser.newPage();
page.on('pageerror', (e) => console.error(e.message));
await page.evaluate(async ([art, W, H]) => {
  window.art = {};
  for (const k in art) { const i = new Image(); i.src = art[k]; await i.decode(); window.art[k] = i; }
  const tinted = new Map();
  // Roblox multiplies the picture by the color, then lays it over (Blend 0) or adds it (Blend 1)
  window.tint = (name, frame, c) => {
    const q = c.map((v) => Math.min(255, Math.round(v / 12) * 12)), key = [name, frame, ...q].join();
    if (tinted.has(key)) return tinted.get(key);
    if (tinted.size > 3000) tinted.clear();
    const im = window.art[name], s = frame < 0 ? im.width : im.width / 4, o = new OffscreenCanvas(s, s), g = o.getContext('2d');
    const from = [frame < 0 ? 0 : (frame % 4) * s, frame < 0 ? 0 : Math.floor(frame / 4) * s, s, s, 0, 0, s, s];
    g.drawImage(im, ...from); g.globalCompositeOperation = 'multiply'; g.fillStyle = `rgb(${q})`; g.fillRect(0, 0, s, s);
    g.globalCompositeOperation = 'destination-in'; g.drawImage(im, ...from);
    tinted.set(key, o); return o;
  };
  window.cell = (g, x0, y0, list, label, sub) => {
    g.save(); g.beginPath(); g.rect(x0, y0, W, H); g.clip();
    const wall = g.createLinearGradient(0, y0, 0, y0 + H); wall.addColorStop(0, '#3a2f6b'); wall.addColorStop(1, '#1d1740'); g.fillStyle = wall; g.fillRect(x0, y0, W, H);
    for (const [name, frame, x, y, hw, hh, turn, alpha, r, gr, b, blend] of Object.values(list)) {
      if (alpha <= 0 || hw <= 0) continue;
      const im = window.tint(name, frame, [r, gr, b]);
      g.setTransform(1, 0, 0, 1, x0 + W / 2 + x, y0 + H / 2 + y); g.rotate((turn * Math.PI) / 180);
      if (blend < 1) { g.globalCompositeOperation = 'source-over'; g.globalAlpha = Math.min(1, alpha * (1 - blend)); g.drawImage(im, -hw, -hh, hw * 2, hh * 2); }
      if (blend > 0) { g.globalCompositeOperation = 'lighter'; g.globalAlpha = Math.min(1, alpha * blend); g.drawImage(im, -hw, -hh, hw * 2, hh * 2); }
    }
    g.restore(); g.fillStyle = '#fff'; g.font = 'bold 26px sans-serif'; g.fillText(label, x0 + 16, y0 + 36); g.font = '18px sans-serif'; g.fillStyle = '#c9c0ee'; g.fillText(sub, x0 + 16, y0 + 62);
    g.strokeStyle = '#0e0a24'; g.lineWidth = 4; g.strokeRect(x0, y0, W, H);
  };
  window.stage = (w, h) => { window.c = document.createElement('canvas'); window.c.width = w; window.c.height = h; window.g = window.c.getContext('2d'); };
}, [art, W, H]);
const frame = (film, name, i) => film.film[name]?.frames[i] || [];
if (at) { // a sheet: a row for every effect and side, a column for every moment
  const rows = names.flatMap((n) => sides.map(([f, l]) => [f, l, n]));
  await page.evaluate(([w, h]) => window.stage(w, h), [W * at.length, H * rows.length]);
  for (const [r, [film, label, name]] of rows.entries()) for (const [k, i] of at.entries())
    await page.evaluate((a) => window.cell(window.g, ...a), [k * W, r * H, frame(film, name, i), k ? '' : label || name, k ? '' : label ? name : '']);
  fs.writeFileSync(out, Buffer.from((await page.evaluate(() => window.c.toDataURL('image/png'))).split(',')[1], 'base64'));
} else {
  await page.evaluate(([w, h]) => window.stage(w, h), [W * sides.length, H]);
  const enc = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-c:v', 'mjpeg', '-r', String(films[0].fps), '-i', '-', '-pix_fmt', 'yuv420p', '-crf', '20', out], { stdio: ['pipe', 'inherit', 'inherit'] });
  for (const name of names) {
    const all = sides.map(([f]) => f.film[name]?.frames || []);
    let last = 24; all.forEach((frames) => Object.values(frames).forEach((l, i) => { if (Object.keys(l).length) last = Math.max(last, i + 1); }));
    for (let i = 0; i < Math.min(last + 8, 90); i++) {
      const data = await page.evaluate(([cells, W]) => { cells.forEach(([list, label, sub], k) => window.cell(window.g, k * W, 0, list, label, sub)); return window.c.toDataURL('image/jpeg', 0.92); },
        [sides.map(([f, l]) => [frame(f, name, i), l || name, l ? name.replace('reveal_', 'reveal: ') : '']), W]);
      if (!enc.stdin.write(Buffer.from(data.split(',')[1], 'base64'))) await new Promise((r) => enc.stdin.once('drain', r));
    }
  }
  enc.stdin.end(); await new Promise((r) => enc.on('close', r));
}
await browser.close();

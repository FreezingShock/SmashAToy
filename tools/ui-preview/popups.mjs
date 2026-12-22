// node tools/ui-preview/popups.mjs <film.json> <out folder> [frames: 10,small-sale+8] [background picture, or an .mp4 to lay it over]
// Draws what popups.luau filmed: the frames asked for, or all of it to <out folder>/popups.mp4.
// Needs playwright and ffmpeg, and the fonts of docs/guides/previews.md in the folder named by UI_FONTS.
import { createRequire } from 'node:module';
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
const [json, out, only = '', back] = process.argv.slice(2);
const film = JSON.parse(fs.readFileSync(json, 'utf8')), [width, height] = film.size;
const tidy = (n) => { n.children = Object.values(n.children); n.children.forEach(tidy); };
film.still ??= { class: 'Frame', BackgroundTransparency: 1, Size: [1, 0, 1, 0], children: {} }; film.marks ??= {};
tidy(film.still); film.frames.forEach(tidy);
const over = back?.endsWith('.mp4') ? back : null, wall = over ? null : back;
const here = path.dirname(new URL(import.meta.url).pathname), root = path.resolve(here, '../..');
const href = (p) => pathToFileURL(path.resolve(p)).href;
const fontFile = (id, w) => `${process.env.UI_FONTS}/@fontsource/${id}/files/${id}-latin-${w}-normal.woff2`;
const families = JSON.parse(fs.readFileSync(path.join(here, 'fonts.json'), 'utf8')).families;
const fonts = [...new Map(Object.values(families).flatMap(([name, id, weights]) => weights.map((w) => [name + w, [name, id, w]]))).values()]
  .filter(([, id, w]) => fs.existsSync(fontFile(id, w)));
const faces = fonts.map(([name, id, w]) => `@font-face{font-family:"${name}";font-weight:${w};src:url(${pathToFileURL(fontFile(id, w))})}`).join('');
const fontScript = `<script>window.FONTS=${JSON.stringify(families)}</script>`;
fs.mkdirSync(out, { recursive: true });
const html = path.join(out, '.film.html');
fs.writeFileSync(html, `<meta charset=utf8><style>${faces}body{margin:0;overflow:hidden;background:${over ? 'transparent' : wall ? `url(${href(wall)}) center/cover` : '#3b3f66'}}div.page{position:absolute;inset:0}</style><body><div class=page id=still></div><div class=page id=film></div></body>${fontScript}<script src="${href(path.join(here, 'preview.js'))}"></script>`);
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: only ? 2 : 1 });
page.on('pageerror', (e) => console.error(e.message)); page.on('console', (m) => console.log(m.text()));
await page.goto(href(html));
await page.evaluate((l) => Promise.all(l.map(([f, , w]) => document.fonts.load(`${w} 20px "${f}"`))), fonts);
const used = new Set(), walk = (n) => { if (n.Image) used.add(n.Image); n.children.forEach(walk); };
walk(film.still); film.frames.forEach(walk);
const pictures = Object.fromEntries(Object.entries(film.images).filter(([k]) => used.has(k)).map(([k, v]) => [k, href(path.join(root, v))]));
// the pop-ups' layer sits inside the HUD's root, so it borrows the root's size and scale
const scale = film.still.children.filter((c) => c.class === 'UIScale').reduce((a, c) => a * (c.Scale ?? 1), 1);
await page.evaluate(async ([still, pictures, w, h, dpr]) => { window.pictures = await window.loadImages(pictures); window.paint(still, document.getElementById('still'), window.pictures, w, h, dpr); }, [film.still, pictures, width, height, only ? 2 : 1]);
const shoot = async (i) => {
  const frame = { class: 'Frame', BackgroundTransparency: 1, Size: [1, 0, 1, 0], children: [{ class: 'UIScale', Scale: scale, children: [] }, film.frames[i]] };
  await page.evaluate(([frame, w, h, dpr]) => { const el = document.getElementById('film'); el.innerHTML = ''; window.paint(frame, el, window.pictures, w, h, dpr); }, [frame, width, height, only ? 2 : 1]);
  return page.screenshot(over ? { type: 'png', omitBackground: true } : { type: 'jpeg', quality: 92 });
};
if (only) {
  for (const want of only.split(',')) { const [a, b = 0] = want.split('+'); fs.writeFileSync(`${out}/${want}.jpg`, await shoot(Math.min((film.marks[a] ?? +a) + +b, film.frames.length - 1))); }
} else {
  const ff = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-r', String(film.fps), '-i', '-',
    ...(over ? ['-i', over, '-filter_complex', `[1:v]scale=${width}:${height}[b];[b][0:v]overlay=shortest=1`] : []), '-c:v', 'libx264', '-crf', '20', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', `${out}/popups.mp4`], { stdio: ['pipe', 'inherit', 'inherit'] });
  for (let i = 0; i < film.frames.length; i++) if (!ff.stdin.write(await shoot(i))) await new Promise((r) => ff.stdin.once('drain', r));
  ff.stdin.end(); await new Promise((r) => ff.on('close', r));
}
await browser.close(); fs.unlinkSync(html);

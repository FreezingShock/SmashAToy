// node tools/ui-preview/render.mjs <dump.json> <out folder> [screen,screen] [background picture, or a folder with <screen>.jpg] [scale]
// A screen with a `view` of its own, such as a sign, is drawn at that size, on nothing without a background picture.
// Needs playwright, and the @fontsource packages of docs/guides/previews.md in the folder named by UI_FONTS.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');

const [json, out, only, back, dpr = '2'] = process.argv.slice(2);
const { images, screens } = JSON.parse(fs.readFileSync(json, 'utf8'));
// an empty list comes out of Luau as {}
const tidy = (n) => { n.children = Object.values(n.children); n.children.forEach(tidy); };
Object.values(screens).forEach(tidy);
const here = path.dirname(new URL(import.meta.url).pathname), root = path.resolve(here, '../..');
const url = (p) => pathToFileURL(path.resolve(root, p)).href;
const fontFile = (id, w) => `${process.env.UI_FONTS}/@fontsource/${id}/files/${id}-latin-${w}-normal.woff2`;
const families = JSON.parse(fs.readFileSync(path.join(here, 'fonts.json'), 'utf8')).families;
const fonts = [...new Map(Object.values(families).flatMap(([name, id, weights]) => weights.map((w) => [name + w, [name, id, w]]))).values()]
  .filter(([, id, w]) => fs.existsSync(fontFile(id, w)));
const faces = fonts.map(([name, id, w]) => `@font-face{font-family:"${name}";font-weight:${w};src:url(${pathToFileURL(fontFile(id, w))})}`).join('');
const fontScript = `<script>window.FONTS=${JSON.stringify(families)}</script>`;
fs.mkdirSync(out, { recursive: true });
const page_ = path.join(out, '.page.html');
fs.writeFileSync(page_, `<meta charset=utf8><style>${faces}</style><body></body>${fontScript}<script src="${pathToFileURL(path.join(here, 'preview.js'))}"></script>`);
const browser = await chromium.launch();
const names = Object.keys(screens).filter((n) => !only || only.split(',').includes(n));
// a few at a time: every screen at once runs out of memory
async function draw(name) {
  const [width, height] = screens[name].view || (name.endsWith('-phone') ? [844, 390] : name.endsWith('-tablet') ? [1024, 768] : [1280, 720]);
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: +dpr });
  page.on('pageerror', (e) => console.error(name, e.message)); page.on('console', (m) => console.log(name, m.text()));
  await page.goto(pathToFileURL(page_).href);
  await page.evaluate((list) => Promise.all(list.map(([f, , w]) => document.fonts.load(`${w} 20px "${f}"`))), fonts);
  await page.evaluate((o) => window.show(o), { screen: screens[name], images: Object.fromEntries(Object.entries(images).map(([k, v]) => [k, url(v)])), width, height, back: back && pathToFileURL(path.resolve(fs.statSync(back).isDirectory() ? path.join(back, name + '.jpg') : back)).href, dpr: +dpr });
  if (screens[name].view && !back) await page.evaluate(() => { document.body.style.background = 'none'; });
  await page.screenshot({ path: path.join(out, name + '.png'), omitBackground: !!screens[name].view && !back });
  await page.close();
}
for (let i = 0; i < names.length; i += 6) await Promise.all(names.slice(i, i + 6).map(draw));
await browser.close();
fs.unlinkSync(page_);

// node tools/ui-preview/render.mjs <dump.json> <out folder> [screen,screen] [background picture, or a folder with <screen>.jpg] [scale]
// Needs playwright, and the seven @fontsource packages of docs/guides/previews.md in the folder named by UI_FONTS.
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
const fonts = [['Monoton', 'monoton', 400], ['Bungee Inline', 'bungee-inline', 400], ['Luckiest Guy', 'luckiest-guy', 400], ['Bangers', 'bangers', 400],
  ['Fredoka One', 'fredoka-one', 400], ['Press Start 2P', 'press-start-2p', 400], ['Nunito', 'nunito', 800]];
const faces = fonts.map(([name, id, weight]) => `@font-face{font-family:"${name}";font-weight:${weight};src:url(${pathToFileURL(`${process.env.UI_FONTS}/@fontsource/${id}/files/${id}-latin-${weight}-normal.woff2`)})}`).join('');
fs.mkdirSync(out, { recursive: true });
const page_ = path.join(out, '.page.html');
fs.writeFileSync(page_, `<meta charset=utf8><style>${faces}</style><body></body><script src="${pathToFileURL(path.join(here, 'preview.js'))}"></script>`);
const browser = await chromium.launch();
const names = Object.keys(screens).filter((n) => !only || only.split(',').includes(n));
await Promise.all(names.map(async (name) => {
  const [width, height] = name.endsWith('-phone') ? [844, 390] : name.endsWith('-tablet') ? [1024, 768] : [1280, 720];
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: +dpr });
  page.on('pageerror', (e) => console.error(name, e.message)); page.on('console', (m) => console.log(name, m.text()));
  await page.goto(pathToFileURL(page_).href);
  await page.evaluate((list) => Promise.all(list.map(([f, , w]) => document.fonts.load(`${w} 20px "${f}"`))), fonts);
  await page.evaluate((o) => window.show(o), { screen: screens[name], images: Object.fromEntries(Object.entries(images).map(([k, v]) => [k, url(v)])), width, height, back: back && pathToFileURL(path.resolve(fs.statSync(back).isDirectory() ? path.join(back, name + '.jpg') : back)).href, dpr: +dpr });
  await page.screenshot({ path: path.join(out, name + '.png') });
}));
await browser.close();
fs.unlinkSync(page_);

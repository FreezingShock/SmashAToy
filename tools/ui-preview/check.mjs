// node tools/ui-preview/check.mjs <dump.json> <out folder> [scale]
// Draws a `SIZE=w,h[,touch] lune run tools/ui-preview/dump` file and says what does not fit: words that
// spill out of their box, buttons hanging off the screen, words under 9 pixels, and buttons under 44
// pixels on touch. A list to look at, not a verdict: check each against the picture.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');

const [json, out, dpr = '1'] = process.argv.slice(2);
const { images, screens } = JSON.parse(fs.readFileSync(json, 'utf8'));
const tidy = (n) => { n.children = Object.values(n.children); n.children.forEach(tidy); };
Object.values(screens).forEach(tidy);
const here = path.dirname(new URL(import.meta.url).pathname), root = path.resolve(here, '../..');
const url = (p) => pathToFileURL(path.resolve(root, p)).href;
const fontFile = (id, w) => `${process.env.UI_FONTS}/@fontsource/${id}/files/${id}-latin-${w}-normal.woff2`;
const families = JSON.parse(fs.readFileSync(path.join(here, 'fonts.json'), 'utf8')).families;
const fonts = [...new Map(Object.values(families).flatMap(([name, id, weights]) => weights.map((w) => [name + w, [name, id, w]]))).values()]
  .filter(([, id, w]) => fs.existsSync(fontFile(id, w)));
const faces = fonts.map(([name, id, w]) => `@font-face{font-family:"${name}";font-weight:${w};src:url(${pathToFileURL(fontFile(id, w))})}`).join('');
fs.mkdirSync(out, { recursive: true });
const page_ = path.join(out, '.page.html');
fs.writeFileSync(page_, `<meta charset=utf8><style>${faces}</style><body></body><script>window.FONTS=${JSON.stringify(families)}</script><script src="${pathToFileURL(path.join(here, 'preview.js'))}"></script>`);
const browser = await chromium.launch();

function measure(touch) {
  const W = innerWidth, H = innerHeight, found = [];
  // what is left of an element after every list and clip it is in, and the screen's own edges left alone
  const clipped = (el) => {
    let r = el.getBoundingClientRect(), box = [r.left, r.top, r.right, r.bottom];
    for (let p = el.parentElement; p && p !== document.body; p = p.parentElement) {
      if (p.style.overflow !== 'hidden') continue;
      const c = p.getBoundingClientRect();
      box = [Math.max(box[0], c.left), Math.max(box[1], c.top), Math.min(box[2], c.right), Math.min(box[3], c.bottom)];
    }
    return box;
  };
  const seen = (el) => { for (let p = el; p && p !== document.body; p = p.parentElement) if (+p.style.opacity === 0 && p.style.opacity !== '') return false; return true; };
  const label = (el) => { const names = []; for (let p = el; p && names.length < 3; p = p.parentElement) if (p.dataset?.name) names.unshift(p.dataset.name); return names.join('/'); };
  const buttons = [...document.querySelectorAll('[data-kind="TextButton"],[data-kind="ImageButton"]')];
  for (const el of document.querySelectorAll('[data-kind]')) {
    // the words: the last text layer drawn over the box
    const layers = [...el.children].filter((c) => c.style.whiteSpace === 'pre');
    const words = layers.at(-1);
    if (!words || !seen(words)) continue;
    const box = clipped(el);
    if (box[2] - box[0] < 2 || box[3] - box[1] < 2) continue;
    const text = [...words.children].map((r) => r.textContent).join(' ').trim();
    if (!text) continue;
    const own = el.getBoundingClientRect(), scale = own.width / el.offsetWidth || 1;
    let wide = 0, high = 0, ink = null;
    for (const row of words.children) {
      const range = document.createRange(); range.selectNodeContents(row);
      const r = range.getBoundingClientRect();
      wide = Math.max(wide, r.width); high += parseFloat(words.style.lineHeight) * scale;
      ink = ink ? [Math.min(ink[0], r.left), Math.min(ink[1], r.top), Math.max(ink[2], r.right), Math.max(ink[3], r.bottom)] : [r.left, r.top, r.right, r.bottom];
    }
    const size = parseFloat(words.style.lineHeight) * scale;
    if (wide > own.width + 3 || (words.children.length > 1 && high > own.height * 1.15 + 3)) found.push(['spills', label(el), text, `${Math.round(wide)}x${Math.round(high)} in ${Math.round(own.width)}x${Math.round(own.height)}`]);
    if (size < 9) found.push(['tiny words', label(el), text, `${size.toFixed(1)} px`]);
    const inList = el.closest('[data-kind="ScrollingFrame"]');
    if (!inList && ink && (ink[0] < -2 || ink[1] < -2 || ink[2] > W + 2 || ink[3] > H + 2)) found.push(['off screen', label(el), text, ink.map(Math.round).join(',')]);
  }
  for (const el of buttons) {
    if (!seen(el)) continue;
    const r = el.getBoundingClientRect(), box = clipped(el);
    if (box[2] - box[0] < 2 || box[3] - box[1] < 2) continue;
    const inList = el.closest('[data-kind="ScrollingFrame"]');
    if (!inList && r.width < W && (r.left < -2 || r.top < -2 || r.right > W + 2 || r.bottom > H + 2)) found.push(['button off screen', label(el), '', [r.left, r.top, r.right, r.bottom].map(Math.round).join(',')]);
    if (touch && Math.min(r.width, r.height) < 43 && !el.parentElement.closest('[data-kind$="Button"]')) found.push(['small button', label(el), el.textContent.trim().slice(0, 30), `${Math.round(r.width)}x${Math.round(r.height)}`]);
  }
  return found;
}

const report = {};
const names = Object.keys(screens);
async function draw(name) {
  const [width, height] = screens[name].view ?? (name.endsWith('-phone') ? [844, 390] : name.endsWith('-tablet') ? [1024, 768] : [1280, 720]);
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: +dpr });
  page.on('pageerror', (e) => console.error(name, e.message));
  await page.goto(pathToFileURL(page_).href);
  await page.evaluate((list) => Promise.all(list.map(([f, , w]) => document.fonts.load(`${w} 20px "${f}"`))), fonts);
  await page.evaluate((o) => window.show(o), { screen: screens[name], images: Object.fromEntries(Object.entries(images).map(([k, v]) => [k, url(v)])), width, height, dpr: +dpr });
  report[name] = await page.evaluate(measure, !!screens[name].touch);
  await page.screenshot({ path: path.join(out, name + '.png') });
  await page.close();
}
for (let i = 0; i < names.length; i += 4) await Promise.all(names.slice(i, i + 4).map(draw));
await browser.close();
fs.unlinkSync(page_);
fs.writeFileSync(path.join(out, 'report.json'), JSON.stringify(report, null, 1));
for (const name of names) for (const row of report[name]) console.log(name, '|', row.join(' | '));

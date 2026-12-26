// node icon_export.js editor.html <folder> [changes.json]
// Saves every icon of the page icon.py wrote, with words and without, at 1024 and 512 px.
// changes.json: {"file-name": {"icon": "uh-oh", "design": {...}}} saves those instead; COPY SETTINGS in the page gives the inner part.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
(async () => {
  const [page, out, changes] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch(), p = await b.newPage();
  const bad = []; p.on('pageerror', e => bad.push(e.message));
  await p.goto('file://' + path.resolve(page));
  const ids = await p.evaluate(() => DATA.icons.map(i => i.id));
  const jobs = changes ? Object.entries(JSON.parse(fs.readFileSync(changes))).map(([n, v]) => [n, v.icon, v.design])
    : ids.flatMap(i => [[i, i, { words: { show: false } }], [i + '-words', i, { words: { show: true } }]]);
  for (const [name, icon, design] of jobs) for (const size of changes ? [1024] : [1024, 512]) {
    const url = await p.evaluate(([i, d, s]) => exportIcon(i, d, s), [icon, design, size]);
    fs.writeFileSync(path.join(out, `${name}-${size}.png`), Buffer.from(url.split(',')[1], 'base64'));
  }
  await b.close();
  if (bad.length) { console.error('PAGE ERRORS', bad); process.exit(1); }
  console.log('SAVED', jobs.length, 'icons in', out);
})();

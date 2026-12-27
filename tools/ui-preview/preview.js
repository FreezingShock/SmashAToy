// Draws a screen written by dump.luau the way Roblox lays it out: scale plus offset, anchors, lists,
// grids, padding, automatic sizes, nine-slices, gradients, outlines and glows. Close, not exact.
// window.FONTS comes from fonts.json: family = [CSS name, package, weights to draw with, size]. Roblox fits a font's whole line
// (ascent plus descent) into TextSize, so size is 1 / that line in em; checked against Studio photos
const face = (n) => { const [family, weight = 400] = (n.FontFace || '').split('|'); return [window.FONTS[family] || window.FONTS.default, +weight]; };
const nearest = (list, w) => list.reduce((a, b) => (Math.abs(b - w) < Math.abs(a - w) ? b : a));
const rgb = (c, t = 0) => `rgba(${c[0]},${c[1]},${c[2]},${1 - t})`;
const ruler = document.createElement('canvas').getContext('2d');
const find = (n, c) => n.children.find((k) => k.class === c);
const all = (n, c) => n.children.filter((k) => k.class === c);
// an empty text box shows its hint
const boxed = (k) => { if (k.class === 'TextBox' && !k.Text) { k.Text = k.PlaceholderText || ''; k.TextColor3 = k.PlaceholderColor3 || k.TextColor3; } return true; };
const visible = (n) => n.children.filter((k) => /^(Frame|TextLabel|TextBox|TextButton|ImageLabel|ImageButton|ScrollingFrame|ViewportFrame|CanvasGroup)$/.test(k.class) && k.Visible !== false && boxed(k));
const cssFont = (n, size) => { const [f, w] = face(n); return `${nearest(f[2], w)} ${size * (f[3] || 1)}px "${f[0]}"`; };

// what a row measures: without rich text tags, and with a wide letter for the private one Roblox draws as its Robux sign
const ROBUX = '\uE002';
// bigger letters in a line (client/InlineTags.luau): as many more of the usual ones, and a taller row
const BIG = /<font size="(\d+)">(.*?)<\/font>/g;
const taller = (node, size) => Math.max(0, ...[...(node.RichText && node.Text || '').matchAll(BIG)].map((m) => m[1] - size));
const bare = (node, row) => (node.RichText ? row.replace(BIG, (_, big, words) => words[0].repeat(Math.round(words.length * big / node.TextSize))).replace(/<[^>]*>/g, '') : row).replaceAll(ROBUX, 'O');
const robuxSign = '<i style="display:inline-block;width:.78em;height:.78em;margin-right:.1em;box-sizing:border-box;border:.17em solid currentColor;border-radius:.2em;transform:rotate(15deg)"></i>';
function write(into, node, row) {
  if (!node.RichText && !row.includes(ROBUX)) { into.textContent = row; return; }
  const text = node.RichText ? row : row.replace(/&/g, '&amp;').replace(/</g, '&lt;');
  into.innerHTML = text.replaceAll(ROBUX, robuxSign).replace(BIG, '<span style="font-size:$1px;line-height:$1px">$2</span>');
}

function lines(node, size, width) {
  ruler.font = cssFont(node, size);
  const rows = [];
  for (const paragraph of (node.Text || '').split('\n')) {
    if (node.TextWrapped === false) { rows.push(paragraph); continue; }
    let row = '';
    for (const word of paragraph.split(' ')) {
      const next = row ? row + ' ' + word : word;
      if (row && ruler.measureText(bare(node, next)).width > width) { rows.push(row); row = word; } else row = next;
    }
    rows.push(row);
  }
  return rows;
}
const textWidth = (node, size, rows) => { ruler.font = cssFont(node, size); return Math.max(0, ...rows.map((r) => ruler.measureText(bare(node, r)).width)); };

// sizes and places everything in pixels: node.box = [x, y, w, h] inside its parent
function layout(node, pw, ph, given) {
  const s = node.Size || [0, 0, 0, 0];
  let w = given ? given[0] : s[0] * pw + s[1], h = given ? given[1] : s[2] * ph + s[3];
  const pad = find(node, 'UIPadding');
  const p = (k) => (pad && pad[k] ? pad[k][1] : 0);
  const [pl, pr, pt, pb] = [p('PaddingLeft'), p('PaddingRight'), p('PaddingTop'), p('PaddingBottom')];
  // Ui.luau's plates take their width from a child named Hug
  const hug = node.children.find((k) => k.Name === 'Hug' && k.AutomaticSize);
  const auto = hug ? 'X' : node.AutomaticSize || 'None';
  const list = find(node, 'UIListLayout'), grid = find(node, 'UIGridLayout');
  let kids = visible(node);
  if (list || grid) kids = kids.map((k, i) => [k, i]).sort((a, b) => (a[0].LayoutOrder || 0) - (b[0].LayoutOrder || 0) || a[1] - b[1]).map((k) => k[0]);
  const iw = w - pl - pr, ih = h - pt - pb;
  let cw = 0, ch = 0;
  if (grid) {
    const c = grid.CellSize, g = grid.CellPadding || [0, 5, 0, 5];
    const sw = c[0] * iw + c[1], sh = c[2] * ih + c[3], gx = g[1], gy = g[3];
    const per = Math.max(1, Math.floor((iw + gx + 0.01) / (sw + gx)));
    const rows = Math.ceil(kids.length / per);
    const used = Math.min(per, kids.length) * (sw + gx) - gx;
    const left = grid.HorizontalAlignment === 'Center' ? (iw - used) / 2 : 0;
    kids.forEach((k, i) => { layout(k, iw, ih, [sw, sh]); k.box[0] = pl + left + (i % per) * (sw + gx); k.box[1] = pt + Math.floor(i / per) * (sh + gy); });
    cw = used; ch = rows * (sh + gy) - gy;
  } else if (list) {
    const row = list.FillDirection === 'Horizontal', gap = list.Padding ? list.Padding[1] : 0;
    kids.forEach((k) => layout(k, iw, ih));
    const total = kids.reduce((a, k) => a + k.box[row ? 2 : 3], 0) + gap * Math.max(0, kids.length - 1);
    const widest = Math.max(0, ...kids.map((k) => k.box[row ? 3 : 2]));
    if (row) { cw = total; ch = widest; } else { cw = widest; ch = total; }
    const W = auto.includes('X') ? cw : iw, H = auto.includes('Y') ? ch : ih;
    const ha = { Center: 0.5, Right: 1 }[list.HorizontalAlignment] || 0, va = { Center: 0.5, Bottom: 1 }[list.VerticalAlignment] || 0;
    let at = row ? (W - total) * ha : (H - total) * va;
    for (const k of kids) {
      if (row) { k.box[0] = pl + at; k.box[1] = pt + (H - k.box[3]) * va; at += k.box[2] + gap; } else { k.box[1] = pt + at; k.box[0] = pl + (W - k.box[2]) * ha; at += k.box[3] + gap; }
    }
  } else {
    const place = (iw, ih) => { for (const k of kids) {
      layout(k, iw, ih);
      const q = k.Position || [0, 0, 0, 0], a = k.AnchorPoint || [0, 0];
      k.box[0] = pl + q[0] * iw + q[1] - a[0] * k.box[2];
      k.box[1] = pt + q[2] * ih + q[3] - a[1] * k.box[3];
      cw = Math.max(cw, k.box[0] - pl + k.box[2]); ch = Math.max(ch, k.box[1] - pt + k.box[3]);
    } };
    place(iw, ih);
    // a parent that grew to fit: children sized by scale follow it
    if (auto !== 'None' && kids.length) { const [gw, gh] = [cw, ch]; place(auto.includes('X') ? Math.max(iw, gw) : iw, auto.includes('Y') ? Math.max(ih, gh) : ih); [cw, ch] = [gw, gh]; }
  }
  if (node.Text !== undefined && /^Text/.test(node.class)) {
    let size = Math.min(node.TextSize || 14, 100); // Roblox draws no text above 100
    if (node.TextScaled) { size = Math.min(find(node, 'UITextSizeConstraint')?.MaxTextSize || 100, 100, h); while (size > 6 && (lines(node, size, w).length * size > h || textWidth(node, size, lines(node, size, w)) > w)) size -= 1; }
    node.size = size;
    if (auto !== 'None') { const rows = lines(node, size, auto.includes('X') ? 1e9 : w); cw = Math.max(cw, textWidth(node, size, rows)); ch = Math.max(ch, rows.length * size + taller(node, size)); 
      // what is hung on a label that fits its words, such as the line through a price, is as wide as they are
      if (!list && !grid && auto.includes('X')) for (const k of kids) { const q = k.Position || [0, 0, 0, 0], a = k.AnchorPoint || [0, 0]; layout(k, cw, ih); k.box[0] = pl + q[0] * cw + q[1] - a[0] * k.box[2]; k.box[1] = pt + q[2] * ih + q[3] - a[1] * k.box[3]; } }
  }
  if (auto.includes('X')) w = Math.max(w, cw + pl + pr);
  if (hug) { w = hug.box[2]; for (const k of kids) { if (k === hug) continue;
    const [x, y] = k.box, q = k.Position || [0, 0, 0, 0], a = k.AnchorPoint || [0, 0];
    layout(k, w, h); k.box[0] = q[0] * w + q[1] - a[0] * k.box[2]; k.box[1] = y; } }
  if (auto.includes('Y')) h = Math.max(h, ch + pt + pb);
  node.box = [0, 0, w, h];
  // a chat line's back is as wide as its longest line of words; in the game client/ChatLine.luau measures that
  const back = node.children.find((k) => k.Name === 'LineBack' && k.box), said = back && node.children.find((k) => k.Name === 'Words');
  if (said) back.box[2] = Math.min(w, textWidth(said, said.size, lines(said, said.size, said.box[2])) + 18);
}

const gradientCss = (g) => `linear-gradient(${(g.Rotation || 0) + 90}deg, ${(g.Color || [[0, [255, 255, 255]], [1, [255, 255, 255]]]).map(([t, c]) => `${rgb(c)} ${t * 100}%`).join(',')})`;
// a see-through gradient becomes a mask
const maskCss = (g) => `linear-gradient(${(g.Rotation || 0) + 90}deg, ${g.Transparency.map(([t, v]) => `rgba(0,0,0,${1 - v}) ${(t + (g.Offset ? g.Offset[0] : 0)) * 100}%`).join(',')})`;
const times = (a, b) => a.map((v, i) => (v * b[i]) / 255);

function picture(node, images, w, h, dpr) {
  const c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(w * dpr)); c.height = Math.max(1, Math.round(h * dpr));
  Object.assign(c.style, { position: 'absolute', left: 0, top: 0, width: w + 'px', height: h + 'px' });
  const g = c.getContext('2d'), im = images[node.Image];
  if (!im) return c;
  g.scale(c.width / w, c.height / h);
  g.imageSmoothingQuality = 'high';
  const [ox, oy] = node.ImageRectOffset || [0, 0];
  let [sw, sh] = node.ImageRectSize || [0, 0];
  if (!sw) { sw = im.width; sh = im.height; }
  if (node.ScaleType === 'Slice') {
    const [x1, y1, x2, y2] = node.SliceCenter, k = node.SliceScale || 1;
    let l = x1 * k, r = (sw - x2) * k, t = y1 * k, b = (sh - y2) * k;
    const fx = Math.min(1, w / (l + r)), fy = Math.min(1, h / (t + b)); l *= fx; r *= fx; t *= fy; b *= fy;
    const X = [[0, x1, 0, l], [x1, x2 - x1, l, w - l - r], [x2, sw - x2, w - r, r]], Y = [[0, y1, 0, t], [y1, y2 - y1, t, h - t - b], [y2, sh - y2, h - b, b]];
    for (const [sx, sW, dx, dW] of X) for (const [sy, sH, dy, dH] of Y) if (dW > 0 && dH > 0 && sW > 0 && sH > 0) g.drawImage(im, ox + sx, oy + sy, sW, sH, dx, dy, dW, dH);
  } else if (node.ScaleType === 'Tile') {
    const t = node.TileSize || [1, 0, 1, 0], tw = t[0] * w + t[1], th = t[2] * h + t[3];
    for (let y = 0; y < h; y += th) for (let x = 0; x < w; x += tw) g.drawImage(im, x, y, tw, th);
  } else if (node.ScaleType === 'Crop') {
    const k = Math.max(w / sw, h / sh); g.drawImage(im, ox + (sw - w / k) / 2, oy + (sh - h / k) / 2, w / k, h / k, 0, 0, w, h);
  } else if (node.ScaleType === 'Fit') {
    const k = Math.min(w / sw, h / sh); g.drawImage(im, ox, oy, sw, sh, (w - sw * k) / 2, (h - sh * k) / 2, sw * k, sh * k);
  } else g.drawImage(im, ox, oy, sw, sh, 0, 0, w, h);
  const tint = node.ImageColor3 || [255, 255, 255], grad = find(node, 'UIGradient');
  if (grad || tint.some((v) => v < 255)) {
    const shape = document.createElement('canvas'); shape.width = c.width; shape.height = c.height; shape.getContext('2d').drawImage(c, 0, 0);
    g.globalCompositeOperation = 'multiply';
    if (grad) {
      const a = ((grad.Rotation || 0) * Math.PI) / 180, dx = (Math.cos(a) * w) / 2, dy = (Math.sin(a) * h) / 2;
      const f = g.createLinearGradient(w / 2 - dx, h / 2 - dy, w / 2 + dx, h / 2 + dy);
      for (const [t, col] of grad.Color) f.addColorStop(t, rgb(times(col, tint)));
      g.fillStyle = f;
    } else g.fillStyle = rgb(tint);
    g.fillRect(0, 0, w, h);
    g.globalCompositeOperation = 'destination-in'; g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(shape, 0, 0);
  }
  c.style.opacity = 1 - (node.ImageTransparency || 0);
  return c;
}

function viewport(node, w, h, dpr) {
  const c = document.createElement('canvas');
  c.width = Math.round(w * dpr); c.height = Math.round(h * dpr);
  Object.assign(c.style, { position: 'absolute', left: 0, top: 0, width: w + 'px', height: h + 'px' });
  if (!node.camera) return c;
  const g = c.getContext('2d'), m = node.camera;
  const at = (cf, x, y, z) => [cf[0] + cf[3] * x + cf[4] * y + cf[5] * z, cf[1] + cf[6] * x + cf[7] * y + cf[8] * z, cf[2] + cf[9] * x + cf[10] * y + cf[11] * z];
  const view = (q) => { const d = [q[0] - m[0], q[1] - m[1], q[2] - m[2]]; return [d[0] * m[3] + d[1] * m[6] + d[2] * m[9], d[0] * m[4] + d[1] * m[7] + d[2] * m[10], -(d[0] * m[5] + d[1] * m[8] + d[2] * m[11])]; };
  const k = c.height / 2 / Math.tan(((node.fov / 2) * Math.PI) / 180), tint = node.ImageColor3 || [255, 255, 255];
  const light = [0.26, 0.86, -0.43], faces = [];
  for (const q of Object.values(node.parts)) { // an empty list is written as an object
    if (q.t > 0.95) continue;
    // `lamp` ([ambient, light, direction], 0 to 1) is a viewport's own light; only the loading film writes it
    const shade = node.lamp && !q.lit ? (normal) => rgb(q.color.map((x, i) => Math.min(255, x * (node.lamp[0][i] + node.lamp[1][i] * Math.max(0, -normal.reduce((a, e, j) => a + e * node.lamp[2][j], 0))))), q.t) : (normal) => rgb(q.color.map((x, i) => Math.min(255, (x * (q.lit ? 1.05 : 0.68 + 0.36 * Math.max(-0.2, normal[0] * light[0] + normal[1] * light[1] + normal[2] * light[2])) * tint[i]) / 255)), q.t);
    if (q.s === 'Cylinder' || q.s === 'Ball') {
      // slices along X: a cylinder has two rings, a ball has nine that close at the ends
      const N = 20, rings = q.s === 'Ball' ? 9 : 2, ring = (i) => { const u = i / (rings - 1), a = Math.PI * u; return q.s === 'Ball' ? [-Math.cos(a) / 2, Math.sin(a) / 2] : [u - 0.5, 0.5]; };
      const point = (i, j) => { const [x, r] = ring(i), a = (j / N) * 2 * Math.PI; return at(q.cf, x * q.size[0], r * Math.cos(a) * q.size[1], r * Math.sin(a) * q.size[2]); };
      const add = (pts) => {
        const d = (a, b) => [0, 1, 2].map((i) => a[i] - b[i]), e = d(pts[2], pts[0]), f = d(pts[3 % pts.length], pts[1]);
        let n = [e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0]]; const len = Math.hypot(...n) || 1;
        const mid = [0, 1, 2].map((i) => pts.reduce((a, b) => a + b[i], 0) / pts.length), out = d(mid, q.cf);
        n = n.map((x) => x / len); if (n[0] * out[0] + n[1] * out[1] + n[2] * out[2] < 0) n = n.map((x) => -x);
        if (n[0] * (m[0] - mid[0]) + n[1] * (m[1] - mid[1]) + n[2] * (m[2] - mid[2]) <= 0) return;
        const seen = pts.map(view); faces.push([(seen.reduce((x, y) => x + y[2], 0) / seen.length) * 4, seen, shade(n)]);
      };
      for (let i = 0; i + 1 < rings; i++) for (let j = 0; j < N; j++) add([point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1)]);
      if (q.s === 'Cylinder') for (const i of [0, 1]) for (let j = 0; j < N; j++) { const c = at(q.cf, (i - 0.5) * q.size[0], 0, 0); add([c, point(i, j), point(i, j + 1)]); }
      continue;
    }
    if (q.s === 'Wedge') { // upright at the back (+Z), sloping down to the front
      const v = (x, y, z) => at(q.cf, x * q.size[0], y * q.size[1], z * q.size[2]), h = 0.5;
      const [a, b, c1, d1, e1, f1] = [v(-h, -h, -h), v(h, -h, -h), v(h, -h, h), v(-h, -h, h), v(-h, h, h), v(h, h, h)];
      const mid = v(0, -0.17, 0.17);
      for (const pts of [[a, b, c1, d1], [d1, c1, f1, e1], [a, b, f1, e1], [a, d1, e1], [b, c1, f1]]) {
        const d = (p, r) => [0, 1, 2].map((i) => p[i] - r[i]), e = d(pts[1], pts[0]), g2 = d(pts[2], pts[0]), centre = [0, 1, 2].map((i) => pts.reduce((x, y) => x + y[i], 0) / pts.length);
        let n = [e[1] * g2[2] - e[2] * g2[1], e[2] * g2[0] - e[0] * g2[2], e[0] * g2[1] - e[1] * g2[0]]; const len = Math.hypot(...n) || 1, o = d(centre, mid);
        n = n.map((x) => (x / len) * (n[0] * o[0] + n[1] * o[1] + n[2] * o[2] < 0 ? -1 : 1));
        if (n[0] * (m[0] - centre[0]) + n[1] * (m[1] - centre[1]) + n[2] * (m[2] - centre[2]) <= 0) continue;
        const seen = pts.map(view); faces.push([seen.reduce((x, y) => x + y[2], 0) / seen.length * 4, seen, shade(n)]);
      }
      continue;
    }
    for (const axis of [0, 1, 2]) for (const s of [-1, 1]) {
      const n = [0, 0, 0]; n[axis] = s;
      const normal = [0, 1, 2].map((i) => q.cf[3 + i * 3] * n[0] + q.cf[4 + i * 3] * n[1] + q.cf[5 + i * 3] * n[2]);
      const centre = at(q.cf, (n[0] * q.size[0]) / 2, (n[1] * q.size[1]) / 2, (n[2] * q.size[2]) / 2);
      if (normal[0] * (m[0] - centre[0]) + normal[1] * (m[1] - centre[1]) + normal[2] * (m[2] - centre[2]) <= 0) continue;
      const [u, v] = [(axis + 1) % 3, (axis + 2) % 3];
      const nu = 1, nv = 1;
      const col = shade(normal);
      for (let a = 0; a < nu; a++) for (let b = 0; b < nv; b++) {
        const pts = [[a, b], [a + 1, b], [a + 1, b + 1], [a, b + 1]].map(([x, y]) => { const o = n.map((e, i) => (e * q.size[i]) / 2); o[u] = q.size[u] * (x / nu - 0.5); o[v] = q.size[v] * (y / nv - 0.5); return view(at(q.cf, ...o)); });
        faces.push([pts.reduce((x, y) => x + y[2], 0), pts, col]);
      }
    }
  }
  // drawn at twice the size with a depth for every pixel, then shrunk
  const W = c.width * 2, H = c.height * 2, buffer = document.createElement('canvas'); buffer.width = W; buffer.height = H;
  const b2 = buffer.getContext('2d'), image = b2.createImageData(W, H), out = image.data, deep = new Float32Array(W * H).fill(Infinity);
  const clear = [], fill = (p, q, r, col, solid) => {
    const area = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]); if (!area) return;
    const x0 = Math.max(0, Math.floor(Math.min(p[0], q[0], r[0]))), x1 = Math.min(W - 1, Math.ceil(Math.max(p[0], q[0], r[0])));
    const y0 = Math.max(0, Math.floor(Math.min(p[1], q[1], r[1]))), y1 = Math.min(H - 1, Math.ceil(Math.max(p[1], q[1], r[1])));
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
      const u = ((q[0] - x) * (r[1] - y) - (q[1] - y) * (r[0] - x)) / area, v = ((r[0] - x) * (p[1] - y) - (r[1] - y) * (p[0] - x)) / area, w1 = 1 - u - v;
      if (u < -0.001 || v < -0.001 || w1 < -0.001) continue;
      const z = 1 / (u / p[2] + v / q[2] + w1 / r[2]), i = y * W + x; if (z >= deep[i]) continue;
      if (solid) deep[i] = z;
      const o = i * 4, k2 = col[3], under = out[o + 3] / 255;
      for (let e = 0; e < 3; e++) out[o + e] = col[e] * k2 + out[o + e] * under * (1 - k2) + (under ? 0 : col[e] * (1 - k2));
      out[o + 3] = 255 * (k2 + under * (1 - k2));
    }
  };
  const paint = ([, pts, text]) => {
    if (pts.some((o) => o[2] < 0.05)) return;
    const col = (text.match(/[\d.]+/g) || []).map(Number); if (col.length < 4) col[3] = 1;
    const flat = pts.map((o) => [W / 2 + (o[0] / o[2]) * k * 2, H / 2 - (o[1] / o[2]) * k * 2, o[2]]);
    for (let i = 1; i + 1 < flat.length; i++) fill(flat[0], flat[i], flat[i + 1], col, col[3] > 0.98);
  };
  for (const f of faces) if (/,\s*0?\.\d+\)$/.test(f[2])) clear.push(f); else paint(f);
  clear.sort((a, b) => b[0] - a[0]).forEach(paint);
  b2.putImageData(image, 0, 0); g.imageSmoothingQuality = 'high'; g.drawImage(buffer, 0, 0, c.width, c.height);
  return c;
}

function draw(node, parent, images, dpr) {
  const [x, y, w, h] = node.box, el = document.createElement('div'), st = el.style;
  Object.assign(el.dataset, { kind: node.class, name: node.Name || '' }); // for check.mjs
  Object.assign(st, { position: 'absolute', left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px', zIndex: node.ZIndex ?? 1, isolation: 'isolate' });
  if (node.Rotation) st.transform = `rotate(${node.Rotation}deg)`;
  const scale = all(node, 'UIScale').reduce((a, s) => a * (s.Scale ?? 1), 1);
  if (scale !== 1) { const a = node.AnchorPoint || [0, 0]; st.transformOrigin = `${a[0] * 100}% ${a[1] * 100}%`; st.transform = `scale(${scale}) ` + (st.transform || ''); }
  const corner = find(node, 'UICorner'), radius = corner ? Math.min(corner.CornerRadius[1], Math.min(w, h) / 2) : 0;
  const text = /^Text/.test(node.class) && node.Text, grad = find(node, 'UIGradient');
  const back = document.createElement('div');
  Object.assign(back.style, { position: 'absolute', inset: 0, borderRadius: radius + 'px', zIndex: -2 });
  if ((node.BackgroundTransparency ?? 0) < 1) {
    back.style.background = grad ? gradientCss({ ...grad, Color: (grad.Color || [[0, [255, 255, 255]], [1, [255, 255, 255]]]).map(([t, c]) => [t, times(c, node.BackgroundColor3 || [255, 255, 255])]) }) : rgb(node.BackgroundColor3 || [255, 255, 255]);
    if (grad && Array.isArray(grad.Transparency)) back.style.webkitMaskImage = maskCss(grad);
    back.style.opacity = 1 - (node.BackgroundTransparency || 0);
  }
  const shadows = [];
  for (const s of all(node, 'UIStroke')) if (s.ApplyStrokeMode === 'Border') shadows.push(`0 0 0 ${s.Thickness}px ${rgb(s.Color, s.Transparency)}`);
  for (const s of all(node, 'UIShadow')) if (s.Mode !== 'Text') shadows.push(`0 0 ${s.BlurRadius[1]}px ${rgb(s.Color, s.Transparency)}`);
  back.style.boxShadow = shadows.join(',');
  el.append(back);
  if (/^Image/.test(node.class) && node.Image) el.append(picture(node, images, w, h, dpr));
  if (node.class === 'ViewportFrame') { const c = viewport(node, w, h, dpr); c.style.opacity = 1 - (node.ImageTransparency || 0); el.append(c); }
  if (text) {
    const rows = lines(node, node.size, w), stroke = all(node, 'UIStroke').find((s) => s.ApplyStrokeMode !== 'Border');
    if (node.TextTruncate === 'AtEnd') { const fit = Math.max(1, Math.floor(h / node.size)); if (rows.length > fit) { rows.length = fit; rows[fit - 1] += '...'; } while (rows[0].length > 4 && rows.length === 1 && textWidth(node, node.size, rows) > w) rows[0] = rows[0].replace(/(\.\.\.)?$/, '').slice(0, -1) + '...'; }
    const make = (over) => {
      const t = document.createElement('div');
      const ax = { Left: 'flex-start', Right: 'flex-end' }[node.TextXAlignment] || 'center', ay = { Top: 'flex-start', Bottom: 'flex-end' }[node.TextYAlignment] || 'center';
      Object.assign(t.style, { position: 'absolute', inset: 0, display: 'flex', justifyContent: ay, alignItems: ax, flexDirection: 'column', font: cssFont(node, node.size), lineHeight: node.size + 'px', paddingTop: (find(node, 'UIPadding')?.PaddingTop?.[1] || 0) + 'px', whiteSpace: 'pre', color: rgb(node.TextColor3 || [0, 0, 0], node.TextTransparency), ...over });
      for (const row of rows) { const r = document.createElement('div'); write(r, node, row); t.append(r); if (over.clip) Object.assign(r.style, { background: over.clip, webkitBackgroundClip: 'text', color: 'transparent' }); }
      return t;
    };
    const glow = all(node, 'UIShadow').filter((s) => s.Mode === 'Text').sort((a, b) => (b.ZIndex || 0) - (a.ZIndex || 0)).map((s) => `0 ${(s.Offset || [0, 0, 0, 0])[3]}px ${s.BlurRadius[1]}px ${rgb(s.Color, s.Transparency)}`);
    if (glow.length) el.append(make({ textShadow: glow.join(',') }));
    if (stroke) { const t = stroke.Thickness * (stroke.StrokeSizingMode === 'ScaledSize' ? node.size : 1); el.append(make({ webkitTextStroke: `${t * 2}px ${rgb(stroke.Color, stroke.Transparency)}`, strokeLinejoin: 'round' })); }
    // a gradient of see-through alone keeps the text's own color
    el.append(make(!grad ? {} : Array.isArray(grad.Transparency) ? { webkitMaskImage: maskCss(grad), ...(grad.Color ? { clip: gradientCss(grad) } : {}) } : { clip: gradientCss(grad), opacity: 1 - (node.TextTransparency || 0) }));
  }
  let into = el;
  if (node.class === 'ScrollingFrame' || node.ClipsDescendants) { into = document.createElement('div'); Object.assign(into.style, { position: 'absolute', inset: 0, overflow: 'hidden' }); el.append(into); }
  if (node.CanvasPosition) { const inner = document.createElement('div'); Object.assign(inner.style, { position: 'absolute', left: -node.CanvasPosition[0] + 'px', top: -node.CanvasPosition[1] + 'px', width: w + 'px', height: h + 'px' }); into.append(inner); into = inner; }
  for (const k of visible(node)) draw(k, into, images, dpr);
  // the scroll bar, for a list that says how tall it is
  const tall = node.CanvasSize?.[3];
  if (tall > h + 1 && node.ScrollBarThickness) { const b = document.createElement('div'), t = node.ScrollBarThickness; Object.assign(b.style, { position: 'absolute', right: 0, width: t + 'px', height: h * h / tall + 'px', top: h * Math.min(node.CanvasPosition?.[1] || 0, tall - h) / tall + 'px', background: rgb(node.ScrollBarImageColor3 || [0, 0, 0], 0) }); el.append(b); }
  if (node.CanvasPosition?.[1] > 1e5) into.style.top = Math.min(0, h - Math.max(0, ...[...into.children].map((k) => parseFloat(k.style.top) + parseFloat(k.style.height)))) + 'px'; // to its end
  if (node.whole) for (const k of into.children) if (parseFloat(k.style.top) + parseFloat(into.style.top) < -0.5) k.style.display = 'none'; // the closed chat leaves out what does not fit whole
  parent.append(el);
}

// draws a written screen into an element, with pictures loaded by loadImages
window.paint = (screen, into, loaded, width, height, dpr) => {
  // the HUD's root is sized up and scaled down so that it still fills the screen
  const scale = all(screen, 'UIScale').reduce((a, s) => a * (s.Scale ?? 1), 1);
  layout(screen, width / scale, height / scale, [width / scale, height / scale]);
  draw(screen, into, loaded, dpr);
};
window.loadImages = async (urls) => {
  const loaded = {};
  await Promise.all(Object.entries(urls).map(async ([id, url]) => { const im = new Image(); im.src = url; try { await im.decode(); loaded[id] = im; } catch { console.log('no picture ' + url); } }));
  return loaded;
};
window.show = async ({ screen, images, width, height, back, dpr }) => {
  document.body.innerHTML = '';
  document.body.style.cssText = `margin:0;width:${width}px;height:${height}px;position:relative;overflow:hidden;background:${back ? `url(${back}) center/cover` : '#3b3f66'}`;
  const used = new Set(), walk = (n) => { if (n.Image) used.add(n.Image); n.children.forEach(walk); };
  walk(screen);
  const loaded = await window.loadImages(Object.fromEntries(Object.entries(images).filter(([id]) => used.has(id))));
  window.paint(screen, document.body, loaded, width, height, dpr);
};

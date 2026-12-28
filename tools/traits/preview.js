// Draws the JSON from export.luau. An approximation of Roblox: colors, sizes and which parts glow are the
// game's own data, but material grain, reflections and particles are stand-ins.
import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';

const renderer = new THREE.WebGLRenderer({ antialias: true, stencil: true, preserveDrawingBuffer: true });
document.body.appendChild(renderer.domElement);
const pmrem = new THREE.PMREMGenerator(renderer);
const env = pmrem.fromScene(new RoomEnvironment(), 0.03).texture;
const unit = new THREE.BoxGeometry(1, 1, 1);

function dot() {
  const c = document.createElement('canvas'); c.width = c.height = 64;
  const g = c.getContext('2d'), r = g.createRadialGradient(32, 32, 0, 32, 32, 32);
  r.addColorStop(0, '#fff'); r.addColorStop(0.35, 'rgba(255,255,255,.55)'); r.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = r; g.fillRect(0, 0, 64, 64);
  return new THREE.CanvasTexture(c);
}
const soft = dot();

let seed = 5;
const rand = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const color = (c) => new THREE.Color().setRGB(c[0] / 255, c[1] / 255, c[2] / 255, THREE.SRGBColorSpace);

function material(m, reflect, c, kind) {
  const col = color(c);
  if (m === 'Neon' || m === 'Gem') return new THREE.MeshBasicMaterial({ color: col, toneMapped: false });
  const rough = { Metal: 0.32, Glass: 0.06, Ice: 0.25, SmoothPlastic: 0.45 }[m] ?? 0.8;
  const mat = new THREE.MeshStandardMaterial({ color: col, roughness: rough, metalness: Math.min(1, reflect * 1.8), envMapIntensity: 0.7 });
  if (m === 'CrackedLava') { mat.emissive = col; mat.emissiveIntensity = 0.35; }
  if (kind === 'Glass') { mat.transparent = true; mat.opacity = 0.65; }
  return mat;
}

function toy(data) {
  const g = new THREE.Group(), cache = {}, s = data.scale, [gx, gy, gz] = data.grid;
  for (const [x, y, z, w, h, d, r, gr, b, m, reflect, kind] of data.boxes) {
    const key = [r, gr, b, m, reflect, kind].join();
    const mesh = new THREE.Mesh(unit, (cache[key] ??= material(m, reflect, [r, gr, b], kind)));
    mesh.scale.set(w * s, h * s, d * s);
    mesh.position.set((x + w / 2 - gx / 2) * s, (y + h / 2) * s, (z + d / 2 - gz / 2) * s);
    const st = mesh.material; st.stencilWrite = true; st.stencilRef = 1; st.stencilZPass = THREE.ReplaceStencilOp;
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    if (data.aura) { // the outline a Highlight draws: grown copies, kept outside the silhouette by the stencil
      const line = new THREE.Mesh(unit, (cache.line ??= new THREE.MeshBasicMaterial({ color: color(data.color), 
        stencilWrite: true, stencilRef: 1, stencilFunc: THREE.NotEqualStencilFunc })));
      line.scale.set(w * s + 0.22, h * s + 0.22, d * s + 0.22);
      line.position.copy(mesh.position); line.renderOrder = 5;
      g.add(line);
    }
  }
  if (data.aura) {
    const a = data.aura, n = Math.round(a.rate * 1.6);
    for (let i = 0; i < n; i++) {
      const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: soft, color: color(a.cycle[i % 2]), transparent: true,
        opacity: 0.35 + rand() * 0.4, depthWrite: false, blending: THREE.AdditiveBlending }));
      sp.scale.setScalar(a.size * (0.5 + rand() * 0.7));
      sp.position.set((rand() - 0.5) * gx * s * 1.15, rand() * gy * s * 1.1, (rand() - 0.5) * gz * s * 1.15);
      g.add(sp);
    }
  }
  g.rotation.y = Math.PI + 0.45; // front is -Z
  return g;
}

function scene() {
  const sc = new THREE.Scene();
  sc.background = new THREE.Color(0x1a1430);
  sc.environment = env; sc.environmentIntensity = 0.55;
  const key = new THREE.DirectionalLight(0xffffff, 1.9);
  key.position.set(14, 26, 22); key.castShadow = true; key.shadow.mapSize.set(2048, 2048);
  Object.assign(key.shadow.camera, { left: -60, right: 60, top: 40, bottom: -20, far: 120 });
  sc.add(key, new THREE.HemisphereLight(0xcfd8ff, 0x40305c, 0.8));
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(400, 400), new THREE.MeshStandardMaterial({ color: 0x2b2150, roughness: 0.8 }));
  floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; sc.add(floor);
  return sc;
}
renderer.shadowMap.enabled = true;

function label(d, x, y, w) {
  const el = document.createElement('div');
  el.style.cssText = `left:${x}px;top:${y}px;width:${w}px`;
  const small = d.oneIn > 1 ? `1 in ${d.oneIn.toLocaleString('en-US')}  •  ${d.value === 1 ? 'same value' : 'x' + Math.round(d.value * 100) / 100 + ' value'}` : 'the regular toy';
  const b = document.createElement('b'), i = document.createElement('i');
  b.textContent = d.prefix || 'Plain'; b.style.color = `rgb(${d.color})`; i.textContent = small;
  el.append(b, i); document.body.append(el);
}

window.draw = (sheets, name) => {
  document.querySelectorAll('div').forEach((e) => e.remove());
  const list = sheets[name];
  renderer.setScissorTest(true);
  if (name === 'sizes') {
    const W = 1800, H = 760; renderer.setSize(W, H);
    renderer.setViewport(0, 0, W, H); renderer.setScissor(0, 0, W, H);
    const sc = scene(), cam = new THREE.PerspectiveCamera(24, W / H, 1, 400);
    const spots = []; let x = 0;
    for (const d of list) { const w = Math.max(d.grid[0], d.grid[2]) * d.scale * 1.12; x += w / 2; const t = toy(d); t.position.x = x; sc.add(t); spots.push([d, x]); x += w / 2 + 2.6; }
    const mid = (x - 2.6) / 2, back = (x + 3) / 2 / Math.tan(THREE.MathUtils.degToRad(12)) / (W / H) + 6;
    cam.position.set(mid, back * 0.16, back); cam.lookAt(mid, 5, 0); cam.updateMatrixWorld();
    renderer.render(sc, cam);
    for (const [d, px] of spots) { const p = new THREE.Vector3(px, 0, 6).project(cam); label(d, (p.x + 1) / 2 * W - 130, (1 - p.y) / 2 * H + 26, 260); }
    return;
  }
  const cols = 4, cw = 450, ch = 440, rows = Math.ceil(list.length / cols);
  renderer.setSize(cols * cw, rows * ch);
  list.forEach((d, i) => {
    const c = i % cols, r = Math.floor(i / cols), sc = scene(), tall = Math.max(d.grid[1], d.grid[0] * 1.05) * d.scale;
    sc.add(toy(d));
    const cam = new THREE.PerspectiveCamera(26, cw / ch, 1, 300);
    cam.position.set(0, tall * 1.0, tall * 3.2); cam.lookAt(0, tall * 0.36, 0);
    const y = (rows - 1 - r) * ch;
    renderer.setViewport(c * cw, y, cw, ch); renderer.setScissor(c * cw, y, cw, ch);
    renderer.render(sc, cam);
    label(d, c * cw, r * ch + ch - 66, cw);
  });
};

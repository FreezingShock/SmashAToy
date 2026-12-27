// The tycoon button mockup: one Arcade, its buttons, and how each thing builds itself out of the button
// that bought it. Used by the page (app.js) and the films (film.mjs). Everything runs on one clock and
// a seeded dice, so a film is the same every time.
//
// How a build works, and what the game will copy:
//   every solid part is cut into tiles that fill it exactly, so the last tile landing IS the finished part
//   each tile leaves the button as a small cube, flies a curve, and unfolds into its tile as it snaps on
//   round and small parts arrive as a cube and pop into their real shape
//   what should not be cut (a claw, toys, a sign, Penny) arrives whole in its own way (`UNITS`)
//   lamps and signs stay dark until the last beat, when they switch on from the floor up
import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';

const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const mix = (a, b, t) => a + (b - a) * t;
const smooth = (t) => { t = clamp(t); return t * t * (3 - 2 * t); };
const backOut = (t, k = 1.9) => { t = clamp(t) - 1; return 1 + t * t * ((k + 1) * t + k); };
const bounce = (t) => { t = clamp(t); if (t < 1 / 2.75) return 7.5625 * t * t; if (t < 2 / 2.75) return 7.5625 * (t -= 1.5 / 2.75) * t + 0.75; if (t < 2.5 / 2.75) return 7.5625 * (t -= 2.25 / 2.75) * t + 0.9375; return 7.5625 * (t -= 2.625 / 2.75) * t + 0.984375; };
const dice = (seed) => () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };

export const FACE = { lime: ['#7CFF5B', '#C9FFAE', '#1C9A38'], orange: ['#FF9A2E', '#FFD595', '#C24E08'], yellow: ['#FFD92E', '#FFF3A6', '#D98200'], cyan: ['#35D9FF', '#B0F4FF', '#0E7DBE'], grey: ['#68638F', '#8A85B0', '#37325C'], red: ['#FF4D5E', '#FFA0A8', '#AD1430'] };

// where each button lies in the room, how long its build streams, the order things attach in, and the
// size of a tile. `order` is the share of each axis; `whirl` how far the cubes swing round the site.
export const PLACES = {
  pad: { at: [0, 0, 26], time: 2.6, order: 'ring', tile: 2.1, whirl: 1.5 },
  sell: { at: [26, 0, 26], time: 2.6, order: 'up', tile: 1.7, whirl: 1.1, coins: true },
  claw: { at: [-33.5, 0, 27], time: 2.7, order: 'up', tile: 1.15, whirl: 1.25 },
  drop: { at: [-33, 0, 7], time: 2.9, order: 'up', tile: 1.3, whirl: 1.25 },
  cannon: { at: [-27.5, 0, -27], time: 2.8, order: 'up', tile: 1.3, whirl: 1.2 },
  chute: { at: [31, 0, -31.5], time: 3, order: 'floors', tile: 1.4, whirl: 1.3 },
  zone1: { at: [-27, 0, -34], time: 1.9, order: 'up', tile: 1.5, whirl: 1 },
  zone2: { at: [-13, 0, -34], time: 1.9, order: 'up', tile: 1.5, whirl: 1 },
  zone3: { at: [1, 0, -34], time: 1.9, order: 'up', tile: 1.5, whirl: 1 },
  zone4: { at: [15, 0, -34], time: 1.9, order: 'up', tile: 1.5, whirl: 1 },
  rail: { at: [-21.5, 0, 12], time: 2.8, order: 'along', tile: 2.2, whirl: 0.5 },
  bench: { at: [-24.5, 0, 36.5], time: 2.4, order: 'side', tile: 1.3, whirl: 1 },
  bags: { at: [13.2, 0, 37], time: 1.7, order: 'up', tile: 1, whirl: 1.1 },
  buyer: { at: [19.8, 0, 38.5], time: 1.5, order: 'up', tile: 0.9, whirl: 1.1 },
  shelves: { at: [37, 0, 3], time: 2.8, order: 'shelf', tile: 2.1, whirl: 0.6 },
  charms: { at: [39.5, 0, -30], time: 1.7, order: 'up', tile: 1.3, whirl: 0.9 },
  keepers: { at: [-34, 0, 37], time: 2.2, order: 'up', tile: 1.1, whirl: 0.9 },
  rebirth: { at: [24, 0, -3.5], time: 2.6, order: 'gate', tile: 0.9, whirl: 2.2 },
  plants: { at: [-20, 0, 27], time: 1.6, order: 'up', tile: 1.4, whirl: 1.2 },
  art: { at: [10, 0, 27.5], time: 2, order: 'side', tile: 1.4, whirl: 0.6 },
  trim: { at: [-10, 0, 27.5], time: 2.2, order: 'side', tile: 3, whirl: 0.3 },
  arch: { at: [0, 0, 36], time: 2, order: 'arch', tile: 1.6, whirl: 0.8 },
};
// seconds from the foot on the button
const T = { cap: 0.16, coins: 0.55, open: 0.62, first: 1.02, fly: [0.62, 0.95], land: 0.26, lights: 0.7, end: 1.5 };
export const buildTime = (id) => T.first + PLACES[id].time + T.lights + T.end;

const NEON = 'Neon', SHAPES = [
  () => new THREE.BoxGeometry(1, 1, 1), () => new THREE.CylinderGeometry(0.5, 0.5, 1, 28).rotateZ(Math.PI / 2), () => new THREE.SphereGeometry(0.5, 22, 16),
  () => { const g = new THREE.BoxGeometry(1, 1, 1).toNonIndexed(), a = g.attributes.position; for (let i = 0; i < a.count; i++) if (a.getY(i) > 0 && a.getZ(i) < 0) a.setY(i, -0.5); g.computeVertexNormals(); return g; },
  () => new THREE.LatheGeometry([[0, -0.5], [0.34, -0.5], [0.44, -0.46], [0.5, -0.34], [0.5, 0.34], [0.44, 0.46], [0.34, 0.5], [0, 0.5]].map(([x, y]) => new THREE.Vector2(x * 1.25, y * 1.25)), 28)];
const LOOK = { Metal: [0.42, 0.65], Foil: [0.3, 0.85], DiamondPlate: [0.5, 0.55], Fabric: [1, 0], Carpet: [1, 0], Wood: [0.75, 0], WoodPlanks: [0.75, 0], Glass: [0.08, 0], Brick: [0.95, 0], Plaster: [0.9, 0], CeramicTiles: [0.35, 0.05] };
const kindOf = (mat) => (mat === NEON ? 'neon' : { Metal: 'metal', Foil: 'foil', DiamondPlate: 'metal', Fabric: 'cloth', Carpet: 'cloth', Wood: 'cloth', WoodPlanks: 'cloth', Brick: 'cloth', Plaster: 'cloth' }[mat] || 'plain');
const KIND = { neon: null, metal: [0.4, 0.6], foil: [0.28, 0.85], cloth: [0.92, 0], plain: [0.5, 0.02] };

export async function createStage({ data, width, height, canvas, dpr = 1, shadows = true, bloomOn = true }) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(dpr); renderer.setSize(width, height, false);
  renderer.shadowMap.enabled = shadows; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  const scene = new THREE.Scene(); scene.background = new THREE.Color('#15122b');
  const pmrem = new THREE.PMREMGenerator(renderer); scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture; scene.environmentIntensity = 0.32;
  scene.add(new THREE.HemisphereLight('#d9dcff', '#5c4a8c', 1.15));
  const sun = new THREE.DirectionalLight('#fff0dc', 2.1); sun.position.set(26, 70, 34); sun.castShadow = shadows;
  sun.shadow.mapSize.set(2048, 2048); Object.assign(sun.shadow.camera, { left: -60, right: 60, top: 60, bottom: -60, near: 1, far: 160 }); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.05; sun.shadow.radius = 3; scene.add(sun);
  const pops = [0, 1].map(() => { const l = new THREE.PointLight('#7CFF5B', 0, 34, 1.4); scene.add(l); return l; }); // the button's glow while it builds
  const camera = new THREE.PerspectiveCamera(60, width / height, 0.2, 500);
  const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(width * dpr, height * dpr, { type: THREE.HalfFloatType, samples: 4 }));
  composer.addPass(new RenderPass(scene, camera));
  const bloom = new UnrealBloomPass(new THREE.Vector2(width / 2, height / 2), 0.38, 0.45, 0.93); if (bloomOn) composer.addPass(bloom);
  composer.addPass(new OutputPass());

  const geo = SHAPES.map((f) => f());
  const material = (kind, t = 0) => {
    const look = KIND[kind];
    const m = look ? new THREE.MeshStandardMaterial({ roughness: look[0], metalness: look[1] }) : new THREE.MeshBasicMaterial();
    if (t) Object.assign(m, { transparent: true, opacity: 1 - t, depthWrite: false });
    return m;
  };
  const texture = async (url) => { const t = await new THREE.TextureLoader().loadAsync(url); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; };
  const pictures = {};
  await Promise.all(Object.entries(data.pictures).map(async ([k, url]) => { pictures[k] = await texture(url); }));
  const images = {};
  await Promise.all([...Object.entries(data.cards), ['coin', data.coin]].map(async ([k, url]) => { const i = new Image(); i.src = url; await i.decode(); images[k] = i; }));

  const COLOR = new THREE.Color(), M = new THREE.Matrix4(), ONE = V(1, 1, 1);
  const read = (row) => ({ p: V(row[0], row[1], row[2]), q: new THREE.Quaternion(row[3], row[4], row[5], row[6]), s: V(row[7], row[8], row[9]), c: new THREE.Color().setHex(row[10], THREE.SRGBColorSpace), kind: kindOf(data.mats[row[11]]), glass: data.mats[row[11]] === 'Glass', shape: row[12], t: row[13], unit: row[14] || null });
  const scaleOf = (part) => (part.shape === 4 ? ONE : part.s);
  const bright = (part) => (part.kind === 'neon' ? 1.3 : 1);

  // finished things: still, one mesh for each shape and material ------------------------------------
  const stillOf = (parts, shadow = true) => {
    const group = new THREE.Group(), lots = new Map();
    for (const part of parts) { const key = `${part.shape}|${part.kind}|${part.t}`; if (!lots.has(key)) lots.set(key, []); lots.get(key).push(part); }
    for (const [key, list] of lots) {
      const [shape, kind, t] = key.split('|'), mesh = new THREE.InstancedMesh(geo[shape], material(kind, +t), list.length);
      list.forEach((part, i) => { mesh.setMatrixAt(i, M.compose(part.p, part.q, scaleOf(part))); mesh.setColorAt(i, COLOR.copy(part.c).multiplyScalar(bright(part))); });
      mesh.castShadow = shadow && kind !== 'neon' && !+t; mesh.receiveShadow = kind !== 'neon'; mesh.frustumCulled = false; group.add(mesh);
    }
    return group;
  };
  const SIDE = { Front: [Math.PI, 2, -1], Back: [0, 2, 1], Right: [Math.PI / 2, 0, 1], Left: [-Math.PI / 2, 0, -1] };
  const signsOf = (list) => { // drawn boards; each has its own material, to switch on by itself
    const group = new THREE.Group();
    for (const [at, size, face, name] of list) {
      const side = SIDE[face], map = pictures[name]; if (!side || !map) continue;
      const mesh = new THREE.Mesh(new THREE.PlaneGeometry(side[1] === 0 ? size[2] : size[0], size[1]), new THREE.MeshBasicMaterial({ map, transparent: true, polygonOffset: true, polygonOffsetFactor: -2 }));
      const local = new THREE.Matrix4().makeRotationY(side[0]); local.setPosition(side[1] === 0 ? side[2] * (size[0] / 2 + 0.03) : 0, 0, side[1] === 2 ? side[2] * (size[2] / 2 + 0.03) : 0);
      mesh.applyMatrix4(M.compose(V(at[0], at[1], at[2]), new THREE.Quaternion(at[3], at[4], at[5], at[6]), ONE).multiply(local));
      mesh.userData.y = at[1]; group.add(mesh);
    }
    return group;
  };

  // everything that moves: filled again each frame --------------------------------------------------
  const pools = new Map();
  const pool = (shape, kind, t = 0) => {
    const key = `${shape}|${kind}|${t}`;
    if (!pools.has(key)) {
      const mesh = new THREE.InstancedMesh(geo[shape], material(kind, t), shape === 0 && !t ? 9000 : 1500);
      mesh.setColorAt(0, COLOR.set('#fff')); mesh.castShadow = kind !== 'neon' && !t; mesh.receiveShadow = kind !== 'neon'; mesh.frustumCulled = false; mesh.count = 0; scene.add(mesh); pools.set(key, mesh);
    }
    return pools.get(key);
  };
  const put = (shape, kind, t, p, q, s, c, k = 1, white = 0) => {
    const mesh = pool(shape, kind, t); if (mesh.count >= mesh.instanceMatrix.count) return;
    mesh.setMatrixAt(mesh.count, M.compose(p, q, s)); COLOR.copy(c).multiplyScalar(k); if (white) COLOR.lerp(FLASH.copy(c).multiplyScalar(1.7).add(LIFT), white); mesh.setColorAt(mesh.count, COLOR); mesh.count++;
  };
  const FLASH = new THREE.Color(), LIFT = new THREE.Color(0.2, 0.2, 0.24);

  // the room and its things -------------------------------------------------------------------------
  const room = data.groups.room.parts.map(read), roofParts = data.groups.roof.parts.map(read);
  const front = new THREE.Group(); front.add(stillOf(data.groups.front.parts.map(read), false), signsOf(data.groups.front.signs)); // the wall with the door
  scene.add(stillOf(room, false), front);
  const roof = stillOf(roofParts, false); scene.add(roof);
  const toyStill = stillOf(data.toy.map(read)); toyStill.visible = false; scene.add(toyStill);

  const things = {};
  data.things.forEach((spec, index) => {
    const g = data.groups[spec.id], place = PLACES[spec.id], parts = g.parts.map(read);
    const box = new THREE.Box3(); for (const p of parts) if (!(p.unit || '').startsWith('hang')) { const r = V(p.s.x / 2, p.s.y / 2, p.s.z / 2).applyQuaternion(p.q); box.expandByPoint(p.p.clone().add(V(Math.abs(r.x), Math.abs(r.y), Math.abs(r.z)))); box.expandByPoint(p.p.clone().sub(V(Math.abs(r.x), Math.abs(r.y), Math.abs(r.z)))); }
    const still = stillOf(parts), signs = signsOf(g.signs); still.visible = signs.visible = false; scene.add(still, signs);
    const lamps = signs.children.map((m) => m);
    things[spec.id] = { ...spec, index, place, parts, box, still, signs, lamps, state: 'hidden', shown: 0, at: V(...place.at), pressed: 0, card: null };
  });

  // cutting a thing up ------------------------------------------------------------------------------
  function plan(thing) {
    const { place, box } = thing, roll = dice(thing.index * 977 + 13), size = box.getSize(V()), mid = box.getCenter(V()), hole = thing.at.clone().setY(0.7);
    const span = Math.max(size.x, size.z);
    const order = (p, tiny) => {
      const up = clamp((p.y - box.min.y) / Math.max(1, size.y)), rnd = roll();
      let o;
      if (place.order === 'ring') o = clamp(Math.max(Math.abs(p.x), Math.abs(p.z)) / 19) * 0.72 + up * 0.14 + rnd * 0.05;
      else if (place.order === 'along') o = clamp(p.distanceTo(V(box.max.x, p.y, 28)) / (Math.max(size.x, size.z) + 6)) * 0.82 + up * 0.08 + rnd * 0.05;
      else if (place.order === 'shelf') o = clamp((p.z - box.min.z) / size.z) * 0.45 + up * 0.42 + rnd * 0.05;
      else if (place.order === 'side') o = clamp(Math.hypot(p.x - hole.x, p.z - hole.z) / span) * 0.42 + up * 0.42 + rnd * 0.06;
      else if (place.order === 'floors') o = Math.floor(up * 6) / 6 * 0.78 + rnd * 0.14;
      else if (place.order === 'gate' || place.order === 'arch') o = up * 0.8 + rnd * 0.1;
      else o = up * 0.74 + rnd * 0.13;
      return clamp(o + (tiny ? 0.1 : 0), 0, 1);
    };
    const tiles = [], units = new Map(), glass = [];
    for (const part of thing.parts) {
      if (part.unit) { if (!units.has(part.unit)) units.set(part.unit, []); units.get(part.unit).push(part); continue; }
      if (part.t) { glass.push(part); continue; }
      const cuts = part.shape ? [1, 1, 1] : ['x', 'y', 'z'].map((a) => clamp(Math.round(part.s[a] / place.tile), 1, 40));
      const [nx, ny, nz] = cuts, dims = V(part.s.x / nx, part.s.y / ny, part.s.z / nz), tiny = part.s.x * part.s.y * part.s.z < 0.6;
      for (let x = 0; x < nx; x++) for (let y = 0; y < ny; y++) for (let z = 0; z < nz; z++) {
        if (x && y && z && x < nx - 1 && y < ny - 1 && z < nz - 1) continue; // nobody would see it
        const p = V((x + 0.5) * dims.x - part.s.x / 2, (y + 0.5) * dims.y - part.s.y / 2, (z + 0.5) * dims.z - part.s.z / 2).applyQuaternion(part.q).add(part.p);
        const o = order(p, tiny), fly = mix(...T.fly, roll()), lands = T.first + o * place.time;
        const out = p.clone().sub(mid).setY(0); if (out.lengthSq() < 0.01) out.set(roll() - 0.5, 0, roll() - 0.5); out.normalize();
        const spin = (roll() < 0.5 ? -1 : 1) * place.whirl * (0.6 + roll() * 0.6);
        const c1 = hole.clone().add(V((roll() - 0.5) * 5, 7 + roll() * 7, (roll() - 0.5) * 5));
        const c2 = p.clone().add(out.clone().applyAxisAngle(V(0, 1, 0), spin).multiplyScalar(4 + roll() * 4)).add(V(0, 2.5 + roll() * 4, 0));
        tiles.push({ part, p, dims, lands, born: Math.max(T.open, lands - fly), c1, c2, axis: V(roll() - 0.5, roll() - 0.5, roll() - 0.5).normalize(), turns: 4 + roll() * 7, cube: 0.32 + roll() * 0.26, cubic: !part.shape });
      }
    }
    // whole pieces come after what they stand on
    const last = T.first + place.time, whole = [];
    const list = [...units].map(([key, parts]) => { const [how, name] = key.split(':'), c = new THREE.Box3(); parts.forEach((p) => c.expandByPoint(p.p)); return { how, name, parts, foot: V((c.min.x + c.max.x) / 2, c.min.y, (c.min.z + c.max.z) / 2) }; });
    const count = {}; list.sort((a, b) => a.foot.y - b.foot.y || a.foot.z - b.foot.z);
    for (const u of list) { const i = (count[u.how] = (count[u.how] ?? -1) + 1), n = list.filter((o) => o.how === u.how).length;
      const when = { pour: last - 0.35 + (i / n) * 0.75, pop: T.first + place.time * (0.45 + 0.6 * clamp((u.foot.z - box.min.z) / Math.max(1, size.z))), hang: last - 0.5 + i * 0.12, lower: last - 0.35, hop: last + 0.05, peg: last - 1 + (i / n) * 1.05, grow: T.first + 0.2 + (i / n) * place.time * 0.8 }[u.how];
      whole.push({ ...u, when, dur: { pour: 0.55, pop: 0.3, hang: 0.6, lower: 0.75, hop: 0.55, peg: 0.22, grow: 0.75 }[u.how], lean: roll() * 2 - 1 }); }
    glass.sort((a, b) => a.p.y - b.p.y);
    const panes = glass.map((part, i) => ({ part, when: T.first + place.time * mix(0.55, 0.95, i / glass.length) }));
    const lit = last + 0.15; // the lamps come on from here
    const done = lit + T.lights;
    const pixels = Array.from({ length: 70 }, () => { const a = roll() * 6.283, r = 0.6 + roll() * 0.4; return { from: V(mid.x + Math.cos(a) * size.x * 0.5 * r, mix(box.min.y + 1, box.max.y, 0.3 + roll() * 0.7), mid.z + Math.sin(a) * size.z * 0.5 * r), v: V(Math.cos(a) * (3 + roll() * 6), 5 + roll() * 9, Math.sin(a) * (3 + roll() * 6)), c: new THREE.Color(['#7CFF5B', '#FFD92E', '#35D9FF', '#FF4FD8', '#ffffff'][Math.floor(roll() * 5)]), s: 0.16 + roll() * 0.22, spin: roll() * 8 }; });
    const dust = Array.from({ length: 46 }, () => { const a = roll() * 6.283; return { a, r: 0.4 + roll() * 0.5, s: 0.3 + roll() * 0.5, far: 2.5 + roll() * 3 }; });
    const coins = Array.from({ length: 14 }, (_, i) => ({ t: (i / 14) * 0.36, x: roll() - 0.5, z: roll() - 0.5, up: 2.5 + roll() * 2.5, spin: roll() * 6 }));
    return { tiles, whole, panes, last, lit, done, mid, size, hole, pixels, dust, coins, sent: tiles.length };
  }

  // the button --------------------------------------------------------------------------------------
  const lathe = (pts, n = 48) => new THREE.LatheGeometry(pts.map(([x, y]) => new THREE.Vector2(x, y)), n);
  const DARK = new THREE.Color('#241d47'), STEEL = new THREE.Color('#9aa7b8'), INK = new THREE.Color('#0e0b1f'), GOLD = new THREE.Color('#ffc42e');
  const caps = {}; // the white pixel picture on the cap, one for each kind of thing (src/shared/BuildIcons.luau)
  const capArt = (kind) => caps[kind] ||= (() => {
    const c = document.createElement('canvas'); c.width = c.height = 168; const g = c.getContext('2d');
    // a dark edge all round keeps the white apart from the lit cap
    for (const [ink, edge] of [['#0b3d2a', 6], ['#e9f2ee', 0]]) { g.fillStyle = ink; data.caps[kind].forEach((r, y) => [...r].forEach((ch, x) => { if (ch === '#') g.fillRect(12 + x * 12 - edge, 12 + y * 12 - edge, 12 + edge * 2, 12 + edge * 2); })); } const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.magFilter = THREE.NearestFilter; return t; })();
  const capGeo = lathe([[1.62, 0], [1.62, 0.42], [1.57, 0.55], [1.46, 0.64], [1.28, 0.7], [0.9, 0.745], [0, 0.76]]);
  const collarGeo = lathe([[1.68, 0], [1.68, 0.3], [1.78, 0.4], [2.02, 0.4], [2.12, 0.3], [2.12, 0]]);
  const coinGeo = lathe([[0, 0], [1.8, 0], [1.9, 0.08], [1.9, 0.34], [1.8, 0.42], [1.55, 0.42], [1.5, 0.34], [0, 0.34]]);
  function makeButton(style = 'arcade', kind = 'claw') {
    const group = new THREE.Group(), glow = [], add = (g, m, x = 0, y = 0, z = 0, s) => { const mesh = new THREE.Mesh(g, m); mesh.position.set(x, y, z); if (s) mesh.scale.set(...s); mesh.castShadow = !m.isMeshBasicMaterial; mesh.receiveShadow = true; group.add(mesh); return mesh; };
    const dark = new THREE.MeshStandardMaterial({ color: DARK, roughness: 0.5, metalness: 0.2 }), steel = new THREE.MeshStandardMaterial({ color: STEEL, roughness: 0.28, metalness: 0.85 }), ink = new THREE.MeshStandardMaterial({ color: INK, roughness: 0.7 });
    const neon = new THREE.MeshBasicMaterial(), cap = new THREE.MeshPhysicalMaterial({ roughness: 0.22, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.12, emissiveIntensity: 0.4 });
    // the plate: a square with stepped corners, like every frame in the game
    const plate = (grow, y, h, m) => { for (const [w, d] of [[5.2, 3.2], [3.2, 5.2], [4.6, 4.2], [4.2, 4.6]]) add(geo[0], m, 0, y + h / 2, 0, [w + grow, h, d + grow]); };
    let top; const bulbs = [];
    if (style === 'arcade') {
      plate(0.5, 0, 0.16, ink); plate(0.24, 0.16, 0.1, neon); plate(0, 0.16, 0.3, dark);
      add(collarGeo, steel, 0, 0.44, 0); add(geo[1], ink, 0, 0.5, 0, [0.12, 3.4, 3.4]).rotation.z = Math.PI / 2;
      top = new THREE.Group(); group.add(top); const c = new THREE.Mesh(capGeo, cap); c.castShadow = true; top.add(c);
      const arrow = new THREE.Mesh(new THREE.PlaneGeometry(2.3, 2.3).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ map: capArt(kind), transparent: true })); arrow.position.y = 0.79; top.add(arrow); glow.push(arrow);
      for (let i = 0; i < 4; i++) for (const s of [-1, 1]) { const a = i * Math.PI / 2, m = new THREE.MeshBasicMaterial(), b = add(geo[0], m, Math.cos(a) * 2.32 - Math.sin(a) * s * 0.95, 0.52, Math.sin(a) * 2.32 + Math.cos(a) * s * 0.95, [0.24, 0.16, 0.24]); bulbs.push(b); }
      group.userData.sink = [0.5, 0.42];
    } else if (style === 'pixel') {
      plate(0.5, 0, 0.12, ink); plate(0.24, 0.12, 0.08, neon); plate(-0.06, 0.12, 0.14, ink); top = new THREE.Group(); group.add(top);
      const art = ['...#...', '..###..', '.#####.', '#######', '..###..', '..###..', '..###..'], cells = [];
      for (let y = 0; y < 7; y++) for (let x = 0; x < 7; x++) { if ((x === 0 || x === 6) && (y === 0 || y === 6)) continue; const on = art[y][x] === '#', m = on ? new THREE.MeshBasicMaterial() : new THREE.MeshStandardMaterial({ color: '#2c2456', roughness: 0.4 }); const b = new THREE.Mesh(geo[0], m); b.scale.set(0.62, 0.3, 0.62); b.position.set((x - 3) * 0.67, 0, (y - 3) * 0.67); b.castShadow = !on; top.add(b); cells.push(b); if (on) bulbs.push(b); }
      group.userData.sink = [0.32, 0.2]; group.userData.cells = cells;
    } else {
      plate(0.5, 0, 0.16, ink); plate(0.24, 0.16, 0.08, neon); plate(0, 0.16, 0.22, dark);
      const gold = new THREE.MeshStandardMaterial({ color: GOLD, roughness: 0.25, metalness: 0.9, emissive: '#8a5200', emissiveIntensity: 0.35 });
      add(geo[1], ink, 0, 0.38, 0, [0.06, 4.1, 4.1]).rotation.z = Math.PI / 2; top = new THREE.Group(); group.add(top); const c = new THREE.Mesh(coinGeo, gold); c.castShadow = true; top.add(c);
      const star = new THREE.Shape(); for (let i = 0; i < 10; i++) { const r = i % 2 ? 0.52 : 1.12, a = Math.PI / 2 + i * Math.PI / 5; star[i ? 'lineTo' : 'moveTo'](Math.cos(a) * r, Math.sin(a) * r); }
      const s = new THREE.Mesh(new THREE.ExtrudeGeometry(star, { depth: 0.14, bevelEnabled: false }).rotateX(-Math.PI / 2), gold); s.position.y = 0.33; top.add(s);
      group.userData.sink = [0.4, 0.22];
    }
    group.userData.set = (face, press, t, power = 1) => { // press 0 to 1; power dims it when coins are short
      const [a, b] = group.userData.sink; top.position.y = a - b * press;
      const pulse = power * (0.86 + 0.14 * Math.sin(t * 4)); neon.color.set(FACE[face][0]).multiplyScalar(0.2 + 0.85 * pulse + press * 0.7);
      cap.color.set(FACE[face][0]).multiplyScalar(0.3 + 0.25 * power); cap.emissive.set(FACE[face][2]); cap.emissiveIntensity = 0.1 + 0.3 * pulse + press * 1.3;
      bulbs.forEach((m, i) => { const on = style === 'pixel' ? 0.75 + 0.45 * Math.max(0, Math.sin(t * 5 + m.position.z * 1.6)) : (Math.floor(t * 6) + i) % 4 === 0 ? 1.4 : 0.35; m.material.color.set(style === 'pixel' ? FACE[face][0] : FACE[face][1]).multiplyScalar(style === 'pixel' ? 0.15 + power * on * 0.8 + press * 0.5 : 0.25 + power * on + press); });
      if (style === 'pixel') group.userData.cells.forEach((m) => { m.position.y = -0.14 * press * Math.sin(clamp(press * 2 - m.position.length() / 3) * 3.14); });
      if (style === 'coin') { top.rotation.x = 0; }
    };
    group.userData.top = top; group.userData.style = style;
    return group;
  }
  let buttonStyle = 'arcade';

  // the billboard -----------------------------------------------------------------------------------
  function makeCard() {
    const c = document.createElement('canvas'); c.width = 712; c.height = 420; const g = c.getContext('2d'), map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace; map.anisotropy = 4;
    const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map, transparent: true, depthWrite: false })); sprite.center.set(0.5, 0.02); let was = '';
    return { sprite, draw(name, price, ink = '#fff') {
      const key = name + price + ink; if (key === was) return; was = key; g.clearRect(0, 0, 712, 420); if (images[name]) g.drawImage(images[name], 0, 0, 712, 420);
      if (price != null) { const text = Math.round(price).toLocaleString('en-US'); g.font = '700 118px Teko'; g.textBaseline = 'middle'; g.fillStyle = ink; const w = g.measureText(text).width, x = (712 - w - 104) / 2; g.drawImage(images.coin, x, 233, 94, 94); g.fillText(text, x + 104, 291); }
      map.needsUpdate = true; } };
  }
  const CARD = [7.2, 4.25];
  // corner brackets on the floor: where the thing will stand
  function makeOutline(thing) {
    const group = new THREE.Group(), m = new THREE.MeshBasicMaterial({ transparent: true, opacity: 0.85 }), b = thing.box;
    const x0 = Math.max(-47, b.min.x), x1 = Math.min(47, b.max.x), z0 = Math.max(-47, b.min.z), z1 = Math.min(47, b.max.z);
    if (['rail', 'art', 'trim', 'plants', 'arch'].includes(thing.id)) return group;
    const bar = (x, z, w, d) => { const k = new THREE.Mesh(geo[0], m); k.position.set(x, 0.12, z); k.scale.set(w, 0.08, d); group.add(k); };
    const dash = (from, to, put) => { const n = Math.max(2, Math.round((to - from) / 2.4)); for (let i = 0; i <= n; i++) { const k = i === 0 || i === n ? 1.5 : 0.9; put(mix(from, to, i / n), k); } };
    dash(x0, x1, (x, k) => { bar(x, z0, k, 0.26); bar(x, z1, k, 0.26); }); dash(z0, z1, (z, k) => { bar(x0, z, 0.26, k); bar(x1, z, 0.26, k); });
    group.userData.m = m; return group;
  }

  // the little player -------------------------------------------------------------------------------
  const hero = { p: V(0, 0, 40), yaw: Math.PI, walk: 0, speed: 0, visible: true, y: 0 };
  const LIMB = [['#ffcf9e', [1.15, 1.15, 1.15], [0, 4.55, 0]], ['#35d9ff', [2, 2, 1], [0, 3, 0]]];
  function drawHero() {
    if (!hero.visible) return; const root = new THREE.Matrix4().compose(V(hero.p.x, hero.y, hero.p.z), new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), hero.yaw), ONE), mm = new THREE.Matrix4(), p = V(), q = new THREE.Quaternion(), s = V();
    const piece = (color, size, m, kind = 'plain', shape = 0) => { mm.multiplyMatrices(root, m).decompose(p, q, s); put(shape, kind, 0, p, q, V(...size), new THREE.Color(color)); };
    const T_ = (x, y, z) => new THREE.Matrix4().makeTranslation(x, y, z), R = (a) => new THREE.Matrix4().makeRotationX(a), sw = Math.sin(hero.walk) * 0.75 * clamp(hero.speed / 10), bob = Math.abs(Math.cos(hero.walk)) * 0.14 * clamp(hero.speed / 10);
    for (const [c, size, at] of LIMB) piece(c, size, T_(at[0], at[1] + bob, at[2]));
    piece('#7a3d1c', [1.28, 0.42, 1.28], T_(0, 5.2 + bob, 0)); piece('#7a3d1c', [1.28, 0.9, 0.3], T_(0, 4.8 + bob, -0.52));
    for (const x of [-0.28, 0.28]) piece('#1d1830', [0.17, 0.26, 0.06], T_(x, 4.62 + bob, 0.59)); piece('#1d1830', [0.44, 0.09, 0.06], T_(0, 4.25 + bob, 0.59));
    piece('#ffd92e', [0.7, 0.7, 0.06], T_(0, 3.15 + bob, 0.51));
    for (const x of [-1, 1]) { const arm = T_(x * 1.5, 3.9 + bob, 0).multiply(R(-sw * x)); piece('#1ea5d6', [0.95, 1.1, 0.95], arm.clone().multiply(T_(0, -0.45, 0))); piece('#ffcf9e', [0.9, 0.95, 0.9], arm.clone().multiply(T_(0, -1.45, 0)));
      const leg = T_(x * 0.5, 2 + bob, 0).multiply(R(sw * x)); piece('#3b3470', [0.95, 1.4, 0.95], leg.clone().multiply(T_(0, -0.7, 0))); piece('#f4f4ff', [0.98, 0.6, 1.15], leg.clone().multiply(T_(0, -1.7, 0.08))); }
  }

  // drawing one build -------------------------------------------------------------------------------
  const P = V(), Q = new THREE.Quaternion(), S = V(), GREEN = new THREE.Color(FACE.lime[0]), YEL = new THREE.Color('#ffd23c');
  const curve = (a, b, c, d, u, out) => { const v = 1 - u; return out.set(0, 0, 0).addScaledVector(a, v * v * v).addScaledVector(b, 3 * v * v * u).addScaledVector(c, 3 * v * u * u).addScaledVector(d, u * u * u); };
  function drawBuild(thing, t, events) {
    const k = thing.plan, sayAt = (name, when, more) => { if (events && !thing.said[name] && t >= when) { thing.said[name] = 1; events.push({ name: name.replace(/\d+$/, ''), id: thing.id, ...more }); } };
    sayAt('press', T.cap * 0.6); sayAt('open', T.open);
    // coins from the player to the button
    for (const [i, c] of k.coins.entries()) { const u = (t - c.t - 0.1) / 0.42; if (u > 1) sayAt('coin' + i, 0); if (thing.free || u < 0 || u > 1 || !thing.from) continue; P.lerpVectors(thing.from, k.hole, u); P.x += c.x * 2 * (1 - u); P.z += c.z * 2 * (1 - u); P.y += Math.sin(u * 3.14) * c.up; Q.setFromEuler(new THREE.Euler(0, c.spin + t * 12, 0)); put(1, 'foil', 0, P, Q, S.set(0.16, 0.8, 0.8), YEL, 1.15); }
    // a flash of light runs up the thing once the lamps are on, and it gives a little on its feet
    const sweep = (t - k.lit - 0.25) / 0.55, band = mix(-2, k.size.y + 4, sweep), give = (t - k.lit - 0.1), squash = give > 0 && give < 0.7 ? 1 + Math.sin(give * 13) * 0.028 * Math.exp(-give * 4.5) : 1;
    const wide = 1 / Math.sqrt(squash), pose = (p) => { if (squash !== 1) { p.y *= squash; p.x = k.mid.x + (p.x - k.mid.x) * wide; p.z = k.mid.z + (p.z - k.mid.z) * wide; } return p; };
    const shine = (y) => (sweep > 0 && sweep < 1 ? Math.max(0, 1 - Math.abs(y - band) / 1.7) * 0.55 : 0);
    const power = (part) => { if (part.kind !== 'neon') return 1; const on = k.lit + clamp((part.p.y - thing.box.min.y) / Math.max(1, k.size.y)) * 0.45, d = t - on; return d < 0 ? 0.16 : d < 0.22 ? (Math.floor(d * 28) % 2 ? 0.3 : 1.7) : 1.3 + 0.7 * Math.exp(-(d - 0.22) * 5); };
    let landed = 0;
    for (const tile of k.tiles) {
      if (t < tile.born) continue; const { part } = tile, since = t - tile.lands;
      if (since < 0) {
        const u = clamp((t - tile.born) / (tile.lands - tile.born)), w = Math.pow(u, 1.25), open = smooth((u - 0.68) / 0.32), grow = clamp(u / 0.16);
        curve(k.hole, tile.c1, tile.c2, tile.p, w, P); Q.setFromAxisAngle(tile.axis, tile.turns * (1 - smooth(u))).premultiply(part.q); if (u === 1) Q.copy(part.q);
        const c = tile.cube * grow, d = tile.dims; tile.cubic ? S.set(mix(c, d.x, open), mix(c, d.y, open), mix(c, d.z, open)) : S.setScalar(mix(c, Math.min(d.x, d.y, d.z, 1.4), open));
        COLOR2.copy(GREEN).lerp(part.c, smooth(u * 2.4)); const hot = thing.place.coins && u < 0.6 ? 1 : 0; if (hot) COLOR2.lerp(YEL, 1 - u / 0.6);
        put(0, part.kind === 'neon' ? 'plain' : part.kind, 0, P, Q, S, COLOR2, part.kind === 'neon' ? 0.7 : 1, 0.28 * (1 - u));
        continue;
      }
      landed++;
      // on: a small overshoot and a flash that cools down
      const hit = since < T.land ? since / T.land : 1, puff = hit < 1 ? 1 + Math.sin(hit * Math.PI) * 0.13 : 1, white = hit < 1 ? 0.85 * (1 - hit) * (1 - hit) : 0;
      P.copy(tile.p); pose(P); const g = tile.cubic ? puff : part.shape === 4 ? 1 : mix(0.45, 1, backOut(hit, 2.4)); if (part.shape === 4) S.setScalar(backOut(hit)); else S.copy(tile.dims).multiplyScalar(g); if (squash !== 1) S.multiplyScalar(Math.max(squash, wide)); // no gap opens between tiles
      put(part.shape, part.kind, 0, P, part.q, S, part.c, power(part), white + shine(tile.p.y) * 0.6);
    }
    if (events && landed > (thing.landed || 0)) events.push({ name: 'tick', id: thing.id, n: landed - (thing.landed || 0), share: landed / k.tiles.length }); thing.landed = landed;
    for (const pane of k.panes) { const u = clamp((t - pane.when) / 0.32); if (!u) continue; const e = 1 - Math.pow(1 - u, 3), { part } = pane; P.copy(part.p).y += (1 - e) * 5; pose(P); put(part.shape, part.kind, part.t, P, part.q, S.copy(scaleOf(part)), part.c, power(part), 0.5 * (1 - u) + shine(part.p.y)); }
    k.whole.forEach((unit, i) => {
      const u = (t - unit.when) / unit.dur; if (u <= 0) return; const v = clamp(u); let dy = 0, s = 1, sy = 1, turn = 0; sayAt(unit.how + i, unit.when + unit.dur * { pour: 0.36, hang: 0.36, hop: 0.45, lower: 0.7, peg: 0.2, pop: 0.2, grow: 0.3 }[unit.how]);
      if (unit.how === 'pour') { dy = (1 - bounce(v)) * 9; turn = unit.lean * 2.6 * (1 - v); s = clamp(v * 6); }
      else if (unit.how === 'hang') { dy = (1 - bounce(v)) * 10; s = clamp(v * 5); }
      else if (unit.how === 'lower') { dy = (1 - backOut(v, 1.4)) * 7; s = clamp(v * 5); }
      else if (unit.how === 'hop') { dy = Math.sin(v * Math.PI) * 4; s = backOut(clamp(v * 1.4), 1.2); sy = 1 - 0.16 * Math.sin(clamp((v - 0.75) / 0.25) * Math.PI); }
      else if (unit.how === 'grow') { s = backOut(v, 2.2); sy = 0.6 + 0.4 * backOut(v, 3.4); turn = (1 - smooth(v)) * 1.8; }
      else s = backOut(v, 2.6);
      Q2.setFromAxisAngle(UP, turn);
      for (const part of unit.parts) {
        P.copy(part.p).sub(unit.foot); if (turn) P.applyQuaternion(Q2); P.multiplyScalar(s); P.y *= sy; P.add(unit.foot); P.y += dy; pose(P); Q.copy(part.q); if (turn) Q.premultiply(Q2);
        S.copy(scaleOf(part)).multiplyScalar(s); if (part.shape === 4) S.multiplyScalar(1); put(part.shape, part.kind, part.t, P, Q, S, part.c, power(part), v < 1 ? 0.12 * (1 - v) : shine(part.p.y));
      }
    });
    // signs flicker on
    thing.signs.visible = t > k.lit; thing.lamps.forEach((m) => { const d = t - k.lit - clamp((m.userData.y - thing.box.min.y) / Math.max(1, k.size.y)) * 0.45; m.material.opacity = d < 0 ? 0 : d < 0.22 ? (Math.floor(d * 28) % 2 ? 0.25 : 1) : 1; });
    sayAt('lights', k.lit); sayAt('done', k.lit + 0.45);
    // pixels, and dust round the foot
    const b = t - k.lit - 0.4; if (b > 0 && b < 1.5) for (const x of k.pixels) { P.copy(x.from).addScaledVector(x.v, b); P.y -= 11 * b * b; if (P.y < 0.1) continue; Q.setFromAxisAngle(tileAxis, x.spin + b * 7); put(0, 'neon', 0, P, Q, S.setScalar(x.s * (1 - smooth((b - 0.8) / 0.7))), x.c, 1.15); }
    const e = t - k.lit - 0.05; if (e > 0 && e < 0.9 && !['rail', 'art', 'trim', 'arch', 'plants'].includes(thing.id)) for (const x of k.dust) { const far = 1 - Math.pow(1 - e / 0.9, 3); P.set(k.mid.x + Math.cos(x.a) * (k.size.x / 2 + far * x.far), 0.25 + far * 0.7, k.mid.z + Math.sin(x.a) * (k.size.z / 2 + far * x.far)); Q.setFromAxisAngle(UP, x.a + far * 2); put(0, 'cloth', 0, P, Q, S.setScalar(x.s * (1 - e / 0.9) * 1.3), DUST, 1); }
    return landed;
  }
  const COLOR2 = new THREE.Color(), Q2 = new THREE.Quaternion(), UP = V(0, 1, 0), tileAxis = V(0.5, 0.7, 0.5).normalize(), DUST = new THREE.Color('#b9b2e6');

  // a button on the floor, from rising to being used up ----------------------------------------------
  const holeGeo = new THREE.CircleGeometry(1, 40).rotateX(-Math.PI / 2), ringGeo = new THREE.RingGeometry(0.93, 1, 56).rotateX(-Math.PI / 2);
  function dress(thing) {
    thing.button = makeButton(buttonStyle, thing.cap); thing.button.position.copy(thing.at); scene.add(thing.button); thing.card = makeCard(); scene.add(thing.card.sprite); thing.outline = makeOutline(thing); scene.add(thing.outline);
    thing.hole = new THREE.Mesh(holeGeo, new THREE.MeshBasicMaterial({ transparent: true })); thing.rings = [0, 1, 2].map(() => new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false })));
    for (const m of [thing.hole, ...thing.rings]) { m.visible = false; scene.add(m); }
  }
  function strip(thing) { for (const m of [thing.button, thing.card?.sprite, thing.outline, thing.hole, ...(thing.rings || [])]) if (m) scene.remove(m); thing.button = thing.card = thing.outline = thing.hole = thing.rings = null; }

  const api = {
    THREE, scene, camera, makeButton, makeCard, renderer, things, hero, data, roof, front, toyStill, time: 0, events: [], coins: 50, cardScale: 1, showCards: true,
    setStyle(s) { buttonStyle = s; for (const t of Object.values(things)) if (t.state === 'offer') { strip(t); dress(t); } },
    offer(id) { const t = things[id]; if (t.state !== 'hidden') return; t.state = 'offer'; t.shown = api.time; dress(t); api.events.push({ name: 'offer', id }); },
    press(id, from) { const t = things[id]; if (t.state !== 'offer') return false; t.state = 'building'; t.t0 = api.time; t.from = from ? from.clone().add(V(0, 3, 0)) : t.at.clone().add(V(0, 5, 6)); t.said = {}; t.landed = 0; t.plan = plan(t); return true; },
    // no button: the floor opens by itself (the free things, when a new player arrives)
    auto(id) { api.offer(id); const t = things[id]; api.press(id, null); t.alone = true; t.t0 -= T.open - 0.1; },
    built(id) { const t = things[id]; strip(t); t.state = 'built'; t.still.visible = t.signs.visible = true; t.lamps.forEach((m) => { m.material.opacity = 1; }); t.plan = null; },
    hide(id) { const t = things[id]; strip(t); t.state = 'hidden'; t.alone = false; t.lift = 0; t.still.visible = t.signs.visible = false; t.plan = null; },
    resize(w, h) { renderer.setSize(w, h, false); composer.setSize(w, h); camera.aspect = w / h; camera.updateProjectionMatrix(); },
    update(dt) {
      api.time += dt; const now = api.time; for (const m of pools.values()) m.count = 0; pops.forEach((l) => { l.intensity = 0; }); let lamp = 0;
      for (const t of Object.values(things)) {
        if (t.state === 'offer') {
          const age = now - t.shown, rise = backOut(age / 0.45, 2.2), can = t.free || api.coins >= t.price, face = t.free ? 'cyan' : can ? 'lime' : 'orange';
          t.button.scale.setScalar(Math.max(0.01, rise)); t.button.userData.set(face, t.hover || 0, now, can ? 1 : 0.35);
          const s = api.cardScale * Math.max(0.001, backOut((age - 0.2) / 0.4, 2)); t.card.sprite.visible = api.showCards; t.card.sprite.scale.set(CARD[0] * s, CARD[1] * s, 1); t.lift = mix(t.lift ?? 0, hero.visible && Math.hypot(hero.p.x - t.at.x, hero.p.z - t.at.z) < 5 ? 1 : 0, 1 - Math.exp(-dt * 9)); t.card.sprite.position.set(t.at.x, 2.3 + t.lift * 4.4 + Math.sin(now * 2 + t.index) * 0.16, t.at.z); // up over the player's head
          t.card.sprite.material.color.setScalar(can ? 0.86 : 0.62); t.card.draw(t.id + '_ready', t.free ? null : t.price, can ? '#fff' : '#ff8d98');
          if (t.outline.userData.m) { t.outline.userData.m.color.set(FACE[face][0]); t.outline.userData.m.opacity = (0.3 + 0.2 * Math.sin(now * 3)) * clamp(age * 2) * (can ? 1.2 : 0.6); }
        } else if (t.state === 'building') {
          const a = now - t.t0, k = t.plan, face = a < T.open ? (t.free ? 'cyan' : 'lime') : 'lime';
          const gone = smooth((a - T.open) / 0.22), press = a < T.cap ? smooth(a / T.cap) : 1; // sinks, swells, and is spent
          const swell = a > 0.42 ? 1 + 0.1 * Math.sin(clamp((a - 0.42) / 0.2) * Math.PI) : 1; t.button.scale.set(swell * (1 - gone * 0.55), Math.max(0.01, (1 - gone) * (a < T.cap ? 1 - 0.08 * press : 1)), swell * (1 - gone * 0.55)); t.button.visible = gone < 1 && !t.alone; t.button.userData.set(face, press, now, 1);
          if (t.button.userData.style === 'coin' && a > 0.1) { const f = clamp((a - 0.1) / 0.5); t.button.userData.top.position.y += Math.sin(f * Math.PI) * 5; t.button.userData.top.rotation.x = f * Math.PI * 6; }
          // the price runs down as the coins go in, then the card is swallowed too
          const away = smooth((a - 0.72) / 0.22), s = api.cardScale * (1 + 0.12 * Math.sin(clamp(a / 0.2) * Math.PI)) * (1 - away); t.card.sprite.visible = api.showCards && away < 1 && !t.alone; t.card.sprite.scale.set(CARD[0] * s, CARD[1] * s, 1); t.card.sprite.position.set(t.at.x, mix(2.3 + (t.lift || 0) * 4.4, 0.5, away), t.at.z); t.card.sprite.material.color.setScalar(0.86);
          a < T.open ? t.card.draw(t.id + '_ready', t.free ? null : t.price * (1 - smooth(a / 0.52))) : t.card.draw(t.id + '_built', null);
          const shut = smooth((a - k.last + 0.35) / 0.3), wide = 1.75 * smooth((a - T.open + 0.05) / 0.2) * (1 - shut); t.hole.visible = wide > 0.01; t.hole.position.set(t.at.x, 0.14, t.at.z); t.hole.scale.setScalar(Math.max(0.01, wide * (1 + 0.05 * Math.sin(now * 40)))); t.hole.material.color.set(FACE.lime[0]).multiplyScalar(1.05);
          t.rings.forEach((r, i) => { const u = (a - [0.08, T.open, k.last - 0.1][i]) / 0.55; r.visible = u > 0 && u < 1; if (r.visible) { r.position.set(t.at.x, 0.2, t.at.z); r.scale.setScalar(mix(2, [6, 9, 6][i], 1 - Math.pow(1 - u, 3))); r.material.color.set(FACE.lime[0]); r.material.opacity = 1 - u; } });
          if (t.outline.userData.m) { t.outline.userData.m.color.set(FACE.lime[1]); t.outline.userData.m.opacity = 1 - smooth((a - k.last + 0.6) / 0.5); }
          if (lamp < 2) { const l = pops[lamp++]; l.position.set(t.at.x, 3, t.at.z); l.color.set(a > k.lit ? '#ffffff' : FACE.lime[0]); if (a > k.lit) l.position.copy(k.mid).add(V(0, 2, 0)).lerp(V(0, 12, 0), 0.25); l.intensity = a > k.lit ? 90 * Math.exp(-(a - k.lit) * 3) : 30 * smooth(a / 0.2) * (1 - shut); }
          drawBuild(t, a, api.events);
          if (a > k.done + 0.9) { api.built(t.id); api.events.push({ name: 'finished', id: t.id }); }
        }
      }
      // a won toy on the pad drops in from above
      if (api.toyAt != null) { const u = clamp((now - api.toyAt) / 0.7); toyStill.visible = u > 0; toyStill.position.y = (1 - bounce(u)) * 16; }
      drawHero();
      for (const m of pools.values()) { m.instanceMatrix.needsUpdate = true; m.instanceColor.needsUpdate = true; }
    },
    render() { composer.render(); },
  };
  return api;
}
export const helpers = { V, clamp, mix, smooth, backOut, bounce, T };

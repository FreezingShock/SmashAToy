// An Arcade drawn from tools/arcade/export: createView(...) gives set(area, stage), look(from, to) and draw().
// The materials are stand-ins for Roblox's own: close, not the same.
import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';

let seed = 7;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const paint = (size, f) => {
  const c = document.createElement('canvas'); c.width = c.height = size; f(c.getContext('2d'), size);
  const t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t;
};
const grey = (v) => `rgb(${v},${v},${v})`;
const fill = (g, S, c) => { g.fillStyle = c; g.fillRect(0, 0, S, S); };
// [studs a tile covers, how it is painted]: white is the part's own color
const TEXTURES = {
  Brick: [6, 256, (g, S) => { fill(g, S, '#a9a9a9'); for (let y = 0; y < 6; y++) for (let x = -1; x < 3; x++) { g.fillStyle = grey(205 + rnd() * 50); g.fillRect((x + (y % 2) / 2) * S / 2 + 4, y * S / 6 + 3, S / 2 - 7, S / 6 - 6); } }],
  CeramicTiles: [4, 128, (g, S) => { fill(g, S, '#cfcfcf'); g.fillStyle = '#fff'; g.fillRect(3, 3, S - 5, S - 5); }],
  Fabric: [4, 128, (g, S) => { fill(g, S, '#eee'); for (let i = 0; i < 2600; i++) { g.fillStyle = grey(190 + rnd() * 65); g.fillRect(rnd() * S, rnd() * S, 2, 2); } }],
  WoodPlanks: [5, 128, (g, S) => { for (let i = 0; i < 4; i++) { g.fillStyle = grey(200 + rnd() * 55); g.fillRect(0, i * S / 4, S, S / 4 - 2); } }],
  Marble: [14, 512, (g, S) => { fill(g, S, '#fff'); for (let i = 0; i < 12; i++) { g.strokeStyle = 'rgba(120,120,130,.35)'; g.lineWidth = 1 + rnd() * 2.5; g.beginPath(); let x = rnd() * S, y = rnd() * S; g.moveTo(x, y); for (let k = 0; k < 6; k++) g.lineTo(x += (rnd() - 0.3) * S / 4, y += (rnd() - 0.4) * S / 4); g.stroke(); } }],
  DiamondPlate: [2, 64, (g, S) => { fill(g, S, '#ddd'); g.strokeStyle = '#fff'; g.lineWidth = 5; for (const [x, y, s] of [[S / 4, S / 4, 1], [S * 0.75, S * 0.75, 1], [S * 0.75, S / 4, -1], [S / 4, S * 0.75, -1]]) { g.beginPath(); g.moveTo(x - 9, y - 9 * s); g.lineTo(x + 9, y + 9 * s); g.stroke(); } }],
};
TEXTURES.Carpet = TEXTURES.Fabric;
const LOOK = { Metal: [0.4, 0.55], Foil: [0.26, 0.7], DiamondPlate: [0.5, 0.5], Marble: [0.22, 0.02], Glass: [0.06, 0.1], Fabric: [1, 0], Carpet: [1, 0], Brick: [0.95, 0], CeramicTiles: [0.4, 0.05], SmoothPlastic: [0.55, 0.02] };

const wedge = (corner) => { // Roblox's: the edge that is high is at +Z; a corner wedge's point is at +X, -Z
  const a = [-0.5, -0.5, -0.5], b = [0.5, -0.5, -0.5], c = [0.5, -0.5, 0.5], d = [-0.5, -0.5, 0.5], u = [-0.5, 0.5, 0.5], v = [0.5, 0.5, 0.5], p = [0.5, 0.5, -0.5];
  const f = corner ? [[a, b, c], [a, c, d], [a, p, b], [b, p, c], [c, p, d], [d, p, a]] : [[a, b, c], [a, c, d], [d, c, v], [d, v, u], [a, u, v], [a, v, b], [a, d, u], [b, v, c]];
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(f.flat(2), 3)); g.computeVertexNormals(); return g;
};
const SHAPE = { Block: () => new THREE.BoxGeometry(1, 1, 1), Cylinder: () => new THREE.CylinderGeometry(0.5, 0.5, 1, 24).rotateZ(Math.PI / 2), Ball: () => new THREE.SphereGeometry(0.5, 22, 16), Wedge: () => wedge(false), CornerWedge: () => wedge(true), Head: () => new THREE.CylinderGeometry(0.62, 0.62, 1.25, 20) };
SHAPE.Sphere = SHAPE.Ball;

export async function createView({ data, pictures = {}, canvas, width, height, dpr = 1, shadows = true, samples = 4 }) {
  const renderer = new THREE.WebGLRenderer({ canvas, preserveDrawingBuffer: true }); renderer.setPixelRatio(dpr); renderer.setSize(width, height, false);
  renderer.shadowMap.enabled = shadows; renderer.shadowMap.type = THREE.PCFSoftShadowMap; renderer.shadowMap.autoUpdate = false;
  const scene = new THREE.Scene(); scene.background = new THREE.Color('#0d0a1e');
  const pm = new THREE.PMREMGenerator(renderer), env = new RoomEnvironment(); env.traverse((o) => { if (o.material?.emissiveIntensity > 7) o.material.emissiveIntensity = 7; });
  scene.environment = pm.fromScene(env, 0.08).texture; scene.environmentIntensity = 0.6;
  scene.add(new THREE.HemisphereLight('#e2e2ff', '#6c5a98', 1.2));
  const sun = new THREE.DirectionalLight('#fff0dc', 1.7); sun.position.set(24, 80, 30); sun.castShadow = shadows; sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left: -60, right: 60, top: 70, bottom: -60, near: 1, far: 170 }); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.05; scene.add(sun);
  const camera = new THREE.PerspectiveCamera(70, width / height, 0.3, 400);
  const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(width * dpr, height * dpr, { type: THREE.HalfFloatType, samples }));
  composer.addPass(new RenderPass(scene, camera)); composer.addPass(new UnrealBloomPass(new THREE.Vector2(width / 2, height / 2), 0.3, 0.45, 0.95)); composer.addPass(new OutputPass());
  const geo = {}, mats = {}, tex = {}, maps = {};
  await Promise.all(Object.entries(pictures).map(async ([k, u]) => { const t = await new THREE.TextureLoader().loadAsync(u); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; maps[k] = t; }));

  const material = (m, clear, shine) => {
    const key = `${m}|${clear}|${shine}`; if (mats[key]) return mats[key];
    const look = LOOK[m] || LOOK.SmoothPlastic, own = TEXTURES[m];
    const mat = m === 'Neon' ? new THREE.MeshBasicMaterial() : new THREE.MeshStandardMaterial({ roughness: Math.max(0.05, look[0] - shine), metalness: Math.min(1, look[1] + shine) });
    if (clear > 0) Object.assign(mat, { transparent: true, opacity: 1 - clear, depthWrite: clear < 0.3 });
    if (own) tex[m] ||= paint(own[1], own[2]);
    if (m !== 'Neon') mat.onBeforeCompile = (s) => { // laid over the room in studs, so it never stretches
      if (own) s.uniforms.uM = { value: tex[m] };
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vP; varying vec3 vN;').replace('#include <project_vertex>', '#include <project_vertex>\nvP = (modelMatrix*instanceMatrix*vec4(transformed,1.)).xyz; vN = mat3(instanceMatrix)*objectNormal;');
      s.fragmentShader = s.fragmentShader.replace('#include <opaque_fragment>', 'outgoingLight = min(outgoingLight, vec3(0.93));\n#include <opaque_fragment>').replace('#include <common>', `#include <common>\nvarying vec3 vP; varying vec3 vN; ${own ? 'uniform sampler2D uM;' : ''}`)
        .replace('#include <color_fragment>', `#include <color_fragment>\n${own ? `{ vec3 n = abs(normalize(vN)); diffuseColor.rgb *= texture2D(uM, (n.y>n.x&&n.y>n.z ? vP.xz : n.x>n.z ? vP.zy : vP.xy)/${own[0].toFixed(1)}).rgb; }` : ''}`);
    };
    mat.customProgramCacheKey = () => key; return (mats[key] = mat);
  };
  const M = new THREE.Matrix4(), S = new THREE.Vector3(), C = new THREE.Color();
  const place = (cf) => M.set(cf[3], cf[4], cf[5], cf[0], cf[6], cf[7], cf[8], cf[1], cf[9], cf[10], cf[11], cf[2], 0, 0, 0, 1);
  const mesh = (parts) => {
    const group = new THREE.Group(), lots = new Map();
    for (const p of parts) { const k = `${p[4]}|${p[3]}|${p[5]}|${p[6]}`; if (!lots.has(k)) lots.set(k, []); lots.get(k).push(p); }
    for (const list of lots.values()) {
      const [, , , m, shape, clear, shine] = list[0], im = new THREE.InstancedMesh(geo[shape] ||= (SHAPE[shape] || SHAPE.Block)(), material(m, clear, shine), list.length);
      list.forEach((p, i) => { im.setMatrixAt(i, place(p[0]).scale(shape === 'Head' ? S.set(1, 1, 1) : S.set(...p[1]))); im.setColorAt(i, C.set(p[2]).multiplyScalar(m === 'Neon' ? 1.1 : 1)); });
      im.castShadow = m !== 'Neon' && !clear; im.receiveShadow = m !== 'Neon'; im.frustumCulled = false; group.add(im);
    }
    return group;
  };
  const groups = {}, stage = {};
  const set = (area, n) => {
    if (stage[area] === n) return; stage[area] = n;
    if (groups[area]) { scene.remove(groups[area]); groups[area].traverse((o) => o.isInstancedMesh && o.dispose()); }
    scene.add(groups[area] = mesh(data.areas[area][n - 1])); renderer.shadowMap.needsUpdate = true;
    if (area === 'roof' || area === 'beams') groups[area].traverse((o) => { o.castShadow = false; });
  };
  const fixed = mesh(data.fixed); scene.add(fixed);
  for (const s of data.signs) {
    const map = maps[s.picture]; if (!map) continue; const back = s.face === 'Back', side = { Front: [Math.PI, -1], Back: [0, 1] }[s.face]; if (!side) continue;
    const p = new THREE.Mesh(new THREE.PlaneGeometry(s.size[0], s.size[1]), new THREE.MeshBasicMaterial({ map, transparent: true, polygonOffset: true, polygonOffsetFactor: -2 }));
    const local = new THREE.Matrix4().makeRotationY(side[0]); local.setPosition(0, 0, side[1] * (s.size[2] / 2 + 0.05)); p.applyMatrix4(place(s.cf).multiply(local)); scene.add(p);
  }
  for (const area in data.areas) set(area, 1);
  let film = null; // one frame of tools/arcade/live, in place of the stages
  const frame = (parts) => {
    for (const area in groups) groups[area].visible = false;
    if (film) { scene.remove(film); film.traverse((o) => o.isInstancedMesh && o.dispose()); }
    scene.add(film = mesh(parts)); renderer.shadowMap.needsUpdate = true;
  };
  return { scene, camera, renderer, set, stage, groups, fixed, frame,
    look(from, to, fov = 70) { camera.position.set(...from); camera.lookAt(...to); camera.fov = fov; camera.updateProjectionMatrix(); },
    resize(w, h) { renderer.setSize(w, h, false); composer.setSize(w, h); camera.aspect = w / h; camera.updateProjectionMatrix(); },
    draw() { if (!film) groups.roof.visible = groups.beams.visible = camera.position.y < 24; composer.render(); } };
}
// [name, from, to], in the room's own studs
export const SPOTS = {
  room: ['Whole room', [26, 13, 44], [-10, 6, -14]], door: ['From the door', [0, 9, 46], [0, 6.5, -20]], back: ['Worker Stations', [-6, 9, -22], [-13, 6, -47]], smash: ['Smash Zone', [18, 10, 25], [0, 2.5, 0]],
  bench: ['Workbench', [-24, 8, 26], [-27, 6, 47]], sell: ['Sell Station', [18, 9.5, 18], [39, 8, 39]], shelf: ['Collection', [20, 10, 12], [47, 9, -4]], roof: ['Roof and beams', [-8, 5, 38], [8, 21, -14]],
  rugs: ['Machine rugs', [-17, 9, -9], [-35, 0, 11]], corner: ['Corner', [-20, 9, 20], [-46, 9, -40]], top: ['From above', [0, 78, 4], [0, 0, 0]],
};

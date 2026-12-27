import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';

const matrix = (c, s = [1, 1, 1]) => new THREE.Matrix4().set(c[3] * s[0], c[4] * s[1], c[5] * s[2], c[0], c[6] * s[0], c[7] * s[1], c[8] * s[2], c[1], c[9] * s[0], c[10] * s[1], c[11] * s[2], c[2], 0, 0, 0, 1);
let composer, camera, world, renderer, stage, moving, day, night, bloom;
const signs = [];

window.setup = (data, width, height) => {
  world = data;
  const scene = stage = new THREE.Scene();
  day = new THREE.Group(); night = new THREE.Group(); scene.add(day, night);
  day.add(new THREE.HemisphereLight('#cfd6ff', '#5a4a80', 1.5));
  const sun = new THREE.DirectionalLight('#fff3e0', 1.5); sun.position.set(40, 100, 60); day.add(sun);
  if (data.lamps) { // the rebirth area: only its own light, its lamps and black fog (RevealLight.Scenes.space)
    night.add(new THREE.AmbientLight('#3e3268', 6));
    for (const g of data.glows) { // a soft round light lying flat, as the picture `glow` draws it
      const c = document.createElement('canvas'); c.width = c.height = 256; const x = c.getContext('2d'), f = x.createRadialGradient(128, 128, 0, 128, 128, 128);
      for (const [at, a] of [[0, 1], [0.25, 0.55], [0.5, 0.2], [0.75, 0.05], [1, 0]]) f.addColorStop(at, `rgba(${g.color.map(Math.round)},${a})`);
      x.fillStyle = f; x.fillRect(0, 0, 256, 256); const map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace;
      const m = new THREE.Mesh(new THREE.PlaneGeometry(g.wide, g.wide).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ map, transparent: true, opacity: 1 - g.clear, depthWrite: false, side: THREE.DoubleSide }));
      m.applyMatrix4(matrix(g.cf)); night.add(m);
    }
    for (const l of data.lamps) { const lamp = new THREE.PointLight(`rgb(${l.color.map(Math.round)})`, l.brightness * 26, l.range, 1); lamp.position.set(...l.at); night.add(lamp); }
  }
  const wedge = new THREE.BoxGeometry(1, 1, 1).toNonIndexed(); // Roblox's: the top slopes down to -Z
  { const at = wedge.attributes.position; for (let i = 0; i < at.count; i++) if (at.getY(i) > 0 && at.getZ(i) < 0) at.setY(i, -0.5); wedge.computeVertexNormals(); }
  const groups = new Map(), shapes = { Wedge: wedge, Ball: new THREE.SphereGeometry(0.5, 20, 14), Cylinder: new THREE.CylinderGeometry(0.5, 0.5, 1, 20).rotateZ(Math.PI / 2),
    Sphere: new THREE.SphereGeometry(0.5, 20, 14),
    // Roblox's head: a round drum with soft edges, 1.25 times the part's 1 stud height
    Head: new THREE.LatheGeometry([[0, -0.5], [0.34, -0.5], [0.44, -0.46], [0.5, -0.34], [0.5, 0.34], [0.44, 0.46], [0.34, 0.5], [0, 0.5]].map(([x, y]) => new THREE.Vector2(x, y)), 28) };
  const box = new THREE.BoxGeometry(1, 1, 1);
  for (const p of data.parts) {
    const key = `${shapes[p.s] ? p.s : 'Block'}|${p.m === 'Neon'}|${p.t || 0}`;
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(p);
  }
  for (const [key, list] of groups) {
    const [shape, neon, t] = key.split('|');
    const mat = neon === 'true' ? new THREE.MeshBasicMaterial() : new THREE.MeshStandardMaterial({ roughness: 0.6 });
    if (+t) Object.assign(mat, { transparent: true, opacity: 1 - t, depthWrite: false });
    const mesh = new THREE.InstancedMesh(shapes[shape] || box, mat, list.length);
    list.forEach((p, i) => { mesh.setMatrixAt(i, matrix(p.cf, shape === 'Head' ? [1.25, 1.25, 1.25] : p.size)); const c = new THREE.Color(`rgb(${p.color.map(Math.round)})`); if (neon === 'true') c.multiplyScalar(1.25); mesh.setColorAt(i, c); });
    mesh.frustumCulled = false;
    scene.add(mesh);
  }
  for (const p of data.parts) if (p.sign) {
    const side = { Front: [0, Math.PI, 2, 0, -1], Back: [0, 0, 2, 0, 1], Right: [0, Math.PI / 2, 0, 1, 1], Left: [0, -Math.PI / 2, 0, 1, -1] }[p.sign.face];
    if (!side) continue;
    const w = p.size[side[2] === 0 ? 2 : 0], h = p.size[1], c = document.createElement('canvas');
    c.width = 512; c.height = Math.max(16, Math.round((512 * h) / w));
    const g = c.getContext('2d'); let size = c.height * 0.7; const rows = p.sign.text.split('\n'); size /= rows.length;
    g.font = `${size}px "Luckiest Guy"`; const wide = Math.max(...rows.map((r) => g.measureText(r).width)); if (wide > 480) size *= 480 / wide;
    g.font = `${size}px "Luckiest Guy"`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillStyle = `rgb(${p.sign.color.map(Math.round)})`;
    rows.forEach((r, i) => g.fillText(r, 256, c.height / 2 + (i - (rows.length - 1) / 2) * size));
    // a sign drawn beforehand by render.mjs (trail.mjs reads signs/<picture>.png)
    const map = p.sign.image ? new THREE.TextureLoader().load(p.sign.image) : new THREE.CanvasTexture(c);
    if (p.sign.image) { map.anisotropy = 8; THREE.DefaultLoadingManager.onLoad = () => { window.signsReady = true; }; }
    const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map, transparent: true }));
    m.material.map.colorSpace = THREE.SRGBColorSpace;
    const at = new THREE.Matrix4().makeRotationY(side[1]);
    at.setPosition(side[2] === 0 ? side[4] * (p.size[0] / 2 + 0.03) : 0, 0, side[2] === 2 ? side[4] * (p.size[2] / 2 + 0.03) : 0);
    m.applyMatrix4(matrix(p.cf).multiply(at));
    if (p.sign.frames) signs.push([m, p.sign.frames]);
    scene.add(m);
  }
  renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(width, height); renderer.toneMapping = THREE.NoToneMapping;
  document.body.style.margin = 0; document.body.append(renderer.domElement);
  camera = new THREE.PerspectiveCamera(70, width / height, 0.3, 900);
  composer = new EffectComposer(renderer);
  composer.addPass(new RenderPass(scene, camera));
  composer.addPass(bloom = new UnrealBloomPass(new THREE.Vector2(width / 2, height / 2), 0.35, 0.4, 0.92));
  composer.addPass(new OutputPass());
  window.space(!!data.space);
};

// the light of the arcade, or of the rebirth area. A film can change it from frame to frame.
window.space = (on) => {
  day.visible = !on; night.visible = on;
  stage.background = new THREE.Color(on ? '#000' : '#6fb4e8'); stage.fog = on ? new THREE.Fog('#020005', 70, 1000) : null;
  [bloom.strength, bloom.radius, bloom.threshold] = on ? [0.55, 0.6, 0.8] : [0.35, 0.4, 0.92];
};

// sun rays (rays.luau), drawn as Roblox draws them: flat strips turned to the camera
let sunbeams;
const drawRays = () => {
  if (sunbeams) stage.remove(sunbeams);
  sunbeams = new THREE.Group(); stage.add(sunbeams);
  if (!world.map) return;
  const shape = (points, uv, color, alpha) => {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(points.flatMap((p) => p.toArray()), 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
    g.setAttribute('color', new THREE.Float32BufferAttribute(alpha.flatMap((a) => [...new THREE.Color(`rgb(${color})`).toArray(), a]), 4));
    g.setIndex(points.slice(2).flatMap((_, i) => (i % 2 ? [] : [i, i + 1, i + 2, i + 1, i + 3, i + 2])));
    return g;
  };
  const v = (a) => new THREE.Vector3(...a);
  for (const r of world.rays) {
    const a = v(r.from), b = v(r.to), points = [], uv = [], alpha = [];
    for (const [t, clear] of r.fade) {
      const p = a.clone().lerp(b, t), side = b.clone().sub(a).cross(camera.position.clone().sub(p)).normalize().multiplyScalar((r.w0 + (r.w1 - r.w0) * t) / 2);
      points.push(p.clone().add(side), p.clone().sub(side)); uv.push(0.5 + t * r.part, 0, 0.5 + t * r.part, 1); alpha.push(1 - clear, 1 - clear);
    }
    const mat = new THREE.MeshBasicMaterial({ map: world.map, vertexColors: true, transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending });
    mat.color.setScalar(r.bright);
    sunbeams.add(new THREE.Mesh(shape(points, uv, r.color, alpha), mat));
  }
};

// plain Beams (Write.beams): strips of light, turned to the camera unless they have a `side`
let strips;
const drawBeams = () => {
  if (strips) stage.remove(strips);
  strips = new THREE.Group(); stage.add(strips);
  const v = (a) => new THREE.Vector3(...a);
  for (const b of world.beams || []) {
    const from = v(b.from), to = v(b.to), points = [], colors = [], index = [];
    b.fade.forEach(([t, clear, r, g, bl], i) => {
      const p = from.clone().lerp(to, t), side = b.side ? v(b.side) : to.clone().sub(from).cross(camera.position.clone().sub(p)).normalize();
      side.multiplyScalar((b.w0 + (b.w1 - b.w0) * t) / 2);
      const c = new THREE.Color(`rgb(${[r, g, bl].map(Math.round)})`).toArray();
      points.push(...p.clone().add(side).toArray(), ...p.clone().sub(side).toArray()); colors.push(...c, 1 - clear, ...c, 1 - clear);
      if (i) index.push(2 * i - 2, 2 * i - 1, 2 * i, 2 * i - 1, 2 * i + 1, 2 * i);
    });
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(points, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(colors, 4)); g.setIndex(index);
    strips.add(new THREE.Mesh(g, new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending })));
  }
};

const pose = (c) => { const m = matrix(c), p = new THREE.Vector3(), q = new THREE.Quaternion(), s = new THREE.Vector3(); m.decompose(p, q, s); return [p, q]; };
window.glow = async (url) => { world.map = await new THREE.TextureLoader().loadAsync(url); };
window.light = (rays) => { world.rays = rays; };
window.look = (spot, alpha) => {
  const [a, b] = [pose(world.spots[spot].from), pose(world.spots[spot].to)];
  camera.position.lerpVectors(a[0], b[0], alpha); camera.quaternion.slerpQuaternions(a[1], b[1], alpha);
  // a conversation's shot has its own lens, and a phone its own shape
  const { fov = 70, view = [innerWidth, innerHeight] } = world.spots[spot];
  camera.fov = fov; camera.aspect = view[0] / view[1]; camera.updateProjectionMatrix();
  renderer.setSize(...view); composer.setSize(...view);
  drawRays();
  drawBeams();
  composer.render();
  return document.querySelector('canvas').toDataURL('image/jpeg', 0.9);
};

// the pieces that move from frame to frame (a film such as teleport.mjs), seen from `from`
// a sign with `frames` shows only in those
window.frame = ({ i, parts, camera: from, view, fov, space, glow = 0, black = 0 }) => {
  if (space !== undefined) window.space(space);
  if (glow) [bloom.strength, bloom.radius, bloom.threshold] = [0.35 + 0.2 * glow, 0.4 + 0.2 * glow, 0.92 - 0.12 * glow]; // what is left of space's
  for (const [m, seen] of signs) m.visible = seen.includes(i);
  if (!moving) {
    const kinds = [new THREE.BoxGeometry(1, 1, 1), new THREE.CylinderGeometry(0.5, 0.5, 1, 20).rotateZ(Math.PI / 2), new THREE.SphereGeometry(0.5, 14, 10)];
    moving = kinds.flatMap((shape) => [new THREE.MeshStandardMaterial({ roughness: 0.6 }), new THREE.MeshBasicMaterial()].map((mat) => new THREE.InstancedMesh(shape, mat, 16000)));
    moving.push(new THREE.InstancedMesh(kinds[0], new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false }), 40)); // see-through light
    for (const mesh of moving) { mesh.frustumCulled = false; stage.add(mesh); }
  }
  moving.forEach((mesh, kind) => {
    const neon = kind % 2, shape = ['Box', 'Cylinder', 'Ball'][kind >> 1];
    const glass = kind === 6, of = (p) => (p.s === 'Cylinder' || p.s === 'Ball' ? p.s : 'Box'), clear = (p) => (p.t || 0) > 0.05;
    const list = glass ? parts.filter(clear).slice(0, 40) : parts.filter((p) => !clear(p) && (p.m === 'Neon') === !!neon && of(p) === shape).slice(0, 16000);
    if (glass && list.length) mesh.material.opacity = 1 - list[0].t;
    mesh.count = list.length;
    list.forEach((p, i) => { mesh.setMatrixAt(i, matrix(p.cf, p.size)); mesh.setColorAt(i, new THREE.Color(`rgb(${p.color.map(Math.round)})`).multiplyScalar(neon ? 1.25 : 1)); });
    mesh.instanceMatrix.needsUpdate = true; if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
  });
  world.spots = [{ from, to: from, view, fov }];
  const url = window.look(0, 0);
  if (!black) return url;
  const c = document.createElement('canvas'), g = c.getContext('2d'); [c.width, c.height] = view; // behind a black curtain
  g.drawImage(renderer.domElement, 0, 0, ...view); g.fillStyle = `rgba(0,0,0,${black})`; g.fillRect(0, 0, ...view);
  return c.toDataURL('image/jpeg', 0.9);
};

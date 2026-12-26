// The mockup you can walk around in: room, player, coins and the order things unlock.
import { createStage, helpers, FACE } from './engine.js';
const { V, clamp, mix } = helpers;
const $ = (id) => document.getElementById(id), box = $('play'), canvas = $('view');
const SOLID = ['claw', 'drop', 'cannon', 'chute', 'keepers', 'bench', 'bags', 'buyer', 'shelves', 'charms', 'sell', 'rebirth', 'zone1', 'zone2', 'zone3', 'zone4'];
let stage, yaw = 0, pitch = 0.3, far = 15, keys = {}, stick = null, queue = [], owned = new Set(), auto = false, coins = 50, running = false, last = 0, sound = null, buffers = {}, bounce = 0;

async function load() {
  const answer = await fetch('data.json'), total = 1740000, reader = answer.body.getReader(), pieces = []; let got = 0;
  for (;;) { const { done, value } = await reader.read(); if (done) break; pieces.push(value); got += value.length; $('load').textContent = `Loading the Arcade, ${Math.min(99, Math.round((got / total) * 100))}%`; }
  const data = JSON.parse(await new Blob(pieces).text()); await document.fonts.load('700 20px Teko');
  const small = matchMedia('(pointer: coarse)').matches, w = box.clientWidth, h = box.clientHeight;
  stage = await createStage({ data, width: w, height: h, canvas, dpr: Math.min(devicePixelRatio || 1, small ? 1.25 : 1.75), shadows: !small });
  new ResizeObserver(() => stage.resize(box.clientWidth, box.clientHeight)).observe(box);
  restart(); stage.update(0.016); view(1); stage.render(); $('load').hidden = true; $('go').hidden = false;
}
function restart() {
  for (const id of Object.keys(stage.things)) stage.hide(id); owned = new Set(); queue = []; coins = 50; auto = false; $('auto').textContent = 'Build it all';
  stage.toyAt = null; stage.toyStill.visible = false; Object.assign(stage.hero, { yaw: Math.PI, speed: 0, y: 0 }); stage.hero.p.set(0, 0, 38); yaw = 0; pitch = 0.3; stage.begin = stage.time + 0.7; stage.started = false; tally();
}
const tally = () => { $('coins').textContent = Math.floor(coins).toLocaleString('en-US'); $('count').textContent = `${owned.size} of ${Object.keys(stage.things).length} built`; };
const offers = () => Object.values(stage.things).filter((t) => t.state === 'offer');
function unlock() { // at most three buttons wait on the floor at a time
  for (const t of Object.values(stage.things)) if (!t.free && t.state === 'hidden' && !queue.includes(t.id) && t.after.every((id) => owned.has(id))) queue.push(t.id);
  while (queue.length && offers().length < 3) stage.offer(queue.shift());
}
// sounds, from the first press of PLAY ---------------------------------------------------------------
const USE = { offer: ['prompt', 0.4], press: ['press', 0.9, 0.8], open: ['open', 0.45], coin: ['coin', 0.3], tick: ['tick', 0.22], pour: ['squeak', 0.12, 1.3], hang: ['land', 0.3], lower: ['claw', 0.4], hop: ['pop', 0.4], peg: ['coin', 0.1, 1.5], pop: ['pop', 0.1, 1.2], grow: ['pop', 0.3], lights: ['built', 0.7], done: ['cheer', 0.35] };
const lastAt = {};
async function hear() {
  try { sound = new AudioContext(); await Promise.all(['prompt', 'press', 'open', 'coin', 'tick', 'squeak', 'land', 'claw', 'pop', 'built', 'cheer'].map(async (n) => { buffers[n] = await sound.decodeAudioData(await (await fetch(`sounds/${n}.mp3`)).arrayBuffer()); })); } catch { sound = null; }
}
function say(e) {
  const use = USE[e.name]; if (!use || !sound || !buffers[use[0]] || $('mute').getAttribute('aria-pressed') === 'true') return;
  const now = sound.currentTime; if (now - (lastAt[e.name] ?? -9) < 0.06) return; lastAt[e.name] = now;
  const s = sound.createBufferSource(), g = sound.createGain(), t = stage.things[e.id]; s.buffer = buffers[use[0]]; s.playbackRate.value = e.name === 'tick' ? 0.85 + 0.75 * e.share : use[2] || 1;
  g.gain.value = use[1] * clamp(1.25 - (t ? Math.hypot(t.at.x - stage.hero.p.x, t.at.z - stage.hero.p.z) : 0) / 70, 0.15, 1); s.connect(g).connect(sound.destination); s.start();
}
// the player -----------------------------------------------------------------------------------------
function walk(dt) {
  const h = stage.hero; let x = (keys.d || keys.arrowright ? 1 : 0) - (keys.a || keys.arrowleft ? 1 : 0), z = (keys.s || keys.arrowdown ? 1 : 0) - (keys.w || keys.arrowup ? 1 : 0);
  if (stick) { x = stick.x; z = stick.y; }
  let size = Math.min(1, Math.hypot(x, z)), dir = null;
  if (size > 0.1) dir = V(x, 0, z).normalize().applyAxisAngle(V(0, 1, 0), yaw);
  else if (auto && owned.size > 1) { const t = offers().find((o) => coins >= o.price) || offers()[0]; if (t) { const to = t.at.clone().sub(h.p).setY(0); if (to.length() > 1) { dir = to.normalize(); size = 1.5; } } }
  h.speed = mix(h.speed, dir ? 17 * size : 0, 1 - Math.exp(-dt * 12)); if (!dir && h.speed < 0.3) h.speed = 0;
  if (dir) { const want = Math.atan2(dir.x, dir.z); let d = want - h.yaw; d = Math.atan2(Math.sin(d), Math.cos(d)); h.yaw += d * (1 - Math.exp(-dt * 14)); h.p.addScaledVector(dir, h.speed * dt); if (auto && size > 1) { let e = want + Math.PI - yaw; e = Math.atan2(Math.sin(e), Math.cos(e)); yaw += e * dt * 1.4; } }
  h.walk += h.speed * dt * 0.8; h.p.x = clamp(h.p.x, -46, 46); h.p.z = clamp(h.p.z, -46, 46); let floor = 0;
  if (stage.things.pad.state === 'built' && Math.max(Math.abs(h.p.x), Math.abs(h.p.z)) < 14.2) { floor = 1; if (stage.toyStill.visible && Math.max(Math.abs(h.p.x), Math.abs(h.p.z)) < 5) { const k = 5 / Math.max(Math.abs(h.p.x), Math.abs(h.p.z), 0.01); h.p.x *= k; h.p.z *= k; } }
  for (const id of SOLID) { const t = stage.things[id]; if (t.state !== 'built' && t.state !== 'building') continue; const b = t.box, m = 1; if (id === 'sell') { const over = h.p.x + h.p.z - 57; if (over > 0) { h.p.x -= over / 2; h.p.z -= over / 2; } continue; }
    const l = h.p.x - b.min.x + m, r = b.max.x + m - h.p.x, n = h.p.z - b.min.z + m, f = b.max.z + m - h.p.z; if (l > 0 && r > 0 && n > 0 && f > 0) { const k = Math.min(l, r, n, f); if (k === l) h.p.x = b.min.x - m; else if (k === r) h.p.x = b.max.x + m; else if (k === n) h.p.z = b.min.z - m; else h.p.z = b.max.z + m; } }
  for (const t of Object.values(stage.things)) if (t.state === 'offer') { const d = Math.hypot(h.p.x - t.at.x, h.p.z - t.at.z); if (d < 2.5) floor = Math.max(floor, 0.75); if (d < 1.75) { if (coins >= t.price) { if (stage.press(t.id, h.p)) { coins -= t.price; bounce = 1; } } else t.hover = mix(t.hover || 0, 0.35, 0.2); } else t.hover = 0; }
  bounce = Math.max(0, bounce - dt * 1.5); h.y = mix(h.y, floor + (bounce > 0 && bounce < 0.62 ? Math.sin((bounce / 0.62) * Math.PI) * 2.6 : 0), 1 - Math.exp(-dt * 16));
}
function view(ease) {
  const h = stage.hero, eye = V(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch)).multiplyScalar(far).add(h.p).add(V(0, 5, 0)); eye.x = clamp(eye.x, -46.5, 46.5); eye.z = clamp(eye.z, -46.5, 46.5); eye.y = clamp(eye.y, 1.5, 19);
  stage.camera.position.lerp(eye, ease); stage.camera.lookAt(h.p.x, h.y + 5.2, h.p.z); const fov = box.clientWidth < box.clientHeight ? 78 : 64; if (stage.camera.fov !== fov) { stage.camera.fov = fov; stage.camera.updateProjectionMatrix(); }
}
function frame(now) {
  if (!running) return; requestAnimationFrame(frame); const dt = Math.min(0.05, (now - last) / 1000 || 0.016); last = now; tick(dt); stage.render();
}
function tick(dt) {
  if (!stage.started && stage.time > stage.begin) { stage.started = true; stage.auto('pad'); }
  walk(dt);
  const next = offers().map((t) => t.price).sort((a, b) => a - b)[0]; if (next && coins < next) coins = Math.min(next, coins + dt * Math.max(20, next * 0.55)); // pretend sales
  stage.coins = coins; stage.update(dt);
  for (const e of stage.events) { say(e); if (e.name === 'finished') { owned.add(e.id); if (e.id === 'pad') stage.auto('sell'); if (e.id === 'sell') { stage.toyAt = stage.time + 0.2; } unlock(); } } stage.events.length = 0;
  tally(); view(1 - Math.exp(-dt * 9));
}
const run = (on) => { if (on === running) return; running = on; if (on) { last = performance.now(); requestAnimationFrame(frame); } };
$('go').addEventListener('click', () => { $('go').hidden = true; $('hud').hidden = false; hear(); run(true); canvas.focus(); });
$('auto').addEventListener('click', () => { auto = !auto; $('auto').textContent = auto ? 'Stop' : 'Build it all'; canvas.focus(); });
$('again').addEventListener('click', () => { restart(); canvas.focus(); });
$('mute').addEventListener('click', (e) => { const on = e.currentTarget.getAttribute('aria-pressed') !== 'true'; e.currentTarget.setAttribute('aria-pressed', on); e.currentTarget.textContent = on ? 'Sound off' : 'Sound on'; });
$('style').addEventListener('change', (e) => { stage?.setStyle(e.target.value); canvas.focus(); });
canvas.addEventListener('keydown', (e) => { const k = e.key.toLowerCase(); if (/^(arrow|[wasd]$)/.test(k)) { keys[k] = true; e.preventDefault(); } });
addEventListener('keyup', (e) => { delete keys[e.key.toLowerCase()]; }); addEventListener('blur', () => { keys = {}; });
// left thumb walks, anything else looks round
const hold = new Map();
canvas.addEventListener('pointerdown', (e) => { if (!running) return; canvas.focus(); canvas.setPointerCapture(e.pointerId); const r = canvas.getBoundingClientRect(), thumb = e.pointerType === 'touch' && e.clientX - r.left < r.width * 0.45; hold.set(e.pointerId, { x: e.clientX, y: e.clientY, thumb }); if (thumb) { stick = { x: 0, y: 0 }; Object.assign($('stick').style, { display: 'block', left: e.clientX - r.left + 'px', top: e.clientY - r.top + 'px' }); } });
canvas.addEventListener('pointermove', (e) => { const h = hold.get(e.pointerId); if (!h) return; const dx = e.clientX - h.x, dy = e.clientY - h.y; if (h.thumb) { const d = Math.max(46, Math.hypot(dx, dy)); stick = { x: dx / d, y: dy / d }; $('nub').style.transform = `translate(${stick.x * 36}px,${stick.y * 36}px)`; } else { yaw -= dx * 0.006; pitch = clamp(pitch + dy * 0.004, -0.05, 1.1); h.x = e.clientX; h.y = e.clientY; } });
for (const n of ['pointerup', 'pointercancel']) canvas.addEventListener(n, (e) => { if (hold.get(e.pointerId)?.thumb) { stick = null; $('stick').style.display = 'none'; $('nub').style.transform = ''; } hold.delete(e.pointerId); });
let paused = false; new IntersectionObserver(([e]) => { if (!e.isIntersecting && running) { run(false); paused = true; } else if (e.isIntersecting && paused) { paused = false; run(true); } }).observe(box);
window.mock = { tick, stop: () => run(false), get stage() { return stage; }, get owned() { return owned; } }; // for trying it without drawing
load().catch((e) => { $('load').textContent = 'The walk-around version could not start in this browser. The films below show everything.'; console.error(e); });

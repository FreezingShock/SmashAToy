// what film.mjs runs in the browser: sets the room up for one clip and draws it frame by frame
import { createStage, helpers, PLACES, buildTime } from './engine.js';
const { V, mix, smooth, clamp } = helpers;
window.start = async (data, width, height, shadows = true) => {
  const canvas = document.createElement('canvas'); document.body.style.margin = 0; document.body.append(canvas); canvas.style.width = width + 'px';
  window.stage = await createStage({ data, width, height, canvas, shadows });
};
// clip: { id, built: [...], offers: [...], from: [x,z] the player's start, cam: [[eye],[look]] at the start and end, style, coins, fov, wait }
window.clip = (c) => {
  const s = window.stage; for (const id of Object.keys(s.things)) s.hide(id); s.time = 0; s.events.length = 0; s.toyAt = null; s.toyStill.visible = false;
  s.setStyle(c.style || 'arcade'); s.coins = c.coins ?? 1e6; s.showCards = c.cards !== false; s.cardScale = c.cardScale || 1; (c.built || []).forEach((id) => s.built(id)); if (c.toy) { s.toyStill.visible = true; s.toyStill.position.y = 0; } s.roof.visible = s.front.visible = true; for (const m of s.shown || []) s.scene.remove(m); s.shown = [];
  s.time = -2; for (const id of [c.id, ...(c.offers || [])]) if (id) s.offer(id); s.time = 0; s.hero.visible = !!c.from; s.log = []; s.clip = c; s.done = false;
};
window.step = (frame, fps, draw = true) => {
  const s = window.stage, c = s.clip, t = frame / fps, at = V(...PLACES[c.id].at), wait = c.wait ?? 0.9, dt = 1 / fps;
  if (c.from) { const a = V(c.from[0], 0, c.from[1]), stop = at.clone().add(a.clone().sub(at).setLength(0.1)), u = clamp(t / wait), h = s.hero, dir = at.clone().sub(a);
    h.p.lerpVectors(a, stop, u); h.speed = u < 1 ? a.distanceTo(stop) / wait : 0; h.walk += h.speed * dt * 0.85; const near = clamp(1 - (h.p.distanceTo(at) - 1.4) / 1.6);
    // steps up on the cap, and rides it down
    const since = t - wait; h.yaw = Math.atan2(dir.x, dir.z); h.y = since < 0 ? near * 1.2 : since < 0.6 ? 1.2 - 0.42 * smooth(since / 0.16) : 0;
    if (since > 0.6) { const back = clamp((since - 0.6) / 0.55), away = V(...(c.away ? [c.away[0], 0, c.away[1]] : [a.x, 0, a.z])); const to = stop.clone().lerp(away, c.away ? 1 : 0.75); h.p.lerpVectors(stop, to, smooth(back)); h.y = Math.sin(back * Math.PI) * 2.6 + 0.4 * (1 - back); h.yaw = Math.atan2(s.things[c.id].box.getCenter(V()).x - h.p.x, s.things[c.id].box.getCenter(V()).z - h.p.z); h.speed = 0; } }
  if (t >= wait && !s.done) { s.done = true; s.press(c.id, c.from ? s.hero.p : null); }
  for (const n of c.next || []) if (t > (n[1]) && s.things[n[0]].state === 'hidden') s.offer(n[0]);
  s.update(dt); for (const e of s.events) s.log.push({ ...e, t }); s.events.length = 0;
  if (!draw) return null;
  const u = smooth(t / c.seconds), eye = V(...c.cam[0]).lerp(V(...(c.cam[2] || c.cam[0])), u), look = V(...c.cam[1]).lerp(V(...(c.cam[3] || c.cam[1])), u); s.camera.fov = c.fov || 55; s.camera.updateProjectionMatrix(); s.camera.position.copy(eye); s.camera.lookAt(look);
  s.render(); return s.renderer.domElement.toDataURL('image/jpeg', 0.93);
};
// other clips: `script` is a list of [second, what, id]; `styles` is the three buttons side by side
window.scene = (c) => {
  window.clip({ ...c, id: null }); const s = window.stage; for (const m of s.shown || []) s.scene.remove(m); s.shown = []; s.roof.visible = s.front.visible = !c.open; s.events.length = 0;
  if (c.styles) s.shown = c.styles.map((name, i) => { const b = s.makeButton(name); b.position.set((i - (c.styles.length - 1) / 2) * 8, 0, 30); s.scene.add(b); return b; });
  // every picture that a cap can wear, six to a row
  if (c.caps) { s.shown = Object.keys(s.data.caps).map((kind, i, all) => { const b = s.makeButton('arcade', kind), row = Math.floor(i / 6), wide = Math.min(6, all.length - row * 6); b.position.set((i % 6 - (wide - 1) / 2) * 7.4, 0, 6 + row * 9); b.userData.kind = kind; s.scene.add(b); return b; }); }
  if (c.states) s.shown = c.states.map(([name, price, ink], i) => { const k = s.makeCard(); k.draw(name, price, ink); k.sprite.position.set((i - (c.states.length - 1) / 2) * 7.6, 1, 30); k.sprite.scale.set(7.2, 4.25, 1); s.scene.add(k.sprite); return k.sprite; });
  if (c.stand) { s.hero.visible = true; s.hero.p.set(c.stand[0], 0, c.stand[1]); s.hero.yaw = Math.PI; s.hero.y = 0; s.hero.speed = 0; }
};
window.sceneStep = (frame, fps, draw = true) => {
  const s = window.stage, c = s.clip, t = frame / fps, dt = 1 / fps;
  for (const [at, what, id] of c.script || []) if (at > t - dt && at <= t) { if (what === 'toy') s.toyAt = s.time; else if (what === 'look') s.hero.yaw = id; else { s[what](id); if (what === 'press') s.things[id].from = null; } s.log.push({ name: 'script-' + what, id, t }); }
  if (c.walk) { const i = c.walk.findIndex((w) => w[0] > t), b = c.walk[i < 0 ? c.walk.length - 1 : i], a = c.walk[Math.max(0, (i < 0 ? c.walk.length : i) - 1)], u = i < 0 ? 1 : clamp((t - a[0]) / (b[0] - a[0])), x = mix(a[1], b[1], u), z = mix(a[2], b[2], u), d = Math.hypot(b[1] - a[1], b[2] - a[2]); s.hero.speed = u < 1 && d > 0.1 ? d / (b[0] - a[0]) : 0; s.hero.walk += s.hero.speed * dt * 0.85; if (s.hero.speed) s.hero.yaw = Math.atan2(b[1] - a[1], b[2] - a[2]); s.hero.p.set(x, 0, z); }
  (s.shown || []).forEach((b, i) => { if (!b.userData.set) return; const a = c.caps ? -1 : t - 1 - i * 1.5, press = a < 0 ? 0 : a < 0.16 ? smooth(a / 0.16) : a < 0.6 ? 1 : 1 - smooth((a - 0.6) / 0.25); b.userData.set('lime', press, t, 1); if (b.userData.style === 'coin') { const f = clamp((a - 0.1) / 0.6); b.userData.top.position.y += Math.sin(f * Math.PI) * 4; b.userData.top.rotation.x = f * Math.PI * 6; } if (Math.abs(a - 0.1) < dt / 2 + 1e-6) s.log.push({ name: 'press', t }); });
  s.update(dt); for (const e of s.events) s.log.push({ ...e, t }); s.events.length = 0; if (!draw) return null;
  const keys = c.keys, n = keys.findIndex((k) => k[0] > t), b = keys[n < 0 ? keys.length - 1 : n], a = keys[Math.max(0, (n < 0 ? keys.length : n) - 1)], u = b === a ? 1 : smooth((t - a[0]) / (b[0] - a[0]));
  s.camera.fov = c.fov || 55; s.camera.updateProjectionMatrix(); s.camera.position.copy(V(...a[1]).lerp(V(...b[1]), u)); s.camera.lookAt(V(...a[2]).lerp(V(...b[2]), u)); s.render(); return s.renderer.domElement.toDataURL('image/jpeg', 0.93);
};
window.length = (id) => buildTime(id);

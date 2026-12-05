// An NBA arena basket system, modelled to regulation: padded portable stanchion, 72 x 42 in tempered glass
// backboard with aluminium frame and edge padding, 2 in white border and 24 x 18 in target, shot clock on top,
// 18 in breakaway rim (5/8 in steel, orange) with mounting plate, spring housing and struts, and a 12-loop
// diamond-mesh nylon net. Built for the right-hand end (baseline at local x = 0, court toward -x); the caller
// places and turns it for either end.
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

const FT = 0.3048, IN = 0.0254;
const BOARD = 4 * FT;          // backboard face, from the baseline
const BASKET = 63 * IN;        // basket centre, from the baseline
const RIM_Y = 10 * FT;         // 3.048 m
const BW = 72 * IN, BH = 42 * IN, BOTTOM = RIM_Y - 6 * IN - 0.12; // board bottom sits ~ 9 ft 4 in up

export function nbaBasket() {
  const g = new THREE.Group();
  const M = materials();

  // ---------- stanchion ----------
  // Base unit behind the baseline: a long padded box with a sloped front pad and the name on its side.
  const base = new THREE.Mesh(new RoundedBoxGeometry(2.3, 1.15, 1.6, 4, 0.08), [M.pad, M.pad, M.pad, M.pad, M.padSide, M.padSide]);
  base.position.set(2.05, 0.575, 0); g.add(base);
  const nose = new THREE.Mesh(new RoundedBoxGeometry(0.62, 1.05, 1.56, 4, 0.08), M.pad);
  nose.position.set(0.82, 0.48, 0); nose.rotation.z = -0.32; g.add(nose);
  // Main padded arm, rising from the back of the base and leaning over the baseline.
  beam(g, new THREE.Vector3(2.55, 1.05, 0), new THREE.Vector3(1.25, 3.86, 0), 0.46, 0.5, M.pad, true);
  // Extension boom out to the back of the backboard, padded underneath.
  beam(g, new THREE.Vector3(1.32, 3.82, 0), new THREE.Vector3(-BOARD + 0.24, 3.72, 0), 0.24, 0.3, M.pad, true);
  beam(g, new THREE.Vector3(1.5, 1.15, 0.45), new THREE.Vector3(1.55, 3.3, 0.12), 0.07, 0.07, M.steel);
  beam(g, new THREE.Vector3(1.5, 1.15, -0.45), new THREE.Vector3(1.55, 3.3, -0.12), 0.07, 0.07, M.steel);
  // Backboard support frame behind the glass.
  const fx = -BOARD + 0.09;
  for (const z of [-0.42, 0.42]) beam(g, new THREE.Vector3(fx, BOTTOM + 0.12, z), new THREE.Vector3(fx, BOTTOM + BH - 0.05, z), 0.05, 0.05, M.steel);
  beam(g, new THREE.Vector3(fx, BOTTOM + BH - 0.1, -0.5), new THREE.Vector3(fx, BOTTOM + BH - 0.1, 0.5), 0.05, 0.05, M.steel);
  beam(g, new THREE.Vector3(fx, BOTTOM + 0.25, -0.5), new THREE.Vector3(fx, BOTTOM + 0.25, 0.5), 0.05, 0.05, M.steel);
  beam(g, new THREE.Vector3(fx, BOTTOM + BH - 0.1, 0), new THREE.Vector3(-BOARD + 0.26, 3.72, 0), 0.06, 0.06, M.steel);

  // ---------- backboard ----------
  const gx = -BOARD + 0.008;
  const glass = new THREE.Mesh(new THREE.BoxGeometry(0.0127, BH, BW), M.glass);
  glass.position.set(gx, BOTTOM + BH / 2, 0); glass.renderOrder = 3; g.add(glass);
  // Aluminium frame around the glass edge.
  const fr = 0.022;
  for (const y of [BOTTOM + fr / 2, BOTTOM + BH - fr / 2]) box(g, [0.03, fr, BW + 0.01], [gx + 0.006, y, 0], M.alu);
  for (const z of [-BW / 2 - fr / 2 + 0.01, BW / 2 + fr / 2 - 0.01]) box(g, [0.03, BH, fr], [gx + 0.006, BOTTOM + BH / 2, z], M.alu);
  // Painted 2 in border and the 24 x 18 in target, on the court face of the glass.
  const px = gx - 0.0075, e = 2 * IN;
  box(g, [0.002, e, BW - 0.03], [px, BOTTOM + BH - 0.015 - e / 2, 0], M.paint);
  box(g, [0.002, e, BW - 0.03], [px, BOTTOM + 0.015 + e / 2, 0], M.paint);
  for (const z of [-1, 1]) box(g, [0.002, BH - 0.03, e], [px, BOTTOM + BH / 2, z * (BW / 2 - 0.015 - e / 2)], M.paint);
  const tw = 24 * IN, th = 18 * IN, ty = RIM_Y;      // target bottom sits level with the rim
  box(g, [0.002, e, tw], [px, ty + e / 2, 0], M.paint);
  box(g, [0.002, e, tw], [px, ty + th - e / 2, 0], M.paint);
  for (const z of [-1, 1]) box(g, [0.002, th, e], [px, ty + th / 2, z * (tw / 2 - e / 2)], M.paint);
  // Edge padding: along the bottom and up the lower sides.
  const pb = new THREE.Mesh(new RoundedBoxGeometry(0.075, 0.06, BW + 0.05, 3, 0.02), M.pad);
  pb.position.set(gx, BOTTOM - 0.03, 0); g.add(pb);
  for (const z of [-1, 1]) { const ps = new THREE.Mesh(new RoundedBoxGeometry(0.075, 0.4, 0.05, 3, 0.02), M.pad); ps.position.set(gx, BOTTOM + 0.18, z * (BW / 2 + 0.012)); g.add(ps); }
  // Shot clock unit on top: game clock and shot clock, lit digits.
  const clock = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.32, 0.92), [M.clockBack, M.clockFace, M.alu, M.alu, M.clockSide, M.clockSide]);
  clock.position.set(gx + 0.08, BOTTOM + BH + 0.18, 0); g.add(clock);

  // ---------- rim assembly ----------
  const rx = -BASKET, rTube = 5 / 16 * IN, rR = 9 * IN + rTube;
  const rim = new THREE.Mesh(new THREE.TorusGeometry(rR, rTube, 12, 96), M.orange);
  rim.rotation.x = Math.PI / 2; rim.position.set(rx, RIM_Y, 0); g.add(rim);
  // Mounting plate bolted to the glass, spring housing out to the rim, and two struts under it.
  box(g, [0.016, 0.2, 0.3], [-BOARD - 0.008, RIM_Y - 0.11, 0], M.orange);
  const backOfRim = rx + rR;
  box(g, [Math.abs(backOfRim - (-BOARD)) + 0.02, 0.07, 0.13], [(backOfRim + -BOARD) / 2 - 0.005, RIM_Y - 0.03, 0], M.orange);
  box(g, [0.1, 0.09, 0.16], [-BOARD - 0.06, RIM_Y - 0.055, 0], M.orangeDark);
  for (const z of [-1, 1]) beam(g, new THREE.Vector3(-BOARD - 0.012, RIM_Y - 0.19, z * 0.1), new THREE.Vector3(rx + rR * 0.55, RIM_Y - 0.008, z * rR * 0.83), 0.016, 0.016, M.orange);
  // Net hooks: 12 small loops under the ring.
  for (let j = 0; j < 12; j++) {
    const a = (j + 0.5) / 12 * Math.PI * 2;
    const hook = new THREE.Mesh(new THREE.TorusGeometry(0.012, 0.0025, 6, 12, Math.PI * 1.2), M.orange);
    hook.position.set(rx + Math.cos(a) * (rR - 0.002), RIM_Y - 0.012, Math.sin(a) * (rR - 0.002));
    hook.rotation.set(Math.PI / 2, 0, a); g.add(hook);
  }
  g.add(net(rx, RIM_Y - 0.02, M.net));

  g.traverse((o) => { if (o.isMesh && o.material !== M.glass && o.material !== M.net) { o.castShadow = true; o.receiveShadow = true; } });
  return g;
}

// A 12-loop diamond mesh: each strand splits and joins its neighbour at every level, tapering then flaring a touch.
function net(cx, top, mat) {
  const loops = 12, levels = 7, len = 0.45;
  const radius = (v) => 9 * IN * (1 - 0.42 * v + 0.12 * v * v) - 0.012 * Math.sin(v * Math.PI);
  const P = (k, j) => {
    const v = k / levels, a = (j + (k % 2) * 0.5 + 0.5) / loops * Math.PI * 2, r = radius(v);
    return new THREE.Vector3(cx + Math.cos(a) * r, top - len * Math.pow(v, 0.92), Math.sin(a) * r);
  };
  const geos = [];
  const cord = (a, b) => {
    const d = new THREE.Vector3().subVectors(b, a), h = d.length();
    const c = new THREE.CylinderGeometry(0.0032, 0.0032, h, 5, 1, true);
    c.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize()));
    c.translate((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2);
    geos.push(c);
  };
  for (let k = 0; k < levels; k++) for (let j = 0; j < loops; j++) {
    const a = P(k, j);
    if (k % 2 === 0) { cord(a, P(k + 1, j)); cord(a, P(k + 1, (j - 1 + loops) % loops)); }
    else { cord(a, P(k + 1, j)); cord(a, P(k + 1, (j + 1) % loops)); }
  }
  // Knots: a slightly thicker band at the bottom edge.
  for (let j = 0; j < loops * 2; j++) {
    const a1 = j / (loops * 2) * Math.PI * 2, a2 = (j + 1) / (loops * 2) * Math.PI * 2, r = radius(1);
    cord(new THREE.Vector3(cx + Math.cos(a1) * r, top - len, Math.sin(a1) * r), new THREE.Vector3(cx + Math.cos(a2) * r, top - len, Math.sin(a2) * r));
  }
  const m = new THREE.Mesh(mergeGeometries(geos), mat);
  m.castShadow = true;
  return m;
}

function materials() {
  const tex = (draw, w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; };
  const padSide = tex((g, w, h) => {
    g.fillStyle = '#0d0d0e'; g.fillRect(0, 0, w, h);
    g.fillStyle = '#f3f1ec'; g.font = `900 ${h * 0.34}px "Archivo", "Arial Black", Impact, sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle';
    if ('letterSpacing' in g) g.letterSpacing = `${h * 0.03}px`;
    g.fillText('HOOPR', w / 2, h * 0.52);
  }, 1024, 512);
  const clockFace = tex((g, w, h) => {
    g.fillStyle = '#050505'; g.fillRect(0, 0, w, h);
    g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillStyle = '#ff2a1a'; g.shadowColor = '#ff2a1a'; g.shadowBlur = 18;
    g.font = `700 ${h * 0.62}px "JetBrains Mono", ui-monospace, monospace`; g.fillText('24', w * 0.72, h * 0.52);
    g.fillStyle = '#ffd9a0'; g.shadowColor = '#ffb050';
    g.font = `700 ${h * 0.36}px "JetBrains Mono", ui-monospace, monospace`; g.fillText('12:00', w * 0.3, h * 0.52);
  }, 1024, 356);
  return {
    pad: new THREE.MeshPhysicalMaterial({ color: 0x0e0e0f, roughness: 0.48, clearcoat: 0.35, clearcoatRoughness: 0.35 }),
    padSide: new THREE.MeshPhysicalMaterial({ map: padSide, roughness: 0.5, clearcoat: 0.35, clearcoatRoughness: 0.35 }),
    steel: new THREE.MeshStandardMaterial({ color: 0x232325, roughness: 0.35, metalness: 0.85 }),
    alu: new THREE.MeshStandardMaterial({ color: 0x1a1a1b, roughness: 0.3, metalness: 0.9 }),
    glass: new THREE.MeshPhysicalMaterial({ color: 0xe6f0f2, roughness: 0.02, metalness: 0, transparent: true, opacity: 0.14, clearcoat: 1, clearcoatRoughness: 0, depthWrite: false, envMapIntensity: 1.6 }),
    paint: new THREE.MeshStandardMaterial({ color: 0xf6f5f1, roughness: 0.45 }),
    orange: new THREE.MeshPhysicalMaterial({ color: 0xff4f12, roughness: 0.32, metalness: 0.35, clearcoat: 0.7, clearcoatRoughness: 0.12 }),
    orangeDark: new THREE.MeshPhysicalMaterial({ color: 0xc8380a, roughness: 0.4, metalness: 0.4, clearcoat: 0.5 }),
    net: new THREE.MeshStandardMaterial({ color: 0xf2f0ea, roughness: 0.9 }),
    clockFace: new THREE.MeshStandardMaterial({ map: clockFace, emissive: 0xffffff, emissiveMap: clockFace, emissiveIntensity: 1.4, roughness: 0.4 }),
    clockBack: new THREE.MeshStandardMaterial({ color: 0x0a0a0a, roughness: 0.5 }),
    clockSide: new THREE.MeshStandardMaterial({ color: 0x0a0a0a, roughness: 0.5 }),
  };
}

function box(g, [x, y, z], [px, py, pz], mat) { const m = new THREE.Mesh(new THREE.BoxGeometry(x, y, z), mat); m.position.set(px, py, pz); g.add(m); return m; }
function beam(g, a, b, w, d, mat, rounded) {
  const dir = new THREE.Vector3().subVectors(b, a), len = dir.length();
  const geo = rounded ? new RoundedBoxGeometry(w, len, d, 4, Math.min(w, d) * 0.35) : new THREE.BoxGeometry(w, len, d);
  const m = new THREE.Mesh(geo, mat);
  m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir.normalize());
  m.position.copy(a).add(b).multiplyScalar(0.5);
  g.add(m); return m;
}

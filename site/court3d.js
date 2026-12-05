// Hoopr hero: a realistic official NBA court in three.js. Painted (non-glowing) lines, light only from
// overhead arena spots, black all around, HOOPR standing courtside behind the far sideline.
// Units: metres. x runs along the court (94 ft), z across it (50 ft), y up. The camera sits on the near sideline.
import * as THREE from 'three';
import { FontLoader } from 'three/addons/loaders/FontLoader.js';
import { TextGeometry } from 'three/addons/geometries/TextGeometry.js';

const FT = 0.3048, IN = 0.0254;
const L = 94 * FT, W = 50 * FT;            // 28.65 x 15.24
const APRON = 2.0;                          // wood beyond the boundary lines
const LINE = 2 * IN;                        // NBA line width
const BASKET = 63 * IN;                     // basket centre from baseline (5 ft 3 in)
const BOARD = 4 * FT;                       // backboard face from baseline

export function mountCourt(canvas, { reduce = false, onReady = () => {} } = {}) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x000000);
  scene.fog = new THREE.Fog(0x000000, 34, 70);

  // Reflections: a dark arena roof with rows of light panels, so the lacquer shows the lights above it.
  const pmrem = new THREE.PMREMGenerator(renderer);
  const env = new THREE.Scene();
  env.background = new THREE.Color(0x000000);
  const panel = new THREE.MeshBasicMaterial({ color: 0xffffff });
  panel.color.setScalar(6);
  for (const x of [-9, -3, 3, 9]) for (const z of [-4, 4]) {
    const m = new THREE.Mesh(new THREE.PlaneGeometry(2.6, 1.2), panel);
    m.position.set(x, 14, z); m.rotation.x = Math.PI / 2; env.add(m);
  }
  scene.environment = pmrem.fromScene(env, 0.02).texture;
  scene.environmentIntensity = 0.55;

  // ---------- floor ----------
  const PPM = 150; // canvas pixels per metre
  const TW = L + 2 * APRON, TD = W + 2 * APRON;
  const tex = courtTexture(TW, TD, PPM);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = renderer.capabilities.getMaxAnisotropy();
  const rough = grainTexture(TW, TD);
  const floorMat = new THREE.MeshPhysicalMaterial({
    map: tex, roughnessMap: rough, roughness: 0.42, metalness: 0,
    clearcoat: 1, clearcoatRoughness: 0.06, envMapIntensity: 1,
  });
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(TW, TD), floorMat);
  floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);
  // The arena floor beyond the court falls into black.
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(400, 400), new THREE.MeshStandardMaterial({ color: 0x050505, roughness: 0.9 }));
  ground.rotation.x = -Math.PI / 2; ground.position.y = -0.01; ground.receiveShadow = true; scene.add(ground);

  // ---------- baskets ----------
  for (const s of [-1, 1]) scene.add(basket(s));

  // ---------- light: only from the top ----------
  scene.add(new THREE.HemisphereLight(0xffffff, 0x000000, 0.04));
  const spots = [];
  const rows = [[-10, 0], [-3.4, 0], [3.4, 0], [10, 0], [0, -9]];
  for (const x of [-12, -4, 4, 12]) {
    const s = new THREE.SpotLight(0xfff0dc, 320, 0, 0.42, 0.85, 1.4);
    s.position.set(x, 22, -10.5); s.target.position.set(x, 5, -14.5);
    scene.add(s, s.target); spots.push(s);
  }
  rows.forEach(([x, z], i) => {
    const s = new THREE.SpotLight(0xfff3e2, i === 4 ? 140 : 210, 0, i === 4 ? 0.55 : 0.62, 0.75, 1.4);
    s.position.set(x, 16, z + 1.5);
    s.target.position.set(x * 1.02, 0, i === 4 ? -10 : z);
    if (i < 4) { s.castShadow = true; s.shadow.mapSize.set(1024, 1024); s.shadow.bias = -0.0004; s.shadow.radius = 4; }
    scene.add(s, s.target); spots.push(s);
  });

  // ---------- camera: on the near sideline, broadcast height ----------
  const camera = new THREE.PerspectiveCamera(30, 16 / 9, 0.1, 200);
  const look = new THREE.Vector3(0, 3.0, -4.0);
  const base = new THREE.Vector3(0, 8.4, 36);

  // ---------- HOOPR, courtside ----------
  new FontLoader().load('https://cdn.jsdelivr.net/npm/three@0.160.0/examples/fonts/helvetiker_bold.typeface.json', (font) => {
    const g = new TextGeometry('HOOPR', { font, size: 7.2, height: 1.4, depth: 1.4, curveSegments: 10, bevelEnabled: true, bevelThickness: 0.06, bevelSize: 0.05, bevelSegments: 3 });
    g.computeBoundingBox(); const bb = g.boundingBox;
    g.translate(-(bb.max.x + bb.min.x) / 2, -bb.min.y, 0);
    const m = new THREE.Mesh(g, new THREE.MeshStandardMaterial({ color: 0x4a4744, roughness: 0.6, metalness: 0.05 }));
    m.position.set(0, 0, -W / 2 - APRON - 4.2); m.castShadow = true; m.receiveShadow = true;
    scene.add(m);
    // A low courtside board along the far sideline with the name repeated, lit only by the spots above.
    const board = new THREE.Mesh(new THREE.BoxGeometry(18, 0.9, 0.5), [0, 0, 0, 0, new THREE.MeshStandardMaterial({ map: boardTexture(), roughness: 0.5 }), 0].map((x) => x || new THREE.MeshStandardMaterial({ color: 0x0c0c0c, roughness: 0.6 })));
    board.material[4].map.colorSpace = THREE.SRGBColorSpace;
    board.position.set(0, 0.45, -W / 2 - 1.3); board.castShadow = true; board.receiveShadow = true;
    scene.add(board);
    ready();
  }, undefined, () => ready());

  let shown = false;
  function ready() { if (!shown) { shown = true; resize(); renderer.render(scene, camera); onReady(); } }

  // ---------- loop ----------
  let mx = 0, my = 0;
  addEventListener('pointermove', (e) => { mx = e.clientX / innerWidth - 0.5; my = e.clientY / innerHeight - 0.5; }, { passive: true });
  function resize() {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    if (!w || !h) return;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    // Keep the whole court in frame on narrow screens.
    // Fit the whole court with both baskets (about 36 m) across the frame at any width.
    camera.fov = Math.max(30, 2 * Math.atan(0.6 / camera.aspect) * 180 / Math.PI);
    camera.updateProjectionMatrix();
  }
  addEventListener('resize', resize);
  let visible = true;
  new IntersectionObserver(([e]) => { visible = e.isIntersecting; }).observe(canvas);
  // ?court_t=8 jumps ahead in the intro (used for screenshots).
  const DELAYS = [1.0, 1.0, 1.0, 1.0, 0.5, 0.2, 0.2, 0.5, 1.6]; // letters first in the list, then the court rows
  const t0 = performance.now() - 1000 * (Number(new URLSearchParams(location.search).get('court_t')) || 0);
  (function frame() {
    requestAnimationFrame(frame);
    if (!visible || !shown) return;
    const t = reduce ? 0 : (performance.now() - t0) / 1000;
    const intro = reduce ? 1 : Math.min(1, t / 3.2);
    const ease = 1 - Math.pow(1 - intro, 3);
    // Slow courtside track along the sideline, settling to a centred view, with a little mouse parallax.
    camera.position.set(base.x + (1 - ease) * -9 + Math.sin(t * 0.12) * 1.4 + mx * 1.5, base.y + (1 - ease) * -2.6 - my * 0.8, base.z + (1 - ease) * 3);
    camera.lookAt(look);
    // The arena lights come up row by row from centre court.
    spots.forEach((s, i) => { s.userData.base ??= s.intensity; const k = reduce ? 1 : Math.min(1, Math.max(0, (t - (DELAYS[i] ?? 1.3)) / 0.9)); s.intensity = s.userData.base * k; });
    renderer.render(scene, camera);
  })();
  return { renderer, scene, camera };
}

// ---------- the court surface: maple boards, NBA markings, painted keys ----------
function courtTexture(TW, TD, PPM) {
  const c = document.createElement('canvas');
  c.width = Math.round(TW * PPM); c.height = Math.round(TD * PPM);
  const g = c.getContext('2d');
  const rnd = mulberry(7);
  // Maple boards run the length of the court, 2.25 in wide, random lengths and tones.
  const bw = 2.25 * IN * PPM;
  for (let y = 0; y < c.height; y += bw) {
    let x = -rnd() * 300;
    while (x < c.width) {
      const len = (1.2 + rnd() * 2.2) * PPM;
      const l = 58 + rnd() * 10, s = 48 + rnd() * 12, h = 30 + rnd() * 6;
      g.fillStyle = `hsl(${h} ${s}% ${l}%)`;
      g.fillRect(x, y, len, bw);
      // grain
      g.globalAlpha = 0.08;
      for (let k = 0; k < 4; k++) { g.fillStyle = rnd() > 0.5 ? '#5a3a1c' : '#fff3dc'; g.fillRect(x, y + rnd() * bw, len, 1 + rnd()); }
      g.globalAlpha = 1;
      g.fillStyle = 'rgba(60,35,15,.35)'; g.fillRect(x, y, 1.2, bw);  // board end
      x += len;
    }
    g.fillStyle = 'rgba(60,35,15,.25)'; g.fillRect(0, y, c.width, 1);  // board seam
  }
  // Apron: darker stain outside the boundary lines.
  const ox = APRON * PPM, oz = APRON * PPM, cl = L * PPM, cw = W * PPM;
  g.fillStyle = 'rgba(40,18,6,.62)';
  g.fillRect(0, 0, c.width, oz); g.fillRect(0, oz + cw, c.width, oz);
  g.fillRect(0, oz, ox, cw); g.fillRect(ox + cl, oz, ox, cw);

  const X = (m) => ox + m * PPM, Z = (m) => oz + m * PPM;   // court coords: 0..L, 0..W
  const lw = LINE * PPM;
  g.lineWidth = lw; g.strokeStyle = '#f4f1ea'; g.fillStyle = '#f4f1ea';
  // Painted lanes (classic deep red), then the lines over them.
  const laneW = 16 * FT, laneL = 19 * FT;
  g.fillStyle = 'rgba(104,24,20,.9)';
  g.fillRect(X(0), Z(W / 2 - laneW / 2), laneL * PPM, laneW * PPM);
  g.fillRect(X(L - laneL), Z(W / 2 - laneW / 2), laneL * PPM, laneW * PPM);
  // Centre circle painted too.
  g.beginPath(); g.arc(X(L / 2), Z(W / 2), 6 * FT * PPM, 0, Math.PI * 2); g.fill();
  g.fillStyle = '#f4f1ea';

  const line = (x1, z1, x2, z2) => { g.beginPath(); g.moveTo(X(x1), Z(z1)); g.lineTo(X(x2), Z(z2)); g.stroke(); };
  const arc = (x, z, r, a1, a2, dash) => { g.setLineDash(dash || []); g.beginPath(); g.arc(X(x), Z(z), r * PPM, a1, a2); g.stroke(); g.setLineDash([]); };
  g.strokeRect(X(0) + lw / 2, Z(0) + lw / 2, cl - lw, cw - lw);           // boundary
  line(L / 2, 0, L / 2, W);                                               // half-court line
  arc(L / 2, W / 2, 6 * FT, 0, Math.PI * 2);                              // centre circle
  for (const end of [0, 1]) {
    const bx = end ? L - BASKET : BASKET, dir = end ? -1 : 1, base = end ? L : 0;
    // lane
    line(base, W / 2 - laneW / 2, base + dir * laneL, W / 2 - laneW / 2);
    line(base, W / 2 + laneW / 2, base + dir * laneL, W / 2 + laneW / 2);
    line(base + dir * laneL, W / 2 - laneW / 2, base + dir * laneL, W / 2 + laneW / 2);
    // free-throw circle: solid outside the lane, dashed inside
    const fx = base + dir * laneL;
    arc(fx, W / 2, 6 * FT, end ? Math.PI / 2 : -Math.PI / 2, end ? Math.PI * 1.5 : Math.PI / 2);
    arc(fx, W / 2, 6 * FT, end ? -Math.PI / 2 : Math.PI / 2, end ? Math.PI / 2 : Math.PI * 1.5, [lw * 4, lw * 3.2]);
    // three-point line: 22 ft in the corners, 23 ft 9 in arc
    const r3 = 23.75 * FT, c3 = 22 * FT, dx = Math.sqrt(r3 * r3 - c3 * c3);
    line(base, W / 2 - c3, bx + dir * dx, W / 2 - c3);
    line(base, W / 2 + c3, bx + dir * dx, W / 2 + c3);
    const a = Math.atan2(c3, dx);
    if (end) arc(bx, W / 2, r3, Math.PI - a + 0.0, Math.PI + a); else arc(bx, W / 2, r3, -a, a);
    // restricted area: 4 ft arc
    const ra = 4 * FT;
    if (end) arc(bx, W / 2, ra, Math.PI / 2, Math.PI * 1.5); else arc(bx, W / 2, ra, -Math.PI / 2, Math.PI / 2);
    line(base + dir * BOARD, W / 2 - ra, bx, W / 2 - ra); line(base + dir * BOARD, W / 2 + ra, bx, W / 2 + ra);
    // lane space marks and the block
    for (const d of [7, 8, 11, 14]) for (const side of [-1, 1]) {
      const z = W / 2 + side * laneW / 2, x = base + dir * d * FT;
      const out = side * 0.5 * FT;
      if (d === 8) { g.fillRect(Math.min(X(x), X(x + dir * FT)), Math.min(Z(z), Z(z + out)), FT * PPM, 0.5 * FT * PPM); }
      else line(x, z, x, z + out);
    }
    // 28 ft hash marks on both sidelines, 3 ft long into the court
    for (const z of [0, W]) line(base + dir * 28 * FT, z, base + dir * 28 * FT, z + (z ? -3 : 3) * FT);
  }
  // Sideline wording on the apron, courtside: HOOPR on both baselines' aprons and the near sideline.
  g.save();
  g.fillStyle = 'rgba(244,241,234,.92)';
  g.font = `900 ${1.2 * PPM}px "Archivo", "Arial Black", Impact, sans-serif`;
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText('H O O P R', X(L / 2), oz + cw + APRON * PPM * 0.5);
  g.translate(ox * 0.5, oz + cw / 2); g.rotate(-Math.PI / 2); g.fillText('HOOPR', 0, 0); g.restore();
  g.save(); g.fillStyle = 'rgba(244,241,234,.92)'; g.font = `900 ${1.2 * PPM}px "Archivo", "Arial Black", Impact, sans-serif`;
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.translate(ox + cl + ox * 0.5, oz + cw / 2); g.rotate(Math.PI / 2); g.fillText('HOOPR', 0, 0); g.restore();
  // Centre-court mark.
  g.save(); g.fillStyle = '#f4f1ea'; g.font = `900 ${0.62 * PPM}px "Archivo", "Arial Black", Impact, sans-serif`;
  g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('HOOPR', X(L / 2), Z(W / 2)); g.restore();
  // Lacquer variation: very faint large-scale tone so the floor is not flat.
  const grad = g.createRadialGradient(c.width / 2, c.height / 2, 0, c.width / 2, c.height / 2, c.width * 0.6);
  grad.addColorStop(0, 'rgba(255,240,215,.05)'); grad.addColorStop(1, 'rgba(0,0,0,.12)');
  g.fillStyle = grad; g.fillRect(0, 0, c.width, c.height);
  const t = new THREE.CanvasTexture(c);
  return t;
}

function grainTexture() {
  const c = document.createElement('canvas'); c.width = 1024; c.height = 512;
  const g = c.getContext('2d'); const rnd = mulberry(3);
  g.fillStyle = '#7a7a7a'; g.fillRect(0, 0, c.width, c.height);
  for (let i = 0; i < 2600; i++) { const v = 100 + rnd() * 60; g.fillStyle = `rgb(${v},${v},${v})`; g.globalAlpha = 0.25; g.fillRect(rnd() * c.width, rnd() * c.height, 40 + rnd() * 160, 1 + rnd() * 2); }
  const t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(6, 4); return t;
}

function boardTexture() {
  const c = document.createElement('canvas'); c.width = 4096; c.height = 205;
  const g = c.getContext('2d');
  g.fillStyle = '#0b0b0b'; g.fillRect(0, 0, c.width, c.height);
  g.fillStyle = '#f2a65a'; g.fillRect(0, c.height - 10, c.width, 10);
  g.fillStyle = '#efe9df'; g.font = '900 120px "Archivo", "Arial Black", Impact, sans-serif'; g.textBaseline = 'middle'; g.textAlign = 'center';
  for (let i = 0; i < 5; i++) g.fillText('HOOPR', (i + 0.5) * c.width / 5, c.height / 2);
  return new THREE.CanvasTexture(c);
}

function basket(side) {
  const grp = new THREE.Group();
  const s = side; // -1 left, +1 right
  const xBoard = s * (L / 2 - BOARD);
  const pad = new THREE.MeshStandardMaterial({ color: 0x141414, roughness: 0.7 });
  const steel = new THREE.MeshStandardMaterial({ color: 0x2a2a2a, roughness: 0.35, metalness: 0.8 });
  // Base unit behind the baseline, padded.
  const baseBox = new THREE.Mesh(new THREE.BoxGeometry(2.1, 1.0, 1.4), pad);
  baseBox.position.set(s * (L / 2 + 2.3), 0.5, 0); grp.add(baseBox);
  // Upright and the boom out to the board.
  const up = new THREE.Mesh(new THREE.BoxGeometry(0.28, 3.1, 0.28), pad);
  up.position.set(s * (L / 2 + 1.75), 2.55, 0); grp.add(up);
  const boomLen = Math.abs((L / 2 + 1.75) - (L / 2 - BOARD)) + 0.1;
  const boom = new THREE.Mesh(new THREE.BoxGeometry(boomLen, 0.18, 0.18), steel);
  boom.position.set(s * (L / 2 + 1.75 - boomLen / 2 + 0.05), 3.55, 0); grp.add(boom);
  const brace = new THREE.Mesh(new THREE.BoxGeometry(boomLen * 0.9, 0.08, 0.08), steel);
  brace.position.set(s * (L / 2 + 1.75 - boomLen * 0.45), 2.85, 0); brace.rotation.z = s * 0.28; grp.add(brace);
  // Glass backboard 6 ft x 3.5 ft, white border and target square.
  const glass = new THREE.Mesh(new THREE.BoxGeometry(0.03, 3.5 * FT, 6 * FT), new THREE.MeshPhysicalMaterial({ color: 0xffffff, transmission: 0.92, roughness: 0.04, thickness: 0.03, transparent: true, opacity: 0.35 }));
  const boardBottom = 2.9;
  glass.position.set(xBoard, boardBottom + 3.5 * FT / 2, 0); grp.add(glass);
  const white = new THREE.MeshStandardMaterial({ color: 0xf2f0ea, roughness: 0.5 });
  const edge = (h, w, y, z) => { const m = new THREE.Mesh(new THREE.BoxGeometry(0.035, h, w), white); m.position.set(xBoard - s * 0.002, y, z); grp.add(m); };
  const bh = 3.5 * FT, bwid = 6 * FT, e = 2 * IN;
  edge(e, bwid, boardBottom + e / 2, 0); edge(e, bwid, boardBottom + bh - e / 2, 0);
  edge(bh, e, boardBottom + bh / 2, -bwid / 2 + e / 2); edge(bh, e, boardBottom + bh / 2, bwid / 2 - e / 2);
  const ty = 3.048 + 6 * IN, tw = 24 * IN, th = 18 * IN;
  edge(e, tw, ty, 0); edge(e, tw, ty + th, 0); edge(th, e, ty + th / 2, -tw / 2); edge(th, e, ty + th / 2, tw / 2);
  // Rim (18 in), bracket and net.
  const rimX = s * (L / 2 - BASKET);
  const rim = new THREE.Mesh(new THREE.TorusGeometry(9 * IN, 0.012, 10, 48), new THREE.MeshStandardMaterial({ color: 0xe8561c, roughness: 0.35, metalness: 0.4 }));
  rim.rotation.x = Math.PI / 2; rim.position.set(rimX, 3.048, 0); rim.castShadow = true; grp.add(rim);
  const br = new THREE.Mesh(new THREE.BoxGeometry(Math.abs(rimX - xBoard) - 9 * IN, 0.04, 0.12), rim.material);
  br.position.set((rimX + xBoard) / 2 + s * 4.5 * IN, 3.03, 0); grp.add(br);
  const pts = []; for (let i = 0; i <= 8; i++) { const v = i / 8; pts.push(new THREE.Vector2(9 * IN * (1 - 0.38 * v) - 0.004 * Math.sin(v * Math.PI), -0.45 * v)); }
  const net = new THREE.Mesh(new THREE.LatheGeometry(pts, 14), new THREE.MeshBasicMaterial({ color: 0xdedbd4, wireframe: true, transparent: true, opacity: 0.75 }));
  net.position.set(rimX, 3.04, 0); grp.add(net);
  grp.traverse((o) => { if (o.isMesh && o !== net) { o.castShadow = true; o.receiveShadow = true; } });
  return grp;
}

function mulberry(a) { return () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

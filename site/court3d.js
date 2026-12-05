// Hoopr hero: a realistic official NBA court in three.js, built from photographed material (CC0 wood scans from
// Poly Haven), painted lines on top, a lacquer that reflects the scene, light only from an overhead broadcast rig,
// a black surround, and white HOOPR letters standing courtside behind the far sideline.
// Units: metres. x runs along the court (94 ft), z across it (50 ft), y up. The camera sits on the near sideline.
import * as THREE from 'three';
import { FontLoader } from 'three/addons/loaders/FontLoader.js';
import { TextGeometry } from 'three/addons/geometries/TextGeometry.js';

const FT = 0.3048, IN = 0.0254;
const L = 94 * FT, W = 50 * FT;            // 28.65 x 15.24
const APRON = 2.4;                          // stained wood beyond the boundary lines
const LINE = 2 * IN;                        // NBA line width
const BASKET = 63 * IN;                     // basket centre from baseline
const BOARD = 4 * FT;                       // backboard face from baseline
const TEX = 'media/tex/laminate_floor_03_';

export function mountCourt(canvas, { reduce = false, onReady = () => {} } = {}) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.AgXToneMapping;
  renderer.toneMappingExposure = 1.15;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x000000);

  // Environment for the lacquer: a black arena roof with the light grid in it.
  const pmrem = new THREE.PMREMGenerator(renderer);
  const env = new THREE.Scene();
  const panel = new THREE.MeshBasicMaterial({ color: new THREE.Color(8, 7.6, 7) });
  for (let x = -12; x <= 12; x += 4) for (const z of [-6, 0, 6]) {
    const m = new THREE.Mesh(new THREE.PlaneGeometry(1.6, 0.9), panel);
    m.position.set(x, 16, z); m.rotation.x = Math.PI / 2; env.add(m);
  }
  scene.environment = pmrem.fromScene(env, 0.035).texture;
  scene.environmentIntensity = 1.1;
  scene.fog = new THREE.Fog(0x000000, 42, 75);

  const loader = new THREE.TextureLoader();
  const aniso = renderer.capabilities.getMaxAnisotropy();
  const wood = (name, srgb) => {
    const t = loader.load(TEX + name + '.jpg');
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    // The scan's planks run vertically; turn them to run the length of the court, at court strip scale.
    t.center.set(0.5, 0.5); t.rotation = Math.PI / 2;
    t.repeat.set((L + 2 * APRON) / 1.5, (W + 2 * APRON) / 1.5);
    t.anisotropy = aniso;
    if (srgb) t.colorSpace = THREE.SRGBColorSpace;
    return t;
  };

  // ---------- floor: wood scan + lacquer ----------
  const TW = L + 2 * APRON, TD = W + 2 * APRON;
  const floorMat = new THREE.MeshPhysicalMaterial({
    map: wood('diff', true), normalMap: wood('nor_gl'), roughnessMap: wood('rough'),
    color: new THREE.Color(1.25, 1.12, 0.95), // lift the scan toward a pale arena maple
    normalScale: new THREE.Vector2(0.5, 0.5), roughness: 0.5,
    clearcoat: 1, clearcoatRoughness: 0.04, transparent: true, opacity: 0.9,
  });
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(TW, TD), floorMat);
  floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; floor.renderOrder = 1; scene.add(floor);

  // Paint on top: lines, keys, apron stain and the courtside wording, as one decal.
  const paint = courtPaint(TW, TD, 160);
  paint.colorSpace = THREE.SRGBColorSpace; paint.anisotropy = aniso;
  const paintMat = new THREE.MeshPhysicalMaterial({ map: paint, transparent: true, roughness: 0.4, clearcoat: 0.8, clearcoatRoughness: 0.15, polygonOffset: true, polygonOffsetFactor: -2 });
  const decal = new THREE.Mesh(new THREE.PlaneGeometry(TW, TD), paintMat);
  decal.rotation.x = -Math.PI / 2; decal.position.y = 0.002; decal.receiveShadow = true; decal.renderOrder = 2; scene.add(decal);

  // Reflections in the lacquer: mirrored copies under a slightly see-through floor (how real polished maple reads).
  const under = new THREE.Group(); under.scale.y = -1; scene.add(under);
  // Black mask around the floor, so reflections only show inside the wood.
  const mask = new THREE.Shape([new THREE.Vector2(-200, -200), new THREE.Vector2(200, -200), new THREE.Vector2(200, 200), new THREE.Vector2(-200, 200)]);
  mask.holes.push(new THREE.Path([new THREE.Vector2(-TW / 2, -TD / 2), new THREE.Vector2(-TW / 2, TD / 2), new THREE.Vector2(TW / 2, TD / 2), new THREE.Vector2(TW / 2, -TD / 2)]));
  const ring = new THREE.Mesh(new THREE.ShapeGeometry(mask), new THREE.MeshBasicMaterial({ color: 0x000000 }));
  ring.rotation.x = -Math.PI / 2; ring.position.y = -0.002; scene.add(ring);
  const reflect = (o) => { const c = o.clone(true); c.traverse((m) => { if (m.isMesh) { m.castShadow = false; m.receiveShadow = false; } }); under.add(c); };
  for (const s of [-1, 1]) { const b = basket(s); scene.add(b); reflect(b); }

  // ---------- light: an overhead broadcast rig only ----------
  scene.add(new THREE.HemisphereLight(0xffffff, 0x000000, 0.02));
  const spots = [];
  const spot = (x, z, tx, tz, I, ang, shadow) => {
    const s = new THREE.SpotLight(0xfff4e8, I, 0, ang, 0.9, 1.3);
    s.position.set(x, 18, z); s.target.position.set(tx, 0, tz);
    if (shadow) { s.castShadow = true; s.shadow.mapSize.set(1024, 1024); s.shadow.bias = -0.0003; s.shadow.radius = 6; }
    scene.add(s, s.target); spots.push(s);
  };
  for (const x of [-10.5, -3.5, 3.5, 10.5]) for (const z of [-3.5, 3.5]) spot(x, z + 2, x, z, 160, 0.55, z < 0);
  for (const x of [-12, -4, 4, 12]) spot(x, -9, x, -15, 260, 0.45, false);   // over the letters

  const camera = new THREE.PerspectiveCamera(30, 16 / 9, 0.1, 220);
  const look = new THREE.Vector3(0, 2.6, -4.0);
  const base = new THREE.Vector3(0, 8.4, 36);

  // ---------- HOOPR courtside, white ----------
  new FontLoader().load('https://cdn.jsdelivr.net/npm/three@0.160.0/examples/fonts/helvetiker_bold.typeface.json', (font) => {
    const opts = { font, size: 7.2, height: 1.2, depth: 1.2, curveSegments: 12, bevelEnabled: true, bevelThickness: 0.05, bevelSize: 0.04, bevelSegments: 4 };
    const g = new TextGeometry('HOOPR', opts);
    g.computeBoundingBox(); const bb = g.boundingBox;
    g.translate(-(bb.max.x + bb.min.x) / 2, -bb.min.y, 0);
    const m = new THREE.Mesh(g, new THREE.MeshStandardMaterial({ color: 0xf3f1ec, roughness: 0.5, metalness: 0 }));
    m.position.set(0, 0, -W / 2 - APRON - 4.2); m.castShadow = true; m.receiveShadow = true;
    scene.add(m); reflect(m);
    // Courtside scorer's table along the far sideline.
    const side = new THREE.MeshStandardMaterial({ color: 0x0b0b0b, roughness: 0.55 });
    const face = new THREE.MeshStandardMaterial({ map: boardTexture(), roughness: 0.4 });
    face.map.colorSpace = THREE.SRGBColorSpace;
    const table = new THREE.Mesh(new THREE.BoxGeometry(16, 0.95, 0.75), [side, side, side, side, face, side]);
    table.position.set(0, 0.475, -W / 2 - 1.2); table.castShadow = true; table.receiveShadow = true;
    scene.add(table); reflect(table);
    ready();
  }, undefined, () => ready());

  let shown = false;
  function ready() { if (!shown) { shown = true; resize(); renderer.render(scene, camera); onReady(); } }

  let mx = 0, my = 0;
  addEventListener('pointermove', (e) => { mx = e.clientX / innerWidth - 0.5; my = e.clientY / innerHeight - 0.5; }, { passive: true });
  function resize() {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    if (!w || !h) return;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    // Fit the whole court with both baskets across the frame at any width.
    camera.fov = Math.max(30, 2 * Math.atan(0.6 / camera.aspect) * 180 / Math.PI);
    camera.updateProjectionMatrix();
  }
  addEventListener('resize', resize);
  let visible = true;
  new IntersectionObserver(([e]) => { visible = e.isIntersecting; }).observe(canvas);
  for (const s of spots) s.userData.base = s.intensity;
  // ?court_t=8 jumps ahead in the intro (used for screenshots).
  const t0 = performance.now() - 1000 * (Number(new URLSearchParams(location.search).get('court_t')) || 0);
  (function frame() {
    requestAnimationFrame(frame);
    if (!visible || !shown) return;
    const t = reduce ? 99 : (performance.now() - t0) / 1000;
    const ease = 1 - Math.pow(1 - Math.min(1, t / 3.6), 3);
    camera.position.set(base.x + (1 - ease) * -8 + Math.sin(t * 0.1) * 1.2 + mx * 1.4, base.y + (1 - ease) * -2 - my * 0.7, base.z + (1 - ease) * 2.5);
    camera.lookAt(look);
    const up = Math.min(1, t / 1.2);   // the house lights come up once, quickly
    for (const s of spots) s.intensity = s.userData.base * up;
    renderer.render(scene, camera);
  })();
  return { renderer, scene, camera, base, look };
}

// ---------- paint: NBA markings, keys, apron stain, courtside wording (transparent elsewhere) ----------
function courtPaint(TW, TD, PPM) {
  const c = document.createElement('canvas');
  c.width = Math.round(TW * PPM); c.height = Math.round(TD * PPM);
  const g = c.getContext('2d');
  const ox = APRON * PPM, oz = APRON * PPM, cl = L * PPM, cw = W * PPM;
  // Apron: a darker stain outside the boundary.
  g.fillStyle = 'rgba(52,26,10,.55)';
  g.fillRect(0, 0, c.width, oz); g.fillRect(0, oz + cw, c.width, oz);
  g.fillRect(0, oz, ox, cw); g.fillRect(ox + cl, oz, ox, cw);

  const X = (m) => ox + m * PPM, Z = (m) => oz + m * PPM;
  const lw = LINE * PPM;
  const laneW = 16 * FT, laneL = 19 * FT;
  // Painted lanes and centre circle, in a deep team colour, translucent so the grain shows through.
  g.fillStyle = 'rgba(96,20,18,.86)';
  g.fillRect(X(0), Z(W / 2 - laneW / 2), laneL * PPM, laneW * PPM);
  g.fillRect(X(L - laneL), Z(W / 2 - laneW / 2), laneL * PPM, laneW * PPM);
  g.beginPath(); g.arc(X(L / 2), Z(W / 2), 6 * FT * PPM, 0, Math.PI * 2); g.fill();

  g.lineWidth = lw; g.strokeStyle = '#f5f3ee'; g.fillStyle = '#f5f3ee';
  const line = (x1, z1, x2, z2) => { g.beginPath(); g.moveTo(X(x1), Z(z1)); g.lineTo(X(x2), Z(z2)); g.stroke(); };
  const arc = (x, z, r, a1, a2, dash) => { g.setLineDash(dash || []); g.beginPath(); g.arc(X(x), Z(z), r * PPM, a1, a2); g.stroke(); g.setLineDash([]); };
  g.strokeRect(X(0) + lw / 2, Z(0) + lw / 2, cl - lw, cw - lw);
  line(L / 2, 0, L / 2, W);
  arc(L / 2, W / 2, 6 * FT, 0, Math.PI * 2);
  for (const end of [0, 1]) {
    const bx = end ? L - BASKET : BASKET, dir = end ? -1 : 1, base = end ? L : 0;
    line(base, W / 2 - laneW / 2, base + dir * laneL, W / 2 - laneW / 2);
    line(base, W / 2 + laneW / 2, base + dir * laneL, W / 2 + laneW / 2);
    line(base + dir * laneL, W / 2 - laneW / 2, base + dir * laneL, W / 2 + laneW / 2);
    const fx = base + dir * laneL;
    arc(fx, W / 2, 6 * FT, end ? Math.PI / 2 : -Math.PI / 2, end ? Math.PI * 1.5 : Math.PI / 2);
    arc(fx, W / 2, 6 * FT, end ? -Math.PI / 2 : Math.PI / 2, end ? Math.PI / 2 : Math.PI * 1.5, [lw * 4, lw * 3.2]);
    const r3 = 23.75 * FT, c3 = 22 * FT, dx = Math.sqrt(r3 * r3 - c3 * c3);
    line(base, W / 2 - c3, bx + dir * dx, W / 2 - c3);
    line(base, W / 2 + c3, bx + dir * dx, W / 2 + c3);
    const a = Math.atan2(c3, dx);
    if (end) arc(bx, W / 2, r3, Math.PI - a, Math.PI + a); else arc(bx, W / 2, r3, -a, a);
    const ra = 4 * FT;
    if (end) arc(bx, W / 2, ra, Math.PI / 2, Math.PI * 1.5); else arc(bx, W / 2, ra, -Math.PI / 2, Math.PI / 2);
    line(base + dir * BOARD, W / 2 - ra, bx, W / 2 - ra); line(base + dir * BOARD, W / 2 + ra, bx, W / 2 + ra);
    for (const d of [7, 8, 11, 14]) for (const side of [-1, 1]) {
      const z = W / 2 + side * laneW / 2, x = base + dir * d * FT, out = side * 0.5 * FT;
      if (d === 8) g.fillRect(Math.min(X(x), X(x + dir * FT)), Math.min(Z(z), Z(z + out)), FT * PPM, 0.5 * FT * PPM);
      else line(x, z, x, z + out);
    }
    for (const z of [0, W]) line(base + dir * 28 * FT, z, base + dir * 28 * FT, z + (z ? -3 : 3) * FT);
  }
  // Courtside wording, painted on the apron like a real arena floor.
  const word = (txt, x, y, rot, size, track) => {
    g.save(); g.translate(x, y); g.rotate(rot);
    g.fillStyle = 'rgba(245,243,238,.94)'; g.font = `900 ${size * PPM}px "Archivo", "Arial Black", Impact, sans-serif`;
    g.textAlign = 'center'; g.textBaseline = 'middle';
    if ('letterSpacing' in g) g.letterSpacing = `${track * PPM}px`;
    g.fillText(txt, 0, 0); g.restore();
  };
  word('HOOPR', X(L / 2), oz + cw + oz * 0.52, 0, 1.25, 0.25);
  word('HOOPR', ox * 0.5, oz + cw / 2, -Math.PI / 2, 1.1, 0.12);
  word('HOOPR', ox + cl + ox * 0.5, oz + cw / 2, Math.PI / 2, 1.1, 0.12);
  word('HOOPR', X(L / 2), Z(W / 2), 0, 0.55, 0.05);
  return new THREE.CanvasTexture(c);
}

function boardTexture() {
  const c = document.createElement('canvas'); c.width = 4096; c.height = 243;
  const g = c.getContext('2d');
  g.fillStyle = '#080808'; g.fillRect(0, 0, c.width, c.height);
  g.fillStyle = '#f3f1ec'; g.font = '900 130px "Archivo", "Arial Black", Impact, sans-serif'; g.textBaseline = 'middle'; g.textAlign = 'center';
  if ('letterSpacing' in g) g.letterSpacing = '8px';
  for (let i = 0; i < 4; i++) g.fillText('HOOPR', (i + 0.5) * c.width / 4, c.height / 2);
  return new THREE.CanvasTexture(c);
}

function basket(side) {
  const grp = new THREE.Group();
  const s = side;
  const xBoard = s * (L / 2 - BOARD);
  const pad = new THREE.MeshStandardMaterial({ color: 0x101010, roughness: 0.75 });
  const steel = new THREE.MeshStandardMaterial({ color: 0x1d1d1d, roughness: 0.35, metalness: 0.7 });
  const baseBox = new THREE.Mesh(new THREE.BoxGeometry(2.2, 1.05, 1.5), pad);
  baseBox.position.set(s * (L / 2 + 2.4), 0.525, 0); grp.add(baseBox);
  const front = new THREE.Mesh(new THREE.BoxGeometry(0.5, 1.05, 1.5), pad);
  front.position.set(s * (L / 2 + 1.1), 0.525, 0); grp.add(front);
  const up = new THREE.Mesh(new THREE.BoxGeometry(0.32, 3.2, 0.32), pad);
  up.position.set(s * (L / 2 + 1.9), 2.6, 0); up.rotation.z = s * 0.08; grp.add(up);
  const boomLen = Math.abs((L / 2 + 1.9) - (L / 2 - BOARD)) + 0.1;
  const boom = new THREE.Mesh(new THREE.BoxGeometry(boomLen, 0.2, 0.2), steel);
  boom.position.set(s * (L / 2 + 1.9 - boomLen / 2 + 0.05), 3.6, 0); grp.add(boom);
  const bh = 3.5 * FT, bw = 6 * FT, e = 2 * IN, bottom = 2.9;
  const glass = new THREE.Mesh(new THREE.BoxGeometry(0.03, bh, bw), new THREE.MeshPhysicalMaterial({ color: 0xdfe8ea, roughness: 0.03, metalness: 0, transparent: true, opacity: 0.18, clearcoat: 1 }));
  glass.position.set(xBoard, bottom + bh / 2, 0); grp.add(glass);
  const pad2 = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.1, bw + 0.04), pad);   // padding along the board's bottom edge
  pad2.position.set(xBoard, bottom - 0.04, 0); grp.add(pad2);
  const white = new THREE.MeshStandardMaterial({ color: 0xf2f0ea, roughness: 0.5 });
  const edge = (h, w, y, z) => { const m = new THREE.Mesh(new THREE.BoxGeometry(0.035, h, w), white); m.position.set(xBoard - s * 0.002, y, z); grp.add(m); };
  edge(e, bw, bottom + e / 2, 0); edge(e, bw, bottom + bh - e / 2, 0);
  edge(bh, e, bottom + bh / 2, -bw / 2 + e / 2); edge(bh, e, bottom + bh / 2, bw / 2 - e / 2);
  const ty = 3.048 + 6 * IN, tw = 24 * IN, th = 18 * IN;
  edge(e, tw, ty, 0); edge(e, tw, ty + th, 0); edge(th, e, ty + th / 2, -tw / 2); edge(th, e, ty + th / 2, tw / 2);
  const rimX = s * (L / 2 - BASKET);
  const orange = new THREE.MeshStandardMaterial({ color: 0xd9481a, roughness: 0.35, metalness: 0.5 });
  const rim = new THREE.Mesh(new THREE.TorusGeometry(9 * IN, 0.011, 10, 56), orange);
  rim.rotation.x = Math.PI / 2; rim.position.set(rimX, 3.048, 0); grp.add(rim);
  const br = new THREE.Mesh(new THREE.BoxGeometry(Math.abs(rimX - xBoard) - 9 * IN, 0.05, 0.14), orange);
  br.position.set((rimX + xBoard) / 2 + s * 4.5 * IN, 3.03, 0); grp.add(br);
  const pts = []; for (let i = 0; i <= 10; i++) { const v = i / 10; pts.push(new THREE.Vector2(9 * IN * (1 - 0.4 * v) - 0.01 * Math.sin(v * Math.PI), -0.43 * v)); }
  const net = new THREE.Mesh(new THREE.LatheGeometry(pts, 12), new THREE.MeshBasicMaterial({ color: 0xe9e6df, wireframe: true, transparent: true, opacity: 0.85 }));
  net.position.set(rimX, 3.04, 0); grp.add(net);
  grp.traverse((o) => { if (o.isMesh && o !== net && o !== glass) { o.castShadow = true; o.receiveShadow = true; } });
  return grp;
}

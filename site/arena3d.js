// Hoopr hero: a real arena photograph lifted into 3D.
// The photo is cleaned (players, logos and branding removed) and graded so the court is the only light, then draped
// over a mesh whose depth comes from Depth Anything V2 Small. The camera moves a little inside the photo, so the
// stands, the stanchions and the floor slide against each other. HOOPR stands on the far apron as five separate
// white sculptures, each set down by hand: a little turned, the odd one leaning.
import * as THREE from 'three';
import { TTFLoader } from 'three/addons/loaders/TTFLoader.js';
import { Font } from 'three/addons/loaders/FontLoader.js';
import { TextGeometry } from 'three/addons/geometries/TextGeometry.js';

const q = new URLSearchParams(location.search);
const num = (k, d) => (q.has(k) ? +q.get(k) : d);

// One entry per photo. uv: 0..1 across the 2048x1152 graded photo, v down.
const SCENES = {
  // "High above courtside", TD Garden, Eric Kilby, CC BY-SA 2.0. Straight side view, a hoop at each end.
  garden: {
    photo: 'media/court/garden', depth: 'media/court/garden-depth.png', hfov: 56,
    floor: [[0.35, 0.62], [0.65, 0.62], [0.5, 0.8]],
    line: [[0.3, 0.425], [0.7, 0.425]],     // far apron, just behind the far sideline
    width: 0.5,                              // word width as a share of the frame
  },
  // Three NBA arenas from the user's screenshots (State Farm Arena, Frost Bank Center, Intuit Dome).
  // Not openly licensed: local previews only until the photos are cleared. `-clean` variants have logos removed.
  hawks: { photo: 'media/court/hawks', depth: 'media/court/hawks-depth.png', hfov: 50,
    floor: [[0.3393, 0.7896], [0.6785, 0.7896], [0.5089, 0.865]], line: [[0.3223, 0.6569], [0.6785, 0.6569]], width: 0.44 },
  spurs: { photo: 'media/court/spurs', depth: 'media/court/spurs-depth.png', hfov: 50,
    floor: [[0.3393, 0.678], [0.6785, 0.678], [0.5089, 0.7534]], line: [[0.3308, 0.5845], [0.6701, 0.5845]], width: 0.44 },
  clippers: { photo: 'media/court/clippers', depth: 'media/court/clippers-depth.png', hfov: 50,
    floor: [[0.3393, 0.6493], [0.6785, 0.6493], [0.5089, 0.8002]], line: [[0.3223, 0.4563], [0.6785, 0.4563]], width: 0.44 },
  'hawks-clean': { photo: 'media/court/hawks-clean', depth: 'media/court/hawks-clean-depth.png', hfov: 50,
    floor: [[0.3393, 0.8627], [0.6785, 0.8627], [0.5089, 0.9382]], line: [[0.3223, 0.73], [0.6785, 0.73]], width: 0.44 },
  'spurs-clean': { photo: 'media/court/spurs-clean', depth: 'media/court/spurs-clean-depth.png', hfov: 50,
    floor: [[0.3393, 0.7662], [0.6785, 0.7662], [0.5089, 0.8416]], line: [[0.3308, 0.6727], [0.6701, 0.6727]], width: 0.44 },
  'clippers-clean': { photo: 'media/court/clippers-clean', depth: 'media/court/clippers-clean-depth.png', hfov: 50,
    floor: [[0.3393, 0.6682], [0.6785, 0.6682], [0.5089, 0.819]], line: [[0.3223, 0.4751], [0.6785, 0.4751]], width: 0.44 },
  // "Empty Hofheinz Pavilion", BrianReading, CC BY-SA 3.0. Corner view.
  hofheinz: {
    photo: 'media/court/arena', depth: 'media/court/arena-depth.png', hfov: 60,
    floor: [[0.45, 0.62], [0.66, 0.55], [0.55, 0.74]],
    line: [[0.36, 0.585], [0.64, 0.505]],
    width: 0.36,
  },
};
const S = SCENES[q.get('scene')] ?? SCENES.spurs;

const IMG_W = 2048, IMG_H = 1152;
const TX = Math.tan(S.hfov * Math.PI / 360), TY = TX * IMG_H / IMG_W;
const Z_NEAR = 3.5, Z_FAR = 85;              // range the 8-bit log depth was stored in
const SEG_X = 384, SEG_Y = 216;

function loadImage(src) {
  return new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = src; });
}

// 8-bit log depth -> metres, sampled bilinearly.
function depthSampler(img) {
  const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
  const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0);
  const px = g.getImageData(0, 0, c.width, c.height).data, w = c.width, h = c.height;
  const at = (x, y) => px[(y * w + x) * 4] / 255;
  return (u, v) => {
    const x = Math.min(w - 1.001, Math.max(0, u * (w - 1))), y = Math.min(h - 1.001, Math.max(0, v * (h - 1)));
    const x0 = x | 0, y0 = y | 0, fx = x - x0, fy = y - y0;
    const d = (at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx) * (1 - fy) + (at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx) * fy;
    return Math.exp(Math.log(Z_NEAR) + d * (Math.log(Z_FAR) - Math.log(Z_NEAR)));
  };
}

// Point in camera space for photo coords (u right, v down, 0..1) at depth z.
const unproject = (u, v, z) => new THREE.Vector3((u * 2 - 1) * TX * z, (1 - v * 2) * TY * z, -z);

export async function mountArena(canvas, { reduce = false, onReady = () => {} } = {}) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.NoToneMapping;
  renderer.autoClear = false;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x000000);
  // The letters live in their own scene, drawn after the photo with a fresh depth buffer: the photo's soft depth
  // never chews their edges. They stand on the open apron, so nothing in the photo should cover them anyway.
  const top = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(2 * Math.atan(TY) * 180 / Math.PI, IMG_W / IMG_H, 0.1, 400);

  const webp = document.createElement('canvas').toDataURL('image/webp').startsWith('data:image/webp');
  const [photo, depthImg, fontBuf] = await Promise.all([
    loadImage(S.photo + (webp ? '.webp' : '.jpg')),
    loadImage(S.depth),
    fetch('media/court/DelaGothicOne-HOOPR.ttf').then(r => r.arrayBuffer()),
  ]);
  const depth = depthSampler(depthImg);

  // --- the photo, draped over its depth
  const tex = new THREE.Texture(photo);
  tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = renderer.capabilities.getMaxAnisotropy();
  tex.minFilter = THREE.LinearMipmapLinearFilter; tex.needsUpdate = true;
  const nx = SEG_X + 1, ny = SEG_Y + 1;
  const pos = new Float32Array(nx * ny * 3), uv = new Float32Array(nx * ny * 2);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    const k = j * nx + i, u = i / SEG_X, v = j / SEG_Y, p = unproject(u, v, depth(u, v));
    pos.set([p.x, p.y, p.z], k * 3); uv.set([u, 1 - v], k * 2);
  }
  const idx = [];   // one continuous sheet: with the small moves used here a stretched edge is invisible, a hole is not
  for (let j = 0; j < SEG_Y; j++) for (let i = 0; i < SEG_X; i++) {
    const a = j * nx + i, b = a + 1, c = a + nx, d = c + 1;
    idx.push(a, c, b, b, c, d);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  geo.setIndex(idx);
  scene.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ map: tex })));

  // --- the floor plane, from three points on the court: its normal is the arena's "up" in camera space
  const P = (u, v) => unproject(u, v, depth(u, v));
  const [f1, f2, f3] = S.floor.map(([u, v]) => P(u, v));
  const up = new THREE.Vector3().crossVectors(f2.clone().sub(f1), f3.clone().sub(f1)).normalize();
  if (up.y < 0) up.negate();
  const onFloor = p => p.clone().addScaledVector(up, f1.clone().sub(p).dot(up));
  const A = onFloor(P(num('u1', S.line[0][0]), num('v1', S.line[0][1])));
  const B = onFloor(P(num('u2', S.line[1][0]), num('v2', S.line[1][1])));
  const along = B.clone().sub(A); along.addScaledVector(up, -along.dot(up)).normalize();
  const facing = new THREE.Vector3().crossVectors(along, up).normalize();
  const base = A.clone().add(B).multiplyScalar(0.5);
  if (facing.dot(base.clone().negate()) < 0) facing.negate();

  // --- HOOPR: five sculptures in Dela Gothic One, wide and heavy so they read from the top of the arena
  const font = new Font(new TTFLoader().parse(fontBuf));
  const D = Math.PI / 180;
  const pose = [   // extra turn (deg), shift toward camera (cap heights), lean back (deg), tilt sideways (deg)
    { yaw: 7, fwd: 0.05, lean: 0, roll: 0 },
    { yaw: -5, fwd: -0.06, lean: 0, roll: 0 },
    { yaw: 4, fwd: 0.07, lean: -5, roll: 0 },
    { yaw: -6, fwd: -0.03, lean: 0, roll: 0 },
    { yaw: 9, fwd: 0.08, lean: 0, roll: -6 },
  ];
  let capH = 0;
  const glyphs = [...'HOOPR'].map(ch => {
    const g = new TextGeometry(ch, { font, size: 1, height: 0.16, curveSegments: 16, bevelEnabled: true, bevelThickness: 0.02, bevelSize: 0.014, bevelSegments: 4 });
    g.computeBoundingBox();
    const b = g.boundingBox;
    g.translate(-(b.max.x + b.min.x) / 2, -b.min.y, -(b.max.z + b.min.z) / 2);   // pivot: bottom centre
    capH = Math.max(capH, b.max.y - b.min.y);
    return { g, w: b.max.x - b.min.x };
  });
  const faceMat = new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0.4, clearcoat: 0.4, clearcoatRoughness: 0.35 });
  const sideMat = new THREE.MeshStandardMaterial({ color: 0x77736d, roughness: 0.7 });   // returns darker so the faces read
  faceMat.onBeforeCompile = sh => {   // the court below lights them: faces fade a touch toward the top
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying float vH;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvH = position.y;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vH;')
      .replace('#include <dithering_fragment>', `#include <dithering_fragment>
        gl_FragColor.rgb *= mix(1.0, ${num('lg', 0.78).toFixed(3)}, smoothstep(0.0, ${capH.toFixed(3)}, vH));`);
  };

  const word = new THREE.Group();
  word.position.copy(base);
  word.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(along, up, facing));
  top.add(word); word.updateMatrixWorld();
  const camL = word.worldToLocal(new THREE.Vector3());          // the camera, in the word's own frame (unscaled)
  const sinB = Math.abs(camL.z) / Math.hypot(camL.x, camL.z);
  const gap = num('lgap', 0.1), turn = num('lturn', 0.85);
  const steps = glyphs.map(({ w }) => (w + gap) / Math.max(0.35, sinB));
  // Size the word by how much of the frame it should span: photos have no reliable metric scale.
  const span = steps.reduce((t, v) => t + v, 0) - gap / Math.max(0.35, sinB);
  const sc0 = num('lw', S.width) * 2 * TX * base.length() / (span * sinB);
  word.scale.setScalar(sc0);
  camL.divideScalar(sc0);
  let x = -(steps.reduce((t, v) => t + v, 0) - steps.at(-1)) / 2;

  const sc = document.createElement('canvas'); sc.width = sc.height = 128;   // soft contact shadow
  const sg = sc.getContext('2d'), rg = sg.createRadialGradient(64, 64, 0, 64, 64, 64);
  rg.addColorStop(0, 'rgba(0,0,0,.7)'); rg.addColorStop(1, 'rgba(0,0,0,0)'); sg.fillStyle = rg; sg.fillRect(0, 0, 128, 128);
  const shadowMat = new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(sc), transparent: true, depthWrite: false });

  glyphs.forEach(({ g, w }, i) => {
    const p = pose[i], m = new THREE.Mesh(g, [faceMat, sideMat]);
    m.position.set(x, 0, p.fwd * capH);
    const toCam = Math.atan2(camL.x - m.position.x, camL.z - m.position.z);
    m.rotation.order = 'YXZ';
    m.rotation.set(p.lean * D, toCam * turn + p.yaw * D, p.roll * D);
    word.add(m);
    const sh = new THREE.Mesh(new THREE.PlaneGeometry(w * 1.6, 0.5), shadowMat);
    sh.rotation.order = 'YXZ'; sh.rotation.set(-Math.PI / 2, m.rotation.y, 0);
    sh.position.set(m.position.x, 0.004, m.position.z); word.add(sh);
    x += steps[i];
  });

  // Light for the letters only (the photo is unlit): warm bounce from the court, a key square onto the faces,
  // a cool rim from behind so each edge separates from the dark stands.
  top.add(new THREE.HemisphereLight(0x050506, 0x7a6a50, 1.0));
  const key = new THREE.DirectionalLight(0xfff6ea, num('lk', 3.0));
  key.position.copy(base).addScaledVector(facing, 10).addScaledVector(up, 4).addScaledVector(along, -4);
  key.target = word; top.add(key);
  const rim = new THREE.DirectionalLight(0xcfd8ff, 1.4);
  rim.position.copy(base).addScaledVector(facing, -8).addScaledVector(up, 6).addScaledVector(along, 5);
  rim.target = word; top.add(rim);

  // --- framing: crop the photo like object-fit: cover
  function resize() {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    renderer.setSize(w, h, false);
    const a = w / h, AR = IMG_W / IMG_H;
    camera.aspect = AR;
    if (a >= AR) { const vh = IMG_W / a; camera.setViewOffset(IMG_W, IMG_H, 0, (IMG_H - vh) * 0.6, IMG_W, vh); }
    else { const vw = IMG_H * a; camera.setViewOffset(IMG_W, IMG_H, (IMG_W - vw) * 0.5, 0, vw, IMG_H); }
    camera.updateProjectionMatrix();
  }
  resize(); addEventListener('resize', resize);

  // --- motion: a slow push in, then the frame breathes with the mouse. Small: the photo is one viewpoint.
  const mouse = { x: 0, y: 0 }, sm = { x: 0, y: 0 };
  addEventListener('pointermove', e => { mouse.x = e.clientX / innerWidth * 2 - 1; mouse.y = e.clientY / innerHeight * 2 - 1; }, { passive: true });
  const t0 = performance.now(), tStart = num('court_t', 0);
  const ease = t => 1 - Math.pow(1 - Math.min(1, Math.max(0, t)), 3);
  let visible = true;
  new IntersectionObserver(([e]) => { visible = e.isIntersecting; }).observe(canvas);

  function frame(now) {
    const t = tStart + (now - t0) / 1000;
    const k = reduce ? 1 : ease(t / 6);
    sm.x += (mouse.x - sm.x) * 0.04; sm.y += (mouse.y - sm.y) * 0.04;
    const drift = reduce ? 0 : Math.sin(t * 0.17) * 0.18;
    camera.position.set(-0.5 * (1 - k) + drift + sm.x * 0.3, 0.2 * (1 - k) - sm.y * 0.12, 1.2 * (1 - k));
    camera.lookAt(camera.position.x * 0.6, camera.position.y * 0.6, -30);
    renderer.clear(); renderer.render(scene, camera); renderer.clearDepth(); renderer.render(top, camera);
  }
  renderer.setAnimationLoop(now => { if (visible) frame(now); });
  frame(performance.now());
  onReady();
  return { renderer, scene, camera, letters: word };
}

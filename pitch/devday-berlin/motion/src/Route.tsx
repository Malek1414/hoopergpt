import React from "react";
import { AbsoluteFill, Img, interpolate, staticFile, useVideoConfig } from "remotion";
import map from "./map.json";
import { C, Ground, mono, ramp, shadow, useLand, useT, easeInOut } from "./look";

type P = { tArc: number; tLand: number; from: string; to: string; fromYear: string; toYear: string; reverse?: boolean; fromCity?: string; toCity?: string };

const quad = (a: number[], c: number[], b: number[], p: number) => [
  (1 - p) * (1 - p) * a[0] + 2 * (1 - p) * p * c[0] + p * p * b[0],
  (1 - p) * (1 - p) * a[1] + 2 * (1 - p) * p * c[1] + p * p * b[1],
];

/** Cairo to Aachen: the camera starts on the team photo in Cairo, an orange line flies north and lands on the
 * first gym in Germany, the camera pulling out mid-flight so both ends read. Real coastlines (Natural Earth 50m). */
export const Route: React.FC<P> = ({ tArc, tLand, from, to, fromYear, toYear, reverse = false, fromCity = "Cairo", toCity = "Aachen" }) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const A = reverse ? map.cities.Aachen : map.cities.Cairo, B = reverse ? map.cities.Cairo : map.cities.Aachen;
  const mid = [(A[0] + B[0]) / 2, (A[1] + B[1]) / 2];
  const dx = B[0] - A[0], dy = B[1] - A[1], len = Math.hypot(dx, dy);
  const ctl = [mid[0] + (dy / len) * 0.3 * len, mid[1] - (dx / len) * 0.3 * len];
  const p = ramp(t, tArc, tLand, easeInOut);
  const head = quad(A, ctl, B, p);
  // arc length by sampling
  const N = 80;
  let L = 0;
  for (let i = 1; i <= N; i++) {
    const q0 = quad(A, ctl, B, (i - 1) / N), q1 = quad(A, ctl, B, i / N);
    L += Math.hypot(q1[0] - q0[0], q1[1] - q0[1]);
  }
  // camera: close on Cairo, pull out mid-flight, settle closer on Aachen; never still
  const out = Math.sin(Math.PI * p);
  const zStart = 1.9 + 0.06 * ramp(t, 0, tArc + 0.01);
  const zEnd = 1.55 + 0.14 * ramp(t, tLand, tLand + 4, (x) => x);
  const z = interpolate(p, [0, 1], [zStart, zEnd]) - 0.95 * out;
  const fx = interpolate(p, [0, 1], [A[0], B[0]]) * (1 - 0.8 * out) + mid[0] * 0.8 * out;
  const fy = interpolate(p, [0, 1], [A[1] - 40, B[1] + 30]) * (1 - 0.8 * out) + mid[1] * 0.8 * out;
  const sx = (x: number) => W / 2 + (x - fx) * z * (W / map.w);
  const sy = (y: number) => H / 2 + (y - fy) * z * (W / map.w);
  const k = z * (W / map.w);
  const land = useLand(tLand, 11, 170);
  const ring = ramp(t, tLand, tLand + 0.9);
  const fromIn = useLand(0.15);
  const toIn = useLand(tLand + 0.12, 13, 150);
  const fromOut = ramp(t, tArc + 0.2, tArc + 0.8);
  return (
    <Ground>
      <AbsoluteFill>
        <svg width={W} height={H}>
          <g transform={`translate(${W / 2 - fx * k} ${H / 2 - fy * k}) scale(${k})`}>
            {map.grat.map((d: string, i: number) => (
              <path key={`g${i}`} d={d} fill="none" stroke={C.line} strokeWidth={1} vectorEffect="non-scaling-stroke" />
            ))}
            {map.paths.map((d: string, i: number) => (
              <path key={i} d={d} fill={C.land} stroke="rgba(60,155,203,0.45)" strokeWidth={1.2} vectorEffect="non-scaling-stroke" />
            ))}
            <path
              d={`M${A[0]},${A[1]} Q${ctl[0]},${ctl[1]} ${B[0]},${B[1]}`}
              fill="none" stroke={C.orange} strokeWidth={4} strokeLinecap="round" vectorEffect="non-scaling-stroke"
              strokeDasharray={`${L} ${L}`} strokeDashoffset={L * (1 - p)}
            />
          </g>
        </svg>
      </AbsoluteFill>
      {/* city dots in screen space so they stay crisp at any zoom */}
      {[A, B].map((c, i) => (
        <div key={i} style={{
          position: "absolute", left: sx(c[0]) - 7, top: sy(c[1]) - 7, width: 14, height: 14, borderRadius: 7,
          background: C.white, boxShadow: "0 0 0 3px rgba(9,14,23,0.9)",
          transform: `scale(${i === 1 ? land : 1})`,
        }} />
      ))}
      <div style={{
        position: "absolute", left: sx(B[0]) - 60 * ring - 7, top: sy(B[1]) - 60 * ring - 7,
        width: 14 + 120 * ring, height: 14 + 120 * ring, borderRadius: "50%", border: `2px solid ${C.orange}`,
        opacity: t > tLand ? 1 - ring : 0,
      }} />
      {p > 0 && p < 1 && (
        <div style={{
          position: "absolute", left: sx(head[0]) - 9, top: sy(head[1]) - 9, width: 18, height: 18, borderRadius: 9,
          background: C.orange, boxShadow: "0 0 0 3px #090E17",
        }} />
      )}
      {/* the two photos, pinned beside their cities */}
      <Pin src={from} x={sx(A[0]) + 30} y={sy(A[1]) - (reverse ? 120 : 330)} w={reverse ? 330 : 430} p={fromIn} fade={1 - 0.75 * fromOut} rot={-2.5}
        label={`${fromCity} · ${fromYear}`} />
      <Pin src={to} x={sx(B[0]) + 34} y={sy(B[1]) - (reverse ? 330 : 120)} w={reverse ? 430 : 330} p={toIn} fade={1} rot={2}
        label={`${toCity} · ${toYear}`} />
    </Ground>
  );
};

const Pin: React.FC<{ src: string; x: number; y: number; w: number; p: number; fade: number; rot: number; label: string }> = ({
  src, x, y, w, p, fade, rot, label,
}) => (
  <div style={{
    position: "absolute", left: x, top: y, width: w, opacity: Math.min(1, p * 1.4) * fade,
    transform: `translateY(${(1 - p) * 60}px) rotate(${rot * p}deg) scale(${0.9 + 0.1 * p})`, transformOrigin: "0% 100%",
  }}>
    <Img src={staticFile(src)} style={{ width: w, borderRadius: 14, display: "block", boxShadow: shadow }} />
    <div style={{ fontFamily: mono, fontSize: 24, letterSpacing: "0.08em", textTransform: "uppercase", color: C.white, marginTop: 14 }}>
      {label}
    </div>
  </div>
);

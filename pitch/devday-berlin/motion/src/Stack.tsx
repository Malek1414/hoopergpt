import React from "react";
import { AbsoluteFill, Img, staticFile, useVideoConfig } from "remotion";
import { C, Ground, mono, ramp, shadow, useLand, useT } from "./look";

type Photo = { src: string; at: number; label?: string; w?: number };

/** His own photos land one on another, each on its word; the older ones step back and dim. */
export const Stack: React.FC<{ photos: Photo[]; dimAll?: number }> = ({ photos, dimAll }) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const push = 1 + 0.07 * ramp(t, 0, 12, (x) => x);
  const dim = dimAll !== undefined ? ramp(t, dimAll, dimAll + 0.8) : 0;
  return (
    <Ground>
      <AbsoluteFill style={{ transform: `scale(${push}) translateX(${-8 * ramp(t, 0, 12, (x) => x)}px)` }}>
        {photos.map((ph, i) => (
          <Card key={i} ph={ph} i={i} n={photos.length} later={photos.slice(i + 1).reduce((a, q) => a + ramp(t, q.at, q.at + 0.55), 0)}
            W={W} H={H} />
        ))}
      </AbsoluteFill>
      <AbsoluteFill style={{ background: C.night, opacity: 0.55 * dim }} />
    </Ground>
  );
};

const Card: React.FC<{ ph: Photo; i: number; n: number; later: number; W: number; H: number }> = ({ ph, i, later, W, H }) => {
  const p = useLand(ph.at, 15, 150);
  const t = useT();
  if (t < ph.at - 0.05) return null;
  const w = ph.w ?? 780;
  const rot = (i % 2 === 0 ? -1 : 1) * (2 + (i % 3));
  const back = later; // how many photos landed on top of this one
  const s = (0.94 + 0.06 * p) * Math.pow(0.93, back);
  const x = W / 2 - w / 2 + (i % 2 === 0 ? -30 : 30) - back * 26;
  const y = H / 2 - w * 0.38 + (1 - p) * 120 - back * 22;
  return (
    <div style={{
      position: "absolute", left: x, top: y, width: w, opacity: Math.min(1, p * 1.6),
      transform: `rotate(${rot * (0.4 + 0.6 * p)}deg) scale(${s})`,
      filter: `brightness(${Math.pow(0.78, back)}) blur(${(1 - Math.min(1, p)) * 8}px)`,
    }}>
      <Img src={staticFile(ph.src)} style={{ width: w, borderRadius: 16, display: "block", boxShadow: shadow }} />
      {ph.label && (
        <div style={{
          fontFamily: mono, fontSize: 24, letterSpacing: "0.08em", textTransform: "uppercase", color: C.white,
          marginTop: 14, opacity: (1 - Math.min(1, back)) * ramp(t, ph.at + 0.25, ph.at + 0.6),
        }}>{ph.label}</div>
      )}
    </div>
  );
};

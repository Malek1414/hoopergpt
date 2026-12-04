import React from "react";
import { Img, OffthreadVideo, Sequence, staticFile, useVideoConfig } from "remotion";
import { C, Ground, ramp, shadow, Tag, useLand, useT } from "./look";

type Item = { src: string; at: number; aspect: number; from?: number };

/** Real product output in rounded cards: each lands on its word, the one before steps back and dims. */
export const Screen: React.FC<{ items: Item[]; tags?: { text: string; at: number }[] }> = ({ items, tags = [] }) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const push = 1 + 0.035 * ramp(t, 0, 10, (x) => x);
  return (
    <Ground>
      <div style={{ position: "absolute", inset: 0, transform: `scale(${push})` }}>
        {items.map((it, i) => <Card key={i} it={it} i={i} later={items.slice(i + 1).reduce((a, q) => a + ramp(t, q.at, q.at + 0.4), 0)} W={W} H={H} />)}
      </div>
      {tags.map((g, i) => (
        <Tag key={i} text={g.text} at={g.at} dot={C.orange} fade={1 - 0.5 * ramp(t, (tags[i + 1]?.at ?? 999), (tags[i + 1]?.at ?? 999) + 0.4)}
          style={{ left: W * 0.06, top: (W > 1500 ? H * 0.035 : H * 0.86) + (W > 1500 ? i * 50 : -(tags.length - 1 - i) * 52), fontSize: W > 1500 ? 30 : 26 }} />
      ))}
    </Ground>
  );
};

const Card: React.FC<{ it: Item; i: number; later: number; W: number; H: number }> = ({ it, later, W, H }) => {
  const p = useLand(it.at, 16, 130);
  const t = useT();
  if (t < it.at - 0.05) return null;
  const full = W > 1500;
  const maxW = W * 0.86, maxH = H * (full ? 0.66 : 0.74);
  const w = Math.min(maxW, maxH * it.aspect), h = w / it.aspect;
  const x = (W - w) / 2 - later * W * 0.08, y = H * (full ? 0.13 : 0.08) + (maxH - h) / 2 + (1 - p) * 90;
  return (
    <div style={{
      position: "absolute", left: x, top: y, width: w, height: h, borderRadius: 18, overflow: "hidden", boxShadow: shadow,
      opacity: Math.min(1, p * 1.5) * (1 - Math.min(1, later)), transform: `scale(${(0.95 + 0.05 * p) * Math.pow(0.92, later)})`,
      background: "#000",
    }}>
      {it.src.endsWith(".png") ? (
        <Img src={staticFile(it.src)} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
      ) : (
        <Sequence from={Math.round(it.at * 30)} layout="none">
          <OffthreadVideo src={staticFile(it.src)} startFrom={Math.round((it.from ?? 0) * 30)} muted style={{ width: "100%", height: "100%", objectFit: "cover" }} />
        </Sequence>
      )}
    </div>
  );
};

/** One of his own clips (portrait), a card with its place and year. */
export const Clip: React.FC<{ src: string; from?: number; tag?: string; tagAt?: number; aspect?: number }> = ({ src, from = 0, tag, tagAt = 0.4, aspect = 9 / 16 }) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const p = useLand(0.0, 16, 130);
  const h = H * 0.88, w = h * aspect;
  const x = W * 0.42 - w / 2 + 40 * (1 - ramp(t, 0, 6, (q) => q)), y = (H - h) / 2 + (1 - p) * 70;
  return (
    <Ground>
      <div style={{
        position: "absolute", left: x, top: y, width: w, height: h, borderRadius: 20, overflow: "hidden", boxShadow: shadow,
        opacity: Math.min(1, p * 1.5), transform: `rotate(${-1.2 * p}deg) scale(${1 + 0.03 * ramp(t, 0, 8, (q) => q)})`,
      }}>
        <OffthreadVideo src={staticFile(src)} startFrom={Math.round(from * 30)} muted style={{ width: "100%", height: "100%", objectFit: "cover" }} />
      </div>
      {tag && <Tag text={tag} at={tagAt} dot={C.orange} style={{ left: x + w + 50, top: H * 0.72 }} />}
    </Ground>
  );
};

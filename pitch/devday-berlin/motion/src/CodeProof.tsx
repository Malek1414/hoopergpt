import React from "react";
import { AbsoluteFill, interpolate, OffthreadVideo, staticFile, useVideoConfig } from "remotion";
import { C, Ground, mono, plex, ramp, shadow, Tag, useLand, useT, easeInOut } from "./look";

type Line = { n: number; text: string };
type Hit = { n: number; find: string; at: number };
type Side = { src: string; label?: string; from?: number; at?: number };

const CHAR = 0.6; // IBM Plex Mono advance, em

/** Greedy wrap at spaces into rows of at most `max` chars; returns [start, end) char ranges of the line. */
const wrap = (s: string, max: number): [number, number][] => {
  const rows: [number, number][] = [];
  let i = 0;
  while (i < s.length) {
    if (s.length - i <= max) { rows.push([i, s.length]); break; }
    let j = s.lastIndexOf(" ", i + max);
    if (j <= i) j = i + max;
    rows.push([i, j]);
    i = j + (s[j] === " " ? 1 : 0);
  }
  if (!rows.length) rows.push([0, 0]);
  return rows;
};

/** A real file's lines, read on screen: path bar, line numbers, and an orange sweep over the quoted words as they
 * are said, the view pushing in on that line. Optional real footage beside it. */
export const CodeProof: React.FC<{ path: string; lines: Line[]; hits: Hit[]; side?: Side; font?: number; cardW?: number }> = ({
  path, lines, hits, side, font = 34, cardW,
}) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const cw = cardW ?? (side ? W * 0.6 : W - 120);
  const gutter = font * 2.6;
  const padX = font * 0.9;
  const max = Math.floor((cw - gutter - 2 * padX) / (font * CHAR));
  const lh = font * 1.5;
  const rows: { n: number; text: string; r: [number, number]; first: boolean }[] = [];
  for (const l of lines) wrap(l.text, max).forEach((r, k) => rows.push({ n: l.n, text: l.text, r, first: k === 0 }));
  const barH = font * 2.2;
  const ch = barH + rows.length * lh + font * 1.2;
  const inC = useLand(0.0, 16, 130);
  // camera: each hit pulls the view toward its line and in a little; between hits it drifts
  const rowOf = (n: number) => rows.findIndex((r) => r.n === n);
  const vh = ch - barH;
  let z = 1, fy = vh / 2;
  hits.forEach((h) => {
    const k = ramp(t, h.at - 0.35, h.at + 0.45, easeInOut);
    const y = font * 0.6 + (rowOf(h.n) + 0.5) * lh;
    fy = fy + (y - fy) * k;
    z = z + (1.05 - z) * k;
  });
  z += 0.045 * ramp(t, 0, 8, (x) => x);
  const cx = side ? 70 : (W - cw) / 2;
  const cy = Math.min((H - ch) / 2, H * 0.79 - ch) + (1 - inC) * 70 - 14 * ramp(t, 0, 8, (x) => x);
  const sideIn = useLand(side?.at ?? 0.25, 15, 140);
  return (
    <Ground>
      <div style={{
        position: "absolute", left: cx, top: cy, width: cw, height: ch, borderRadius: 18, overflow: "hidden",
        background: "#0D1117", boxShadow: `${shadow}, inset 0 0 0 1px #30363D`, opacity: Math.min(1, inC * 1.5),
        transform: `scale(${z})`,
      }}>
        <div style={{
          height: barH, background: "#161B22", borderBottom: "1px solid #30363D", display: "flex", alignItems: "center",
          padding: `0 ${padX}px`, fontFamily: plex, fontWeight: 600, fontSize: font * 0.72, color: "#E6EDF3", gap: 16,
        }}>
          {path}<span style={{ color: "#7D8590", fontWeight: 400 }}>{`· line ${hits[0]?.n ?? lines[0].n}`}</span>
        </div>
        <div style={{ position: "absolute", left: 0, top: barH, width: cw, height: vh, overflow: "hidden" }}>
        <div style={{ paddingTop: font * 0.6, transform: `translateY(${Math.min(0, vh / 2 - fy)}px)` }}>
          {rows.map((row, i) => {
            const hit = hits.find((h) => h.n === row.n);
            const lit = hit ? ramp(t, hit.at - 0.15, hit.at + 0.1) : 0;
            return (
              <div key={i} style={{
                position: "relative", display: "flex", height: lh, alignItems: "center", fontFamily: mono, fontSize: font,
                color: "#C9D1D9", whiteSpace: "pre", background: `rgba(255,106,43,${0.16 * lit})`,
                boxShadow: lit ? `inset ${6 * lit}px 0 0 ${C.orange}` : undefined,
              }}>
                <span style={{ width: gutter, textAlign: "right", paddingRight: font * 0.7, color: "#6E7681", flex: "none" }}>
                  {row.first ? row.n : ""}
                </span>
                <span style={{ paddingLeft: padX * 0.3 }}>{marked(row.text, row.r, hit, t)}</span>
              </div>
            );
          })}
        </div>
        </div>
      </div>
      {side && (
        <div style={{
          position: "absolute", left: cx + cw + 50, top: Math.min((H - (W - cx - cw - 120) * 16 / 9 * 0.72) / 2, H * 0.79 - (W - cx - cw - 120) * 16 / 9 * 0.72), opacity: Math.min(1, sideIn * 1.5),
          transform: `translateY(${(1 - sideIn) * 60}px) rotate(${1.5 * sideIn}deg)`,
        }}>
          <div style={{ width: W - cx - cw - 120, height: (W - cx - cw - 120) * 16 / 9 * 0.72, borderRadius: 18, overflow: "hidden", boxShadow: shadow }}>
            <OffthreadVideo src={staticFile(side.src)} startFrom={Math.round((side.from ?? 0) * 30)} muted
              style={{ width: "100%", height: "100%", objectFit: "cover" }} />
          </div>
          {side.label && <Tag text={side.label} at={(side.at ?? 0.25) + 0.4} dot={C.orange} style={{ top: -52 }} />}
        </div>
      )}
    </Ground>
  );
};

/** The row's text with the hit's `find` swept in orange as it is said. */
const marked = (text: string, r: [number, number], hit: Hit | undefined, t: number) => {
  const seg = text.slice(r[0], r[1]);
  if (!hit) return seg;
  const a = text.indexOf(hit.find);
  if (a < 0) return seg;
  const b = a + hit.find.length;
  const s = Math.max(a, r[0]), e = Math.min(b, r[1]);
  if (s >= e) return seg;
  const sweep = interpolate(t, [hit.at - 0.1, hit.at + 0.35], [0, 100], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  return (
    <>
      {text.slice(r[0], s)}
      <span style={{
        backgroundImage: `linear-gradient(${C.orange}, ${C.orange})`, backgroundRepeat: "no-repeat",
        backgroundSize: `${sweep}% 100%`, color: sweep > 50 ? "#fff" : undefined, borderRadius: 4,
      }}>{text.slice(s, e)}</span>
      {text.slice(e, r[1])}
    </>
  );
};

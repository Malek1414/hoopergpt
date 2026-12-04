import React from "react";
import { AbsoluteFill, OffthreadVideo, Sequence, staticFile, useVideoConfig } from "remotion";
import { C, Ground, mono, ramp, Tag, useLand, useT } from "./look";
import { Phone, screenOf } from "./Phone";

/** The camera app around a 9:16 clip on a 9:19.5 screen: the clip whole, controls in the bars. */
export const CamScreen: React.FC<{ src: string; w: number; from?: number; rec?: boolean; brackets?: string }> = ({
  src, w, from = 0, rec = true, brackets = "rgba(255,255,255,0.85)",
}) => {
  const t = useT();
  const { fps } = useVideoConfig();
  const { sw, sh } = screenOf(w);
  const vh = (sw * 16) / 9;
  const top = (sh - vh) / 2;
  const secs = Math.floor(t);
  const b = sw * 0.08;
  const corner = (s: React.CSSProperties) => (
    <div style={{ position: "absolute", width: b, height: b, borderColor: brackets, borderStyle: "solid", borderWidth: 0, ...s }} />
  );
  return (
    <AbsoluteFill style={{ background: "#000" }}>
      <div style={{ position: "absolute", left: 0, top, width: sw, height: vh, overflow: "hidden" }}>
        <OffthreadVideo src={staticFile(src)} startFrom={Math.round(from * fps)} muted style={{ width: sw, height: vh, objectFit: "cover" }} />
        {corner({ left: sw * 0.06, top: sw * 0.06, borderLeftWidth: 3, borderTopWidth: 3 })}
        {corner({ right: sw * 0.06, top: sw * 0.06, borderRightWidth: 3, borderTopWidth: 3 })}
        {corner({ left: sw * 0.06, bottom: sw * 0.06, borderLeftWidth: 3, borderBottomWidth: 3 })}
        {corner({ right: sw * 0.06, bottom: sw * 0.06, borderRightWidth: 3, borderBottomWidth: 3 })}
      </div>
      {rec && (
        <div style={{
          position: "absolute", top: top + sw * 0.05, left: "50%", transform: "translateX(-50%)", fontFamily: mono,
          fontSize: sw * 0.05, color: C.white, display: "flex", alignItems: "center", gap: sw * 0.022,
          background: "rgba(0,0,0,0.55)", padding: `${sw * 0.012}px ${sw * 0.035}px`, borderRadius: sw,
        }}>
          <span style={{ width: sw * 0.03, height: sw * 0.03, borderRadius: sw, background: "#FF3B30", opacity: Math.floor(t * 2) % 2 ? 0.35 : 1 }} />
          {`00:00:${String(secs).padStart(2, "0")}`}
        </div>
      )}
      <div style={{
        position: "absolute", left: sw / 2 - sw * 0.1, top: top + vh + (top - sw * 0.2) / 2, width: sw * 0.2, height: sw * 0.2,
        borderRadius: sw, border: `${sw * 0.012}px solid ${C.white}`, display: "flex", alignItems: "center", justifyContent: "center",
      }}>
        <div style={{ width: sw * 0.08, height: sw * 0.08, borderRadius: sw * 0.015, background: "#FF3B30" }} />
      </div>
    </AbsoluteFill>
  );
};

/** "A phone on a tripod loses the ball. Filming by hand means someone misses the game."
 * His own clips: the phone on the gym floor in Aachen (2024) shows an empty court while he plays out of frame;
 * the handheld night clip (2023) loses the play and points at the ground. */
export const Tried: React.FC<{ tHand: number; tLeave?: number }> = ({ tHand, tLeave }) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const w = 340;
  const { h } = screenOf(w);
  const inA = useLand(0.05, 15, 140);
  const legs = ramp(t, 0.25, 0.9);
  const shift = ramp(t, tHand - 0.15, tHand + 0.55);
  const inB = useLand(tHand, 13, 130);
  const ax = W / 2 - w / 2 - 230 * shift;
  const ay = 70 + (1 - inA) * 80;
  const cx = ax + w / 2, footY = ay + h + 8;
  const legLen = (H - 40 - footY) * legs;
  // handheld: a slow sway plus a fast small shake
  const sway = Math.sin(t * 2.1) * 3 + Math.sin(t * 7.3) * 0.9;
  const shakeX = Math.sin(t * 11.7) * 4 + Math.sin(t * 5.1) * 6;
  const shakeY = Math.cos(t * 9.4) * 4 + Math.sin(t * 3.3) * 5;
  const leave = tLeave !== undefined ? ramp(t, tLeave, tLeave + 0.5) : 0;
  return (
    <Ground>
      <AbsoluteFill style={{ opacity: 1 - leave }}>
        <svg width={W} height={H} style={{ position: "absolute", opacity: 1 - 0.45 * shift }}>
          {[[-0.5, 1], [0.5, 1], [0.08, 1.06]].map(([dx, k], i) => (
            <line key={i} x1={cx} y1={footY} x2={cx + dx * legLen * 0.75} y2={footY + legLen * k}
              stroke="#2A3446" strokeWidth={10} strokeLinecap="round" />
          ))}
          <rect x={cx - 34} y={footY - 6} width={68} height={22} rx={6} fill="#2A3446" opacity={legs} />
        </svg>
        <Phone w={w} style={{ left: ax, top: ay, opacity: Math.min(1, inA * 1.5), filter: `brightness(${1 - 0.4 * shift})` }}>
          <CamScreen src="tripod.mp4" w={w} />
        </Phone>
        <Tag text="phone on a tripod" at={0.6} style={{ left: ax + w + 36, top: ay + 120 }} fade={1 - shift} dot={C.orange} />
        {t >= tHand - 0.05 && (
          <Sequence from={Math.round(tHand * 30)}>
            <Phone w={w} style={{
              left: W / 2 + 40 + shakeX, top: 90 + shakeY + (1 - inB) * 160, opacity: Math.min(1, inB * 1.6),
              transform: `rotate(${-9 + sway}deg)`,
            }}>
              <CamScreen src="handheld.mp4" w={w} />
            </Phone>
          </Sequence>
        )}
        <Tag text="filming by hand" at={tHand + 0.45} style={{ left: W / 2 + 60, top: H - 96 }} dot={C.orange} />
      </AbsoluteFill>
    </Ground>
  );
};

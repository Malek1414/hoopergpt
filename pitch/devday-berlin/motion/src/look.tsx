import React from "react";
import { AbsoluteFill, Easing, continueRender, delayRender, interpolate, spring, staticFile, useCurrentFrame, useVideoConfig } from "remotion";

// IBM Plex served from public/fonts: a render never waits on the network.
export const plex = "Plex Sans Local";
export const mono = "Plex Mono Local";
if (typeof document !== "undefined") {
  const faces = [
    new FontFace(plex, `url(${staticFile("fonts/plex-sans-400.woff2")})`, { weight: "100 900" }),
    new FontFace(mono, `url(${staticFile("fonts/plex-mono-400.woff2")})`, { weight: "400" }),
    new FontFace(mono, `url(${staticFile("fonts/plex-mono-500.woff2")})`, { weight: "500" }),
  ];
  const h = delayRender("local IBM Plex");
  Promise.all(faces.map((f) => f.load().then((ff) => document.fonts.add(ff)))).then(() => continueRender(h), () => continueRender(h));
}

// Measured off the "Therapeutic" reel: night sky, floodlit court blue, the orange rim, warm arcade lights.
export const C = {
  night: "#090E17",
  navy: "#111C2C",
  land: "#1A2C44",
  line: "rgba(120, 170, 205, 0.16)",
  court: "#3C9BCB",
  orange: "#FF6A2B",
  amber: "#FFB25A",
  white: "#F3F1EC",
  muted: "rgba(243, 241, 236, 0.62)",
};

export const ease = Easing.bezier(0.22, 1, 0.36, 1); // settle
export const easeInOut = Easing.bezier(0.65, 0, 0.35, 1);

/** Seconds from frame. */
export const useT = () => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  return f / fps;
};

/** 0..1 over [a, b] seconds, eased. */
export const ramp = (t: number, a: number, b: number, e = ease) =>
  interpolate(t, [a, b], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: e });

/** A spring that starts at `at` seconds: lands with a small overshoot. */
export const useLand = (at: number, damping = 14, stiffness = 140) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  return spring({ frame: f - Math.round(at * fps), fps, config: { damping, stiffness, mass: 0.9 } });
};

/** Film grain, re-seeded every 2 frames, overlay blend: keeps flat colour from reading as vector default. */
export const Grain: React.FC<{ amount?: number }> = ({ amount = 0.22 }) => {
  const f = useCurrentFrame();
  const seed = Math.floor(f / 2) % 97;
  return (
    <AbsoluteFill style={{ mixBlendMode: "overlay", opacity: amount, pointerEvents: "none" }}>
      <svg width="100%" height="100%">
        <filter id={`g${seed}`}>
          <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves={2} seed={seed} stitchTiles="stitch" />
          <feColorMatrix type="saturate" values="0" />
        </filter>
        <rect width="100%" height="100%" filter={`url(#g${seed})`} />
      </svg>
    </AbsoluteFill>
  );
};

/** The night ground every piece sits on: one flat colour (no vignette: a lighter centre reads as a glow round the card). */
export const Ground: React.FC<{ children?: React.ReactNode }> = ({ children }) => (
  <AbsoluteFill style={{ background: C.night }}>
    {children}
    <Grain />
  </AbsoluteFill>
);

/** A small label: mono, tracked, the speaker's own words only. */
export const Tag: React.FC<{ text: string; at: number; style?: React.CSSProperties; color?: string; dot?: string; fade?: number }> = ({
  text, at, style, color = C.white, dot, fade = 1,
}) => {
  const t = useT();
  const p = ramp(t, at, at + 0.45);
  return (
    <div style={{
      position: "absolute", fontFamily: mono, fontSize: 26, letterSpacing: "0.08em", textTransform: "uppercase",
      color, opacity: p * fade, transform: `translateY(${(1 - p) * 14}px)`, display: "flex", alignItems: "center", gap: 12,
      whiteSpace: "nowrap", ...style,
    }}>
      {dot && <span style={{ width: 12, height: 12, borderRadius: 6, background: dot, display: "inline-block" }} />}
      {text}
    </div>
  );
};

/** Soft, realistic depth: no glow, no halo. */
export const shadow = "0 2px 4px rgba(0,0,0,0.35), 0 14px 28px rgba(0,0,0,0.35), 0 40px 80px rgba(0,0,0,0.35)";

import React from "react";
import { AbsoluteFill, Img, OffthreadVideo, Sequence, staticFile, useVideoConfig } from "remotion";
import { C, Grain, Ground, plex, ramp, shadow, Tag, useLand, useT, easeInOut } from "./look";
import { Phone, screenOf } from "./Phone";
import { CamScreen } from "./Tried";

const fps = 30;

/** "So I built HooperGPT. It turns the phone you already own into a camera that follows the game."
 * The real app (his screen recording) on a phone; on `tSwap` the screen becomes the camera, boxes on him dunking in Aachen. */
export const Built: React.FC<{ tSwap: number; appFrom?: number }> = ({ tSwap, appFrom = 1.2 }) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const w = 400;
  const { sw, sh, h } = screenOf(w);
  const inP = useLand(0.05, 15, 140);
  const icon = useLand(0.3, 12, 160);
  const swap = ramp(t, tSwap - 0.2, tSwap + 0.35, easeInOut);
  const x = W / 2 + 40 - w / 2 + 120 * (1 - ramp(t, 0, 1.2));
  const y = (H - h) / 2 + (1 - inP) * 90;
  return (
    <Ground>
      <Phone w={w} style={{ left: x, top: y - 18 * ramp(t, 0, 8, (q) => q), opacity: Math.min(1, inP * 1.5),
        transform: `rotate(${2 - 2.6 * ramp(t, 0, 8, (q) => q)}deg) scale(${1 + 0.035 * ramp(t, 0, 8, (q) => q)})` }}>
        <AbsoluteFill>
          <OffthreadVideo src={staticFile("apphome.mp4")} startFrom={Math.round(appFrom * fps)} muted
            style={{ width: sw, height: sh, objectFit: "cover" }} />
        </AbsoluteFill>
        {t >= tSwap - 0.25 && (
          <AbsoluteFill style={{ clipPath: `inset(${(1 - swap) * 100}% 0 0 0 round 0)` }}>
            <Sequence from={Math.round((tSwap - 0.25) * fps)}>
              <CamScreen src="aachen_boxes.mp4" w={w} from={7.6} brackets="rgba(255,255,255,0)" />
            </Sequence>
          </AbsoluteFill>
        )}
      </Phone>
      <div style={{
        position: "absolute", left: x - 330, top: y + 140, display: "flex", alignItems: "center", gap: 22,
        opacity: Math.min(1, icon * 1.4) * (1 - 0.6 * swap), transform: `translateY(${(1 - icon) * 30}px)`,
      }}>
        <Img src={staticFile("appicon.png")} style={{ width: 120, height: 120, borderRadius: 27, boxShadow: shadow }} />
      </div>
      <Tag text="HooperGPT" at={0.55} fade={1 - 0.6 * swap} style={{ left: x - 330, top: y + 290 }} />
      <Tag text="follows the game" at={tSwap + 0.3} style={{ left: x - 330, top: y + 470 }} dot={C.orange} />
    </Ground>
  );
};

/** Full frame: the night court, dark, behind the phone that films it with HooperGPT's boxes on. Tags land on the
 * narration's words. */
export const Hero: React.FC<{ clean: string; boxes: string; from?: number; tags?: { text: string; at: number }[]; tagSide?: "left" | "right"; frame?: "phone" | "card"; aspect?: number }> = ({
  clean, boxes, from = 0, tags = [], tagSide = "right", frame = "phone", aspect = 0.8,
}) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const w = H > 1050 ? 372 : 430;
  const { h } = screenOf(w);
  const inP = useLand(0.0, 16, 120);
  const top0 = H > 1050 ? H * 0.045 : (H - h) / 2;
  const push = 1.06 + 0.05 * ramp(t, 0, 10, (x) => x);
  const px = tagSide === "right" ? W * 0.36 - w / 2 : W * 0.64 - w / 2;
  return (
    <AbsoluteFill style={{ background: C.night }}>
      <AbsoluteFill style={{ transform: `scale(${push})`, filter: "brightness(0.34) saturate(0.85)" }}>
        <OffthreadVideo src={staticFile(clean)} startFrom={Math.round(from * fps)} muted
          style={{ width: W, height: H, objectFit: "cover", objectPosition: "50% 35%" }} />
      </AbsoluteFill>
      <AbsoluteFill style={{ background: "linear-gradient(90deg, rgba(9,14,23,0.55), rgba(9,14,23,0.15) 50%, rgba(9,14,23,0.55))" }} />
      {frame === "phone" ? (
        <Phone w={w} style={{ left: px, top: top0 + (1 - inP) * 70, transform: `rotate(${-1.5 + 1.5 * inP}deg) translateX(${-6 * ramp(t, 0, 10, (x) => x)}px)` }}>
          <CamScreen src={boxes} w={w} from={from} brackets="rgba(255,255,255,0)" />
        </Phone>
      ) : (
        <div style={{
          position: "absolute", height: H * 0.74, width: H * 0.74 * aspect, left: (tagSide === "right" ? W * 0.4 : W * 0.6) - (H * 0.74 * aspect) / 2,
          top: H * 0.045 + (1 - inP) * 70, borderRadius: 20, overflow: "hidden", boxShadow: shadow,
          transform: `translateX(${-6 * ramp(t, 0, 10, (x) => x)}px)`,
        }}>
          <OffthreadVideo src={staticFile(boxes)} startFrom={Math.round(from * fps)} muted style={{ width: "100%", height: "100%", objectFit: "contain", background: "#000" }} />
        </div>
      )}
      {tags.map((g, i) => (
        <Tag key={i} text={g.text} at={g.at} dot={C.orange}
          fade={1 - ramp(t, (tags[i + 1]?.at ?? 999) + 0.3, (tags[i + 1]?.at ?? 999) + 0.7) * 0.55}
          style={{ left: tagSide === "right" ? (frame === "phone" ? px + w + 90 : W * 0.4 + (H * 0.74 * aspect) / 2 + 80) : px - 560, top: H * 0.3 + i * 74, fontSize: 34 }} />
      ))}
      <Grain />
    </AbsoluteFill>
  );
};

const YT = "M23.498 6.186a3.016 3.016 0 0 0-2.122-2.136C19.505 3.545 12 3.545 12 3.545s-7.505 0-9.377.505A3.017 3.017 0 0 0 .502 6.186C0 8.07 0 12 0 12s0 3.93.502 5.814a3.016 3.016 0 0 0 2.122 2.136c1.871.505 9.376.505 9.376.505s7.505 0 9.377-.505a3.015 3.015 0 0 0 2.122-2.136C24 15.93 24 12 24 12s0-3.93-.502-5.814zM9.545 15.568V8.432L15.818 12l-6.273 3.568z";

/** "Go live on YouTube. People watching get a clean picture. My phone still shows the boxes."
 * The same seconds of the same game, twice: the YouTube live player (clean) and his phone (boxes). */
export const Live: React.FC<{ tPhone: number; solo?: boolean; clean: string; boxes: string; from?: number }> = ({
  tPhone, solo = false, clean, boxes, from = 0,
}) => {
  const t = useT();
  const { width: W, height: H } = useVideoConfig();
  const inY = useLand(0.0, 15, 130);
  const inP = useLand(tPhone, 14, 140);
  const pw = H > 1050 ? 344 : 400;
  const { h: ph } = screenOf(pw);
  const full = H > 1050;
  const yh = full ? 740 : 860, yw = (yh * 9) / 16;
  const yx = solo ? (W - yw) / 2 : W / 2 - yw - 150, yy = full ? 120 : (H - yh) / 2 - 24;
  const live = Math.floor(t * 1.4) % 2 === 0;
  return (
    <Ground>
      <div style={{
        position: "absolute", left: yx, top: yy + (1 - inY) * 70, width: yw, height: yh, borderRadius: 18, overflow: "hidden",
        background: "#0F0F0F", boxShadow: shadow, opacity: Math.min(1, inY * 1.5),
      }}>
        <OffthreadVideo src={staticFile(clean)} startFrom={Math.round(from * fps)} muted
          style={{ width: yw, height: yh, objectFit: "cover" }} />
        <div style={{
          position: "absolute", left: 22, top: 20, background: "#CC0000", color: "white", fontFamily: plex, fontWeight: 600,
          fontSize: 22, padding: "5px 12px", borderRadius: 6, letterSpacing: "0.04em", display: "flex", alignItems: "center", gap: 8,
        }}>
          <span style={{ width: 9, height: 9, borderRadius: 5, background: "white", opacity: live ? 1 : 0.5 }} /> LIVE
        </div>
        <svg viewBox="0 0 24 24" width={58} height={58} style={{ position: "absolute", right: 24, bottom: 12 }}>
          <path d={YT} fill="#FF0000" />
          <path d="M9.545 15.568V8.432L15.818 12l-6.273 3.568z" fill="#fff" />
        </svg>
      </div>
      <Tag text="people watching" at={0.5} dot="#FF0000" style={{ left: yx, top: full ? yy - 58 : yy + yh + 34 }} />
      {!solo && (
        <>
          <Phone w={pw} style={{
            left: W / 2 + 150, top: (full ? yy + (yh - ph) / 2 : (H - ph) / 2 - 24) + (1 - inP) * 120, opacity: t < tPhone ? 0 : Math.min(1, inP * 1.6),
            transform: `rotate(${3 * inP}deg)`,
          }}>
            <CamScreen src={boxes} w={pw} from={from} brackets="rgba(255,255,255,0)" />
          </Phone>
          <Tag text="my phone" at={tPhone + 0.4} dot={C.orange} style={{ left: W / 2 + 150, top: full ? yy - 58 : (H + ph) / 2 + 6 }} />
        </>
      )}
    </Ground>
  );
};

import React from "react";
import { shadow } from "./look";

/** An iPhone-shaped frame (9:19.5 screen). `w` is the outer width in px; the screen gets the children. */
export const Phone: React.FC<{ w: number; children: React.ReactNode; style?: React.CSSProperties; island?: boolean }> = ({
  w, children, style, island = true,
}) => {
  const bezel = Math.round(w * 0.035);
  const sw = w - 2 * bezel;
  const sh = Math.round((sw * 19.5) / 9);
  const r = Math.round(w * 0.15);
  return (
    <div style={{
      position: "absolute", width: w, height: sh + 2 * bezel, borderRadius: r, background: "#0B0C0F",
      boxShadow: `${shadow}, inset 0 0 0 1.5px #2C3038, inset 0 0 0 ${Math.max(2, bezel * 0.35)}px #15171C`,
      ...style,
    }}>
      <div style={{
        position: "absolute", left: bezel, top: bezel, width: sw, height: sh, borderRadius: r - bezel,
        overflow: "hidden", background: "#000",
      }}>
        {children}
        {island && (
          <div style={{
            position: "absolute", left: "50%", top: sw * 0.035, width: sw * 0.3, height: sw * 0.085,
            transform: "translateX(-50%)", borderRadius: sw, background: "#000",
          }} />
        )}
      </div>
    </div>
  );
};

/** Screen size for a phone of outer width w. */
export const screenOf = (w: number) => {
  const bezel = Math.round(w * 0.035);
  const sw = w - 2 * bezel;
  return { sw, sh: Math.round((sw * 19.5) / 9), bezel, h: Math.round((sw * 19.5) / 9) + 2 * bezel };
};

import React from "react";
import { Composition } from "remotion";
import { Route } from "./Route";
import { Stack } from "./Stack";
import { Tried } from "./Tried";
import { Built, Hero, Live } from "./Product";
import { CodeProof } from "./CodeProof";
import { Clip, Screen } from "./Screen";
import proofs from "./proofs.json";

// Panel pieces fill the wide split's art box (1075 x 895 px on 1920 x 1080): 1200 x 1000.
// Full-frame pieces (the voice-over beats) are 1920 x 1080. Timings are seconds from the card's start,
// set from the cut's words at render time with --props.
const P = { width: 1200, height: 1000, fps: 30 };
const F = { width: 1920, height: 1080, fps: 30 };
export const Root: React.FC = () => (
  <>
    <Composition id="Route" component={Route} {...P} durationInFrames={900}
      defaultProps={{ tArc: 1.4, tLand: 3.2, from: "photos/team2018.jpg", to: "photos/aachen2023.jpg", fromYear: "2018", toYear: "2023" }} />
    <Composition id="RouteBack" component={Route} {...P} durationInFrames={900}
      defaultProps={{ tArc: 0.6, tLand: 2.4, reverse: true, from: "photos/jersey2026b.jpg", to: "photos/team2018.jpg", fromYear: "2026", toYear: "2018", fromCity: "Aachen", toCity: "Cairo" }} />
    <Composition id="HeroPanel" component={Hero} {...P} durationInFrames={900}
      defaultProps={{ clean: "ther_clean.mp4", boxes: "ther_boxes.mp4", from: 0, tags: [] }} />
    <Composition id="Stack" component={Stack} {...P} durationInFrames={900}
      defaultProps={{ photos: [
        { src: "photos/arena2020.jpg", at: 0.1, label: "2020" },
        { src: "photos/group2020.jpg", at: 1.6, label: "2020" },
        { src: "photos/dribble2020.jpg", at: 3.4, label: "2020" },
      ] }} />
    <Composition id="Tried" component={Tried} {...P} durationInFrames={900} defaultProps={{ tHand: 3.0 }} />
    <Composition id="Built" component={Built} {...P} durationInFrames={900} defaultProps={{ tSwap: 3.0 }} />
    <Composition id="Hero" component={Hero} {...F} durationInFrames={900}
      defaultProps={{ clean: "ther_clean.mp4", boxes: "ther_boxes.mp4", from: 0, tags: [{ text: "a box on every player", at: 1.5 }] }} />
    <Composition id="Live" component={Live} {...F} durationInFrames={900}
      defaultProps={{ tPhone: 2.6, clean: "ther_clean.mp4", boxes: "ther_boxes.mp4", from: 8 }} />
    <Composition id="ProofPrice" component={CodeProof} {...P} durationInFrames={900} defaultProps={{ ...proofs.price, font: 32 }} />
    <Composition id="ProofCodex" component={CodeProof} {...P} durationInFrames={900} defaultProps={{ ...proofs.codex, font: 28 }} />
    <Composition id="ProofSammy" component={CodeProof} {...F} durationInFrames={900}
      defaultProps={{ ...proofs.sammy, font: 30, side: { src: "game10_side.mp4", label: "the 10-minute game", from: 0, at: 0.3 } }} />
    <Composition id="ProofSpark" component={CodeProof} {...F} durationInFrames={900} defaultProps={{ ...proofs.spark, font: 38 }} />
    <Composition id="ProofPlayer" component={CodeProof} {...F} durationInFrames={900}
      defaultProps={{ ...proofs.player, font: 34, side: { src: "ther_boxes.mp4", label: "a box on a player", from: 3, at: 0.3 } }} />
    <Composition id="ProofBall" component={CodeProof} {...F} durationInFrames={900}
      defaultProps={{ ...proofs.ball, font: 34, side: { src: "ther_boxes.mp4", label: "trained on a DGX Spark", from: 19, at: 0.3 } }} />
    <Composition id="ScreenF" component={Screen} {...F} durationInFrames={900}
      defaultProps={{ items: [{ src: "dash_score.mp4", at: 0, aspect: 1920 / 900 }, { src: "dash_table.mp4", at: 2.8, aspect: 920 / 1080 }], tags: [] }} />
    <Composition id="ScreenP" component={Screen} {...P} durationInFrames={900}
      defaultProps={{ items: [{ src: "dash_table.mp4", at: 0, aspect: 920 / 1080 }], tags: [] }} />
    <Composition id="Clip" component={Clip} {...P} durationInFrames={900} defaultProps={{ src: "cologne.mp4", tag: "Cologne · 2023" }} />
  </>
);

# HooperGPT kill list: the cons standing between us and investor money

Started 2026-11-04. Sources: `competitors_pricing.md`, `customer_segments.md`, `vision_demos_vs_hoopergpt.md` (same folder).
Rule: a con is only "killed" when a measured number or a signed customer proves it. Update the Status column, and never delete a row.

## The cons (from the competitor comparison)

| # | Con | Where we stand today (measured) | Kill condition (what proves it gone) | First move | Status |
|---|---|---|---|---|---|
| C1 | Accuracy compared with sensor systems | make/miss 16/22 = **73%**; shot attempts 22/23 = 96%; shooter team 77%; shooter identity 6/15 = 40%; ball recall 53% (`docs/RESULTS.md`) | make/miss **≥ 90%** and shooter identity **≥ 80%** on a ≥ 200-shot human-labelled set, plus one-tap human veto in the app | Rim depth gate (ball > 1.2× rim width = in front of the rim, not a make) + ViTPose wrist-over-head shooter signal (from vision-demos); label more pilot footage | open |
| C2 | 14 fps against 30–60 fps broadcast cameras | live overlay **14 fps** on Mac; tracker 6–7 fps on CPU | **Record 30 fps** full-res always; run detection at a lower rate on device, so stream fps ≠ AI fps; measured ≥ 30 fps stream on iPhone 15+ | Decouple capture/stream from inference; CoreML on the Neural Engine; detect every Nth frame, track in between | open |
| C3 | Basketball only, while Veo, Pixellot and Hudl cover many sports | basketball only | Reframe: basketball-first is the wedge (deep stats beat shallow multi-sport video). Second sport (3x3 → volleyball/handball) only after the beachhead pays | Position as "the basketball box score from one phone". Multi-sport goes on the roadmap slide, not into the product now | open |
| C4 | No brand, and no FIBA approval (which Pixellot has) | none | Named design partners: ≥ 1 Landesverband or league pilot, ≥ 3 clubs, public testimonials. FIBA approval isn't needed for amateur leagues | Pilot with a Berlin league / BBV; 3x3 events; DevDay/Unicon stage footage | open |

## Pricing decided (well above €5/month)

| Tier | Price | Anchor |
|---|---|---|
| Player / Family | **€9.99–14.99 / month** | Just above HomeCourt+ ($69.99/yr, drills only); the full box score + live stream justify the premium |
| Team | **€29.99–49.99 / month** | Between GameChanger ($100–180/yr, stats entered by hand) and Veo (~$200/mo, video only) |
| Club / league / school | **€199–499 / month per programme** | Well under Veo school packages and institutional systems (Hudl, ShotTracker, Pixellot) |

Prices to re-verify on official pages before they go on a slide: Veo, Pixellot, Hudl (some flagged UNVERIFIED in `competitors_pricing.md`).

## Open facts to verify (from `customer_segments.md`)
- Pixellot contracts with 3 Landesverbände (BY, BW, NRW)
- Number of Bezirksliga/Kreisliga teams in Germany (1,000–3,000 assumed)
- US AAU / travel team count (150–250k assumed)
- Sporttotal: the segment report cites it as proof of willingness to pay, but Pain Atlas says it went **insolvent**. Read: people pay, but fixed-install hardware businesses die → supports phone-first.

## Deliverables this list feeds
1. Website
2. Investor pitch deck (money slides in Julia Köhn's format, see `pitch/money-slides/`)
3. Capital model: how much money until profit, and the path to a 10× return for a VC

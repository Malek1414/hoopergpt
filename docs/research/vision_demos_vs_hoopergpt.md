# vision-demos (jeremyipark) vs. HooperGPT — comparison and what to borrow

Researched 2026-11-04. Repo cloned shallow to a scratch dir, not added to this repo.

## 1. What vision-demos is

`github.com/jeremyipark/vision-demos` — Apache-2.0, ~1000 stars, description "Fun real-world
computer vision demos!". It's a Gradio app (`app.py`) plus eight standalone demo folders, all
built as thin orchestration around **hosted VLM Run Gateway models**, not local/trained
detectors:

| Demo | Task | Models |
|---|---|---|
| `dance_sync` | compares two dancers' timing, similarity score | ViTPose+-Large |
| `chin_ups`, `pull_ups`, `push_ups`, `running` | rep counting / cadence / ROM grading | ViTPose+-Large |
| `rock_climbing`, `rock_climbing_3d` | hold segmentation + order, 3D route from LiDAR | SAM 3.1 + ViTPose+-Large |
| `deadlift` | rep counting, back-rounding classifier | SAM 3.1 + ViTPose+-Large + Gemma-4-26B-A4B-it (VLM judge) |
| **`basketball`** | calls each shot make/miss, shot chart with FG%, elbow angle | SAM 3.1 (hoop + ball) + ViTPose+-Large (shooter pose) |

No YOLO, RF-DETR, SAM2, or ByteTrack anywhere in the repo — it's pose (ViTPose+) and
promptable segmentation (SAM 3.1) called as a remote API (VLM Run Gateway), with results
cached locally (`data/cache/`) so re-runs don't re-call the models. No local training, no
GPU requirement on the user's machine, no multi-player tracking: the basketball demo
explicitly assumes **one shooter, one ball, one fixed/still phone camera** (see
`basketball/how-it-works.md`, "Limits"). No jersey OCR, no multi-player identity, no live
overlay, no court-keypoint calibration beyond a pinhole-camera distance estimate from the
rim's known width (0.49 m) and the shooter's height.

Make/miss logic is a 5-rule heuristic on the ball's 3D-estimated trajectory crossing the rim
(direction, lateral position, apparent depth from size, dwell time in the net, no re-rise) —
notably similar in spirit to HooperGPT's rim-crossing shot detector, but built on SAM-tracked
ball boxes instead of a fine-tuned YOLO ball detector.

**Benchmarks in the repo: none.** No mAP, FPS, or accuracy numbers are reported anywhere in
the README, demo READMEs, or `how-it-works.md` files — the repo's own test artifact is the
README's demo thumbnail ("7 of 9 field goals, 78%"), not a measured evaluation. Since the
pipeline is 100% hosted-API calls, there is also no local-hardware FPS to report; throughput
is bounded by the VLM Run Gateway's API rate limits (free tier is "anonymous, rate-limited").

Benchmarks for the underlying models, from their official sources (not from vision-demos):
- **ViTPose+ (ViTPose++, arXiv:2212.04246)**: ViTPose-G (1B params) reports 80.9 AP on COCO
  test-dev (SOTA at publication); the "+L" (Large) variant used by vision-demos is a scaled
  variant from the same paper family — exact COCO AP for +L specifically isn't broken out in
  secondary sources, but ViTPose+-L reports 80.4 AP on the animal-pose AP-10K benchmark (vs.
  82.4 for +H, 74.5 for +B), i.e. it sits in the upper-mid tier of the family, not the top.
- **SAM 3 / SAM 3.1** (Meta, Nov 2025–Mar 2026): zero-shot mask AP 48.8 on LVIS (vs. 38.5 for
  the prior best, DINO-X) on the new SA-Co concept-segmentation benchmark; COCO box AP 53.6.
  SAM 3.1 is an incremental checkpoint adding "Object Multiplex" (~7x faster multi-object
  video tracking at 128 objects on one H100) with segmentation accuracy essentially unchanged
  from SAM 3 (cgF1 30.3 → 30.5 on SA-V test). These are zero-shot, general-object numbers —
  not basketball/court-specific, and not measured by vision-demos itself.

## 2. Side-by-side benchmark table

All HooperGPT numbers verified against `docs/RESULTS.md` (29 Aug 2026 hackathon measurement,
Mac M3/MPS, `data/clips/game10.mp4`, 10-min 1080p50 broadcast-style footage) plus a later
(24 Oct) detector-rounds update on the Spark GPU, also in RESULTS.md.

| Metric | HooperGPT (measured) | vision-demos basketball (reported) | Apples-to-apples? |
|---|---|---|---|
| Shot attempt detection | 22/23 real shots called, **96% precision** (game10, 24 called total) | Not reported (no held-out eval; README example shows "7 of 9" shots on an unverified demo clip) | No — HooperGPT has a human-QA'd eval set; vision-demos has none |
| Make/miss accuracy | 16/22 correct, **73%** | Not reported | No |
| Shooter team ID | 17/22, **77%** | N/A — single shooter, no teams | Different problem entirely (vision-demos has no multi-player/team task) |
| Shooter identity | 6/15, **40%** | N/A — single, known shooter, no re-ID needed | Different problem |
| Ball detector recall/precision | v2: 53% recall / 67% precision at conf 0.35 (held-out hand-labeled frames); rounds 1-5 (Spark): best round-1 ball mAP50 0.772, round-5-mini 0.766, ball precision ≥0.83 across rounds | Not reported; relies on SAM 3.1 tracking a prompted "ball" mask per-shot window, no recall/precision number given | No — different detection paradigm (fine-tuned tiny YOLO vs. prompted zero-shot SAM) and no eval set published for vision-demos |
| Hoop detection | mAP50 0.973 (YOLO11n val); Core ML round-5 hoop recall 0.692 (up from 0.535 round-4) | SAM 3.1 one-shot mask on first frame, "basketball hoop" prompt; no accuracy number | No |
| Live overlay FPS | 14 fps on Mac (full detection load) | N/A — not a live/streaming demo; batch video analysis only, speed bounded by remote API latency | Not comparable — different system class |
| Tracker FPS (CPU, physical rig) | 6-7 fps on CPU (ball_tracker_yolo.py, HSV+YOLO rig tracker) | N/A | Not comparable |
| Court calibration coverage | 92.7% of frames (27,821/30,001) homography-calibrated via SIFT anchor chaining | N/A — no court lines assumed in frame; distance is a monocular pinhole estimate from rim width + shooter height, no stated accuracy | No — different technique and no accuracy claim to compare against |
| Underlying model benchmarks (official, not project-measured) | YOLO11n: project-measured only, no official standalone benchmark cited here | ViTPose+-L: ~80 AP COCO-class pose family (exact +L COCO number not isolated in sources); SAM 3.1: 48.8 LVIS zero-shot mask AP, COCO box AP 53.6 | Different model families and tasks (small fine-tuned detector vs. foundation pose/segmentation models), so these are context, not head-to-head |

Key caveat: **no column here is a true apples-to-apples comparison.** HooperGPT is evaluated
on real broadcast-angle multi-player game footage with a human-verified QA set; vision-demos'
basketball demo is designed for a single still phone, one shooter, no teams, and ships with
no published evaluation at all — its "benchmarks" are really the general-purpose foundation
models' own published numbers on unrelated datasets (COCO, LVIS), not basketball-specific
performance.

## 3. Where vision-demos could concretely help HooperGPT

1. **Shooter-identity and elbow/release-form signal from ViTPose+ pose, as a second feature
   for shot attribution (targets the 40% shooter-identity weak point).** HooperGPT's shooter
   identity (6/15, 40%) likely fails on track-id/jersey ambiguity at the moment of release.
   vision-demos' shot-trigger rule ("both wrists over the head, after both were below the
   shoulders," from `basketball/how-it-works.md`) is a cheap, pose-only shot-moment detector
   that could cross-check *which tracked player's pose* matches the release motion in the
   same frame window as the ball leaving the hand — a second independent signal to break ties
   when jersey OCR and track continuity disagree. Effort: small (1-2 days) — pose is already
   in scope since HooperGPT doesn't currently run full-body pose, only detection+tracking;
   would need to add a pose model (ViTPose or a lighter COCO-pose YOLO) for the ~1 player per
   shot window, not every frame, so it's cheap even on CPU.
2. **SAM 3.1 promptable segmentation as a *second* ball detector for hard frames (targets
   ball recall 53%).** HooperGPT's own data shows the ball detector's main failure mode is
   "the ball in a player's hands" (RESULTS.md, LABEL section) — exactly the occluded/ambiguous
   case where a fine-tuned 25px-object YOLO struggles but a promptable segmenter with
   temporal memory (SAM 3.1's video tracking) might carry the mask through occlusion better.
   Running SAM 3.1 only inside the ±0.6-2.4s shot windows the stats engine already defines
   (not every frame — cost would be prohibitive) could lift recall specifically during the
   shot sequences that matter for make/miss scoring. Effort: medium (requires either a hosted
   VLM Run Gateway key — ongoing per-call cost and an external dependency — or self-hosting
   SAM 3.1 weights, which is a multi-GB model and real GPU-inference cost per shot window;
   not free at HooperGPT's current all-local pipeline). License: Apache-2.0 vision-demos code
   is fine to read/adapt; SAM 3.1 itself is released under Meta's own license (check its
   terms on the Hugging Face/GitHub release — not Apache — before shipping in a commercial
   product; it has historically been permissive for commercial use for recent SAM releases,
   but verify the exact 3.1 license text).
3. **Rim-crossing make/miss heuristic structure as a cross-check (targets make/miss 73%).**
   vision-demos' 5-rule crossing test (direction, lateral position-in-rim, apparent-depth via
   rim-width ratio, net dwell time ≥0.15s, no re-rise) is conceptually close to what HooperGPT
   already does, but its depth check ("ball >1.2x the rim's apparent width = too close to the
   camera, not at the rim") is a simple, cheap monocular-depth heuristic HooperGPT's own
   RESULTS.md shows is exactly its error mode (4 of 6 make/miss errors are rim-outs scored as
   makes). Worth porting that single depth-ratio check as an extra gate even without touching
   SAM. Effort: tiny (a few hours, pure logic port, no new model/dependency).
4. **Gemma-4-26B-A4B VLM-as-judge pattern (deadlift's back-rounding classifier) as a model
   for disputed/low-confidence shot calls.** Rather than a new detector, this is a usable
   *pattern*: when HooperGPT's rule engine returns a low-confidence make/miss or an
   "unconfirmed" verdict (RESULTS.md flags these explicitly), route just that clip to a VLM
   judge call instead of leaving it unconfirmed. Low volume (only the ambiguous ~10-20% of
   calls), so API cost stays small. Effort: small-medium; adds an external API dependency and
   per-call latency/cost, so it's a quality-vs-cost tradeoff, not a drop-in win.

License compatibility for a commercial product: vision-demos' own code is **Apache-2.0** —
fully compatible with a commercial product (permissive, patent grant, only requires
attribution/notice retention on copied code). The risk is entirely in the *models it calls*,
not the repo: ViTPose+ and SAM 3.1 weights carry their own separate licenses (research-origin
checkpoints historically range from MIT-like to Meta's custom non-commercial-leaning terms in
some releases) — each must be checked individually before any weight or hosted-API call is
embedded in HooperGPT's commercial pipeline, and VLM Run Gateway itself is a paid third-party
API, not a license HooperGPT would own.

## 4. What NOT to adopt, and why

- **Don't swap HooperGPT's local YOLO11 pipeline for vision-demos' hosted-API architecture.**
  vision-demos is single-shooter/still-camera/batch-only by design; HooperGPT's product needs
  multi-player, moving-camera, live-overlay (14 fps) operation, which a remote API call per
  frame cannot sustain at any reasonable cost or latency. The "VLM Run Gateway" dependency is
  the wrong shape for a live, on-device/edge iOS product (HooperGPT already has a CoreML
  `HooperDetector` running on-device — swapping to a cloud API would be a regression, not an
  upgrade).
- **Don't adopt vision-demos' court/distance model.** It's a single-camera pinhole estimate
  using rim width and shooter height with no stated accuracy and no calibration against a
  real court — strictly weaker than HooperGPT's own homography-based court calibration
  (92.7% of frames calibrated, sub-meter accuracy at keyframes). There's nothing to gain here.
- **Don't treat vision-demos' lack of published benchmarks as evidence its models are
  better or worse than HooperGPT's fine-tuned YOLO11.** The comparison in section 2 is
  explicitly not apples-to-apples; importing SAM 3.1 or ViTPose+ without first measuring them
  on HooperGPT's own held-out game10/Spark test sets would be exactly the kind of untested
  swap HooperGPT's own process (RESULTS.md's round-by-round detector comparisons) argues
  against.
- **Don't adopt the Gemma-VLM-judge pattern wholesale for every call** — it's fine as a
  fallback for the minority of ambiguous verdicts, but running a 26B VLM per shot would add
  meaningful cost and latency for no measurable gain on the 73%-77% range calls that are
  already high-confidence.

## Sources
- ViTPose++ benchmarks: [arXiv:2212.04246](https://arxiv.org/abs/2212.04246v2)
- SAM 3 / SAM 3.1 benchmarks: [docs.ultralytics.com/models/sam-3](https://docs.ultralytics.com/models/sam-3), [arXiv:2511.16719](https://arxiv.org/html/2511.16719v2)

# HooperGPT Driveway: hoop camera, v0 phone kit and v1 device (design)

Date: 2026-10-31. Status: design agreed section by section in chat (sections 1-4 approved,
5-6 written on request without a separate review). Companion PDF:
`docs/driveway/HooperGPT_Driveway_Design.pdf`. CAD: `cad/blender/driveway_v0/`.

## 0. The bet

HooperGPT becomes a hardware + software company that takes the driveway hoop market from HUUPE.

HUUPE (Milwaukee, $11M raised) already sells a clip-on camera for existing hoops: the **ARENA
Upgrade Kit, $699**, a backboard-mounted sensor hub + camera, IP65, Bluetooth app, optional huupe+
subscription, 10-20 min install with two people. Full ARENA hoops cost $995-2,995, the Mini $200-600.

Their gap: HUUPE states its backboard camera "does not output footage that humans can even
decipher". It tracks the ball and throws the video away. For a 10-17 year old the clip is the
product, and every clip a kid posts is free distribution. HooperGPT is video-first.

| | HUUPE ARENA Upgrade Kit | HooperGPT v0 (beta) | HooperGPT v1 |
|---|---|---|---|
| Price | $699 | $79 kit + a spare iPhone 11+ | $299 target |
| Your own video and highlights | No (by HUUPE's own statement) | Yes, auto reel | Yes, plus live view |
| Makes, misses, shot chart | Yes | Yes | Yes |
| Form analysis | Premium | Later | Later |
| Night play | LED lights | Weak (test condition) | LED light bar |
| Install | Backboard mount, 2 people | 1 clamp, 1 person, ~10 min | Same clamp |
| Subscription | huupe+ optional | Free during beta | HooperGPT+ optional |

Customer order (grand vision): **driveway families first**, then serious players, gyms/trainers/teams,
pickup and rec courts. Hardware order: **v0 phone kit first, v1 dedicated camera second**, both in
this document.

## 1. The experience (v0, driveway)

**In the box:** quick-release backboard clamp (44-72" boards, framed or glass), phone cradle, pole
hook for any standard painter's pole, 5 m charging cable, cable clips. One-time install ~10 min.

**First setup (once):** open the app, choose Driveway, put the phone in the cradle and lift it up.
The app finds the rim and the backboard. The kid stands on the free-throw line for 3 s (15 ft from
the board) so the app knows the court's scale. The app also says which tilt detent to use
(45/50/55 deg) from where the rim sits in the frame.

**A session:**
1. Lift the phone up. The session starts once the rim is visible and the phone has been still for
   3 s (sound + screen flash).
2. Shoot. Every shot is logged as make or miss with its position. Only clips around shots are kept
   (about 3 s before the release to 2 s after).
3. Take it down. The session ends and the summary is ready: makes/attempts, %, best streak, shot
   chart by zone, and **the reel**: the makes cut together in vertical 9:16 with stat captions
   ("8 in a row", "12/15 from the left wing"), one tap to share to IG/TikTok or save.

**Over time:** session history and % by zone.

**Left out of v0 on purpose:** telling players apart (a session counts everyone together), form
analysis, games and challenges, live view on a second phone, night lighting (a test condition).

## 2. The v0 kit (hardware)

Printed in-house first (same Blender -> STL -> Prusa pipeline as the pod). Detailed part table,
print orientations and bought parts: `cad/blender/driveway_v0/README.md`.

| No | Part | Material | Job |
|---|---|---|---|
| 01 | Clamp body | ASA | Straddles the top frame edge, fixed front lip, rear tower with M8 thread, pivot bosses + detent arc for 03 |
| 02 | Clamp jaw | ASA + EPDM pad | Pushed by the M8 thumbscrew, grips frames 12-75 mm deep |
| 03 | Receiver | ASA | Upward-open dovetail socket, tilts on an M6 axle, locks at 45/50/55 deg with a spring plunger |
| 04 | Cradle | ASA, white | Landscape phone tray (iPhone 11 to Pro Max with a thin case), lens windows at both ends, sun-hood lip, D-handle for the pole hook, dovetail tongue, cable notch |
| 05 | Bumper (x2) | TPU | Corner caps against shots that clip the top of the board |
| 06 | Pole hook | PETG | Screws onto any painter's pole (3/4"-5 Acme), J-hook catches the D-handle |
| 07 | Cable clip (x4) | PETG | Holds the cable on the arm and pole with zip ties |
| 08 | Grip slider | ASA | Spring-loaded jaw that holds the phone in the cradle |

Bought: M8x80 stainless star-knob thumbscrew + captive nut (80 mm reaches across 12-75 mm
frames), M6x60 pivot bolt + nyloc, M6 spring plunger, 2 compression springs, EPDM pads, 25 mm
webbing safety strap with cam buckle (loops around the support arm so the kit can never fall),
5 m cable (USB-C for iPhone 15+, USB-C-to-Lightning for 11-14), UV-proof zip ties, optional power
bank + pole pouch. The cradle is 189 x 86 x 17 mm outside with 48 mm lens windows and a 15 mm sun
hood (kept out of the lens's view); the pole hook is 228 mm tall (Core One/XL, or on its side on
an MK4).

**Camera geometry:** the phone sits about 30 mm above the board's top edge, back to the court, and
uses the 0.5x ultra-wide lens (every iPhone 11+). Tilt is 50 deg below horizontal by default
(corrected from the 35 deg first said in chat: at 35 deg the rim falls partly out of frame). With
a ~68 deg vertical field of view the frame covers the rim and the court out past the high-school
three-point line. Detents at 45/55 cover other board sizes; a 42" regulation board wants 55.

**Heat:** charging + filming + AI in summer sun overheats phones. White cradle, sun hood, and the
app throttles itself (section 3). What we learn sets v1's thermal design.

**Weather:** the clamp stays outside (ASA, stainless). The phone comes down after each session
(iPhone 11+ is IP68, so rain mid-session is fine).

**Cost per kit (estimate):** ~200 g ASA (~EUR 5-6) + hardware incl. cable (~EUR 18) = **about EUR 24
($20-25)**.
30-50 printed beta kits. No injection molding until the design is proven.

## 3. The app pipeline (Driveway mode in the existing app)

Driveway is a new mode in the existing iOS app (Xcode target FollowCam, iOS 26, so iPhone 11+).

**Reused:** `Capture/CameraManager`, `Vision/HooperVision` (on-device detector),
`Vision/TrackBook`, `Vision/DetectorConfig`, `Capture/VideoFileSource` (replays clips for tests),
the `make app-model` export.

**Not reused as is:** `Game/ShotDetector` assumes a sideline view ("above the rim" = higher in the
image). From the top of the backboard the rim sits low in the frame and the ball flies toward the
camera, so make/miss needs a new top-view detector. The camera does not move during a session, so
the rim is located once and stays fixed.

New files in `app/FollowCamApp/Driveway/`:

| File | Job |
|---|---|
| `SessionController.swift` | Auto start (phone still + rim visible 3 s) and stop (jolt + rim lost, 5 s grace); manual buttons; screen dimmed near black during a session to cut heat |
| `RimCalibration.swift` | Locks the rim; builds the image-to-driveway map from iOS lens data, phone tilt (Core Motion) and the rim's known 10 ft height; free-throw stand checks the scale; recommends the tilt detent |
| `TopViewShotDetector.swift` | Make/miss from above: the ball's path drops through the rim ellipse and the net moves = make; bounce away = miss |
| `ShotLocator.swift` | Shooter's feet at release through the map = shot position; zones measured from the rim, 3-pt distance is a setting (high school default) |
| `ThermalGovernor.swift` | Watches the phone's thermal state; lowers frame rate, then pauses AI before iOS stops the camera |
| `ClipCutter.swift` | Session records to a temp file; clips around shots are cut without re-encoding; the full recording is deleted |
| `ReelRenderer.swift` | Landscape to vertical 9:16 framed on the shot, stat captions, rendered on the phone; no music in v0 |
| `SessionStore.swift` | Session history on the phone |
| `UploadQueue.swift` | Opt-in shot-clip uploads (Wi-Fi + charging only), face blur first (section 4) |
| `Screens/Driveway*View.swift` | Ready, Session, Summary (with tap-to-correct), History |

Tests in `app/FollowCamTests/Driveway/`, golden replay clips in `data/driveway/test/` (gitignored
like other clips).

**Failure handling:** phone bumped and the rim moved -> pause and recalibrate automatically. Too
dark -> "tracking off, still recording". Hot -> lower frame rate, then pause AI. Cable unplugged or
low storage -> warning before the session starts.

**Gates before any family gets a kit:** make/miss correct on >= 95% of daytime shots; shot position
within 3 ft on 90% of shots; reel ready <= 30 s after the phone comes down. Measured by replaying
labeled backboard-view clips through `VideoFileSource`.

## 4. ML and the data flywheel

**Step 0, bootstrap (before families):** film ~25 sessions from the v0 mount on 3-5 different
hoops (own, friends', a public court) across daytime, dusk, glass and acrylic boards and different
balls, about 2,000 shots. Frames (ball, player, rim, net) are pre-labeled by the current model and
fixed by people through the existing Roboflow + annotation bridge setup. Make/miss labels: a person
taps make or miss on each 2 s clip, about 10 per minute, 3-4 hours for 2,000 shots.

**Models, in order:**
1. Detector: the existing YOLO fine-tuned on backboard-view frames (same `ml/spark` pipeline,
   same CoreML export).
2. Make/miss: rule-based first (section 3); once a few thousand labeled shots exist, a small
   classifier that watches only the rim area during each shot. Accuracy here is the moat.
3. Later: form analysis (pose) from the same footage.

**The flywheel with families:**
- Parent-owned opt-in consent (most users are minors: COPPA under 13 in the US, parental consent
  under 16 in the EU). Only short shot clips upload, faces blurred on the phone, Wi-Fi + charging
  only, stored in the EU, one-tap delete. Extends `docs/PRIVACY.md`.
- Tap-to-correct in the summary turns every mistake into a labeled example.
- Weekly loop: new clips to the DGX Spark through NVIDIA Sync (never plain SSH, one job at a time),
  auto-label, human review of corrections and low-confidence shots, retrain.
- Ship gate: a fixed test set never trained on, sliced by condition (day/dusk/night, board type).
  A model ships only if no slice gets worse. Models download over the air and compile on the
  phone, so families get improvements without an App Store release.
- Every clip stores its lens data, so the same dataset trains the v1 model on a different lens.

YC line: "every hoop makes every other hoop smarter." HUUPE's no-human-readable-footage stance
probably limits how much real footage it can collect and label (an inference from their public
statements, not verified).

## 5. The v1 dedicated camera

Same clamp (01-03) and the same dovetail as v0, so a v0 family upgrades by buying only the device.

**Hardware (targets, estimates):**
- Compute: a Rockchip RK3576-class system-on-module (6 TOPS NPU, Linux) on a small carrier
  board. Alternative if the port is painful: RK3588. Jetson Orin Nano is the easiest port (same
  NVIDIA toolchain as the Spark) but too expensive for a $299 product.
- Camera: wide-angle (about 120 deg) low-light sensor in the Sony IMX678/IMX585 class.
- Pre-certified Wi-Fi 6 + Bluetooth LE module (inherits its radio approval).
- LED light bar facing the court: fixes v0's night weakness and matches HUUPE's lights.
- Sealed IP65 housing (~150 x 75 x 50 mm): white front, black glass window, aluminium rear shell
  as the heatsink. One weatherproof 12 V cable down the pole on the v0 cable route; certified
  outdoor power supply.
- Parts cost estimate at 1k units: module $45-60, camera $20-35, carrier board $10-15, housing
  $8-12, LED bar ~$10, power + cable ~$8 = **$100-140**.

**Software:**
- Device: capture -> detector on the NPU (the same YOLO, converted to Rockchip's format) -> the
  shot logic ported from the Swift files -> clips and reel on the device. Parity is enforced by
  running the same golden replay clips against both the Swift and the device implementation.
- App: pairs over Bluetooth, sets up Wi-Fi, becomes the remote, gallery and live view.
- Always on: sessions start when someone shoots, with no phone on the hoop.

**Work and cost before sale:** EVT prototypes on a dev board in a printed housing, then DVT with a
real board and housing, then PVT. FCC Part 15 + CE/RED (radio inherited from the module), IP65
test, injection-mold tooling. Rough money: tooling $30-60k, certification $15-30k. This is what a
pre-seed or YC round pays for. 6-9 months from the start of v1 work.

## 6. Business and the YC path

**Pricing:**
- v0 beta: **$79 kit**, the family supplies a spare iPhone 11+ (or buys a ~$120 refurbished one).
  App free during beta. Kit gross margin ~$45 after parts and shipping. Charging money validates
  demand better than free kits; the first ~10 kits to friends can be free.
- v1: **$299 device**. Free tier: stats + recent clips. HooperGPT+ (~$7.99/mo): full highlight
  history, HD reels, advanced charts, later form analysis. Positioning: "the hoop camera that
  actually gives you the video, at under half HUUPE's price."

**Distribution:**
1. The reels: a small HooperGPT mark on every shared reel; each post advertises the product.
2. Seed kits to micro-influencer basketball trainers on TikTok/IG.
3. AAU and club parent networks.
4. A fast, well-built direct-to-consumer site (HUUPE's site is a weakness).
5. Retail (sporting goods chains) only after v1.

**Grand vision, one data engine:** driveway -> serious players (form) -> gyms and trainers
(multi-hoop dashboard) -> pickup and rec courts (per-player highlights) -> leagues and broadcast
(the existing FollowCam pod, live streaming, game stats).

**Milestones:**

| When | Milestone |
|---|---|
| Weeks 1-3 | v0 kit printed and installed on 3-5 hoops; bootstrap filming (~25 sessions, ~2,000 shots); labels; backboard-view detector round 1 |
| Weeks 3-6 | Driveway mode: calibration, top-view make/miss, shot chart, clips, reel; pass the three gates on replay tests |
| Weeks 6-8 | TestFlight beta, first 10 families (free kits) |
| Weeks 8-14 | 30-50 paying families, weekly model updates, metrics tracked |
| Month 4 | YC application with beta data; v1 EVT starts on a dev board |

**Metrics YC will ask about:** families with a kit, weekly active hoops, sessions per hoop per week,
reels shared per week, week-4 retention, waitlist size, kit revenue.

**Risks:**
- Phone overheating outdoors (mitigated: hood, white cradle, throttling; real fix in v1).
- Make/miss accuracy at dusk and night (test slices; v1 LED bar + low-light sensor).
- HUUPE cuts its price (answer: video, which their privacy stance rules out, and the data loop).
- Hardware cash for v1 (tooling + certification, see section 5).
- Minors' data (parent consent, face blur, EU storage, delete).
- Solo founder across hardware, ML and app (YC prefers co-founders; a hardware/EE co-founder for v1
  would close the biggest gap).

**Open questions (decide before the beta):**
1. Where the beta families are. Driveway hoops are mostly American; Berlin has few. Options: US
   families through your network (shipping + TestFlight), German homes with garden hoops, or
   public-court sessions in Berlin with the quick-release (the clamp cannot stay on a public hoop).
2. The name. "GPT" in a hardware brand can confuse people and invite trademark questions with
   OpenAI. Check before printing it on boxes.
3. Co-founder for v1 hardware.

## File map (everything this design adds)

| Path | What |
|---|---|
| `docs/superpowers/specs/2026-10-31-driveway-hoop-camera-design.md` | This spec |
| `docs/driveway/HooperGPT_Driveway_Design.pdf` + `design.html` | The one-document version with renders |
| `cad/blender/driveway_v0/build_driveway_v0.py` | Parametric model of the v0 kit + v1 concept, STL export, renders |
| `cad/blender/driveway_v0/STL/` | One STL per printed part (01-08, bumpers L/R), bed-oriented, all pass a watertight gate |
| `cad/blender/driveway_v0/renders/` | Hero, close-up, exploded, parts sheet, pole lift, side geometry, lens view, v1 concept, v1 exploded |
| `cad/blender/driveway_v0/README.md` | Part table, print orientation, bought parts |
| `cad/blender/driveway_v0/assets/` | CC0 Poly Haven HDRI + concrete/grass textures for the renders (32 MB) |
| `app/FollowCamApp/Driveway/*` | New app files (section 3), to be built from the implementation plan |
| `app/FollowCamTests/Driveway/*` | Replay tests for the three gates |
| `data/driveway/test/` | Golden labeled backboard-view clips (gitignored) |
| `ml/spark/` (config only) | Backboard-view training rounds |

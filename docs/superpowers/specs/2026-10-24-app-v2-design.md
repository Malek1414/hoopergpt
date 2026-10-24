# HooperGPT app v2: exact targeting, redesign, live stream, multi-cam, game stats

Date: 2026-10-24. Status: approved in conversation (option A, synced viewfinder).

The iOS app (Xcode target still `FollowCam`, home-screen name **HooperGPT**) gets five things, all built
before it is installed on the phones:

1. Boxes, rings and brackets that sit exactly on the ball and the players, with stable IDs.
2. A premium redesign: onboarding, a home screen with the recording options, a Liquid Glass camera.
3. Optional live streaming to YouTube or Twitch over RTMP. The stream is the clean camera picture.
4. Multi-cam: several phones film one game, paired over Bluetooth and peer-to-peer Wi-Fi, analysed live.
5. Game stats on the phone: jersey numbers, a scoreboard, points, rebounds and assists per player.

Plus one more detector training round on the Spark (round 5) aimed at ball recall.

## 1. Why the boxes are off today (and the fix)

| Bug | Example on an iPhone 16 (393 x 852 pt) | Fix |
|---|---|---|
| Overlays live in the safe area, the preview fills the screen | Boxes squeezed into 759 pt of height, shifted down about 59 pt | Overlays and picture are one UIKit view, full screen |
| Aspect-fill crop ignored | The 1080 x 1920 frame is 479 pt wide, 43 pt cut per side; a box at the right edge lands about 40 pt left of the player | One `ViewMapping` (aspect fill) for drawing and for taps |
| Rings keyed by array index and animated | Detections are re-sorted by confidence each frame, so ring 0 slides from one player to another | `TrackBook`: stable track IDs, overlays keyed by ID |
| Tap converted through the preview layer's metadata space (sensor landscape) | A tap is compared with portrait Vision boxes, so the lock lands off | Tap -> `ViewMapping.visionPoint` -> nearest track |
| Live preview, boxes from an older frame | Ball ring trails the ball by 1-2 frames | Synced viewfinder (below) |

**Synced viewfinder.** The app shows the frames it analysed. Each camera frame goes into a short FIFO.
The newest frame is analysed when the detector is free. When a result arrives, every waiting frame is
shown in order in the same Core Animation transaction as its overlay: the analysed frame with its own
detections, the frames before it with tracks predicted to their own timestamps. The picture is about
one inference (~30 ms) behind real time. Recording and streaming take the raw frame before any of
this, so neither ever contains an overlay.

**Overlays.** Ball: orange ring plus a short fading trail (last 0.4 s). Players: thin white corner
brackets with a label (`#23` once the jersey number is read, else `P4`). Locked target: bold orange
brackets and label. Hoops: dashed outline. Referees: grey brackets, never followed.

**Tap to lock.** A tap selects the track under the finger (nearest centre within 0.08 of the view, in
Vision space). The lock follows the track ID; when the track dies the lock jumps to the nearest new
track within 0.3 for 3 s, then gives up and auto-follow takes over. Without the detector the old
Vision object tracker remains as the fallback.

## 2. Orientation

Portrait and landscape. The camera follows the device until recording or streaming starts, then
locks. The detector has two Core ML exports of the same weights: `HooperDetector` (736 x 1280) and
`HooperDetectorLandscape` (1280 x 736); the app picks the one matching the frame and reads the input
size from the model description. Pan control uses the horizontal centre in either orientation.

## 3. Screens and look

- **Onboarding** (first launch, re-openable from settings): 3 pages (what it does, how it films,
  privacy), a primer before each permission (camera, microphone, local network/Bluetooth), then
  "How will you film?": Solo phone, FollowCam rig, Multi-cam.
- **Home**: large glass cards for the recording options (Record a game, Multi-cam host/join, Go live,
  Analyze a video), recent games below.
- **Camera**: Liquid Glass pills at the top (RIG, HR, AUTO, cameras, settings), viewfinder, pan arc,
  a RECORD / MULTI-CAM / LIVE mode switcher above the shutter, clips button, scoreboard pill.
- **Game report**: score, box score (PTS, REB, AST, FGM-FGA per player), multi-cam coverage, duration,
  heart rate. Player number and team are editable.
- **Settings**: rig, heart rate, stream destination, camera name, WHOOP, setup guide.
- iOS 26 minimum (Liquid Glass). SF Pro with monospaced digits; one accent (orange `#EB6414`), red only
  for REC and LIVE. Haptics on lock, loss, record, made basket.

**Analyze a video** runs the same pipeline on a clip from Photos (e.g. NBA footage for the pitch demo):
overlays, jersey numbers, scoreboard and box score, no rig and no recording.

## 4. Live stream

- HaishinKit 2.2.5 (`RTMPHaishinKit`), pinned exactly. `RTMPStream.append` takes our own raw video and
  audio sample buffers and encodes them.
- Destination: RTMP(S) server URL plus stream key, stored in the Keychain (`bbb.rtmpURL`), shown masked
  (`rtmp://host/app/***`), never logged.
- Default 720p, 30 fps, 3 Mbps, keyframe every 2 s; 1080p option. Record locally at the same time.
- LIVE badge with elapsed time and health (fps, connection); automatic reconnect with backoff.
- Optional score bug burned into the stream frames only (off by default). No boxes, rings or IDs.

## 5. Multi-cam (live on the phones)

- MultipeerConnectivity, service type `hoopergpt` (Bluetooth discovery plus peer-to-peer Wi-Fi).
  The host advertises; nearby phones list the session and tap to join; the host accepts automatically.
- Each joiner syncs its clock to the host (NTP style, 8 pings, median offset of the 5 lowest RTTs).
- Host Record / Stop drives every phone. Each phone records and saves its own clip plus a sidecar
  `<clip>.hooper.json` (session, view, device, host offset, record start in host ms, fps, size, label).
- During recording each phone sends a sighting 10 times a second (host ms, best ball box and
  confidence, player count) and a 320 px JPEG thumbnail twice a second.
- Host fusion in 100 ms slots: a slot is covered if any view saw the ball; best view by confidence
  with hysteresis (the new view must win by 0.1 for 3 slots). Live: grid of angles, which one sees
  the ball, combined coverage. Report: coverage combined vs each view alone, longest gap without the
  ball, best-angle timeline.

## 6. Game stats on the phone

Ports of the Mac pipeline's rules (`vision/stats`, `vision/numbers`), simplified for one live camera:

- **Possession**: holder = player track nearest the ball, within 1.5 box heights; a new holder must
  persist 0.2 s, a loose ball 0.5 s.
- **Shots**: hoop-relative "up" zone (4 hoop widths wide, 4 hoop heights above the rim), attempt when
  the ball comes down within 1.5 s, made when a sample is in the net or the up->down segment crosses
  the central 80% of the rim, cooldown 1.5 s. Shooter = holder before the "up" sighting.
- **Rebound**: the first new holder after a miss. **Assist**: on a made shot, the previous holder (not
  the shooter) if the pass happened within 3 s. **Points**: 2 by default; one tap on the shot toast
  turns it into a 3 or removes it.
- **Teams**: Home and Away. "Home shoots at" left/right hoop (swappable at half time) decides which team
  a made basket counts for; players inherit the team they score for and can be reassigned.
  Manual +1/+2/+3 and undo per team.
- **Jersey numbers**: Vision text recognition on the torso (rows 15-60% of the box) of up to two
  tracks per second, 1-2 digit reads with confidence >= 0.4; a number needs >= 2 reads and >= 60% of the
  vote mass for that track.
- Numbers on the report are labelled "auto" and editable. The pitch quotes only measured figures.

## 7. Round 5 on the Spark

Round 4 kept only the YouTube frames with no ball (all ball labels from the Roboflow sets). Round 5
puts the ball frames back, labelled by round 4 itself (ball precision 0.904): the auto ball labels are
dropped and replaced by round 4's ball boxes at confidence >= 0.6. Fine-tune from round 4's weights,
60 epochs, AdamW `lr0` 0.002, everything else as round 4. Compare rounds 1-5 on the fixed test set.
Ship round 5 to the app only if ball mAP50 beats round 4 (0.753) without losing ball precision below
0.85; otherwise keep round 4. The Spark rules hold: one GPU job, 48 GB cap, Slack heads-up first.

## 8. Testing

- Unit tests (simulator): ViewMapping, TrackBook, overlay model, possession, shots, box score, jersey
  votes, clock sync, fusion, message codec, stream target parsing.
- Stream end to end against a local RTMP server on the Mac (`ffmpeg -listen 1`).
- On the two phones: overlay alignment by eye (ball ring on the ball at the frame edges, after a
  rotation), tap lock, record + save, stream, multi-cam pairing and a clap test, HR strap, rig link.

## 9. Out of scope

Spark upload and offline fusion, 3D triangulation, panning the rig from several phones, accounts.

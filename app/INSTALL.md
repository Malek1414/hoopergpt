# Install HooperGPT on an iPhone

HooperGPT is the iOS app in `app/` (the Xcode target is still called `FollowCam`). There is no App
Store build: you build it on a Mac and install it on your phone. That takes about 10 minutes the
first time.

## 1. What you need

| | Requirement | Check |
|---|---|---|
| Mac | macOS with **Xcode 27** in `/Applications/Xcode.app` | `xcodebuild -version` |
| XcodeGen | generates the Xcode project from `app/project.yml` | `brew install xcodegen` |
| iPhone | **iOS 26 or newer** (Liquid Glass UI). iPhone 12 or newer recommended; the detector runs on the Neural Engine | Settings → General → About |
| Apple ID | a free Apple ID works; a paid developer account removes the limits below | Xcode → Settings → Accounts |
| Cable | USB-C / Lightning to the Mac for the first install | |
| Detector | `app/Models/HooperDetector.mlpackage` (gitignored, see step 3) | `ls app/Models` |

**Free Apple ID limits.** A free developer profile can have at most **3 sideloaded apps** on a
phone, and the install **expires after 7 days** (re-run step 6 to renew). If the phone is full, the
install fails with *"This device has reached the maximum number of installed apps using a free
developer profile"*: delete one of the listed apps first (`xcrun devicectl device uninstall app
--device <UDID> <bundle id>`, or long-press it on the home screen).

## 2. Prepare the iPhone (once)

1. **Developer Mode**: Settings → Privacy & Security → Developer Mode → on, restart, confirm.
   (The toggle appears after the phone has been connected to Xcode once.)
2. Connect the phone with the cable, unlock it, tap **Trust This Computer**.
3. Check the Mac sees it:

   ```bash
   export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
   xcrun devicectl list devices        # your phone shows as "connected", note its UDID
   ```

## 3. Get the code and the detector

```bash
git clone https://github.com/Malek1414/hoopergpt.git && cd hoopergpt
git switch app-v2                     # the v2 app (until it is merged)
```

The trained detector is not in git (it is ~40 MB of weights). Either copy
`app/Models/HooperDetector.mlpackage` from a teammate, or export it from weights on the Mac:

```bash
make app-model WEIGHTS=models/hooper_m_1280_clean100.pt    # round 4; needs models/ and data/spark/test_r1
```

Without the model the app still builds and runs, but with tap-to-track only: no automatic boxes,
jersey numbers, score or multi-cam ball coverage. The build log then says
`warning: app/Models/HooperDetector.mlpackage missing`.

## 4. Set your signing team (once per Apple ID)

`app/project.yml` is set to Malek's team (`DEVELOPMENT_TEAM: AHU398M2XY`, bundle id
`com.followcam.FollowCam`). On another Apple ID:

1. Xcode → Settings → Accounts → add your Apple ID. Your team ID is shown there
   (or `security find-identity -v -p codesigning`, the `OU=` of the certificate).
2. In `app/project.yml` set `DEVELOPMENT_TEAM` to your team ID, and change `bundleIdPrefix`
   (e.g. `com.yourname`), because a bundle id can only belong to one team.

## 5. Generate the project

```bash
cd app
xcodegen generate
```

Run this again whenever files are added or `project.yml` changes. Swift packages (HaishinKit
2.2.5 for live streaming, Logboard) download on the first build.

## 6. Build and install

**From Xcode:** open `app/FollowCam.xcodeproj`, pick your iPhone at the top, press **Run** (⌘R).

**From the terminal** (what we use; replace the UDID):

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
UDID=00008140-00124C940241801C
xcodebuild -scheme FollowCam -destination "id=$UDID" -derivedDataPath build/dd-dev \
  -allowProvisioningUpdates build
xcrun devicectl device install app --device $UDID build/dd-dev/Build/Products/Debug-iphoneos/FollowCam.app
xcrun devicectl device process launch --terminate-existing --device $UDID com.followcam.FollowCam
```

The home-screen icon is called **HooperGPT**.

## 7. First launch on the phone

1. If iOS says the developer is not trusted (launch fails with *"profile has not been explicitly
   trusted by the user"*): Settings → General → **VPN & Device Management** → your Apple ID →
   **Trust**. Open HooperGPT again.
2. Onboarding asks how you film (one phone, FollowCam rig, multi-cam, live) and asks for the
   camera. Allow it.
3. Other permissions are asked the first time they are needed: **microphone** (first recording or
   stream; deny it and clips are silent), **Photos** (saving the first clip), **Local Network** and
   **Bluetooth** (multi-cam, heart-rate strap, rig). If one was denied: Settings → HooperGPT.

## 8. Using it

| Control | What it does |
|---|---|
| Tap a player or the ball | Locks it (orange box, `LOCKED`); the rig follows it. **✕ Lock** releases it |
| **AUTO** | Auto-follow on/off: the ball, then whoever has it, then the middle of the players |
| `.5` `1×` `2×` | Zoom like the Camera app; pinch the picture or drag across the circles for any value |
| **HOME 0 – 0 AWAY** | The box score: points, rebounds, assists, FG per player; +1/+2/+3 and Undo per team; long-press a player to set the team |
| RECORD | Red button: record; clips go to Photos with sound |
| MULTI-CAM | Host a game or join one nearby (see 9) |
| LIVE | Stream to YouTube or Twitch (see 10) |
| ⚙︎ | Settings: detector scores, stream key, viewfinder, heart-rate strap, rig, WHOOP, setup guide |
| ‹ | Back to the home screen (disabled while recording or live) |

Boxes and labels are only on your screen. Recordings and the live stream are the clean camera picture.

## 9. Multi-cam (two or more phones)

Install the app on every phone (steps 2-7; each phone counts against its own 3-app limit).

1. All phones: Bluetooth and Wi-Fi **on** (no shared network or internet needed; they connect
   phone to phone). Allow **Local Network** when asked.
2. Phone A: MULTI-CAM → **Host game**.
3. Phone B: MULTI-CAM → **Join game** → tap phone A's name. It shows "clock synced" after a second.
4. Phone A presses the red button: every phone starts recording at the same moment, and stops
   together. Phone A shows each angle, which one sees the ball, and the combined ball coverage.

## 10. Live stream

1. YouTube: Studio → **Create → Go live → Stream** → copy the **Stream key**
   (server `rtmp://a.rtmp.youtube.com/live2`). Twitch: Creator Dashboard → Settings → Stream →
   Primary Stream key (server `rtmp://live.twitch.tv/app`).
2. HooperGPT → ⚙︎ → **Live stream**: paste the server and the key → **Save stream destination**.
   The key is stored in the iOS Keychain and only shown masked (`rtmp://…/live2/***`).
3. LIVE → **GO LIVE**. The badge shows `● LIVE mm:ss · fps`. The stream reconnects by itself if
   the connection drops. Optional: "Show the score on the stream".

Test without YouTube, from a Mac on the same Wi-Fi:

```bash
ffmpeg -listen 1 -f flv -i rtmp://0.0.0.0:1935/live/test -c copy test.flv
# app: server rtmp://<mac-ip>:1935/live, key test → GO LIVE; stop, then: ffprobe test.flv
```

## 11. FollowCam rig and heart rate (optional)

- **Rig**: on the laptop, `python3 software/pan_bridge.py --port /dev/cu.usbmodem*` (or `--dry-run`).
  Phone and laptop on the same Wi-Fi. ⚙︎ → Rig link → laptop IP → **Connect**. The RIG lamp and the
  pan ruler appear once linked. Wrong direction: **Invert pan direction**.
- **Heart rate**: ⚙︎ → **Connect a heart rate strap** (any Bluetooth strap, or WHOOP with Heart
  Rate Broadcast on). The ♥ pill shows the live value.

## 12. Troubleshooting

| Symptom | Fix |
|---|---|
| "maximum number of installed apps using a free developer profile" | Delete one of the listed sideloaded apps (section 1), install again |
| Launch fails, "not explicitly trusted" | Settings → General → VPN & Device Management → Trust (step 7) |
| App stops opening after a week | Free profile expired: re-run step 6 |
| No boxes at all, AUTO pill missing | The detector was not built in: add `app/Models/HooperDetector.mlpackage` (step 3), rebuild |
| Black camera | Settings → HooperGPT → Camera on; close other camera apps |
| Multi-cam doesn't find the host | Bluetooth + Wi-Fi on for both; Settings → HooperGPT → Local Network on; keep both apps open |
| GO LIVE fails | Check the key and the server; the stream must be set up (and not ended) in YouTube Studio |
| Clip not in Photos | The summary card says why; allow Photos (Settings → HooperGPT → Photos → Add Photos Only) |
| `xcodebuild` error "requires Xcode" | `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` |

Unit tests (no phone needed):

```bash
cd app && xcodebuild test -scheme FollowCam -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

# HooperGPT MCP plugin: design

Date: 2026-11-24. Status: draft for Malek's review.

## 1. Goal

Ship HooperGPT as a plugin people install by pasting one line into Claude Code or Codex.
They point it at a video of their game, say who they are, and get their stats on a public
results page with a QR code. Every use is counted, so after a few weeks Malek has real demand
numbers to take to investors.

This is a proof of demand, not the finished product. Success is measured in usage, not features.

### Success numbers (what goes in the investor deck)

| Metric | Why it matters | Target after 6 weeks |
|---|---|---|
| Games analysed (published) | Core usage | 100 |
| Unique players | Breadth | 50 |
| Repeat players (2+ games) | Retention, the number investors trust most | 20 % |
| Result page views by others | Viral loop (parents, coaches, teammates) | 3 views per result |
| QR scans | Offline spread at the gym | tracked, no target |
| Waitlist signups ("analyse my game too") | Demand from people without Claude/Codex | 100 |
| GitHub stars | Social proof only | tracked, no target |

## 2. Users

- **A. Developers and AI people who play.** Install and use it themselves.
- **C. Malek's Berlin teams and leagues.** Malek runs it for them after games and posts QR codes in the group chat.
- **B. Players, parents, coaches.** Mostly reached through A and C via the QR page. Without
  Claude Code/Codex (both need a paid plan) they join the waitlist on the results page.

## 3. User flow

```
1. Install (once)
   Claude Code:  claude mcp add hoopergpt -- uvx hoopergpt
   Codex:        codex mcp add hoopergpt -- uvx hoopergpt
   (Needs uv. If missing: curl -LsSf https://astral.sh/uv/install.sh | sh)

2. In the chat
   "analyze ~/Movies/game.mov, I'm #23 in white"

3. The AI calls the tools:
   analyze_video  -> runs locally, reports progress, returns a job id
   list_players   -> player thumbnails + jersey/team guesses
   identify       -> matches "#23 in white" (or a name, or a picked thumbnail)
   review_shots   -> shows each shot it gave to the user, user confirms or rejects in chat
   get_stats      -> final stats
   publish        -> uploads stats + optional clips, returns URL + QR code (PNG + terminal QR)

4. The user shares the link or QR. Anyone can open the page, no install.
```

First run downloads the model weights (about 50-100 MB) from Hugging Face and caches them.

## 4. Accuracy: what we can honestly promise

Measured today (`docs/RESULTS.md`, game10, human-checked by Sami):

| Step | Today |
|---|---|
| Shot attempt detection | 96 % precision (22 of 23), 0 missed |
| Made / miss | 73 % (most errors: rim-outs called makes) |
| Shooter's team | 77 % |
| **Shooter identity** | **40 %** |
| Ball detection (test set, round 5) | mAP50 0.766, precision 0.86 |

Personal stats depend on shooter identity, the weakest step. So the design does not promise
"90 % automatic". It reaches high accuracy **with the player's help**:

1. **Identify once.** The user confirms which thumbnail is them (jersey OCR + team colour do the first guess).
2. **Review their shots.** `review_shots` lists only the shots attributed to them, plus "maybe yours"
   shots by players with the same team colour near them, each with a 3-second clip or still. The user
   says "yes / no / that was a miss". Ten shots take under a minute in chat.
3. **Confidence on the page.** Results show "confirmed by player" vs "automatic" per stat.

Target: confirmed stats are what the player says they are (that is the point of confirmation), and we
**measure** automatic accuracy by logging how many automatic calls the user corrected. That correction
rate is itself a strong metric: it shows the model improving over time and doubles as training data
(only with consent, see 8).

## 5. Architecture

```
User machine                                           Free cloud
┌──────────────────────────────────────────┐          ┌────────────────────────────────┐
│ Claude Code / Codex                      │          │ Supabase (free tier)           │
│   │ MCP stdio                             │          │  Edge Function: publish,       │
│   ▼                                       │  HTTPS   │   view, waitlist (rate-limited)│
│ hoopergpt MCP server (Python, uvx)        │ ───────► │  Postgres: results, events     │
│  ├ analyze: TRACK -> NUMBERS -> STATS     │          │  Storage: clips, QR, thumbnails│
│  ├ local job store ~/.hoopergpt/jobs/<id> │          └───────────────┬────────────────┘
│  └ publish client (anon install id)       │                          │ read (anon, RLS)
└──────────────────────────────────────────┘                           ▼
                                                        Results page (GitHub Pages, static)
                                                        malek1414.github.io/hoopergpt/r/?id=<id> + waitlist
                                                        Owner dashboard  /admin (Malek only)
```

### 5.1 MCP server (`plugin/` in this repo, published to PyPI as `hoopergpt`)

- Python 3.11+, the official `mcp` SDK, stdio transport. Entry point `hoopergpt` (so `uvx hoopergpt` works).
- Reuses the existing pipeline code: `vision/track` (detector + tracker + teams), `vision/numbers`
  (jersey OCR + vote), `vision/stats` (shots, possession, engine). The court step is skipped in v1
  (it needs a manual calibration). The package vendors these modules instead of importing the repo layout.
- Device: Apple Silicon (MPS) and NVIDIA CUDA are supported. CPU works but is slow; the server warns
  with an estimate before starting.
- Limits in v1: one video, max 15 minutes, max 1080p (larger is downscaled), mp4/mov.
- Long jobs: `analyze_video` starts a background job and returns at once; `job_status` reports progress.
  This avoids MCP client timeouts on long videos.

### 5.2 Tools

| Tool | Input | Output |
|---|---|---|
| `analyze_video` | `path`, optional `team_colors`, `start`/`end` seconds | `job_id`, time estimate |
| `job_status` | `job_id` | stage, percent, ETA, errors |
| `list_players` | `job_id` | players: id, team colour, jersey guess + confidence, screen time, thumbnail path |
| `identify` | `job_id`, one of `jersey`, `description`, `player_id`, optional `name` | chosen player + why, or a short list to pick from |
| `review_shots` | `job_id`, `player_id` | shots with time, made/miss guess, confidence, still/clip path |
| `confirm_shots` | `job_id`, list of `{shot_id, verdict: mine/not_mine/made/missed}` | updated stats |
| `get_stats` | `job_id`, `player_id` | FGA, FGM, FG %, 2PT/3PT where known, minutes on court, shot timeline |
| `publish` | `job_id`, `player_id`, `display_name`, `include_clips` (default false), `blur_others` (default true) | URL, QR PNG path, QR as terminal text |
| `delete_result` | `result_id` | confirms deletion (uses the delete token stored locally at publish) |

Descriptions are written so the AI asks the user before `publish` and explains what gets uploaded.

### 5.3 Data model (Postgres)

```
results(id text pk, created_at, install_id, display_name, team_label,
        stats jsonb, shots jsonb, clip_paths text[], auto_calls int, corrected_calls int,
        model_version, plugin_version, client ('claude-code'|'codex'|'other'),
        delete_token_hash)
events(id bigserial, at, kind ('install','analyze','publish','view','qr_scan','waitlist','delete'),
       result_id null, install_id null, referrer null, country null)
waitlist(id, at, email, role ('player','parent','coach','other'), result_id null)
```

- `install_id`: random UUID made on first run, stored in `~/.hoopergpt/install_id`. No name, no email,
  no IP stored. This is how unique and repeat players are counted.
- `analyze` events are sent only if the user has not opted out (see 8). `publish` is always counted
  because publishing is the user's explicit action.
- QR codes encode `.../r/?id=<id>&src=qr` so scans are told apart from link clicks.

### 5.4 Edge Functions (the only write path)

- `publish`: validates the payload size and schema, stores the row and files, returns the id and a
  delete token. Rate limit: 10 publishes per install per day.
- `view`: records a view (and `src=qr`) when the results page loads. One per browser per result per day.
- `waitlist`: stores an email from the results page form, with double opt-in email skipped in v1
  (just the stored address, deletable on request).
- The anon key can only read `results` rows (RLS); all writes go through the functions.

### 5.5 Results page (static, GitHub Pages)

- `/r/?id=<id>`: player name, team, date, stats with "confirmed" badges, shot timeline, optional clips,
  "made with HooperGPT" plus **"Analyse your own game"** (two-line install) and **"No Claude? Join the waitlist"**.
- Mobile first (most opens come from a QR code on a phone). Hoopr branding from `site/`.
- `/admin`: Malek-only dashboard (Supabase auth, Malek's account): the success-number table from section 1,
  per day, plus the correction rate.

### 5.6 Claude Code plugin wrapper

A `.claude-plugin/plugin.json` + `marketplace.json` in the repo so people can also do
`/plugin marketplace add Malek1414/hoopergpt` then `/plugin install hoopergpt`. It bundles the same MCP
server (via `uvx hoopergpt`) plus a short skill that tells Claude the flow in section 3.

## 6. Error handling

| Situation | Behaviour |
|---|---|
| File missing / wrong format / too long | Tool error with the exact fix ("trim to 15 min with ...") |
| No GPU | Warn with an estimate, ask the user to confirm, offer `start`/`end` to analyse a part |
| Jersey not readable | `identify` falls back to team colour + thumbnails and asks the user to pick |
| No shots found for the player | Say so, offer `review_shots` for nearby same-team shots |
| Weights download fails | Retry once, then explain how to download manually |
| Publish fails / offline | Keep the result locally, `publish` can be retried later |
| Supabase free project paused (inactive 7 days) | Admin dashboard ping keeps it active; the page shows a friendly retry |

## 7. Free-only constraints (hard rule)

- PyPI, GitHub, GitHub Pages, Hugging Face (weights): free.
- Supabase free tier: 500 MB database, 1 GB storage, Edge Function invocations within the free quota.
  At ~1-2 MB per clip with clips off by default, 1 GB holds the whole proof-of-concept phase.
- No paid domain is required (GitHub Pages URL works). A domain is optional and Malek decides.
- If any limit is reached, the server stops publishing clips first, then shows a waitlist, and Malek is told.
  Nothing is ever upgraded automatically.

## 8. Privacy and legal

- The video never leaves the user's machine. Only what `publish` lists is uploaded, and the AI must show
  that list and ask before publishing.
- Youth basketball: other players are minors. Clips are off by default, and with clips on, `blur_others`
  (reusing `vision/privacy/blur.py`) blurs every face except the confirmed player. Thumbnails stay local.
- Telemetry: `analyze` events only, anonymous, opt-out with `HOOPERGPT_TELEMETRY=0`, explained in the README.
- Training data: corrections are uploaded only if the user explicitly opts in (`share_corrections: true`).
- Every result has a delete token. A simple privacy page (GDPR: what is stored, how to delete).
- **License check (blocker before the public release):** `ultralytics` is AGPL-3.0. Shipping it inside a
  public package means the plugin must be open source under AGPL-compatible terms (fine for a public
  GitHub plugin) or the detector must move to a permissive runtime (for example ONNX Runtime with an
  exported model, still verify the weights' terms). Decide this in plan task 1.

## 9. Testing

- Unit tests for each tool's input checks and the identify matcher (jersey, description, id).
- A golden test on a 60 s clip (`dev60`): fixed expected players, shots and stats within tolerance.
- MCP contract test: start the server over stdio and call every tool in order.
- Install test: `uvx hoopergpt --version` on a clean macOS and a clean Linux machine.
- Edge Function tests: schema rejection, rate limit, RLS (anon cannot write).
- Manual: one full run in Claude Code and one in Codex before launch.

## 10. Out of scope for v1

Web upload without Claude/Codex, the iOS app, live streaming, court calibration and shot charts on a
court diagram, rebounds/assists per player, multi-camera, payments.

## 11. Launch

1. Malek's own games and his teams (group C) for one week, fix what breaks.
2. Public launch: GitHub README with the two lines + a 30 s demo video, posts on LinkedIn and the
   personal Instagram ("I built a Claude plugin that scouts your game"), Claude Code plugin marketplace.
3. Weekly: export the success-number table for the investor update.

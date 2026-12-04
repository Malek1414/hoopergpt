# HooperGPT: EXIST Startup Grant idea paper (DRAFT v0.1)

> **Rough draft. Every number in this document is an estimate, not a commitment.**
> Prices, market sizes, costs, milestones and dates are first guesses from the pitch materials
> (`pitch/investor-deck`, `pitch/money-slides`, `pitch/capital-model`). They exist to make the
> draft readable and will change after pilots, mentor feedback and CODE's review.
> Nothing here is something Malek has to stick to.
>
> Items marked **[CHECK]** need a decision or a fact from Malek before submission.
> **[CHECK]** Ask CODE whether the idea paper must be in German. This draft is in English.

Applicant: Malek Hassan, CODE University of Applied Sciences, Berlin
Planned grant period (estimate): 1 April 2027 to 31 March 2028 (12 months)
Founding network: CODE University of Applied Sciences
Mentor: **[CHECK]** not confirmed yet

---

## 1. The idea in one paragraph

HooperGPT turns the phone a team already owns into a camera that follows the game, keeps the
score and builds every player's stats. A small 3D-printed pan pod (roughly €20 in parts)
replaces the head of an ordinary tripod and turns the phone to follow the ball. On the phone,
computer vision detects the ball and every player, reads jersey numbers, places each shot on a
2D court and writes a box score with points, rebounds and assists per player. Games can be
streamed live with the score on screen, so families, fans and scouts can follow from anywhere.
We start with basketball in German amateur leagues and 3x3.

## 2. The problem

- Most amateur and youth games are never filmed and never analysed. Cameras that follow the
  ball (Veo, Pixellot) cost roughly €900 to €2,000+ in hardware plus yearly subscriptions
  (source: `docs/research/competitors_pricing.md`, seen 2026-11-04).
- Without such a camera, one parent or teammate films by hand and misses the game.
- Official results in German amateur leagues usually contain only the final score. Players get
  no stats, no video and nothing to show coaches or scouts.
- Families who live far away, like Malek's own family after he moved to Germany, only get the
  score by text.

## 3. The solution and customer value

| For | What they get |
|---|---|
| Players and families | Live stream with score overlay, personal stats and highlights after every game |
| Teams and coaches | Box score, shot chart, full-game video and archive, with no extra staff |
| Leagues | Every game counted automatically, with consent handling built in |

Set-up is a phone, a tripod and the optional pod. The pod is sold at cost; the business is the
software subscription.

## 4. Innovation and what makes it different

1. **One phone does the whole job.** Competing systems need dedicated cameras (Veo, Pixellot),
   wearable or ball sensors (ShotTracker) or manual stat entry (GameChanger). HooperGPT runs
   detection, tracking and scoring on the phone.
2. **Hardware retrofit instead of a new camera.** The printed pod drives the pan axis directly
   (1:1, slew-rate limited), so any tripod with a 1/4-20 screw becomes a tracking camera.
3. **Stats, not just video.** Jersey-number reading and shot attribution turn a video into a
   per-player box score. Veo's automatic event tagging does not cover basketball today
   (source: veo.com/pricing, seen 2026-11-04).
4. **On-device model trained for one fixed sideline phone.** Training data is layered: public
   broadcast play-by-play for events, amateur single-camera streams for viewpoint, and our own
   recordings for the exact camera height and motion (`docs/ML_DATA_PLAN.md`).

Link to CODE: the project started at a CODE University hackathon (28 August 2026). It builds on
Malek's Software Engineering studies (computer vision, iOS, embedded control) and the
Entrepreneurial Bootcamp (OS_03).

## 5. Where it stands today (prototype)

Measured on a real 10-minute game and checked by hand (estimates from a small sample):

- 22 of 23 shots the system called were real shots (~96%)
- Detection accuracy ~91% (mAP50) for the model running on the phone
- ~93% of frames placed on the 2D court
- Make/miss right ~73% of the time, shooter identity ~40% (main things to improve)

Built so far: pan pod v4 (12 printed parts, firmware), iOS app (camera, tracking, pan control,
live stats), training pipeline on an NVIDIA DGX Spark, live streaming with score overlay.
Demo: https://youtu.be/iPMFK3SKGdQ · Deck: https://malek1414.github.io/hoopergpt/

## 6. Market (estimates)

| | Size (estimate) | Basis |
|---|---|---|
| Clubs in the German Basketball Federation (DBB) | ~2,000 | DBB figures, to be verified |
| Registered basketball players in Germany | ~242,000 | DBB figures, to be verified |
| US high-school basketball teams (later market) | ~36,700 | NFHS figures, to be verified |
| First target | Adult leagues and 3x3 in Germany, then U12–U16 teams at ~23 Berlin clubs | Own club list |

All market figures are rough and need checking against DBB / DOSB statistics.

## 7. Competition

| | Automatic game stats | Needs extra hardware | Price range (estimate) |
|---|---|---|---|
| Veo, Pixellot | Limited for basketball | Dedicated camera | ~€900–2,000+ plus subscription |
| ShotTracker, Hudl | Yes | Sensors / staff | High, B2B |
| Pivo, XbotGo | No, video only | Motorised mount | ~€150–400 |
| GameChanger | Typed by hand | No | Subscription |
| HomeCourt | Drills only, not games | No | Subscription |
| **HooperGPT** | **Yes** | **Optional €20 pod** | **Subscription, pod at cost** |

Honest view: sensor systems are more accurate and Veo covers more sports. HooperGPT wins on cost,
set-up time and per-player basketball stats.

## 8. Business model (estimates only)

| Plan | Price per month (estimate) | Who pays |
|---|---|---|
| Player | ~€20 | Players or parents |
| Team | ~€250 | Club or team |
| League | ~€2,000 | League or regional federation |

These prices are placeholders until pilot customers pay, and will be tested during the grant
year. Unit economics (contribution per team, customer acquisition cost, payback) will be
measured in the pilots instead of assumed.

## 9. Goals for the grant year (estimates)

| Month (estimate) | Milestone |
|---|---|
| 1–3 | Pilots with 5–10 Berlin teams; make/miss accuracy from ~73% toward ~85%; consent and GDPR flow for filming minors |
| 4–6 | Public beta on the App Store; shooter identity from ~40% toward ~70%; first paying teams |
| 7–9 | Team and family plans live; ~30 paying teams; first league conversation |
| 10–12 | ~60 paying teams; company incorporated (UG or GmbH); follow-on funding prepared (pre-seed or EXIST follow-up) |

Detailed work packages: see `02_expense_plan.md` and section 11.

## 10. Team

**Malek Hassan**, founder (grant recipient). B.Sc. Software Engineering at CODE University,
after two years of Computer Science at RWTH Aachen (2023–2026). Expected to complete 120 of 180
ECTS once his Recognition of Prior Learning (RPL) is accepted, and to graduate about one month
after the grant starts. Basketball player. Built the detection models, the iOS app, the live
stats pipeline and the pan pod. The first version of HooperGPT (FollowCam) won the CODE
Hackathon Berlin in August 2026. Earlier: software engineering intern at the Digital Factory of
African Arab International Bank (AI support assistant), SummerUP Berlin top 10 of 72 teams
(Offerprofi). Fluent in German and English.

Gaps the grant year should close: sales to clubs and leagues, and a second technical or
business co-founder for the follow-on phase.

## 11. Work plan (estimates)

| Work package | Content | Months (estimate) |
|---|---|---|
| WP1 Model quality | More labelled footage from pilot games, make/miss and shooter identity, on-device speed | 1–9 |
| WP2 App and stream | App Store release, live stream, highlights, team dashboard | 1–8 |
| WP3 Pod | Small batch of pods, assembly guide, at-cost kit | 2–6 |
| WP4 Pilots and sales | Berlin club pilots, pricing tests, first paying teams and league talks | 1–12 |
| WP5 Legal and company | GDPR for filming minors, terms, incorporation, IP check | 3–12 |
| WP6 Follow-on funding | Pre-seed or follow-on grant preparation | 9–12 |

## 12. Funding

During the grant: EXIST stipend for living costs, EXIST material costs and coaching budget
(see `02_expense_plan.md`). After the grant (estimate): pre-seed round of roughly €90–100k
(e.g. CODE Capital or angels) or growth from revenue, depending on pilot results.

## 13. Main risks

| Risk | How we handle it |
|---|---|
| Accuracy not good enough to pay for | Human veto on every shot call; more labelled footage from pilots |
| Filming minors and GDPR | Consent flow, face blurring, short retention (`docs/PRIVACY.md`) |
| Clubs slow to adopt | Free pilots, family plan with a share for the club's Förderverein |
| Single founder | Add a co-founder during the grant year; use mentor and coaching budget |

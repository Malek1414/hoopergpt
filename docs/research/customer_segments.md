# HooperGPT — Customer Segment Research

**Prepared:** November 2026
**Scope:** Who needs/benefits from HooperGPT (iPhone auto-filming + player/ball tracking + jersey OCR + score + box-score stats + highlights + clean-feed livestreaming, optional cheap pan pod on a normal tripod), beyond pro teams. Germany/EU first, US second.
**Method:** Two parallel research passes (Germany/EU; United States) using web search across federation sites (DBB, NFHS, AAU, NWBA, NIRSA, ADH, RBB), incumbent-vendor pricing pages (Hudl, Pixellot, GameChanger, BallerTV, NCSA, SportsRecruits), forums/press, and German legal commentary on KUG/GDPR for minors. Every number below is sourced; anything not independently verifiable is marked **UNVERIFIED** with the reasoning shown. No figure was invented.

---

## 1. Executive summary

HooperGPT sits at the intersection of two gaps that are large, well-documented, and currently unserved or underserved by any single product:

1. **Nobody affordable auto-films amateur basketball games with usable stats and highlights.** In the US, Hudl (and its absorbed competitor Krossover) owns the HS/club film-and-stats layer at $900–$4,900+/team/year, but it requires someone to operate a camera and an institutional budget. In Germany, the federation results system (basketball-bund.net) is 2000s-era text-only box scores with **zero video layer**, and Pixellot's fixed-install cameras have only reached 3 Landesverbände, with no German-language UI.
2. **The highest, clearest willingness-to-pay in the whole market sits in recruiting film** — US families already pay $250–$6,000+/year for recruiting-exposure platforms (NCSA, SportsRecruits) layered on top of whatever raw film they can scrape together (Hudl, BallerTV, or $30–$400 Fiverr editors), and German families chasing US college scholarships for their kids (a documented, growing pipeline — 5 Germans in ESPN's 2026 top-70 draft projection) have the same need with even less existing infrastructure.

A cheap phone-and-tripod auto-filming product that *also* produces box scores and clips attacks the expensive, labor-intensive layer that both the institutional (Hudl/Pixellot) and consumer (recruiting services, Fiverr editors) markets currently depend on humans to produce manually.

**Recommended beachhead: German adult amateur league + 3x3 clubs, sold through Landesverbände, with a built-in GDPR/KUG consent workflow as the wedge feature.** See §5 for full reasoning.

**Two follow-on segments:** (1) German-players-going-to-US-college recruiting film (highest per-user willingness to pay, small but intense, reachable via Urspring-style academies and NBBL/JBBL clubs); (2) US AAU/youth travel basketball (large, underserved by anything beyond patchy livestreaming, no incumbent stats product, Hudl's institutional sales model doesn't reach it).

---

## 2. Segment map with evidence

### Germany / EU

#### 2.1 Headline national numbers (context)
- **DBB (Deutscher Basketball Bund):** 15 Landesverbände, **1,999 Vereine/Abteilungen** (clubs) as of the 2025 DBB Factsheet, up from 1,916 in 2024. [Factsheet Basketball 5on5 2024](https://www.basketball-bund.de/content/uploads/2024/03/Factsheet_Basketball_5on5_2024.pdf); [DOSB-Bestandserhebung 2025](https://www.basketball-bund.de/wp-content/uploads/sites/2/2025/11/DOSB-Bestandserhebung-2025-neu.pdf).
- **Total DBB membership:** **≈242,344** as of the Jan 1, 2023 DOSB census, +12.4% YoY, described as an all-time high at the time. [web.de — "Deutscher Basketball: Vormarsch mit Boom..."](https://web.de/magazine/sport/basketball/deutscher-basketball-vormarsch-boom-schoenheitsfehlern-40260276). A later "~265,000" figure circulating on marketing blogs is **UNVERIFIED** (not DBB/DOSB-sourced); best anchor is ≈242,000 (Jan 2023) with a reasoned **UNVERIFIED estimate of ~250,000–270,000 for 2024/25**, extrapolated from the general DOSB membership record (29.3M in 2025 vs 28.7M in 2024, [Flashscore](https://www.flashscore.de/news/dosb-meldet-rekord-mehr-als-28-millionen-mitglieder/ARTKi9iK/)).
- DBB itself flags **gym/court capacity**, not demand, as the binding constraint on growth — directly relevant, since any filming hardware has to work in cramped, shared halls.

#### 2.2 Youth club teams (Nachwuchs)
- No national youth-team count published. Regional proof point: Oberbayern Bezirk alone grew from 11,686 to 13,069 youth players (2022→2023), still rising into 2024/25. [BBV Berichtsheft 2025](https://basketballverband-bayern.de/wp-content/uploads/2025/04/Berichtsheft-VA-2025.pdf).
- Elite federal youth leagues exist above Landesverband level: **NBBL** (U19) and **JBBL** (U16), run by the DBB; everything below is Landesverband/Bezirk-run.
- **UNVERIFIED estimate: 8,000–12,000 youth teams nationally**, reasoned from 1,999 clubs × 2–6 youth age-group teams each — not sourced to a single figure.
- Filming today: parent-run smartphones, no stats. Landesverbände already issue hall-filming guidance ("Hinweis Videoaufnahme in Hallen"), confirming filming is common enough to need rules.
- Buyer: parents (direct spend) and volunteer-run club boards, constrained by a documented **Ehrenamt (volunteer) shortage** ([Berliner Zeitung](https://www.berliner-zeitung.de/article/rekord-mitgliederzahlen-aber-zu-wenig-helfer-berliner-sportvereine-kaempfen-mit-ehrenamtsluecken-2268823)).
- JTBD: remote family viewing, memory-keeping, light recruiting film for older youth, relieving the parent currently stuck filming.

#### 2.3 School teams (Schulmannschaften, Jugend trainiert für Olympia / JtfO)
- JtfO explicitly billed as the world's largest school sports competition; basketball runs Kreisfinale → Regionalfinale → Landesfinale → Bundesfinale, age-grouped, with a dedicated wheelchair-basketball 3x3 track. [Berlin JtfO Rollstuhlbasketball 2025](https://schulportal.berlin.de/get-data/cd48d36b-a80e-4ea7-a932-949fe310085c/ausschreibungrollstuhlbasketball2025.pdf); [Brandenburg U16 Landesfinale](https://bildungsserver.berlin-brandenburg.de/fileadmin/bbb/schule/Schulkultur/jtfo/Landesfinale/Basketball/LF_BRB_BB_U16_m.pdf).
- National basketball-specific participant count: **UNVERIFIED**. Scale proxy from an adjacent sport (Futsal/DFB): ~53,000 teams nationally in regional hall championships — illustrates how large these federated school-tournament systems can get, not a basketball figure.
- Filming/stats: essentially none; schools have no sports-tech budget. Low near-term priority — greenfield but no budget holder.

#### 2.4 University/college club teams (Hochschulsport, ADH)
- ADH runs the annual **DHM Basketball** (men/women) plus **DHM 3x3** and a cup (DHP). Concrete counts: 2023 DHM men's finals drew at least 6 named teams (Würzburg, Karlsruhe, Tübingen, Köln, Bayreuth, Dresden); 2025 DHM women's Endrunde had 5 teams; DHM 3x3 2024 had capacity for 12+12 teams. [ADH 2023 results](https://www.adh.de/fileadmin/user_upload/pdf/wettkampf/ergebnisse-national/DHM/2023/DHM_Basketball_Endrunde_2023_Ergebnisse.pdf); [ADH 2025 women's results](https://www.adh.de/fileadmin/user_upload/pdf/wettkampf/ergebnisse-national/DHM/2025/Ergebnisse_DHM_Basketball__Frauen__2025_Endrunde.pdf).
- Regular campus intramural participant count: **UNVERIFIED**, likely low thousands nationally.
- Filming/stats: none beyond final scorelines. Low WTP as an institution; low near-term priority.

#### 2.5 Adult amateur leagues (Regionalliga, Oberliga, Bezirksliga, Kreisliga) — men's and women's
- League pyramid below the pro tiers (BBL/ProA/ProB): **1. Regionalliga — 53 teams in 4 groups; 2. Regionalliga — 112 teams in 9 groups; Landesliga/Oberliga — 218 teams in 13 groups**; below that, Bezirksoberliga → Bezirksliga → Bezirksklasse → Kreisliga → Kreisklasse, run by Bezirke/Kreise, not centrally published. [Wikipedia "German basketball league system"](https://en.wikipedia.org/wiki/German_basketball_league_system); [BBV Spielordnung 2021](https://basketballverband-bayern.de/wp-content/uploads/2021/08/2021-BBV-SO_Web.pdf); [RLN Spielordnung 2023/24](https://www.rln-basketball.de/images/stories/rln_pdf/2023-24/RLN-Spielordnung_2023_11_12.pdf).
- **UNVERIFIED estimate: several hundred to low thousands of teams nationally** at Bezirksliga/Kreisliga level, reasoned from 218 teams already existing one tier above at Landesliga/Oberliga.
- Women's (Damen): 1. DBBL has **14 teams** (2025/26 roster docs, [BC Marburg Kaderliste](https://bc-marburg.de/wp-content/uploads/2025/09/2526-D1-Kaderliste.pdf)); same tiered structure below it.
- Filming/stats today: **basketball-bund.net**, a legacy JSP results portal, manual text-only box-score entry by officials after the game — no video, no live tracking, no auto-highlights anywhere in the stack (a third-party scraper tool, "korb," exists purely to parse this legacy site — [PyPI](https://pypi.org/project/korb/)).
- Livestreaming: Sportdeutschland.TV (DOSB's platform) offers free streaming slots to affiliated clubs who bring their own camera — confirmed in handball ([HVW FAQ](https://www.handballwestfalen.de/fileadmin/user_upload/SD.TVxHVW_FAQ_SF.pdf)), likely available in basketball too but not directly confirmed.
- **Pixellot already has formal partnerships with 3 Landesverbände** (Bavaria/BBV, Baden-Württemberg/BBW, West-NRW/WBV) — [advanced-television.com](https://www.advanced-television.com/2024/03/11/pixellot-ai-cameras-for-bbw-basketball-wbv). Weaknesses: no German-language UI, ~$850+ hardware cost, fixed-install (not a cheap go-anywhere tripod).
- Hudl: positioned in German commentary as too expensive for small clubs and a non-EU-hosting GDPR concern — a direct opening.
- Pain points: no video+stats integration at amateur tiers; manual legacy box-score entry; Ehrenamt shortage limits who can run a camera/scorer's table.
- Buyer: club board (Abteilungsleiter Basketball) for livestream/PR use cases; individual players/parents for personal highlights.
- JTBD: opponent scouting film, club PR/sponsor content, personal highlights, remote family viewing.

#### 2.6 Women's basketball leagues in Germany
- 1. DBBL run by "Damen-Basketball-Bundesligen GmbH" (Frankfurt), now "Toyota DBBL." [Wikipedia](https://en.wikipedia.org/wiki/Damen-Basketball-Bundesliga).
- **Sporttotal signed a 10-year women's Bundesliga streaming deal** ([SportBusiness](https://media.sportbusiness.com/news/sporttotal-nets-10-year-womens-basketball-bundesliga-streaming-deal/)) — real commercial appetite exists at the top tier, but amateur women's tiers mirror men's tiers exactly, with pain points identical to §2.5 and (reasoned, UNVERIFIED) even less filming/streaming coverage at equivalent amateur levels.

#### 2.7 3x3 basketball in Germany
- **48,761 registered 3x3 profiles** in the 2025/2026 DBB Factsheet, up from ~25,058 the year before — **+94% YoY**. [DBB Factsheet 3x3 2024](https://www.basketball-bund.de/content/uploads/2024/03/Factsheet_Basketball_3x3_2024.pdf); [2026 update](https://sport-iat.de/fileadmin/user_upload/IAT-HUB/Wissen/Factsheet-Sportarten/Basketball_3x3/Factsheet_Basketball_3x3_2026.pdf).
- **NRW3x3Tour**: 16 cities, 3 weeks, **6,500 participants in 2024** (record), 150,000+ cumulative players since 1994 ([AOK Nordwest](https://www.aok.de/pp/fileadmin/bereiche/nordwest/Presse/Dokumente/2025/2025-05-13_nrw3x3tour-2025_wl_pm.pdf)).
- ING 3x3 Deutsche Meisterschaft (Dresden, 2025) feeds the FIBA 3x3 World Tour via play.fiba3x3.com, which already handles registration/stats digitally — but **zero video layer** at grassroots tour level.
- This is the **single-camera-friendliest, fastest-growing segment researched** — a half-court, one-hoop format maps almost exactly onto a single cheap pan-pod.
- Buyer: event organizers/sponsors (e.g., AOK) for the tour; individual players for personal content.

#### 2.8 Streetball/pickup and tournaments in Germany
- Explicitly characterized in German sport-science commentary as closer to youth outreach than a path to stardom ("the street plays football in Germany, not basketball"). Cities actively build/expand courts on demand (Heidelberg, Munich's FC Bayern Basketball Park, Berlin's Dreilinden). No filming/stats infrastructure exists; fully informal, self-officiated.
- Not a near-term paying segment — brand-awareness/viral-content channel at best.

#### 2.9 Wheelchair basketball / adaptive sports (RBB)
- **~2,500 players, ~130 clubs, 17 Landesverbände** under RBB/DRS/DBS; league structure: **116 teams across 16 Staffeln in 5 leagues**, top tier **RBBL has 10 teams**. [Factsheet Rollstuhlbasketball, Jan 2023](https://sport-iat.de/fileadmin/user_upload/Veranstaltungen/Steilpass_NWLS_Foerderung_2023/Poster/Factsheet_Rollstuhlbasketball.pdf).
- No filming/stats infrastructure found. Small addressable revenue; good PR/accessibility angle, not a GTM wedge. Note for product: tracking models tuned for standing players need adaptation for wheelchair play — a real technical consideration, not just a market-size one.

#### 2.10 Coaches and private skills trainers in Germany
- Superprof lists **100+ basketball instructors in Germany**, average **€27/hour**; individual rates range **€15–€75/hour**. [Superprof](https://www.superprof.de/unterrichtsangebot/basketball/deutschland/); CoachUp also lists Germany.
- Natural early-adopter/prosumer wedge: tech-savvy, individually motivated, price-insensitive relative to club boards, no procurement bureaucracy. Wants session film for client progress-tracking/marketing.

#### 2.11 German players going to US colleges — recruiting film
- Germany is mid-boom in the NBA/NCAA pipeline: ESPN's 2026 top-100 draft projections reportedly include **5 Germans in the top 70**; projections of **10 German pros in the NBA in 2026/27** (all-time high). [t-online.de](https://www.t-online.de/sport/mehr-sport/basketball/id_101303730/bald-zehn-deutsche-in-der-nba-trio-mit-chancen-beim-draft.html).
- **Urspring School** (Schelklingen) is the dominant feeder academy — founded 1998, combines Abitur-track schooling with NCAA-track training, winningest NBBL program, multiple JtfO national titles, alumni land US scholarships. [Urspringschule Basketball Academy](https://www.urspringschule.de/en/education-concepts/basketball-academy).
- Recruiting-film convention (sourced from international-player recruiting guides): 3–3.5 min highlight reel (best 4–5 plays) + full unedited game, name/grad-year/position/contact up front, no music/slow-mo ("college coaches verify what they see") — i.e., a **"coach mode"** export distinct from a social "highlight mode" is a real product requirement, not a nice-to-have.
- Buyer: parents/players — likely the **highest willingness-to-pay individual segment in the German market**, since a US scholarship is worth tens of thousands of dollars/year and even several hundred euros of filming is trivial by comparison.

#### 2.12 Parents/family watching remotely
- Directly transferable precedent from handball (same Sportdeutschland.TV infrastructure that already serves basketball at the pro tier): HVW's own marketing explicitly targets "die kranke Mutter, der im Ausland studierende Bruder, Großeltern in anderen Bundesländern" (the sick mother, the brother abroad, grandparents in other states) as streaming personas, and data shows streaming does **not** cannibalize in-person attendance — it can increase it. [HVW FAQ](https://www.handballwestfalen.de/fileadmin/user_upload/SD.TVxHVW_FAQ_SF.pdf).
- This JTBD is federation-validated at the pro/semi-pro tier; the gap is purely that grassroots/youth games have no staff to run a camera — exactly what HooperGPT's pod solves.

#### 2.13 Local streamers/media
- Found example: University of Tübingen sport-science students produce the livestream for Tigers Tübingen as a "learning by doing" project — i.e., amateur/student labor fills this gap today, not a professional streaming cottage industry (unlike the US). Comparable precedent in adjacent German sport: **Sporttotal** already runs an automated-camera subscription business for amateur **football** clubs — proof the German amateur-sport market will pay for automated cameras once positioned right, just not yet in basketball.

#### 2.14 League organizers and federations (DBB, Landesverbände)
- 15 Landesverbände, 1,999 clubs (§2.1).
- **basketball-bund.net is the single highest-leverage integration point**: legacy, manual, text-only — if HooperGPT's auto-generated box scores could feed it directly, that removes a manual step officials do by hand today, a strong institutional wedge beyond club/parent adoption.
- Federations are already actively managing filming/consent policy: Bavaria's "Hinweis Videoaufnahme in Hallen," and a DBB document titled "Anlage WNBL Videorichtlinien mit Einwilligungserklärung" (the Women's youth league ships video guidelines *with* a ready-made consent form) — both confirm federations already treat this as an operational requirement, validating a consent-workflow feature as a selling point (see §4).
- Pixellot already sells to 3 Landesverbände — any GTM into federations should assume officials will benchmark against Pixellot.

#### 2.15 Camps and academies
- Urspring School (§2.11) is the dominant named academy; tuition/boarding costs not found in public sources (**UNVERIFIED**, would need direct outreach). Beyond Urspring, no consolidated camp directory or participant count exists — **UNVERIFIED**, likely fragmented at club level (Sommercamps). Likely overlaps with §2.10 and §2.11 in buyer psychology (performance-ROI driven, price-insensitive).

#### 2.16 Adjacent sports in Germany/EU (for later expansion)

| Sport | Federation | Members/clubs | Teams/leagues | Notes |
|---|---|---|---|---|
| Volleyball | DVV | ~436,000 members (2024, Statista); historical peak 530,946 (2000) | Same Bundesliga→Regionalliga→Oberliga→Bezirksliga pyramid as basketball | Larger TAM than basketball but different camera geometry (two ends, net-level angle) |
| Handball | DHB | ~760,000 members, ~4,200 clubs (figure dated, **UNVERIFIED** precise current year) | Same pyramid; HVW already has a confirmed Sportdeutschland.TV partnership giving every affiliated club free livestream (club brings camera) | **Best adjacent-sport candidate** — proven federation-brokered streaming precedent, larger base than basketball |
| Futsal | DFB | ~53,000 teams nationally in regional hall championships (all ages/genders) | Top tier Futsal-Bundesliga: 10 teams (2025/26) | Single-camera-friendly like 3x3; huge grassroots base; requires a football-federation relationship, not basketball's |

#### 2.17 GDPR / KUG — filming minors in German youth sport (legal factor across every German youth segment)
- German image-rights law runs on **two overlapping frameworks**: §22/§23 Kunsturhebergesetz (KUG, in force since ~1907 — publication generally requires the subject's consent, narrow exceptions for incidental crowd shots) and Art. 6(1)(a)/Art. 7 GDPR (image = personal data). The exact relationship between the two is **explicitly unresolved** in German legal commentary, but practitioner consensus leans toward KUG governing publication specifically, GDPR governing processing. [Rosepartner](https://www.rosepartner.de/blog/die-einwilligung-nach-dsgvo-und-das-kunsturhebergesetz.html).
- Players/coaches/referees need **explicit** consent; pure spectators generally do not (lower expectation of image-rights protection at a public amateur match).
- **Minors:** consent of **both** parents/guardians generally required; from roughly **age 13–14** many data-protection authorities (e.g., Sachsen-Anhalt's 2019 guidance, recommending age 14 as the threshold) also expect the minor's *own* consent, based on "Einsichtsfähigkeit" (capacity to understand) — **there is no single nationally harmonized age threshold**, a genuine cross-state compliance headache. §8 SGB VIII separately requires children's own substantive agreement, not just a parent's formal signature.
- In practice, DBB/Landesverbände already issue consent templates (the WNBL video-guidelines-with-consent-form, Bavaria's hall-filming notice) and general German sport-club practice is a standard Einwilligungserklärung signed at season start.
- Real litigation risk is not hypothetical: a documented football-club case where parents' lawyers sent a formal Abmahnung (cease-and-desist) over published youth team photos.
- **Product implication:** build a structured, versioned, age-gated digital consent workflow (parent + minor co-consent, exportable/auditable, aware that thresholds vary by Landesdatenschutzbehörde) as a *core* feature, not an afterthought — this differentiates against Pixellot (no confirmed consent tooling, English-only UI) and Hudl (non-EU hosting, a second independent GDPR objection) and is a credible wedge into federations and clubs simultaneously.

---

### United States

#### 2.18 Youth club/travel teams (AAU)
- AAU is structurally decentralized across **56 geographic districts**; no national basketball-specific team/player count is published. AAU leadership describes org-wide membership (all 45+ sports) as "approaching one million" (2024); GuideStar filings show ~775,000 total annual AAU registrations org-wide. **UNVERIFIED estimate: 150,000–250,000 AAU-sanctioned basketball teams/rosters nationally**, reasoned from district scale and tournament volume, not sourced to one AAU figure. [hoopsaddict.com](https://www.hoopsaddict.com/what-is-aau-basketball/); [AAU GuideStar](https://www.guidestar.org/profile/35-6057862).
- Tools/spend: **BallerTV** is the official AAU streaming partner — $7.99–$19.99/month ($96–$240/yr); filmed 350,000+ youth games in 2021 ([Sportico](https://www.sportico.com/business/tech/2021/youth-sports-streaming-ballertv-nextpro-acquisition-1234640828/)). GameChanger: free coaching tier, $39.99–$99.99/yr individual, $199–$449.99 team/season pass. Many clubs rely on a parent with a phone on a tripod, or pay a freelancer $50–$300/tournament.
- Pain points: BallerTV coverage inconsistency despite payment; no volunteer to film every game; shaky low-angle film not useful for recruiting; stats almost never tracked beyond the scoreboard.
- WTP: families already spend $150–$300/yr on video access plus $1,000–$3,000+/season in club fees/travel — a sub-$200/season tool that also produces usable film+stats is a plausible add, not a new budget line.
- Buyer: parent (video/streaming access) and club director (official tournament vendor contracts).
- JTBD: recruiting film (dominant from ~U14 up), development, remote viewing, social clips.
- Minors/COPPA applies to under-13 data/video.

#### 2.19 US high school basketball (critical segment — Hudl is the incumbent to design around)
- NFHS 2023-24 Participation Survey: **18,587 boys' teams, 18,090 girls' teams**; total US HS athletics participation hit a record **8,062,302** in 2023-24. [NFHS](https://nfhs.org/stories/participation-in-high-school-sports-tops-eight-million-for-first-time-in-2023-24); [full PDF](https://assets.nfhs.org/umbraco/media/7213111/2023-24-nfhs-participation-survey-full.pdf).
- **Hudl pricing** (official, [hudl.com/pricing/high-school](https://www.hudl.com/pricing/high-school)): Silver $900/team/yr ($650 additional team), Gold $1,600/yr ($1,100 additional), Platinum $3,300/yr ($2,100 additional); **Hudl Assist** (human stat breakdowns) adds $1,500–$4,000/program/yr on top.
- **Hudl penetration:** marketing claims 98–99% of US high schools; independent analysis cites 90–95% in football specifically; 230,000+ teams, 8M users, ~$210M ARR, football+basketball ~68% of revenue ([youthsportsbusinessreport.com](https://youthsportsbusinessreport.com/exclusive-how-hudl-built-americas-largest-amateur-sports-media-platform-with-adam-gouttierre-vice-president-of-media-at-hudl/)). **Krossover**, the former #1 standalone basketball-stats competitor, was acquired by Hudl in 2019 and folded into Hudl Assist — there is currently **no major independent basketball-stats competitor to Hudl** in the US HS market.
- **Pixellot**: no transparent public pricing; real examples ~$3,500 first camera + $2,000–$3,000/yr school license (one district), other sources from ~$849; 7-year/$80M contract extension with PlayOn!/NFHS Network targeting 20,000+ installs, 7,000+ HS already equipped a few years ago.
- **NFHS Network**: fan subscriptions $69.99–$79.99/yr (~$10.99/mo); revenue-share returns $20–$45/annual pass sold back to schools; $200M NFHS investment gave 2 free Pixellot cameras (normally ~$9,000 each) to 19,000+ high schools; $25M+ distributed back to schools/associations to date.
- Pain points: filming is a staffing burden, shaky handheld video is near-worthless for review, small gyms constrain tripod placement, coaches want both full game film (for scouting) and short highlights (for recruiting) and producing both manually is costly.
- WTP: programs already pay $900–$4,900+/team/yr to Hudl, $2,000–$9,000+ per Pixellot install, families pay $70–$80/yr just to watch on NFHS Network.
- Buyer: Athletic Director (institutional contracts); coaches within AD budget; parents for fan-access tools.
- JTBD: scouting opponents (primary Hudl use case via film exchange between programs), recruiting film, development, program/social stats, remote viewing, state-association broadcast revenue.
- NIL: over half of state HSAAs now allow some HS NIL activity, nearly always requiring parental co-signature and sometimes school IP consent/time limits tied to eligibility — a secondary, emerging legal factor.

#### 2.20 College club/intramural basketball (non-varsity)
- NIRSA-affiliated programs serve an estimated **7M college students, ~5.5M regular recreational-sports participants** nationally ([NIRSA](https://nirsa.net/)); basketball is consistently one of the most popular intramural sports. **UNVERIFIED estimate: low hundreds of thousands of intramural/club basketball participants.**
- Near-greenfield: essentially zero paid film/stats tooling exists for this segment. Low urgency (non-recruiting), low near-term priority, but genuinely unserved.
- Buyer: campus recreation department (if any) or informal club organizers. JTBD: social content/bragging rights only.

#### 2.21 Adult amateur/rec leagues (YMCA, city rec, private)
- Highly fragmented, no national count. Verified pricing examples: YMCA leagues **$50–$150/player/season** (e.g., Joliet YMCA $100–$150, or $250–$300/team + $25 non-member fee); private leagues **$200–$500+/team or player/season**. [Asbury Seminary aggregation](https://dev.asburyseminary.edu/manual/how-much-does-it-typically-cost-to-join-an-adult-recreationa-yf9w.html).
- Essentially no film/stats tooling in use today; league operators use scheduling apps (TeamSnap, LeagueApps) for logistics only.
- Buyer: **individual adult player** (self-funded hobby spend), unlike every youth/HS segment where an AD/club/parent decides.
- JTBD: pure social/ego content, casual stat-keeping, zero recruiting/scouting use case.

#### 2.22 Women's basketball (youth/HS/amateur) in US
- NFHS girls' basketball: **18,090 teams**, nearly matching boys' 18,587 — a dramatic closure from 1971-72 (294,015 girls in all sports combined). AAU/travel structure mirrors boys' side (56 districts, no national basketball-specific count). USA Basketball notes 2025 Women's 3x3 program alumni made up 20%+ of that year's WNBA Draft class.
- Tools/pain points/buyer: functionally identical to §2.18/§2.19 (same Hudl/GameChanger/BallerTV/NFHS Network footprint, no girls'-specific pricing tier anywhere); one difference flagged in recruiting-industry marketing visibility is that fewer freelance highlight editors appear to market specifically to girls' basketball vs. boys'/football (**UNVERIFIED** as a differentiated gap, but consistent with general marketing-visibility skew).

#### 2.23 3x3 basketball in US
- No standalone national participation database. Elite pipeline is small: 2025 USA 3x3 U18 National Tournaments had **13 men's + 8 women's teams**; 2018 Women's 3x3 Nationals had 12 teams/48 players. Grassroots 3x3/streetball is much larger but uncounted — see §2.24 (Gus Macker) as the closest mass-participation proxy.
- No dedicated 3x3-specific commercial filming/stats product found — **largely unserved**, and structurally the easiest format for HooperGPT's tracking (single half-court, single hoop) since 5v5 tools like Hudl/GameChanger don't map cleanly onto 3x3 scoring/pace.
- Buyer: tournament organizers/grassroots promoters. JTBD: content/social + event livestreaming, not recruiting (FIBA 3x3 eligibility is ranking-based).

#### 2.24 Streetball/pickup/grassroots tournaments in US
- **Gus Macker** tour: since 1987, **972 tournaments, 2.2M+ total players, 23M+ spectators**; flagship Belding, MI event draws ~5,100 teams/20,400 players; smaller stops draw 200–500 teams. [Gus Macker history](https://www.evesun.com/news/stories/2023-07-07/38601/Gus-Macker-returns-for-its-26th-year-this-weekend). Unstructured pickup basketball has no count at all.
- Essentially zero paid video/stats tooling — the most informal, lowest-monetization segment researched. Not a near-term B2B segment; a consumer self-pay / brand-awareness channel at best.

#### 2.25 Wheelchair basketball/adaptive sports (NWBA)
- NWBA's current site: **~3,000 members, 225+ teams, 42 states** ([nwba.org/about](https://www.nwba.org/about)); other sources show variance (181–229 teams depending on year/source) — treat the ~3,000/225+ figure as the current best citation.
- No evidence of NWBA-specific video/stats tooling. Small (225 teams vs ~18,500 HS boys' teams alone) — low near-term priority, meaningful accessibility/goodwill angle; same tracking-model caveat as the German RBB segment (§2.9).

#### 2.26 Scouts and recruiting services (key segment — strongest WTP signal in the whole study)
- **NCSA**: no published pricing (sales-call gated); independent sources converge on **$1,500–$4,200/yr**, top tiers reportedly $6,000+; contracts often run the full HS career, billed monthly ($50–$200/mo), access lost at graduation. [getrecruited.college](https://getrecruited.college/how-much-does-ncsa-cost).
- **SportsRecruits** (NCSA's lower-cost sister company): Pro tier **$399/yr or $99/mo**; ~500,000 athlete profiles, 11,000+ college programs, 2.2M coach profile views in H1 2024 — a concrete scale signal: **roughly half a million US athletes maintain a paid-adjacent recruiting profile on this one platform alone**.
- **FieldLevel**: $348–$948/yr. **Recruit Spotlight**: one-time $297. Boutique consultants: $3,000–$5,000/yr (**UNVERIFIED** precise figure, widely repeated).
- **Hudl's recruiting tooling** is bundled into the base subscription most HS athletes already have; 90%+ of Division I programs reportedly use Hudl to *scout*, functionally forcing athletes to stay on Hudl to remain visible regardless of other paid services.
- **Fiverr freelance highlight editors**: clear tiers, $30–$50 basic, $50–$100 mid, $100–$200 recruiting-focused with stat/GPA overlays, $200–$400 premium (3-day turnaround); several explicitly advertise editing footage sourced from Hudl, Veo, Trace, BallerTV, SportsRecruits — confirming freelance editors are a *downstream* layer on top of whatever raw film the family already produced.
- WTP: **$250–$6,000+/year** for exposure/profile services alone, on top of separately sourced raw film — this is upstream of HooperGPT's opportunity (families already demonstrably pay for the layer HooperGPT would make unnecessary to source manually).
- Buyer: parent. JTBD: 100% recruiting for scholarships. Minors/COPPA + extensive personal-data collection (academic records, contact info, video) are a real factor for any adjacent recruiting-profile feature.

#### 2.27 Private skills trainers/coaches in US
- No national database (atomized gig-economy market). Pricing: **$50–$200+/hour** solo; **$20–$50/hour/athlete** group; real examples $75–$150/hr depending on credentials (ex-pro/D-League trainers at the top). [teachme.to](https://teachme.to/blog/how-much-do-basketball-lessons-cost-in-2026).
- Rarely use any dedicated video/stats tool beyond an occasional phone clip. Unserved by team-oriented tools (Hudl etc. assume full-team/full-game context). WTP: plausible $20–$50/month trainer-facing tool for auto-capturing drill sessions for client retention/marketing — **UNVERIFIED** but directionally reasonable given $50–$150+/hr session economics.
- Buyer: the trainer (small-business tool) or secondarily the paying parent. JTBD: development evidence + trainer's own marketing content.

#### 2.28 Camps and academies in US
- No aggregate national count; **IMG Academy** is the highest-profile anchor. Pricing: weekend clinics $500–$1,500; one-week intensives $2,000–$4,000+; full boarding tuition ~$64,000–$96,000/yr (not a "camp" purchase, shows category ceiling). Smaller regional camps plausibly $50–$300/day (**UNVERIFIED** for basketball specifically, consistent with general youth-camp norms).
- High-end academies have in-house production; mid-market camps have none and would value easy highlight capture for marketing/parent retention.
- Buyer: camp/academy director (B2B, marketing-value purchase) or parent. JTBD: development evaluation, camp marketing content, parent engagement, light recruiting value for older academy programs.

#### 2.29 Local streamers/media
- NFHS Network is the dominant national aggregator (see §2.19); parallel local/regional media (prep-sports press, independent streamers, booster volunteers) exists with no comprehensive count. Georgia HS brought in ~$142,000 in one year of NFHS Network subscription revenue (top state), California ~$109,000. Individual volunteer streamers lack Pixellot-level production value, widening the gap between equipped and unequipped schools.
- Buyer: school/AD (NFHS Network contract) or the independent outlet itself (ad/subscription monetization). JTBD: broadcasting revenue, remote viewing, local content supply.

---

## 3. Competitive/incumbent landscape (cross-cutting)

| Incumbent | Market | Price | What it does / doesn't do |
|---|---|---|---|
| **Hudl** (+ absorbed Krossover) | US HS/club, dominant | $900–$4,900+/team/yr (+ Assist add-on) | Film exchange, analysis, recruiting visibility; requires institutional budget + someone to film; non-EU hosting (GDPR friction in DE) |
| **Pixellot** | US (NFHS Network deal) + DE (3 Landesverbände: Bavaria, Baden-Württemberg, NRW/West) | ~$850–$9,000+ hardware/install + annual license | Fixed-install auto-camera; no German UI; not a cheap go-anywhere tripod pod |
| **GameChanger** | US youth/HS, fan-facing | Free coach tier; $40–$450/season fan tiers | Scoring/stats app, not a filming/auto-tracking system |
| **BallerTV** | US AAU/youth tournaments | $96–$240/yr | Livestreaming only, inconsistent coverage, no stats/highlights |
| **NCSA / SportsRecruits** | US recruiting | $250–$6,000+/yr | Exposure/profile hosting; depends entirely on family sourcing raw film elsewhere |
| **Sporttotal** | DE amateur football (adjacent) | Not found, but proven subscription model exists | Automated-camera precedent for German amateur sport — proof of willingness to pay once basketball-specific |
| **Sportdeutschland.TV** | DE amateur sport (via Landesverbände) | Free streaming slot, club brings camera | Validates remote-family-viewing JTBD at federation level; no camera/stats layer |
| **basketball-bund.net** | DE official results | Free (federation infra) | Manual, text-only box scores; zero video; highest-leverage integration target |

---

## 4. Ranking methodology and results

Segments ranked on four axes: **pain intensity** (how acute/unserved is the problem today), **willingness to pay** (direct evidence of spend on adjacent services), **ease of reach from Berlin** (can the founder realistically sell into this with no local US presence), and **fit with what HooperGPT does today** (auto-film + track + stats + highlights + livestream, no custom hardware beyond a cheap pod).

| Rank | Segment | Pain | WTP | Reach from Berlin | Product fit | Notes |
|---|---|---|---|---|---|---|
| 1 | **DE adult amateur leagues + 3x3 clubs (via Landesverbände)** | High (legacy box-score system, no video, Ehrenamt shortage) | Medium-high (Pixellot already sold to 3 Landesverbände at higher price points) | **Very high** — home turf, German-language, in-person reachable | Very high — 3x3's single-camera format is close to ideal | Beachhead |
| 2 | **DE players recruiting to US colleges (Urspring/NBBL/JBBL)** | High (scholarship stakes, little existing infra) | **Highest of any segment researched** (scholarship value) | High — small, named academies, reachable | High, needs "coach mode" export | Follow-on #1 |
| 3 | **US AAU/youth travel basketball** | High (BallerTV inconsistent, no stats, no film ownership) | Medium-high ($150–$300/yr already spent on video access alone) | Medium — remote market, decentralized (56 districts), no single buyer | High | Follow-on #2 |
| 4 | US scouts/recruiting-services layer (NCSA/SportsRecruits ecosystem) | High | **Very high** ($250–$6,000+/yr) | Low-medium — requires US sales motion, competitive/entrenched | Medium — HooperGPT would need a recruiting-profile layer, not just filming | Later expansion, not beachhead (too far from current reach) |
| 5 | US high school basketball | Medium (Hudl already serves this, but expensively/institutionally) | High (institutional budgets exist) | Low — Hudl's 90–99% penetration, AD procurement cycles, no Berlin presence | High | Large but defended; attack via underserved programs later |
| 6 | DE private trainers / US private trainers | Medium | Medium-high relative to session price | High (DE) / Low (US) | Medium — single-session, not full-game | Good early-adopter/prosumer wedge in DE specifically |
| 7 | DE parents/remote family viewing | Medium (validated JTBD, no product yet) | Medium (consumer subscription-level) | High | High, but needs a camera already present (chicken-and-egg with §1) | Natural attach-on to beachhead, not standalone GTM |
| 8 | Adjacent sport: handball (DE) | Medium | Medium (federation-brokered) | High | Medium — larger court geometry change | Best adjacent-sport expansion, after basketball traction |
| 9 | US college club/intramural, US adult rec, streetball/pickup (DE+US), wheelchair/adaptive (DE+US), school teams (DE), university sport (DE) | Low-medium | Low | Varies | Medium | Long tail — real but small/diffuse, low urgency, no clear institutional budget holder |

---

## 5. Recommended beachhead and follow-ons

**Beachhead: German adult amateur basketball leagues (Bezirksliga/Kreisliga/Oberliga) and 3x3 clubs, sold through Landesverbände, led with a GDPR/KUG-compliant consent workflow as the differentiating feature.**

Why: this is the one segment where (a) the founder has home-market reach and language advantage, (b) an incumbent (Pixellot) has already proven Landesverbände will pay for automated cameras, meaning the market education is partly done, (c) the existing official infrastructure (basketball-bund.net) is so primitive that any video+stats layer is a clear upgrade, not a hard sell against a good incumbent, and (d) KUG/GDPR consent handling is a real, unsolved pain point federations are already managing manually (WNBL's bundled consent form, Bavaria's hall-filming notice) — turning a compliance burden into a product feature is a defensible wedge Pixellot and Hudl do not currently offer. 3x3's explosive growth (+94% YoY to 48,761 registered profiles) and single-camera-friendly format make it the fastest, cheapest entry point within this beachhead.

**Follow-on #1: German players recruiting to US colleges**, reached via named academies (Urspring) and elite youth leagues (NBBL/JBBL). Smallest segment in absolute numbers but the single highest per-user willingness to pay identified in either market (scholarship stakes), and requires only a "coach mode" export feature on top of the beachhead product — low incremental build cost, high margin, strong word-of-mouth potential given how concentrated and visible this community is (documented talent boom, 5 Germans projected in ESPN's 2026 top-70).

**Follow-on #2: US AAU/youth travel basketball.** Large (plausibly 150,000–250,000 teams, UNVERIFIED but directionally well-supported), demonstrably already spends $150–$300+/year per family on inferior video-only solutions (BallerTV) with zero stats, and is structurally unreachable by Hudl's institutional AD-procurement sales model — meaning HooperGPT's consumer/club-direct model (not requiring a $900+/year institutional contract) fits this segment's buying behavior better than it fits US high schools. Requires a US go-to-market motion eventually, but can be approached via a handful of large AAU club organizations rather than 56 fragmented districts at once.

---

## 6. Bottom-up market size (stated assumptions, UNVERIFIED flagged)

All figures below are **illustrative, bottom-up sizing exercises**, not verified TAM claims. Every multiplier is stated; replace with real data (ideally sourced directly from DBB, AAU, or BallerTV/GameChanger, who likely hold proprietary registration numbers not public anywhere found in this research) before using in a pitch deck as a hard number.

### 6.1 Beachhead: German adult amateur leagues + 3x3

- Verified team counts one tier above the beachhead: Regionalliga (53+112=165 teams) + Landesliga/Oberliga (218 teams) = **383 teams** confirmed in public Spielordnung documents.
- Below that (Bezirksliga/Kreisliga, where most of the beachhead volume sits): **UNVERIFIED, estimated 1,000–3,000 teams nationally** — reasoned from the shape of the pyramid (roughly 2–5x team count per tier moving down, applied to the 383 confirmed teams one tier up); treat this range as a planning assumption, not a fact.
- 3x3: **48,761 registered profiles** (verified, DBB Factsheet) is a hard floor for individual reachable players in this format alone.
- **Illustrative paid-seat calculation:** if 1,500 adult amateur teams (midpoint of the UNVERIFIED range) adopt HooperGPT at a club level at, say, €300–€600/season (a planning assumption, roughly in line with what a Verein already spends on referee fees for a season, not sourced to any HooperGPT pricing decision), that is **€450,000–€900,000/year addressable within this single beachhead tier alone**, before 3x3 event/individual-player revenue or federation-level deals are added. This is a planning exercise, not a verified figure — the 1,500-team midpoint and the €300–€600 price point are both assumptions stated explicitly for transparency, not sourced data.

### 6.2 Follow-on #1: DE→US recruiting film
- Small N (plausibly low hundreds to low thousands of DE players/year genuinely pursuing US college basketball — **UNVERIFIED**, no source found for an exact annual figure; reasoned from Urspring being described as the dominant single feeder school plus NBBL/JBBL's limited roster sizes). At a plausible **€500–€1,500/season** price point (reasoned against US recruiting-service pricing of $250–$6,000+/yr, scaled down since this is a film-production add-on, not a full exposure platform), this is a small-revenue, high-margin, high-word-of-mouth segment rather than a volume play.

### 6.3 Follow-on #2: US AAU
- **UNVERIFIED estimate: 150,000–250,000 AAU basketball teams/rosters nationally** (stated in §2.18, reasoned from AAU's org-wide ~1M-member, 56-district scale, not sourced to a single AAU basketball-specific figure). At even a small single-digit-percent adoption rate and a $150–$300/season family-level price point (anchored to what families already spend on BallerTV+GameChanger today, per §2.18), this segment's revenue ceiling is an order of magnitude larger than the German beachhead — but requires a US sales motion the founder does not yet have, which is why it is ranked as a follow-on, not the beachhead.

**Overall conclusion on sizing:** the German beachhead is modest in absolute market size (low-to-mid six figures to perhaps seven figures annually, on the stated assumptions above) but matches the founder's reach and the market's readiness (Pixellot precedent, primitive incumbent infra, real compliance pain). The US segments (AAU, and especially the $250–$6,000+/yr recruiting-services layer) are an order of magnitude larger in dollar terms but require US market presence the founder does not currently have — consistent with the brief's own sequencing (Germany/EU first, US second).

---

## 7. Open research gaps (recommend direct outreach, not further public search)

- Exact national Bezirksliga/Kreisliga team counts in Germany (not centrally published by any single source found).
- AAU's basketball-specific national team/player count (AAU publishes only org-wide, all-sport totals).
- NIRSA's basketball-specific intramural participant count (NIRSA publishes only aggregate recreational-sports totals).
- Urspring School and comparable DE academy tuition/participant numbers.
- Confirmed current-year DHB (handball) and precise current DVV (volleyball) membership figures (both had conflicting or dated figures across sources).
- Direct DBB/Landesverband or BallerTV/GameChanger registration data, which likely exists internally but was not published anywhere found in this public-source research pass.

---

## Sources (consolidated)

**Germany/EU:** basketball-bund.de Factsheets (3x3, 5on5) and DOSB-Bestandserhebung 2025; web.de DBB membership article; Wikipedia "German basketball league system"; RLN/BBV/BVRP Spielordnungen and Ausschreibungen; ADH (adh.de) DHM/DHP results archives; JtfO Landesfinale/Kreisfinale Ausschreibungen (Berlin, Brandenburg, Niedersachsen, Rheinland-Pfalz); Rollstuhlbasketball.de / sport-iat.de Factsheet Rollstuhlbasketball; Rosepartner, ferner-alsdorf.de, Datenschutz-Notizen, LfD Niedersachsen, Baden-Württemberg Datenschutzbeauftragter (KUG/DSGVO commentary); FVM, SFV, HTV, BBV club-level image-rights templates and case examples; advanced-television.com and hudl.com (Pixellot/Hudl in DE); SportBusiness and Handballverband Westfalen FAQ (Sportdeutschland.TV); Urspringschule site; t-online.de / ran.joyn.de (DE NBA/NCAA pipeline); Superprof.de / CoachUp.com (trainer pricing); DVV/Statista, DHB, DFB Futsal (adjacent sports); Flashscore/DOSB (national membership record).

**United States:** NFHS 2023-24 Participation Survey (nfhs.org); hoopsaddict.com and AAU GuideStar filings; Sportico and thestreamable.com (BallerTV); gc.com/pricing (GameChanger); hudl.com/pricing/high-school and youthsportsbusinessreport.com (Hudl penetration/revenue); hudl.com/blog (Krossover acquisition); districtadministration.com and pulse2.com (Pixellot); multiple district news items (NFHS Network); NIRSA.net; asburyseminary.edu (adult rec league pricing); bluestarmedia.org and SwishAppeal (3x3); evesun.com (Gus Macker); nwba.org and Wikipedia (NWBA); getrecruited.college and collegevine.com (NCSA/SportsRecruits pricing); Fiverr listing samples (freelance highlight editors); teachme.to and lessons.com (private trainer pricing); oembed.org (IMG Academy pricing); Vanderbilt Law Review and South Carolina Law Review (HS NIL for minors).

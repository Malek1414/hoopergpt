# The shot list for the redo: every piece anchored to a word in captions.json, timed inside from the same words.
#   python3 shots.py visuals   -> edits/devday-berlin/visuals.json (+ shots.json with each card's planned span)
#   python3 shots.py render    -> renders every piece (timings from plan.json when it exists) into edits/.../images/
import json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
EDIT = os.path.expanduser("~/Desktop/Projects/hoopergpt/edits/devday-berlin")
caps = json.load(open(f"{EDIT}/captions.json"))
TOK = caps["words"] if isinstance(caps, dict) else caps
norm = lambda s: re.sub(r"[^\w']", "", s).lower()
DUR = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f"{EDIT}/cut.mp4"],
                           capture_output=True, text=True).stdout)


def at(text, near):
    """Index of the token spelled `text` closest to `near` seconds."""
    c = [i for i, t in enumerate(TOK) if norm(t["text"]) == norm(text)]
    if not c:
        sys.exit(f"no word {text!r}")
    return min(c, key=lambda i: abs(TOK[i]["start"] - near))


def T(text, near):
    return TOK[at(text, near)]["start"]


def nth(i):
    return sum(1 for t in TOK[: i + 1] if norm(t["text"]) == norm(TOK[i]["text"]))


# (id, composition, anchor word, ~time, layout, props(start) -> dict)
P = lambda s, x: round(x - s, 3)
SHOTS = [
    ("s01-route", "Route", "Hi", 0.0, "box", lambda s: dict(
        tArc=P(s, T("moved", 2.0) - 0.2), tLand=P(s, T("Germany", 2.4) + 0.45), from_="photos/team2018.jpg", to="photos/aachen2023.jpg",
        fromYear="2018", toYear="2023")),
    ("s02-games", "Stack", "After", 6.44, "box", lambda s: dict(photos=[
        dict(src="photos/arena2020.jpg", at=P(s, T("big", 6.64)), label="2020", w=820),
        dict(src="photos/night2019.jpg", at=P(s, T("score", 8.28)), label="2019", w=860),
        dict(src="photos/dribble2020.jpg", at=P(s, T("text", 8.84) + 0.2), label="2020", w=860)],
        dimAll=P(s, T("never", 10.64)))),
    ("s03-tried", "Tried", "tripod", 12.10, "box", lambda s: dict(tHand=P(s, T("Filming", 13.88) - 0.1))),
    ("s04-price", "ProofPrice", "camera", 16.68, "box", lambda s: dict(font=42, hits=[dict(n=5, find="instead of a €2,000+ Veo/Pixellot unit.", at=P(s, T("2,000", 19.44)))])),
    ("s05-built", "Built", "Then", 22.34, "box", lambda s: dict(tSwap=P(s, T("camera", 27.46)), appFrom=0)),
    ("s06-codex", "ProofCodex", "OpenAI's", 30.18, "box", lambda s: dict(font=34, hits=[dict(n=662, find="Created app/FollowCamApp/Screens/GameReportView.swift: 156 lines", at=P(s, T("wrote", 32.62)))])),
    ("s07-hero", "Hero", "This", 34.82, "scene", lambda s: dict(clean="ther_clean.mp4", boxes="ther_boxes.mp4", from_=0.5, tags=[])),
    ("s08-every", "Hero", "every", 37.42, "scene", lambda s: dict(clean="game_clean.mp4", boxes="game_boxes.mp4", from_=3, frame="card", aspect=0.8,
        tags=[dict(text="a box on every player", at=P(s, T("box", 38.54)))])),
    ("s09-stats", "ScreenF", "reads", 40.92, "scene", lambda s: dict(items=[
        dict(src="dash_score.mp4", at=0, aspect=1920 / 900),
        dict(src="dash_table.png", at=P(s, T("Each", 43.06)), aspect=920 / 620)],
        tags=[dict(text="keeps the score", at=P(s, T("score", 42.82))), dict(text="each player's points", at=P(s, T("points", 44.56)))])),
    ("s10-live", "Live", "now", 48.24, "scene", lambda s: dict(tPhone=P(s, T("this", 52.48)), clean="ther_clean.mp4", boxes="ther_boxes.mp4", from_=8)),
    ("s11-sammy", "ProofSammy", "checked", 54.76, "scene", lambda s: dict(hits=[
        dict(n=198, find="Sami reviewed every shot the pipeline called on the 10 minute game10 clip", at=P(s, T("checked", 54.76))),
        dict(n=204, find="22 real of 23 called", at=P(s, T("22", 57.36)))])),
    ("s12-ball", "ProofBall", "when", 61.40, "scene", lambda s: dict(hits=[dict(n=9, find="ball: precision 0.904", at=P(s, T("90.4", 63.44)))])),
    ("s13-cologne", "Clip", "I'm", 66.24, "box", lambda s: dict(src="cologne.mp4", from_=0, tag="Cologne · 2023", tagAt=0.5)),
    ("s14-home", "Live", "sees", 69.06, "box", lambda s: dict(tPhone=99, solo=True, clean="ther_clean.mp4", boxes="ther_boxes.mp4", from_=2)),
    ("s15-shot", "HeroPanel", "Not", 72.18, "box", lambda s: dict(clean="aachen_clean.mp4", boxes="aachen_boxes.mp4", from_=7.4, tags=[])),
    ("s16-back", "RouteBack", "with", 75.50, "box", lambda s: dict(tArc=P(s, T("HooperGPT", 77.38)), tLand=P(s, T("them", 79.16) + 0.15), reverse=True,
        from_="photos/jersey2026b.jpg", to="photos/team2018.jpg", fromYear="2026", toYear="2018", fromCity="Germany", toCity="Cairo")),
    ("s17-dream", "Clip", "something", 80.92, "box", lambda s: dict(src="alone2024.mp4", from_=0, tag="Aachen · 2024", tagAt=0.6)),
    ("s18-mystats", "ScreenP", "get", 86.22, "box", lambda s: dict(items=[dict(src="dash_table.png", at=0, aspect=920 / 620)],
        tags=[dict(text="my own stats", at=P(s, T("stats", 86.82)))])),
    ("s19-vote", "HeroPanel", "Vote", 88.70, "box", lambda s: dict(clean="ther_clean.mp4", boxes="ther_boxes.mp4", from_=17.8, tags=[])),
    ("s20-everyone", "Stack", "everyone", 94.42, "box", lambda s: dict(photos=[
        dict(src="photos/team2018.jpg", at=0.05, label="Cairo · 2018", w=860),
        dict(src="photos/group2020.jpg", at=P(s, T("family", 95.36)), label="2020", w=860)])),
]
LEAD = 0.1  # a cut-in card is whole this long before its word (plan.py CARD_LEAD_S)


def spans():
    """[(id, start, end)] from plan.json when planned, else the estimate (word - LEAD, to the next card)."""
    plan = f"{EDIT}/plan.json"
    out = []
    starts = [TOK[at(w, near)]["start"] - LEAD for _, _, w, near, _, _ in SHOTS]
    starts[0] = 0.0
    for k, sh in enumerate(SHOTS):
        out.append([sh[0], max(0.0, starts[k]), starts[k + 1] if k + 1 < len(SHOTS) else DUR])
    if os.path.exists(plan):
        cards = json.load(open(plan)).get("cards", [])
        byid = {}
        for c in cards:
            src = (c.get("anim") or {}).get("props", {}).get("src") or c.get("src") or ""
            m = re.search(r"(s\d\d-[\w-]+)\.mp4", src)
            if m:
                byid[m.group(1)] = (c["start"], c["end"])
        for o in out:
            if o[0] in byid:
                o[1], o[2] = byid[o[0]]
    return out


def visuals():
    sp = {i: (a, b) for i, a, b in spans()}
    vis = []
    for sid, comp, w, near, layout, _ in SHOTS:
        i = at(w, near)
        a, b = sp[sid]
        beat = {"word": TOK[i]["text"], "nth": nth(i), "kind": "anim", "type": "video_card",
                "props": {"src": f"images/{sid}.mp4", "enter": {"kind": "cut", "dur": 0}, "exit": {"kind": "cut", "dur": 0},
                          "ambient": "still"},
                "hold_s": round(b - TOK[i]["start"] + 0.12, 3)}
        if layout == "scene":
            beat.update(layout="scene", transition_in="cut", transition_out="cut", box=[0, 0, 99.9, 100])
            beat["props"]["size"] = [1920, 1080]
        else:
            beat["props"]["size"] = [1200, 1000]
        vis.append(beat)
    json.dump(vis, open(f"{EDIT}/visuals.json", "w"), indent=1, ensure_ascii=False)
    json.dump(spans(), open(f"{HERE}/shots.json", "w"), indent=1)
    print(f"{len(vis)} beats -> visuals.json")


def render(only=None):
    os.makedirs(f"{EDIT}/images", exist_ok=True)
    for (sid, a, b), (_, comp, _, _, _, fn) in zip(spans(), SHOTS):
        if only and sid not in only:
            continue
        props = {k.rstrip("_"): v for k, v in fn(a).items()}
        frames = max(30, round((b - a) * 30) + 6)   # a few frames of slack past the card's end
        out = f"{EDIT}/images/{sid}.mp4"
        cmd = ["npx", "remotion", "render", "src/index.ts", comp, out, f"--props={json.dumps(props)}", f"--frames=0-{frames - 1}",
               "--codec=h264", "--crf=12", "--x264-preset=slow", "--image-format=png", "--pixel-format=yuv420p",
               "--concurrency=8", "--log=error"]
        print(f"{sid:14s} {comp:11s} {a:6.2f}-{b:6.2f}  {frames} frames", flush=True)
        r = subprocess.run(cmd, cwd=HERE, capture_output=True, text=True)
        if r.returncode:
            print(r.stdout[-1500:], r.stderr[-1500:])
            sys.exit(1)


def fixplan():
    """After plan.py: scenes fill the frame (plan.py resets them to the inset scene box)."""
    f = f"{EDIT}/plan.json"
    p = json.load(open(f))
    n = 0
    for c in p["cards"]:
        if c.get("layout") == "scene":
            c["box"] = [0, 0, 99.95, 100]; c["ground"] = "ground"; n += 1
        props = (c.get("anim") or {}).get("props")
        if props is not None:
            props["word_at"] = 0      # each piece is whole from its first frame: no blank panel at a swap
    # The vertical selfie sits in a 608 px strip of the 16:9 proxy (x 656-1264). Scale it so that strip exactly fills the
    # 691 px column (no blurred sides, no face cut when he leans), its left edge on the column's, the head's top kept.
    W, colw = 1920, p["layout"]["column"] / 100 * 1920
    vw = 1080 * 9 / 16
    k = colw / vw
    left = (W - vw) / 2 * k
    p["layout"]["speaker"] = {"scale": round(k, 4), "x": round(left / W * 100, 3), "y": 0, "origin": [50.8, 45]}
    # The selfie is a close-up: the column's foot is his chin. Captions go under the visual instead: centred on
    # the art box, below its card, and at the frame's foot while a full-frame scene is up.
    # The art box shrinks a little so the card ends near 79% down; the captions sit under it, clear of the player's controls.
    art = [40, 5, 56, 76]
    p["layout"]["art"] = art
    k = 0
    for c in p["cards"]:
        if c.get("layout") != "scene":
            c["box"] = list(art)
            # alternate lanes: neighbours never "swap" (the renderer's wipe shows an empty panel once the old
            # piece has hidden itself); each piece hard-cuts to the next, and its own entrance carries the change
            c["lane"] = "pa" if k % 2 == 0 else "pb"; k += 1
    p["layout"]["caption"] = {"x_pct": round(art[0] + art[2] / 2, 1), "y_pct": 86.2, "width_pct": round(art[2] * 0.92, 1), "size_pct": 2.7}
    p["layout"]["caption_full_y"] = 86.5
    p["captions"]["style"]["size_pct"] = 3.6
    json.dump(p, open(f, "w"), indent=1)
    print(f"{n} scenes set to the full frame; speaker", p["layout"]["speaker"])


if __name__ == "__main__":
    {"visuals": visuals, "fixplan": fixplan, "render": lambda: render(sys.argv[2:] or None)}[sys.argv[1]]()

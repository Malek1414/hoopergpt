# Reads the exact lines each proof shows from the repo, so nothing on screen is retyped.
import json, os
REPO = os.path.expanduser("~/Desktop/Projects/hoopergpt")
def lines(path, a, b):
    src = open(os.path.join(REPO, path), encoding="utf-8").read().splitlines()
    return [{"n": i, "text": src[i - 1]} for i in range(a, b + 1)]
P = {
  "price": {"path": "README.md", "lines": lines("README.md", 4, 5),
            "hits": [{"n": 5, "find": "instead of a €2,000+ Veo/Pixellot unit.", "at": 0.6}]},
  "codex": {"path": "pitch/devday-berlin/proof/codex-run.log", "lines": lines("pitch/devday-berlin/proof/codex-run.log", 659, 662),
            "hits": [{"n": 662, "find": "Created app/FollowCamApp/Screens/GameReportView.swift: 156 lines", "at": 0.6}]},
  "sammy": {"path": "docs/RESULTS.md", "lines": lines("docs/RESULTS.md", 196, 204),
            "hits": [{"n": 198, "find": "Sami reviewed every shot the pipeline called on the 10 minute game10 clip", "at": 0.6},
                     {"n": 204, "find": "22 real of 23 called", "at": 3.0}]},
  "spark": {"path": "ml/spark/SETUP.md", "lines": lines("ml/spark/SETUP.md", 1, 6),
            "hits": [{"n": 1, "find": "DGX Spark, GB10, 128 GB unified", "at": 0.5}]},
  "player": {"path": "app/FollowCamApp/Vision/DetectorConfig.swift", "lines": lines("app/FollowCamApp/Vision/DetectorConfig.swift", 4, 11),
             "hits": [{"n": 8, "find": "player: precision 0.904", "at": 0.6}]},
  "ball": {"path": "DetectorConfig.swift · round 4 (commit 48b270f)", "lines": lines("pitch/devday-berlin/proof/DetectorConfig.round4.swift", 6, 11),
           "hits": [{"n": 9, "find": "ball: precision 0.904", "at": 0.6}]},
}
json.dump(P, open("src/proofs.json", "w"), ensure_ascii=False, indent=1)
for k, v in P.items():
    for h in v["hits"]:
        assert any(h["find"] in l["text"] for l in v["lines"] if l["n"] == h["n"]), (k, h)
print("ok", list(P))

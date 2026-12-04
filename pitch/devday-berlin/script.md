# HooperGPT: script

| time | beat | who | says | shot |
|---|---|---|---|---|
| 0:00 | B1 person | A | I'm Malek. When I moved to Germany, my family couldn't watch my games anymore. My whole family. After big games, they only got the score, by text or on the phone. They never saw me play. | face |
| 0:14 | B2 tried | A | A phone on a tripod loses the ball. Filming by hand means someone misses the game. A camera that follows the ball costs over 2,000 euros. We could never afford that. | face |
| 0:26 | B3 thing | A | Then I got into tech. So I built HooperGPT. It turns the phone you already own into a camera that follows the game and keeps the score. OpenAI's coding agent, Codex, wrote the screen with every player's stats. | face |
| 0:42 | B4 works | A | This is my phone, filming me play, here in Germany. Every player gets a box, and the box stays on that player. It reads the jersey numbers and keeps the score. Each player's points, rebounds and assists fill in as they play. And I can go live on YouTube. People watching get a clean picture. My phone still shows the boxes. | demo |
| 1:06 | B5 proof | A | My friend Sammy checked every shot it called in a 10-minute game. 22 of 23 were real shots. We trained it on an NVIDIA DGX Spark, a small supercomputer. When it puts a box on a player, it's right 90.4 percent of the time. | proof |
| 1:24 | B6 means | A | I'm still in Germany. But now my whole family sees me play, live from home. Not just the score. Every shot, every rebound, with my number on it. HooperGPT connects them to my life. Something that I've been dreaming of having while I was in Germany. And I get my own stats after every game. | face |
| 1:46 | B7 ask | A | Vote for HooperGPT, and my family gets a seat at every game, and everyone else's family too. | face |

About 1:52 spoken at 150 words a minute.

## Facts behind the lines

- **I1** after Malek moved to Germany, his family couldn't watch his games (the interview)
- **I5** Malek's whole family misses his games (the interview)
- **I6** after big games his family only got the result by text or phone and never saw it (the interview)
- **I6** after big games his family only got the result by text or phone and never saw it (the interview)
- **I2** a tripod loses the ball, filming by hand misses the game, and they could never afford a tracking camera (the interview)
- **I2** a tripod loses the ball, filming by hand misses the game, and they could never afford a tracking camera (the interview)
- **F1** cameras that follow the ball automatically cost over 2,000 euros (`README.md:5`)
- **I2** a tripod loses the ball, filming by hand misses the game, and they could never afford a tracking camera (the interview)
- **I4** after becoming interested in tech, Malek built HooperGPT (the interview)
- **I4** after becoming interested in tech, Malek built HooperGPT (the interview)
- **F6** the phone reads jersey numbers and keeps the score and each player's points, rebounds and assists (`docs/superpowers/specs/2026-10-24-app-v2-design.md:12`)
- **F7** Codex built HooperGPT's box score screen (`pitch/devday-berlin/proof/codex-run.log:662`)
- **F4** boxes sit exactly on the ball and the players, each player keeps the same label (`docs/superpowers/specs/2026-10-24-app-v2-design.md:8`)
- **F5** you can go live on YouTube and viewers get the clean picture (`docs/superpowers/specs/2026-10-24-app-v2-design.md:10`)
- **I3** live viewers see it clean, the recording phone shows the boxes (the interview)
- **I3** live viewers see it clean, the recording phone shows the boxes (the interview)
- **F3** Sammy checked every shot it called in a 10 minute game (`docs/RESULTS.md:198`)
- **F2** 22 of the 23 shots it called were real shots (`docs/RESULTS.md:204`)
- **F9** the detector was trained on an NVIDIA DGX Spark (`ml/spark/SETUP.md:1`)
- **F8** when the detector puts a box on a player, it is right 90.4% of the time (`app/FollowCamApp/Vision/DetectorConfig.swift:8`)
- **I7** Malek wants to connect his family to his life (the interview)
- **I8** Malek had been dreaming of this while in Germany (the interview)

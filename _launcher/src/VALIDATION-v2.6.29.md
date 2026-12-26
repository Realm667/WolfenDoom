# Chapter 1 headquarters start (#1777)

- The WPF regression suite selected INTERMAP immediately after INTROMAP, checked
  the recorded launch arguments, changed chapters, and verified Continue and
  ordinary mission selection. Chapter 2 did not gain a headquarters entry.
- On UZDoom 5.0.3 the launcher's `-skill 3 +map INTERMAP +pukename NOINTRO`
  started the player outside HQ at (-1568, 928) with input enabled and the
  player camera active. Without NOINTRO the arrival cinematic ran normally.
- On the original map the test interacted with Miller, observed the C1M1
  briefing slides and used Douglas to reach C1M1 with 100 health. No direct
  mission warp or global skip setting was used.

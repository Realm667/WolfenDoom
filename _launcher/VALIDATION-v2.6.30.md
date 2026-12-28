# Chapter selection and HQ arrival (#1785, #1777)

- The WPF regression suite checked all three chapter defaults, switching back
  to Chapter 1, the mission list and warning, ordinary mission jumps, Continue
  and Main menu. The opening maps use New Campaign; HQ uses Mission Select.
- UZDoom 5.0.3 loaded INTROMAP, C2M1 and C3INTRO with their opening sequences
  active. The normal Chapter 1 route retained the HQ camera sequence and
  Douglas's welcome after skipping the cinematic.
- Reproduced the old direct HQ start at 315 degrees without a welcome.
  With the updated INTERMAP and the same +pukename NOINTRO, the player
  faced Douglas (69.14 degrees vs. 69.15 to target) at (-1568, 928).
  The player camera and controls stayed active, intro props were removed,
  and DARRENMESSAGE49 appeared without starting a cinematic.
- The direct route continued through Miller's briefing and Douglas's
  departure interaction to C1M1 with 100 health, without a mission warp.

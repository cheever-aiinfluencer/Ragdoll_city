# Ragdoll City first visit

## Design brief

Give a new visitor a physics story to tell before the first shopping trip and robbery blur together. Make the first jump easy to attempt, land near the next decision, and leave a reason to experiment after the last lever. Preserve the option to skip, explore, or enter the lab without jumping.

1. Surface the first affordable mission purchase in the existing Arsenal. Offer the existing starter drop as soon as the player reaches the robbery, with the original timer as a fallback. Show how to fling a target while the gun is equipped.
2. Use a clear run at Main West for the guided car call. Keep ordinary calls and traffic control intact. Test the first launch with forward input alone.
3. Guide players to the lab ramp before its levers. Remove the obstruction at its foot. Follow the final release with an optional recipe worth trying.

Keep the current steel HUD, server checks, rewards, remote names, profile format, dummy cap and Phase E boundary. Verify on disk with Lune, Selene and a Rojo build, then replay in Studio. Aim for an equal-weight mean of 8.5 out of 10 across the six design judgments below.

## Baseline

Solo Studio on place `75418939513887`, fresh Passive visitor. Elapsed times are approximate client `time()` samples including tool latency and observation. Input used Studio keyboard, mouse, camera turns and some Studio character navigation. No money, mission flags, seats or wins were injected.

| Client time | Observed play |
| --- | --- |
| 0:06–0:43 | Spawned facing two hecklers. E earned $60. B showed four owned items. Found the crowbar via Melee, bought it, left with $20. |
| 0:56–1:28 | Tried the Gravity Gun. One shot missed, another sent an NPC flying. No teaching cue for the best toy. Burger Blitz paid $120 plus the existing $80 bonus, bringing the wallet to $220. |
| 1:36–2:30 | Called a car ($320) and drove it ($670). The route pointed through a parked muscle car. Held W and stopped at X≈50. |
| 2:40–4:05 | Reversed, steered around, got stuck against a backwards ramp, swapped cars, then hit a solid crate near X=102. Claimed it, launched, rolled sideways and got the $25 stunt recap. |
| 4:12–5:13 | Clicked Retry Stunt. Returned to the lab on foot. “On the left” depended on camera angle. The distant objective was invisible behind the player. |
| 5:24–7:05 | Wedged by the west ramp. Jumped free. Triggered a hazard, mixed Giant + Bouncy for Mega Pinball, hit the wrong lever on the way across, then released the bay. Ended with $1,420 and no concrete next experiment. |

## What changed in two passes

**Pass 1 · Make the stunt easy to find.** The Arsenal put the crowbar first for the guided purchase. The existing 45-second Gravity Gun trial was available by 0:18 with a fling hint. Slow shoppers still have the original drop timer. The guided call placed the car at X = −112 facing Main West, with an ordinary spawn if the lane is occupied. Holding W alone launched it and two NPCs cheered. The jump stayed optional. Camera-relative directions tracked the entrance, register and lab. Removing one decorative pipe panel cleared the ramp for walking. Finished at 4:26 with $1,370. Two interruptions stood out. The Burger Blitz door competed for E and the $25 jump recap left the wallet at $670.

**Pass 2 · Keep the action moving and give it a follow-up.** Burger Blitz now opens automatically for all visitors. Walked straight in. After switching simulated devices the first register hold missed, and a longer hold worked. Calling a car early still required a second call at step 4. The guided car again jumped with forward input alone. The wallet rose from $670 to $745 including a $50 city paycheck and the $25 stunt. The existing server award path now updates the wallet once for jumps and trees. Lab entry and the hazard brought it to $970, then Mega Pinball to $1,195. Finished by 5:39 with $1,445. The last mission card offered Sky Hopper for 20 seconds. LOAD opened the mixer with the Codex still at 1/22. Choosing Synthesize earned the existing $80 and reached 2/22 and $1,525. Skip showed no offer.

## Subjective scorecard

Each column is a solo design judgment out of 10. The overall score is the equally weighted mean rounded to one decimal. These are neither player survey results nor retention measurements. Tool delays, detours and device changes make these runs unsuitable as a speed comparison.

| Dimension | Before | Pass 1 | Pass 2 | What drove the final score |
| --- | ---: | ---: | ---: | --- |
| Fun | 7.0 | 8.2 | 8.7 | The fling, jump and mutation made three distinct physics payoffs. The long coast can still carry the car past the lab. |
| Clarity | 6.0 | 7.4 | 8.1 | The next purchase and door are obvious. The register hold and crowded portrait controls still take attention. |
| Excitement | 7.5 | 8.7 | 9.0 | The ramp delivered a launch on both retests without a steering puzzle. |
| Freedom | 8.0 | 8.5 | 9.0 | Skip, free exploration and walking into the lab remain viable. The recipe suggestion expires quietly. |
| Progression | 7.0 | 7.6 | 8.6 | The wallet reflected the jump and a second discovery was tangible. An early car call still gets no mission credit. |
| Replayability | 6.0 | 6.8 | 7.8 | The second recipe was worth trying. There is little evidence yet for a reason to return tomorrow. |
| **Overall** | **6.9** | **7.9** | **8.5** | **Reached the design target in the second pass.** |

## Verification and follow-up

- Verified local Rojo on port 34873 and synced scripts in Studio place 75418939513887. Tested desktop at 1274 × 452 and iPhone 13 simulation in landscape and portrait. Moved the marker clear of the receipt and portrait controls, then checked the placement again. Studio returned to Edit with device simulation off.
- Six focused Lune tests cover car placement, trial hints, lab navigation, door timing with two simulated visitors, recipe preview and single $25 jump / $15 tree credits. The existing worktree suite passed 63 tests. Selene reported zero issues and the Rojo build succeeded.
- Kept the payout amounts, remote names, ProfileSchema, MaxActiveDummies = 24 and Phase E unchanged. Existing asset warnings and PlaytestCopilot connection errors were visible. Physical touch, controller, live multiplayer and saved-profile persistence remain unverified.
- For a future live check, compare new visitors reaching the first car, stunt, lab and first mix. Track voluntary second mixes, skips and next-day return by device, including people who bypass the ramp. No live cohort was measured here.

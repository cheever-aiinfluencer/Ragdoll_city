# Daily Sky Run — replayability pass

## Observation and iterations
- Original Astra Codex baseline: 10:03 of post-onboarding play. Reached 5/22 recipes and mission 4/6, claimed Day 1, and voluntarily returned to Air Park. Individual ring payouts worked, but there was no recognition of a complete route; the Daily screen offered a static tip instead of a reason to return tomorrow. Subjective replayability 7.8/10.
- Iteration 1: seven rotating UTC courses, server-timed ring crossing, session personal best and direct World travel. Codex finished Double Dip in 12.14s, 5.58s and 5.37s and rated replayability 8.2/10. The initial camera faced away from the pads and the result lacked an improvement delta.
- Iteration 2: explicit camera facing on arrival, elapsed and gold-target display, retry/delta, pad sequence, tomorrow's route preview, Tasks shortcut and Daily screen course/UTC rotation. The prior session was interrupted by workspace credits after implementation. Dot resumed the live Studio session at a 4.89s gold best (-4.90s improvement). It then verified the remaining views and completed another real ring sequence via assisted character movement in 5.15s; the previous 4.89s best persisted and the server delta was +0.26s.
- Subjective estimate for the completed repeatable challenge: 8.5/10 for replayability relative to the previous build. The loop is easy to discover, quick to retry and offers a different daily objective. The score is a design judgment drawing on Codex's baseline, two passes and this follow-up; it is not an independently repeated ten-minute playtest, a human playtest or actual D1 retention.

## Implementation and guardrails
- Uses existing Air Park rings, existing teleport remote, server clock, and per-player session attributes. Only the player's own ring contacts count toward the race. Each course uses all three pads and rotates at UTC midnight; no extra race cash, XP, schema changes, leaderboard or cross-session persistence. The existing ring payout cooldown and amount are untouched.
- In-progress runs cancel on leaving the park, timeout, death, sitting, and midnight rollover. Added a regression for sitting after a run has begun.
- Existing Phase E, MaxActiveDummies=24, payouts, remote names, ProfileSchema and unrelated unsaved source/asset changes preserved.
- The pre-finish rollback copy was hash-verified: C:/Users/admin/RagdollCity-Rollbacks/sky-run-20261225-201106 (13 files). Original HEAD 34cbd32.

## Verification
- Roblox Studio place 75418939513887, one-player local session. Desktop viewport 1274x452 and simulated iPhone 13 landscape 749x388 plus portrait 388x762; race HUD, skin, Tasks shortcut, World race row and portrait layout captured. Tasks shortcut actually traveled to (-62, 4.01, 381) and faced the rings (+Z); next run finished 5.15s with best retained at 4.89s. Daily screen showed Double Dip today / Skyline at 00:00 UTC and unchanged Day 2 claim timer. Phone visuals checked, not physical touch or controller.
- Existing asset TexturePack warnings and PlaytestCopilot localhost connection errors remain; no Sky Run script errors seen in the inspected console. Device simulation restored to default, Level21 unchanged, Studio stopped in Edit. New seat guard source confirmed in synced Edit model; guard tested by Lune, not live seat interaction.
- Regression checks: seven routes, UTC boundary, invalid sequence, duplicate limb events, simultaneous independent simulated players, timed retries, signed improvement, exit, death, timeout, seating during a run, rollover. Working-tree checks: 63 existing + 6 first-visit + 5 Sky Run test groups passed; isolated staged commit: 59 + 6 + 5 passed. Selene zero errors/warnings/parse errors and Rojo build passed for both.
- No push, place publish or live profile writes.

## Next evidence to collect
- New-player cohort: percentage reaching first Air Park race, finishing it, voluntarily retrying, and coming back tomorrow by device. Compare D1 for visitors who saw the challenge against those who did not, controlling for onboarding completion where possible. No result from real users exists yet.
- Live two-client run, physical touch controls, and rejoin behavior. Session best intentionally resets on rejoin and is not a permanent record. Consider a persistent challenge goal only after owner approves the data change, if measuring suggests it is valuable.

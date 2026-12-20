# Ragdoll City implementation follow-up
- **VM follow-up** Repeat a third foreground cycle, sustained expressway driving, individual recovery and memory soak. Trace GPU and presentation stalls before tuning. See PERFORMANCE.md.

Reviewed against the post-`9bfcaac` Master Plan and gameplay commit `09cba9d`. Phases A–D have working implementations. The items below distinguish differences from the plan and checks still outstanding.

## Implementation gaps and decisions

| Plan item | Remaining work or decision |
| --- | --- |
| C.2 Ramp approaches | Inspect the six-stud approach corridor at each of the four stunt ramps and remove or reposition any obstructing decor. Launch ribbons are implemented. |
| D.2 Session gifts | The gift ladder is implemented alongside the existing $50 paycheck to preserve payouts. The plan proposed replacing the paycheck. Keep both unless the owner approves a payout change. |
| D.3 Stunt recap | Floating text is implemented. The planned crowd cheer and optional one-tap co-op rematch are outstanding. |
| D.4 Bounties | Mutually opted-in PvP capture is implemented. Passive cop and trap assists still need a reliable server-side attribution rule. |
| D.4 LiveOps | Creator chat commands and a Saturday billboard are implemented. Events run in one server at a time. Cross-server events and a graphical creator console remain outstanding. Confirm the assumed Saturday 18:00–19:00 UTC window before scheduling an event. |

## Verification still needed

- **A and opening flow** — Run a continuous fresh join through the first ramp and lab on physical touch and gamepad. Check saved rejoin, real friends and mode switching with multiple players. The existing opening score came from scripted solo Studio tests.
- **B and performance** — Check audible NPC voice quality, levels and fallbacks across districts. Profile busy scenes with multiple players and on representative phones. The latest Intel UHD 620 Studio street samples ranged from 22 to 35 FPS. Stable 60 FPS and adaptive shadow recovery remain open.
- **C and combat** — Play through the gold handoff, all ramp approaches, moving-car aim, and the ice, oil and street-drag combos. The 21-item smoke test covered equip and a server response. Validate damage, cooldowns and cleanup for each interaction, plus animation visibility to other players.
- **D and retention** — Verify all breach rotations and rare-crate cleanup, the full gift ladder at normal session times, the Vault from locked through eight mutations and Apex encounter, shared showcase placement and cleanup, multiplayer bounty capture and survival, and creator event permissions. Accelerated Studio tests covered gift eligibility and the Zero-G warning and launch. Production analytics and player retention are unmeasured.

## Phase E needs owner approval

Offline Safehouse earnings, a permanent Day 7 cosmetic, and a saved talking mutant companion with Codex milestone unlocks remain unimplemented. These require explicit approval before additive profile schema changes and migration tests.

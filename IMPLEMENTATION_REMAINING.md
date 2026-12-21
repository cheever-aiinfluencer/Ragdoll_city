# Ragdoll City implementation follow-up

See [driving evidence](DRIVING.md) for the continuous ground perimeter, Z345 segment, coastal recovery and exit fix. Elevated ring completed in 71 s. Two-client moving damage and observer replication verified. Solo steering accuracy verified through 42.8 studs/s. Two multiplayer steering hits replicated. Moving shot direction corrected from server origin to requested point. Multiplayer retest passed with cover/range rejection. See DRIVING.md. Access ramps, physical controls, manual aim and sustained multiplayer remain open.
- **VM follow-up** Pushed `4daab29..b91f7bd` (incl. Codex's 12 files `4864b6a`, MicroProfiler trace, `Outer_Z345` 320-stud drive, `Dummy_7`/`Dummy_30` non-KO recovery, `VehicleHudGui`/`HudLayout` fix, `LadderRaycast 3780→0`, lights `253→53 on`, vehicle shadows `411→327`, server `phys p95 7.14→4.47 ms`). Local follow-up split `ArsenalModal` (`603` desc) and `CityChaosDrawer` (`219` desc) into culled `ScreenGui`s (`0/12` idle, enabled `PlayerGui` `1,221→399`, `-67.3%`, hidden refreshes gated); `microprofile-20261220-215210.html` showed `fillGuiVertices 1.037→1.008 ms` because Studio's 4 `PluginGui`s (`Prepare2dWindow 0.989 ms`) dominate UI work and Roblox already skips `Visible=false` subtrees. Integrated `origin/main` (`a3564a7`: `WhiteMannequinTemplate`, car parking-brake/lane/ramp fixes, `AutoAimController` vehicle-lock gate, UHD 620 non-RDP verification) with `src/shared/RagdollHandler.luau` (idempotent pre-built disabled `BallSocketConstraint`s, `0.6 s` stumble + Euphoria wobble, leg-shot `IsLimping` penalty, `8 s` death cleanup + respawn, `0–2` minimal gang/role accessories, `NpcAnimator`/`NpcBrain` keepers); verified live in Studio Play (23/23 R15 pure-white mannequins, `0` shadow-casting limbs, `0` state leaks, `0` errors) and `run-tests.bat` (Lune 21/21, Selene 0/0, Rojo build OK). Still open: standalone Roblox Player dedicated-GPU non-RDP 60 FPS soak, sustained loop driving, `StreamingEnabled`, physical touch/gamepad, and live multiplayer. See [PERFORMANCE.md](PERFORMANCE.md).

Reviewed against the post-`9bfcaac` Master Plan and gameplay commit `09cba9d`. Phases A–D have working implementations. The items below distinguish differences from the plan and checks still outstanding.

## Implementation gaps and decisions

| Plan item | Remaining work or decision |
| --- | --- |
| C.2 Ramp approaches | Studio overlap checks found no anchored collidable blockers in the four six-stud approach corridors. All four launched with W after staged approaches in solo Studio. |
| D.2 Session gifts | The gift ladder is implemented alongside the existing $50 paycheck to preserve payouts. The plan proposed replacing the paycheck. Keep both unless the owner approves a payout change. |
| D.3 Stunt recap | Floating text is implemented. The planned crowd cheer and optional one-tap co-op rematch are outstanding. |
| D.4 Bounties | Mutually opted-in PvP capture is implemented. Passive cop and trap assists still need a reliable server-side attribution rule. |
| D.4 LiveOps | Creator chat commands, the graphical City Live console, and the Saturday billboard are implemented. The console triggered Zero-G in solo Studio. Cross-server events and production permission testing remain outstanding. Confirm the assumed Saturday 18:00–19:00 UTC window before scheduling an event. |

## Combat and performance pass

- Reused targeting filters, reduced repeated projections and shotgun allocations, and skipped idle oil scans. Kept lighting, shadows, effects, payouts and the dummy cap unchanged. Fixed touch assist drifting between candidates, held vehicle fire timing, initial cooldown and stale elemental state.
- Gunfire now alerts nearby witnesses at both ends, groups rapid repeats and replaces the seated brawl callout. Frozen actors pause combat. Simulated W + F after staged seating produced five shots, measured speed 51 studs/s and a drive-by warning. Observed civilian panic and freeze → rejected duplicate → shatter.
- Solo Studio 75418939513887 at 1046×404, shadows on. Seven seconds stationary 59.6 → 60.0 FPS. Twelve-second rotation 60 → 60 FPS, p95 18.5 → 18.0 ms. Final staged 21-item sweep 60 FPS, p95 19.1 ms. Runtime-only ownership fixture, anchored targets and real remotes. Each item yielded FX. Small samples near the cap cannot establish an FPS gain or reproduce the prior UHD 620 result. Client history had zero errors. Server reported five errors, latest Studio profile API access denied. No save settings changed.

## Verification still needed

- **A and opening flow** — Run a continuous fresh join through the first ramp and lab on physical touch and gamepad. Check saved rejoin, real friends and mode switching with multiple players. The existing opening score came from scripted solo Studio tests.
- **B and performance** — Check audible NPC voice quality, levels and fallbacks across districts. Profile busy scenes with multiple players and on representative phones. The latest Intel UHD 620 Studio street samples ranged from 22 to 35 FPS. Stable 60 FPS and adaptive shadow recovery remain open.
- **C and combat** — Play through the gold handoff, all ramp approaches, precise moving-car hits, and the ice, oil and street-drag combos. The 21-item smoke test covered equip and a server response. Validate damage, cooldowns and cleanup for each interaction, plus animation visibility to other players.
- **D and retention** — Verify all breach rotations and rare-crate cleanup, the full gift ladder at normal session times, the Vault from locked through eight mutations and Apex encounter, shared showcase placement and cleanup, multiplayer bounty capture and survival, and creator event permissions. Accelerated Studio tests covered gift eligibility and the Zero-G warning and launch. Production analytics and player retention are unmeasured.

## Phase E needs owner approval

Offline Safehouse earnings, a permanent Day 7 cosmetic, and a saved talking mutant companion with Codex milestone unlocks remain unimplemented. These require explicit approval before additive profile schema changes and migration tests.

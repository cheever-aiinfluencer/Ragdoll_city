# Full-resolution Studio profile · 20 December 2026

Realistic Ragdoll City (75418939513887), Solo Play, Intel UHD 620, HD 1080 device preset with ActualResolution. Verified Camera.ViewportSize 1920×1080, Studio quality Level21. Both passes used the working tree based on 4daab29, including the existing uncommitted combat and City Live changes. The local performance commit excludes those changes. The Rojo snapshot for VM testing includes them.

**60 FPS remains open.** A 16.67 ms frame budget is well below the 51–76 ms median GPU times here. The initially blank HUD-only view with frozen scene counts was discarded. All gameplay rows below were rendered at full resolution after the existing emergency shadow fallback had activated, with zero global-shadow frames in both passes. No change to quality level, shadow thresholds, lighting palette, bloom, population, effects counts or combat rules.

## Measurements

Each pair is baseline → revised. FPS is frames divided by summed RenderStepped time, cross-checked against elapsed wall time. Frame p95 is the 95th percentile interval. GPU and physics are Stats medians. Render CPU p95 includes blocking. Times in ms, overlapping counters should not be added.

| Scenario | Frames | FPS | Frame p95 | GPU | Render CPU p95 | Physics |
| --- | --- | --- | --- | --- | --- | --- |
| Street | 152 → 176 | 15.03 → 17.44 | 130.0 → 107.8 | 61.8 → 51.2 | 129.3 → 106.6 | 2.9 → 3.3 |
| Staged crowd | 118 → 132 | 14.53 → 16.48 | 132.9 → 121.8 | 64.4 → 53.1 | 131.5 → 119.7 | 2.7 → 2.2 |
| SMG | 111 → 127 | 13.72 → 15.77 | 133.1 → 112.6 | 65.8 → 55.8 | 132.6 → 110.8 | 6.4 → 7.6 |
| RPG | 123 → 166 | 12.26 → 16.51 | 162.7 → 114.3 | 75.9 → 54.9 | 161.3 → 112.9 | 2.5 → 5.2 |
| Sedan | 120 → 112 | 14.90 → 13.96 | 156.4 → 130.7 | 62.3 → 64.3 | 156.7 → 128.1 | 2.8 → 13.0 |
| Released crowd | 88 → 116 | 12.30 → 16.45 | 163.7 → 110.2 | 77.0 → 54.4 | 163.1 → 108.9 | 4.6 → 9.9 |

The first revised drive regressed in average FPS. It peaked at 214 ms per frame, with 830 median moving primitives versus 577 before. A repeat reached 16.75 FPS, 116.6 ms p95, 53.4 ms GPU and 8.3 ms physics with 650 moving primitives. Sustained driving improvement is unproven. All drives hit the Clinic / Air Park sign near Z 377 and included time stopped. Retest on a clear longer route.

## What the measurements support

- **GPU** — Two temporary cloud-off probes reached 16.70 and 17.32 FPS versus roughly 14–15 with clouds. Disabling 245 lights or 136 world GUIs did little. Neither cut shipped. In the revised build a separate five-second-per-leg resolution sweep at the crossing gave 16.79 → 41.70 → 15.82 FPS for 1080p → 540p → 1080p. Median GPU time was 53.85 → 19.19 → 57.17 ms. This points to a large pixel cost. Resolution stays unchanged in game.
- **Sky** — Original → darker atmosphere color and decay → additionally cooler tint and −0.7 exposure → restored original gave 15.66 → 15.56 → 16.47 → 16.90 FPS at 1080p. No reliable gain from darker colors. The only new visual tradeoff is a gradual fade of the volumetric cloud layer when looking down under sustained severe GPU pressure. Thin wisps can disappear above rooftops. The skybox stays. Studio verified down → up → down restored the original 0.40 cover then faded it out again. Lune verified recovery after sustained fast frames. No sustained real-device shadow recovery observed.
- **CPU** — Separate baseline MicroProfiler sample, 18 frames, inclusive Present ~55 ms and waitOnGpu ~22 ms, simulation ~5.2 ms, physicsStepped ~3.7 ms. The GPU scope timeline was empty, so GPU numbers use Stats.RenderGPUFrameTime. Client heartbeat p95 stayed under 2 ms in the listed runs. Short and long frames alternated. Investigate presentation stalls and collect a script profile on a GPU with headroom before attributing long render CPU frames to Luau.
- **Physics** — Six seconds of server Heartbeat sampling after releasing ten NPCs showed physics median/p95 4.76/5.66 → 6.93/10.05 ms, heartbeat 0.91/1.01 → 1.50/2.15 ms. Moving primitives changed from 522 to 626. A later client snapshot showed 524 contacts. Check contact pairs, sleeping vehicles and ragdoll recovery in a controlled repeat. No solver, collision or AI changes here.
- **Memory** — SceneAnalysisService found 55 unparented parts attributed to SlowMoAndVfx after cleanup, then none after releasing expired FIFO entries on Destroying. Bounded stale references, no evidence of an unbounded leak. Total unparented instances 94 → 40, script memory 3.60 → 3.59 MB. Studio total MB street → post-RPG → later was 2915 → 2961 → 2944 before and 2812 → 2855 → 2890 after. Different session ages, profiling overhead and caches confound totals. Revised late tags included Internal 1349 MB, LuaHeap 852 MB and Instances 154 MB. Tags overlap and include Studio. Repeat longer cycles in a standalone client.

## Replay and limits

1. Verify a visible rendered street, Level21 and exact 1920×1080. Warm up and log lighting state. Keep player near (−24, 4, 22), aim camera from (−24, 7.94, 24) at (−21, 3, −14). Sample 10 seconds. Start with 23 dummies.
2. Stage ten existing street NPCs in two rows of five at X −33 to −13 step 5, Z −1 and −7, roots anchored for comparable framing. Sample 8 seconds. Fire SMG through the normal equip/use remotes at alternating targets for 8 seconds, minimum interval 0.21 s. Restage, then aim RPG at (−24, 0, −4) every 1.6 seconds for 10 seconds. Runtime-only Studio ownership fixture. Counted 29 → 33 SMG shot events and seven explosions each, without verifying every hit. Release remaining roots. No fixture saved.
3. Stage CitySedan_1 at (−6, 2.1, 255) facing +Z, seat the player and hold simulated W for 5.2 seconds. Sample 8 seconds after speed exceeds 4 studs/s. Peak speeds 46 → 49, repeat 46. Exit, restage ten, release, measure server for 6 seconds then client for 7. AI, traffic, day cycle, physics and session age varied. These are short observations, not controlled estimates of the change alone.
4. For the VM, use the same local Rojo snapshot on both machines. Verify hardware acceleration, Studio version, viewport, quality, global shadows and clouds. Use client frame data rather than the remote desktop stream. A faster GPU may keep shadows and clouds enabled. Compare like states and repeat each route at least three times. A local file may differ from the cloud place in asset access and saved settings. Multiplayer, mobile, VM and standalone Roblox Player remain untested.

Project checks passed via `run-tests.bat` including 15 Lune tests, Selene and Rojo build. Revised playtest recorded zero client errors and five server Studio API access denials for the profile store. No API access, data schema or publish settings changed.

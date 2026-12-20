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
## VM replay · 20 December 2026 · stable 60 FPS still open

Google Compute Engine, Xeon 2 GHz (8 cores / 16 logical), 60 GiB RAM, Tesla T4 15 GiB WDDM 597.30 pass-through. Studio 0.751.0.7511598 D3D11.1 log and NVIDIA process list confirmed the T4. Local Rojo 7.8.1 build of da31651 plus laptop edits, 201 script checksums matched Studio via MCP. Rojo served 34873. Live plugin sync and cloud parity unverified.

[Per-run counters](vm-profile.csv) and [combat capture](vm-combat.jpg). Camera 1920×1080 using 1921×1081 custom preset to compensate for Studio rounding. Level21, shadows and clouds at 0.40 checked every frame. CityDetail bypassed in temporary Studio copy. 23 initial dummies. Two complete foreground cycles using replay below, seat throttle instead of W. Excluded interrupted third cycle after respawn and focus loss. RenderStepped FPS and wall cross-check, independent of desktop stream. Captures show visible viewport region only.

|Scenario|Laptop revised FPS (shadows off)|VM FPS runs|VM p95 ms|VM p99 ms|
|---|---|---|---|---|
|Street|17.44|45.43 / 33.73|62.57 / 67.55|70.7 / 76.16|
|Rotation|—|44.16 / 44.69|73.18 / 71.45|87.99 / 85.37|
|Sedan|13.96 / 16.75|57.90 / 56.30|18.7 / 19.82|57.6 / 59.93|
|Crowd|16.48|28.66 / 39.48|70.25 / 63.15|78.87 / 72.03|
|SMG|15.77|27.58 / 36.97|66.72 / 62.95|73.45 / 70.79|
|RPG|16.51|40.24 / 33.87|59.1 / 67.11|67.32 / 77.19|
|Released|16.45|40.65 / 38.97|60.8 / 59.14|69.91 / 64.38|

GPU p95 reached 40.69 ms. Render CPU includes waits. Server released-crowd physics p95 7.14 / 6.71 ms, heartbeat 1.25 / 1.01 ms. Sedan moving only 3.76 / 3.30 seconds before sign area. Separate earlier Z60 probe reached 712 contacts. Investigate presentation and GPU stalls with MicroProfiler before changing gameplay. No optimization applied.

Ten staged NPCs went from one ragdolled to ten then two after 3.5 s. Fight fixture recorded 15 health decreases and 1080 animator updates totaling 14.15 ms over 10 s. Verify individual recovery separately. CSV heap decreases are GC proxies only. Studio memory includes caches. Long soak and attribution pending. Final local console history had zero errors, 29 client warnings and one server warning. Lune 15/15, Selene clean and Rojo build passed.

## MicroProfiler root-cause diagnosis & optimization pass · 20 December 2026

Same Tesla T4 VM (`CityVM.rbxl`, Studio 0.751.0.7511598, `1920×1080`, `Level21`, `GlobalShadows=true`, `Clouds=0.40`). Decoded three 64-frame Legacy HTML MicroProfiler dumps via headless Edge (`microprofile-20261220-205527.html` pre-opt, `211144.html` mid-pass, `212016.html` final with client Humanoid state culling).

### Root-cause finding (RDP multi-swapchain presentation stall)
- **Real 3D game GPU time (`[GPU] Scene #1`) is `4.43–8.28 ms`** at full 1080p Level21 with shadows and clouds ON (`Id_Opaque 1.36–1.85 ms`, `HbaoRenderCompute 0.93–1.17 ms`, `Clouds+CloudsComp 0.64–0.97 ms`, `Glow 0.23 ms`, `FroxelGrid 0.11–0.21 ms`, `SSAOApply 0.15 ms`, `Glass 0.05–0.06 ms`, `ShadowMap 0.04 ms`, `UI 0.04 ms`) — comfortably inside the 16.67 ms 60 FPS budget.
- The `11–40 ms` `[GPU] Scene` bubbles and `22–83 ms` `Present`/`waitUntilCompleted` stalls occur in Studio's 4th 2D standalone `PluginGui` swapchain (`Scene2D`, `0.03 ms` actual GPU work) on Windows RDP (`rdp-tcp#1`, `Microsoft Remote Display Adapter`, `WUDFHost.exe` + `dwm.exe` sharing the T4; GPU clocked `615–825 / 1590 MHz` at `34–39%` util).
- Early in the session before Studio was focused/clicked, `STREET_10S` ran `60.00 FPS`, `ROTATE_10S` `60.01 FPS`, and `CROWD_8S(bg)` `60.01 FPS` (`gt25=0`, `dt p95=18.0 ms`, `gpu p95=7.1 ms`). After Studio had been focused/clicked, intermittent `Scene2D`/`Present` stalls persisted even when the terminal was maximized over Studio (`OCCLUDED_5S`: `44.12 FPS`, `gt25=45`).
- Live foreground A/B probes confirmed real scene/UI work still reduces stall frequency (`BASE 33.5 -> 53.8 FPS` disabling 8 idle modal `ScreenGui`s; `32.9 -> 51.8 FPS` disabling 199 lights >100 studs).

### Zero-visual-loss optimizations applied
- **`src/client/UI/IdleScreenGuiCuller.luau`** (new): disables 10 allowlisted idle modal/contextual `ScreenGui`s and re-enables synchronously when any child becomes visible. Live Studio verified 9/10 start `Enabled=false`, `RagdollBuildUi` toggles `false -> true -> false`, and `VehicleHudGui` flipped `hudSeated=true -> hudExit=false` on drive/exit. *(Follow-up: `VehicleHudGui` still started `Enabled=true` on fresh boot until re-init despite all 5 children being `Visible=false`.)*
- **`src/client/Physics/WorldLightAndSignCuller.luau`** (new): distance-culls static/world `Light`s with hysteresis (`onDist = max(95, range+65)`, `offDist = max(115, range+85)`) while preserving externally disabled lights, and caps non-`Dummies`/non-player `SurfaceGui.MaxDistance` at `240`. Studio verified `Lights=253`, `on=53`, `nearOn(<95)=40`, `farOn(>140)=0/182`, Harbor move re-enabled `8` lights, `SurfaceGui over240=0` (24 in `Dummies` untouched). Street capture confirmed identical visual quality.
- **`src/client/Audio/CoastalDay.luau`**: `0.5s -> 1.5s` update cadence, `>=0.008` `ClockTime` threshold, skips disabled lamps and reapplies step on `Enabled`.
- **`src/client/Physics/AutoAimController.luau`**: preserved uncommitted edits; replaced `GetPartBoundsInRadius` scan with tracked prop cache, `0.08s` scan interval, cached GUI writes. Live client reticle verified lock on `Dummy_27`, `MuscleCar_3`, and `CityBlock.Destructibles.Crate` (orange Destructible bracket).
- **`src/client/Slice2UI/MinimapAndToyFx.luau` & `src/client/Slice6UI/OnboardingWaypointUi.luau`**: cached blip/north/wanted/text/pin properties, hoisted `UserInputService`, `0.15s` non-position throttle when pin hidden.
- **`src/server/AI/NpcRigBuilder.luau` & `src/client/Physics/NpcReactions.luau`**: disabled `Climbing`, `Swimming`, `Flying`, and `StrafingNoPhysics` on NPC Humanoids on both server and client (`Humanoid:SetStateEnabled` does not replicate). Both Server and Client verified `Climbing=0`, `Swimming=0`, `Ragdoll=23`.
- **`src/server/Vehicles/TrafficAndRoadRage.luau`**: reused `RaycastParams` per `TrafficRec` instead of allocating per Heartbeat.
- **`src/server/Vehicles/VehicleFactory.luau`**: trimmed `CastShadow` on `Transparency >= 0.95`, `InteriorDash`, `RimWell`, `ArchLip`; `Vehicles CastShadow` dropped `411 -> 327` (`-84` casters).

### MicroProfiler 64-frame comparison (`crowd`, 1080p Level21)
| Metric | Pre-opt (`205527`) | Mid server-only (`211144`*) | Final (`212016`) |
| --- | --- | --- | --- |
| `[Physics] LadderRaycast` calls | 3,780 | 2,772 (−26.7%) | **0 (−100%)** |
| `[GPU] Scene` avg (incl. RDP bubbles) | 20.77 ms | 23.90 ms | **12.91 ms (−37.8%)** |
| `[GPU] Scene #1` (real 3D sample) | 5.62 ms | 6.44–8.28 ms | **4.43 ms** (`FRAME 20`) |
| `[Render] Perform` avg | 21.62 ms | 25.04 ms | **13.14 ms (−39.2%)** |
| `[Render] Present` avg | 18.48 ms | 21.91 ms | **9.66 ms (−47.7%)** |
| `[Render] waitOnGpu` avg | 5.23 ms | 8.19 ms | **1.86 ms (−64.4%)** |
| `[GPU] FroxelGrid` avg | 0.19 ms | 0.21 ms | **0.11 ms (−42%)** |
| `[GPU] Id_Opaque` avg | 1.76 ms | 1.92 ms | **1.41 ms (−19.9%)** |
| `[Physics]` group avg | 6.23 ms | 5.45 ms | 8.25 ms† |
| `[Script] Script_Client` avg | 1.042 ms | 0.979 ms | 1.054 ms |
| `[UI] Process GuiEffect` calls | 8,532 | 7,900 | 8,260 |
| `CWFG > 0` avg | — | 5.75 ms (20/64) | **1.60 ms (11/64)** |

*\*`211144` included a 1,353.6 ms Frame 47 from clicking `[Dump]`. †`212016` had heavier live street physics activity (`9,390` `physicsStepped` / `8,232` `worldStep` calls vs `2,408` / `1,661` pre-opt).*

### Studio foreground benchmarks (`1920×1080`, `Level21`, shadows+clouds ON)
| Scenario | Codex baseline FPS | Post-opt Cycle 1 / 2 FPS | `dt` med / p95 (ms) | `gpu` med / p95 (ms) | `phys` med / p95 (ms) | Calls / Tris |
| --- | --- | --- | --- | --- | --- | --- |
| Street | 45.43 / 33.73 | 44.55 / — | 16.5 / 59.5 | 6.4 / 34.0 | 1.8 / 2.0 | 192 / 69.1k |
| Turn | 44.16 / 44.69 | 37.48 / — | 16.6 / 83.3 | 6.4 / 46.1 | 2.1 / 2.5 | 114 / 66.0k |
| Clear Sedan (`Outer_Z345`, 320.2 st) | 57.90 / 56.30* | 42.32 / — | 16.6 / 74.4 | 5.9 / 40.8 | 3.6 / 5.1 | 72 / 73.8k |
| Crowd | 28.66 / 39.48 | 44.44 / 42.15 | 16.5–16.7 / 60.1–62.2 | 6.4–7.1 / 32.8–38.0 | 3.2–5.1 / 3.9–6.4 | 248–256 / 104–105k |
| SMG (35 shots) | 27.58 / 36.97 | 49.89 / 32.28 | 16.7–18.7 / 58.2–72.6 | 4.9–25.3 / 33.8–44.0 | 4.7–6.7 / 6.7–7.6 | 277–279 / 105–109k |
| RPG (7 booms) | 40.24 / 33.87 | 47.86 / 37.04 | 16.6–17.8 / 58.1–65.9 | 5.5–16.3 / 34.4–39.0 | 5.1–6.8 / 6.8–8.0 | 266–269 / 100–109k |
| Released crowd | 40.65 / 38.97 | 43.11 / 47.39 | 16.5–16.6 / 61.1–62.6 | 5.6–6.2 / 36.4–36.7 | 4.5–5.6 / 5.8–7.1 | 209–230 / 72.9–90.8k |

*\*Codex sedan moved only 3.30–3.76 s before the sign area; `Outer_Z345` ran 7.87/8.00 s sustained at 44.0 studs/s (`320.2` studs).*

- **Server released-crowd**: Codex `phys p95 7.14 / 6.71 ms`, `hb p95 1.25 / 1.01 ms` → Post-opt Cycle 1 `phys p95 4.58 ms`, `hb p95 0.78 ms`; Cycle 2 `phys p95 4.47 ms`, `hb p95 0.98 ms`.
- **Individual non-KO ragdoll recovery**: verified `Dummy_7` (`2.6 s`, `hp=98`, `ko=false`, `Running`) and `Dummy_30` (`2.8 s`, `ko=false`) both ragdolled and recovered cleanly; `nonKoStuck=0` across all sweeps. (KO'd NPCs stayed ragdolled as intended.)
- **Console & checks**: zero client script errors, zero new server errors (existing `203785492` type warning and `FilteredText` sound logs only). `run-tests.bat`: Lune **17/17**, Selene 0 errors/0 warnings, Rojo build passed. All 11 synced scripts matched disk byte lengths in Studio Edit (203 scripts total).

### `VehicleHudGui` fix & next-wave hotspot diagnostic
- **Ownership conflict resolved**: `HudLayout.luau` already owns `VehicleHudGui.Enabled` (hiding it when a modal or Tasks drawer opens). Removed `VehicleHudGui` from `IdleScreenGuiCuller.luau` and updated `HudLayout.luau` to check direct `GuiObject` visibility (`not modal and not open and anyCarUi`) and watch `Visible`/`ChildAdded`/`ChildRemoved` on `VehicleHudGui`. Studio Play verified: fresh boot **`0/10`** idle ScreenGuis enabled; seated `true` → Arsenal modal open `false` → modal closed `true` → exited car `false`; zero new console errors.
- **Next-wave optimization targets measured (read-only)**:
  - **Hidden modal UI split (DONE locally)**: moved `RagdollToyboxUi.ArsenalModal` (`603` desc) → `RagdollArsenalModalGui` (`DisplayOrder = 15`) and `CityChaosGui.CityChaosDrawer` (`219` desc) → `CityChaosDrawerGui` (`DisplayOrder = 15`), both registered in `IdleScreenGuiCuller`, and gated hidden `refreshUi()` (21-card loop) and `applyBreachSnapshot`/`applyCoopSnapshot` DOM rebuilds while closed (flushed on open). Live Studio Play (`1920×1080`, `Level21`, `GlobalShadows=true`, `Clouds=0.40`): **`0/12`** idle ScreenGuis enabled on boot and after closing; `RagdollToyboxUi` `674 -> 71` desc, `CityChaosGui` `252 -> 32` desc; enabled `PlayerGui` total `1,221 -> 399` (**`-67.3%`**, `45` `UIStroke`, `3` `UIGradient`, `100` texts; `2,542` desc disabled). Verified Street HUD, Arsenal (`B`, `GridCell 226x174`), World drawer (`C`, `WorldActionsAbs 613x218`, all 11 buttons `icon=true`), `C -> B -> Esc` mutual exclusion, and zero new console errors. *(Note: `Escape` opens Roblox's CoreGui menu, setting `GuiService.MenuIsOpen=true`, which suppresses `CAS` `C` until closed; toggling `C` while `MenuIsOpen=false` works cleanly.)*
  - **Post-split MicroProfiler (`microprofile-20261220-215210.html`, 64 frames, `0` frames `>200 ms`, `MenuIsOpen=false`, `LadderRaycast=0`) vs `212016`**: `[UI] fillGuiVertices` `1.037 -> 1.008 ms` (`max 1.65 -> 1.58`, `calls=300` = 5/frame), `[UI] TextRender::render` `0.152 -> 0.154 ms` (`4,055 -> 4,123` calls), `[UI] Process GuiEffect` `0.095 -> 0.102 ms` (`8,260 -> 8,556` calls), `[Render] UpdateUILayouts` `0.171 -> 0.172 ms` (`181 -> 180`), `[UI]` group `1.30 -> 1.25 ms` (`max 2.06 -> 1.84`), `[UI] TweenService` `0.039 -> 0.015 ms`. *(Diagnostic note: `215205`, clicked immediately on `Legacy HTML format`, had a `1,126.5 ms` click frame and stale `TimerInfo` matching `212016`, so it was discarded.)* Key takeaway: `[Render] Prepare2dWindow` (`0.989 ms`, `240` calls = 4 Studio `PluginGui` windows/frame) dominates `fillGuiVertices`, and `Workspace` keeps `128` enabled `SurfaceGui`s (`349` desc) + `9` `BillboardGui`s (`36` desc). Roblox already skips `Visible=false` `GuiObject` subtrees for vertex/text passes, so further `ScreenGui` micro-splitting is not a meaningful frame-time lever; the real remaining game CPU/render levers are `StreamingEnabled` (`CullJob`/`queryOcclusion` `2.07–2.22 ms`) and awake NPC gear parts.
  - **Distant world geometry (`StreamingEnabled=false`)**: `9,257` `BasePart`s total (`CityBlock=4,579`, `CityDistricts=2,397`, `Vehicles=955`, `Dummies=583`, `WorkshopLab=415`, `AlchemyStations=183`); **`3,918` (`42.3%`)** are `>250` studs from Main Street (`2,656` `CityBlock` + `1,262` `CityDistricts`), and `1,368` are `>400` studs away. Evaluating `StreamingEnabled` (with `WaitForChild` audit) targets `CullJob`/`queryOcclusion` (`2.15 ms`).
  - **Physics `MovingPrimitives=615` / `Contacts=732` on Server**: only **`7` of `118`** unanchored assemblies are awake — all 7 are `Dummies` (`194` awake parts, ~`29` parts each including cosmetic gear). `Vehicles` (`955` unanchored parts), `CityBlock` (`130`), and `CityDistricts` (`92`) are all asleep (`0` awake).

### Still open
- **Stable 60 FPS proof outside Studio RDP**: verify in standalone Roblox Player or local non-RDP display (no Studio 4th `Scene2D` swapchain) plus long memory soak.
- **Live multiplayer, physical mobile/gamepad devices, and full `Outer_Z` expressway loop** (and `CityVM.rbxl` snapshot itself was not overwritten on disk; Rojo serves `src/` on port 34873).


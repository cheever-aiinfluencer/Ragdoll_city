# `[🗣️TALKING] Realistic Ragdoll City` — High-Retention & Studio-Quality Production Spec

> **Goal:** Elevate the working Slices 1–6 codebase from "running prototype" to a **cohesive, studio-grade, high-retention front-page Roblox release** matching the polish and addictive hooks of the 40K-CCU *Ragdoll City* + 7.3K-CCU *Ragdoll Streets* + 76K-CCU *Hyper Realistic Ragdoll* while keeping our unique moat front and center.

---

## 0. HARD ANTI-PLACEHOLDER STANDARD (ORCHESTRATOR REJECTS VIOLATIONS IMMEDIATELY!)
**NEVER ship "just enough to check a box in code."** Every single system must look finished, feel tuned, and actually work end-to-end before a section passes:
1. **Auto-Aim Cursor (NO Giant `AUTO` Circle!):** Replace any giant circle or `"AUTO"` billboard with a **sleek, minimal dynamic corner-bracket reticle + subtle center dot** that smoothly glides from person to person as you pan your camera.
2. **Hold-to-Drag Lanyard / Tether (`R`):**
   - Cursor snaps cleanly onto the target dummy/object in front of you.
   - **Press & HOLD `R` (or Hold Lasso button on Touch/Gamepad):** Immediately attaches a taut glowing lanyard to the target in your cursor so you can **physically DRAG & SWING them** as you move/turn.
   - **While STILL holding `R`:** Press **`LMB` / `F` (Throw/Yank)** to violently **YANK or THROW them** in the exact direction you're turning/facing (with launch momentum + trail + `LAUNCH XX STUDS` popup!), OR press **`E` (Tie)** aimed at a second object/car/post to tie them together!
   - **Release `R`:** Cleanly detaches with zero stuck beams.
3. **Finished Weapons & Toys Screen (NO Awkward Text Placeholder Grid!):**
   - Full, real, usable selection across crisp tabs (`MELEE`, `GUNS`, `THROWABLES`, `EXPERIMENTAL`, `GADGETS` — e.g. Fists, Bat, Crowbar, Sledgehammer, 9mm Pistol, .45 Pistol, Shotgun, SMG/UZI, RPG, Grenade, Sticky Bomb, Oil Sprayer, Flamethrower, Freeze Ray, Shrink/Grow, Gravity Gun, Vacuum, Black Hole, Lanyard, Balloons, Mini Rockets, Magnets).
   - **Every single item** has: (a) a real modeled 3D handheld visual + firing VFX/projectile/SFX, (b) a clean card UI with proper ViewportFrame/icon preview, crisp title, real price & unlock requirement (zero overflowing awkward text!), and (c) **a working escalating unlock curve** (30s → 90s → 3m → 6m → 12m → 20m) where buying/earning ACTUALLY unlocks, equips to the hotbar, persists in DataStore, and fires cleanly!
4. **Full 4-Platform Support (Computer + Tablet + Phone + Console — Load `roblox-input` + `roblox-gui`!):**
   - **Computer:** Keyboard + Mouse + Trackpad-friendly Auto-Aim.
   - **Phone & Tablet:** Clean `TouchEnabled` responsive layout (`UIScale` / safe margins, never overlapping or giant) with ergonomic thumb buttons (Punch/Fire, Hold-Lasso + Yank, Drive pedals).
   - **Console (Xbox/PS):** Full `GamepadEnabled` bindings (`ContextActionService` + `GuiService.SelectedObject` D-pad/A/B modal focus) so EVERY menu & action works smoothly with a controller!

---

## 1. High-Retention Architecture (What Turns Visitors Into 20+ Min Sessions & D7 Returners)

| Retention Window | What Must Happen | Concrete Systems Owning It |
|---|---|---|
| **0–60 Seconds (Zero Drop-Off)** | Spawn facing Main Street & Bio-Lab; immediately see a **floating waypoint pin** (`1/7 Rob a Store Register · +$500`), throw a punch/tether with **Auto-Aim ON**, hear a crisp talking NPC react, and see flying `$` cash + glowing X-Ray bone crack. | `StarterOnboardingService`, `AutoAimController`, `PlayerMeleeAnim`, `XRayImpactCam`, `SpatialVoiceClient` |
| **Minutes 1–5 (Dopamine Escalation)** | Constant top-right **`🏆 Next Unlock (X/10)`** bar; unlock first car/weapon in <90s; fast GTA driving + Stunt Jumps (`+$25 LAUNCH 45 STUDS`); Rob `BURGER BLITZ` or `CITY BANK` (alarm sirens + cops!). | `UnlockProgressTracker`, `VehicleFactory`, `StoreRobberyService`, `StuntClipboard`, `SupplyCrateService` |
| **Minutes 5–20 (Creative Toybox & Mastery)** | Duck into the premium **Workshop Bio-Lab**; mix 2–3 serums in a real glowing **Serum Alchemy Machine**, bolt a **Jetpack Arm** onto a dummy on a real **Cybernetic Workbench**, build a **Rube Goldberg Trap**, pull the **Big Red Bay Door**, and watch your creation chaos-sprint into Rival Gangs & Cops. | `LabMachineUpgrader`, `AlchemyService`, `ProstheticsService`, `ContraptionBuilder`, `GangPatrolService` |
| **Day 1 → Day 7 Returners** | **7-Day Daily Rewards** (Streak Shield), **22-Mutation Codex**, **5 Saved Trap Presets**, **`SANDBOX` Power Panel** + **`NPC LOOK` Customizer**, **`MULTIPLAYER` Lobby Codes** (play with friends, Passive PvP toggle), and **9 R$ Starter Pack** first-buy icebreaker. | `DailyRewardService`, `SandboxSettingsUi`, `NpcLookCustomizer`, `MultiplayerLobbyUi`, `PassManager` |

---

## 2. Orchestrator Governance & Verification Protocol (MANDATORY)

### Retry & Escalation Caps (Zero Token Spiral)
1. **Subagents:** Maximum **2 retries** on any build, lint, or Studio verification failure. If still failing after Retry #2, **stop immediately and escalate** to the Orchestrator with exact error + file/line.
2. **Orchestrator:** Maximum **3 attempts** to diagnose, patch, and re-verify an escalated issue. If still unresolved after Attempt #3, **record it concisely in `BLOCKERS.md`** (root cause, attempted fixes, impact) and **move on to the next section** — never stall overnight.
3. **Token Discipline:** Follow `AGENTS.md` strictly: keep modules `< 220` lines, read only `STATUS.md` + `STUDIO_QUALITY_SPEC.md` (current section) + target files, and load ONLY `roblox-collaboration-mode` + the exact skills listed for each section.

### Mandatory "Does This Look Studio-Made?" Gate (After EVERY Section)
Before advancing to the next section, the Orchestrator MUST run a live Studio MCP Playtest and verify ALL FOUR:
1. **Visual Craft Check (Screenshot Inspection):** Take checkpoint screenshots and critically ask:
   - *Does this look like a real front-page Roblox studio made it, or like a flat colored placeholder box?*
   - *Are proportions, lighting, depth, trim, frames, and signage sharp and cohesive?*
2. **Modal & UI Integrity Check:** Open **every** touched modal/panel, verify matching dark-glass theme/typography/corner radius, verify **only 1 modal stays open at a time** (mutual exclusion!), verify **`X` button and `Esc` close it cleanly**, and verify **zero overlap** with Roblox topbar, notifications, or minimap.
3. **Interactive Trigger & Door Check:** Verify every door swings/slides smoothly, every `ProximityPrompt` / click trigger fires the exact expected server & client outcome, and nothing is blocked by invisible walls or Z-fighting.
4. **Physics Chain Check:** Verify actual runtime physics values (velocities, attachment distances, constraint cleanup, zero leaked `VectorForce`/`Highlight`/`BillboardGui`, `badHeads = 0`, zero new Studio Output errors).

---

## 3. Section-by-Section Production Breakdown (`Part → Connected To → Must Watch Every Time`)

### SECTION A — Fast GTA Driving, Stunt Jumps, Destructible Trees & Dopamine Feedback
**Skills:** `roblox-collaboration-mode`, `roblox-physics`, `roblox-audio`, `roblox-animation-vfx`, `roblox-gui`, `roblox-player-psychology`
- **Part A1: Fast Arcade GTA Vehicles + Drift + Speedometer + Radio (`VehicleFactory`, `TrafficAndRoadRage`, `VehicleHudClient`)**
  - *Connected To:* `WantedEscalationService` (pursuit speed parity), `TrafficAndRoadRage` (visible seated `TrafficDriver` + crash ejection), `AutoAimController` (drive-by targeting).
  - *Must Watch Every Time:* Top speeds feel genuinely fast & controllable (`Sedan ~62`, `Police ~72`, `Muscle ~86`, `SWAT ~58`), `Space` handbrake emits real wheel drift smoke + skid SFX, Speedometer + `[Q] CITY FM` radio UI appears ONLY while seated and hides cleanly on exit, zero flipped/stuck cars on spawn, seated NPC drivers still cruise smoothly and eject cleanly on crash.
- **Part A2: Stunt Jump Ramps & Snapping Destructible Trees (`CityDecorBuilder`, `StorefrontBuilder`, `WorldResetService`)**
  - *Connected To:* `StuntClipboard` (`+$25 LAUNCH XX STUDS` air-distance tracker), `WorldResetService` (respawns snapped trees/signs cleanly).
  - *Must Watch Every Time:* 4 chevron Stunt Ramps grounded flush (`>= 0.2` stud clearance, zero Z-fighting, car tires don't snag on lip), trees snap cleanly at the trunk on high-speed impact, tumble over hoods without flinging cars into space, and clean up via `Debris`.
- **Part A3: Cash Bursts, Combo & Next-Unlock Bar (`SlowMoAndVfx`, `HudController`, `UnlockProgressTracker`)**
  - *Connected To:* `ProfileService` / `StuntClipboard` / `ToyCatalog` / `VehicleFactory`.
  - *Must Watch Every Time:* Green `$` particles burst visibly on ragdoll hits/KOs (capped for FPS), `COMBO xN` & `+$XX LAUNCH YY STUDS` callouts animate cleanly without overlapping HUD, top-right `🏆 Unlock: [Item] (X/10)` accurately reflects real player progress and updates live!

---

### SECTION B — Enterable Buildings, Interiors, Robbable Registers, Bank Vault & Rival Gangs
**Skills:** `roblox-collaboration-mode`, `roblox-building`, `roblox-npc-ai`, `roblox-scripter` (persona), `roblox-audio`
- **Part B1: Enterable Storefronts & Interiors (`StorefrontBuilder`, `StoreRobberyService`)**
  - *Connected To:* `WantedEscalationService` (robbery adds Wanted Stars + spawns Police), `ProvocationService` (clerk reacts verbally & panics!), `StarterOnboardingService` (`1/7 Rob a Store Register`), `WorldResetService`.
  - *Must Watch Every Time:* **Every major Main Street building (`BURGER BLITZ`, `DONUTS`, `CITY BANK`, `AUTO SHOP`) has a real openable `[E]` door** (hinged/sliding, wide enough so players/ragdolls never snag!), **real furnished interior** (checkered/tile floor, ceiling light, counter, booths/shelves/vault bars, display props — NOT an empty box!), working **Hold-`[E]` Cash Register / Bank Vault** (`Popping Drawer → Grabbing Cash → Cash payout + cooldown`), and **loud Bank Alarm siren + flashing red beacon** on `CITY BANK` heist!
- **Part B2: Rival Street Gangs (`GangPatrolService`, `NpcBrain`, `NpcAppearanceBuilder`)**
  - *Connected To:* `SandboxRulesService` (`Hostility` + `Gang Friendly Fire`), `SpatialVoiceClient` (gang barks), `DummySpawner` (respects `MaxActiveDummies`).
  - *Must Watch Every Time:* Distinct red/purple street gang members cruising in lowriders or guarding corners, wearing crisp fitted gang bandanas/accents (never bulky boxes!), reacting to provocations/turf intrusions, and fighting rival gang members when `Gang Friendly Fire` is ON.

---

### SECTION C — Premium Workshop Bio-Lab Machines (Upgrade Off "Colored Kids' Board" Look!)
**Skills:** `roblox-collaboration-mode`, `roblox-building`, `roblox-animation-vfx`, `roblox-lighting`, `roblox-physics`
- **Part C1: Premium Serum Alchemy Mixer (`LabDetailBuilder`, `AlchemyService`, `AlchemyStations`)**
  - *Connected To:* `AlchemyCodexUi`, `SerumEffectApplier` (mutations + live Helium/Giant voice pitch), `StuntClipboard`.
  - *Must Watch Every Time:* Replace flat colored blocks with a **studio-grade sci-fi industrial alchemy station** — brushed steel chassis, dark recessed control screen, **3 translucent glass containment cylinders filled with glowing colored liquid + rising bubble particles**, metal pipe manifold feeding a central mixing chamber, glowing reagent vials on a stepped rack, and an active **mixing surge animation + hiss/bubble SFX + glowing steam burst** whenever a serum is synthesized!
- **Part C2: Premium Cybernetic Prosthetics Workbench (`LabDetailBuilder`, `ProstheticsService`, `ProstheticsStations`)**
  - *Connected To:* `BodyScanUi` (Doctor Mode), `ProstheticsApplier` (`SpringLegs`, `JetpackArm`, `MagnetHead`, `WreckingArm`, `ThrusterPack`).
  - *Must Watch Every Time:* Brushed gunmetal surgical/engineering bay with overhead articulated robotic arm frame, glowing cyan holographic blueprint screen, metallic tray holding visible prosthetic previews, and spark/weld VFX + mechanical ratchet SFX when bolting a prosthetic onto a dummy!
- **Part C3: Premium Control Deck Consoles & Big Red Bay Door (`WorkshopLabBuilder`, `LabHazardController`, `LabHazardEffects`)**
  - *Connected To:* All 5 Lab Hazards (`ZeroG`, `DropPit`, `Crusher`, `WindTunnel`, `FireHazard`), `NpcBrain` (released dummies flood Main Street!), `WorldResetService`.
  - *Must Watch Every Time:* Recessed angled control desks with glowing status gauges, physical moving lever arms + blinking amber beacons when active, animated heavy steel containment shutter with warning chevron trim & siren when releasing Lab dummies onto Main Street, and **every single hazard physics chain verified one-by-one** (Zero-G floats 10s, Drop Pit drops & launches out, Crusher slams & damages, Wind blows across chamber, Fire ignites & triggers screams).

---

### SECTION D — Toggleable Auto-Aim, `SANDBOX` Power Panel, `NPC LOOK` Customizer & Click-Only Doctor Mode
**Skills:** `roblox-collaboration-mode`, `roblox-input`, `roblox-camera`, `roblox-gui`, `roblox-experience-designer` (persona), `roblox-scripter` (persona)
- **Part D1: Toggleable Auto-Aim (`AutoAimController`, `InputBinder`, `GrabClient`, `ToybarAndShopUi`)**
  - *Connected To:* Guns, Combo Weapons, **Tether Rope / Lasso**, Grab, Melee, Syringe Launcher, Drive-By shooting, `SandboxSettingsUi` (`Auto-Aim ON/OFF`).
  - *Must Watch Every Time:* ON by default for laptop trackpad & mobile; locks smoothly onto nearest valid dummy/vehicle/barrel inside `~35°` forward cone; displays crisp subtle target lock ring on locked entity; Tether Press 1 & Press 2 lock cleanly without missing; turning Auto-Aim OFF restores pure cursor aiming immediately.
- **Part D2: `SANDBOX` Control Drawer + `NPC LOOK` Live Customizer (`SandboxSettingsUi`, `SandboxRulesService`, `DummySpawner`, `NpcAppearanceBuilder`)**
  - *Connected To:* `AutoAimController`, `SlowMoAndVfx` (blood style/color), `DummySpawner` (`Ragdoll Count` 6/12/18/24), `NpcBrain` (`Hostility` Peaceful/Normal/Aggressive/Riot), `WantedEscalationService` (`Wanted Stars ON/OFF`), `GangPatrolService` (`Gang Friendly Fire`), `Humanoid` (`Run Speed` / `Gravity`).
  - *Must Watch Every Time:* Every single toggle & slider visibly changes live game behavior immediately, `NPC LOOK` customizer updates both preview and street NPCs (Body: `Man / Blocky / Woman / Mixed`, Face: `Man / Woman / Mixed / Classic`, Outfit accent, Blood color: `Red / Purple / Cyan / OFF`), and never resets or leaks detached heads (`badHeads = 0` after every switch!).
- **Part D3: Click-Only Doctor Mode (`BodyScanUi`, `BodyScanService`)**
  - *Connected To:* `LimbDamage`, `ProstheticsService`, `HudController`.
  - *Must Watch Every Time:* Diagnostic sheet (Alive/Dead, Blood %, 6-limb fracture readout, Heal / Revive / Bolt Prosthetic buttons) **NEVER opens on accidental touch or bump** — ONLY opens when the player explicitly activates **Doctor Mode** and clicks a dummy!

---

### SECTION E — Unified Studio UI Polish, 7-Step Onboarding Waypoint, `MULTIPLAYER` Lobby & 9 R$ Starter Pack
**Skills:** `roblox-collaboration-mode`, `roblox-gui`, `roblox-experience-designer` (persona), `roblox-networking`, `roblox-player-psychology`
- **Part E1: Unified Modal Manager & Visual Consistency Audit (ALL `client/UI/`, `Slice2UI/`, `Slice3UI/`, `Slice4UI/`, `Slice6UI/` panels)**
  - *Connected To:* Every single modal (`Store`, `Daily Rewards`, `Toybox/Weapons`, `Cars`, `Trap Builder`, `Alchemy Codex`, `Sandbox`, `NPC Look`, `Doctor Mode`, `Multiplayer Lobby`, `City/Co-op`).
  - *Must Watch Every Time:* **Create one tiny shared `ModalManager.luau`** so opening ANY modal automatically closes any other open modal (zero stacked windows!), **`Esc` and `X` close every modal cleanly**, every modal shares the exact same cohesive **dark-glass + crisp border + bold Gotham typography + hover/press feedback**, and nothing overlaps Roblox's Topbar, chat, or minimap on desktop or mobile!
- **Part E2: 7-Step Guided Onboarding Waypoint + `MULTIPLAYER` Lobby Picker + `9 R$` Starter Pack (`StarterOnboardingService`, `MultiplayerLobbyUi`, `MonetizationConfig`, `StoreAndDailyUi`)**
  - *Connected To:* `StoreRobberyService`, `ToybarAndShopUi`, `VehicleFactory`, `WorkshopLabBuilder`, `AlchemyService`, `PartyService`.
  - *Must Watch Every Time:* Floating glowing distance beacon guides `1/7 Rob a Store → 2/7 Buy a Weapon → 3/7 Call a Car → 4/7 Enter Bio-Lab → 5/7 Pull a Hazard Lever → 6/7 Mix a Serum → 7/7 Open Bay Door` (skippable anytime); `MULTIPLAYER` modal cleanly shows `Public Server`, `Make a Private Lobby` (6-char code), `Join by Code`, and `PvP Safe Shield (3m) + Passive PvP Toggle`; `Starter Pack (9 R$)` sits cleanly as a placeholder DevProduct with zero fake countdown timers.

---

### SECTION F — Final Full-Game "Studio-Made" QA Sweep & Publish Readiness
**Skills:** `roblox-collaboration-mode`, `roblox-publish-checklist`, `roblox-security`, `roblox-performance`, `roblox-studio-mcp`
- End-to-end Playtest across ALL 5 districts + ALL enterable buildings + ALL Lab machines + ALL modals + ALL physics systems:
  - Verify `rojo build` exit `0`, Lune specs pass, Selene `0` errors, zero new Studio Output errors.
  - Capture a final **Studio Showcase Screenshot Set** (Main Street, Enterable Store Interior, Premium Bio-Lab Serum Mixer & Cybernetic Workbench, Driving/Stunt Jump, Auto-Aim + X-Ray Impact, Sandbox/NPC Look/Store Modals).
  - Update `STATUS.md` (<35 lines), `PUBLISH_AUDIT.md`, and `BLOCKERS.md` (if any unresolved items exist).
  - **DO NOT publish or hardcode live Robux IDs** — stop cleanly for owner review in the morning!

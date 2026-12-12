# `[🗣️TALKING] Realistic Ragdoll City` — Master Session & Direction Log

*Last updated: 2026-12-09 · Workspace: `C:\Users\admin\OneDrive\Desktop\ragdoll-project` · Rojo port: `34873` (`start-rojo.bat`)*

---

## 1. Where We Are Right Now (Verified on Disk & in Roblox Studio)
- **Codebase:** `109` modular Luau files (`rojo build` exit `0`, zero Studio Output errors, `badHeads = 0`).
- **Completed & Studio-Verified Foundations:**
  - **Core Physics & Combat:** Official Roblox `Man` R15 sculpted matte-white ragdolls (`86500008` etc.) with attached classic `Head` (`Neck` `Motor6D`), `BallSocketConstraint` ragdoll & recovery, localized 6-limb HP/fractures, procedural player Punch/Shove arm animations + swoosh trails, visceral hit-flash/droplets/bruise/scorch/camera shake, **15-bone Glowing Internal X-Ray Skeleton (`XRayImpactCam.luau`)**, Grab/Throw beam, Slow-Mo (`T`), and true 10s per-limb weightless **Zero-G** chamber.
  - **Talking GTA Street AI:** 4 archetypes (`Coward`, `Hothead`, `Medic`, `Cop` + `SWAT`), 12-state official classic `FaceCatalog.luau` (`Man`/`Woman` 50/50 civilians, `Serious Scar` Hothead, `Grr!` fighting, `>_<` pain, `Shocked` mid-air, `Aghast` panic, `Dizzy` KO, `Drool` dazed; 3 optional custom PNGs staged in `assets/faces/`: `swat_headset.png`, `coward_crying.png`, `mutant_horror.png`), relaxed GTA stroll (`4.5–6.0` studs/s + scaled R15 walk tracks), staggered Victim/Witness/Cop reactions, **single-speaker GTA voice queue (`MAX_CONCURRENT_SPEECH = 1`)**, compact `140×28` floating speech pills.
  - **World & Systems:** Interconnected sunny city (`280`-stud Main Street + `54`-stud South Connector to `SUNNY CUL-DE-SAC`, `HighwayOverpass`, `ConstructionSite`, grounded `2400×2400` perimeter, `PixelsPerStud = 90` HD signs, crisp non-hazy daylight), connected **Workshop Bio-Lab** (5 hazard levers + **Big Red "Release to Street" Bay Door**), 4 drivable vehicles + visible seated `TrafficDriver` NPCs with crash ejections, 1–5 Wanted Stars, 10 toys/weapons + Tether Preview Beam & Lasso Yank, 9 snap-together contraption parts + 5 DataStore save presets, 22-recipe **Syringe Alchemy** + **Mutation Codex**, **Body Scanner** + 5 bolt-on **Cybernetic Prosthetics**, City Chaos Breaches, Co-op Party mode, **7-Day Daily Rewards**, ethical placeholder **Game Passes / Dev Products** (`MonetizationConfig.luau`), Analytics, and `PUBLISH_AUDIT.md`.

---

## 2. Owner's Creative Vision, Vibe & Reference DNA
- **Positioning ("Familiar Wrapper, Unmistakable Upgrade"):** Combine the proven hooks of the top live ragdoll hits we studied while beating their pain points:
  - ***Ragdoll City* (40K CCU clip):** Fast snappy GTA arcade driving + handbrake drift smoke + speedometer + in-car radio (`CITY FM`), Stunt Jumps across the city, destructible snapping trees, Rival Gangs in lowriders, flying `$` cash bursts + `COMBO` + `LAUNCH XX STUDS`, top-right `🏆 Unlock: Next Item (X/10)` bar, **`SANDBOX` God-Mode Panel** (`Auto-Aim`, `Violence/Blood`, `Ragdoll Count`, `Hostility`, `Gravity`, `Speed`, `Wanted Stars`), **`NPC LOOK` Customizer**, `MULTIPLAYER` Lobby Code picker, `9 R$` Starter Pack.
  - ***Ragdoll Streets* (7.3K CCU clip):** Walk-in enterable storefronts with working doors + **Robbable Cash Registers & Bank Vault Alarm**, **7-Step Guided Tutorial with floating distance waypoint**, optional PvP with New-Player Safe Timer + Passive Mode toggle.
  - ***Hyper Realistic Ragdoll* (76K CCU) & Doctor Mode:** Explicit **Click-Only Doctor Mode** (shows Alive/Dead, Blood %, Injured Limbs, Fractures & Heal/Prosthetics ONLY when you activate Doctor Mode and click a dummy — never auto-popping on touch).
  - **Owner's Unfair Moat (What NONE of Those Have):** Real 3D Talking & Provoking NPCs, Workshop Bio-Lab + Big Red Release Bay Door, Build-Your-Own Contraptions with Save Slots, 22-Combo Syringe Alchemy Codex, Bolt-On Cybernetic Prosthetics, Glowing Internal X-Ray Skeletons, and **Trackpad/Mobile-Friendly Toggleable Auto-Aim**.
- **Maturity & Safety:** **Mild Blood & Repeated Violence** (+ Clean/YouTube-Safe & custom blood color options).
- **Non-Negotiable Quality Bar:** Must feel **studio-made and publish-ready**, NOT like cheap colored placeholder boxes or clunky menus.
- **Hard Boundaries:** **DO NOT publish the place or hardcode live Robux IDs** automatically — leave `MonetizationConfig.luau` placeholder IDs and `PUBLISH_AUDIT.md` ready for owner sign-off.

---

## 3. Next Direction — Studio-Quality Polish & Completion Run
Execute **`STUDIO_QUALITY_SPEC.md`** section by section under strict Orchestrator governance:
- **Subagent retry cap:** Max **2 retries** → escalate to Orchestrator.
- **Orchestrator retry cap:** Max **3 tries** → log in `BLOCKERS.md` and continue.
- **Mandatory Visual + Functional Studio Gate** after every section (check every modal open/close/consistency, every door/interior/trigger, every Lab machine's visual craftsmanship, and every physics interaction one-by-one).

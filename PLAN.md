# Ragdoll Project — Milestone Plan (GTA-Style City + Connected Secret Lab)

Each slice delivers a playable, verified build in Roblox Studio via Rojo (`rojo serve default.project.json`).
**Rule:** Load `roblox-collaboration-mode` first, then the skills listed for the active slice. Do not start the next slice until the current slice is verified in Studio.

---

## Slice 1 — Core Active-Ragdoll Feel, Talking Provoking NPCs & Starter City Block + Lab (CURRENT)
**Skills:** `roblox-physics`, `roblox-npc-ai`, `roblox-audio`, `roblox-animation-vfx`, `roblox-performance`
- [ ] **Active-Ragdoll Dummy Rig:** `BallSocketConstraint` limb rig with localized limb HP, bone-fracture thresholds, limping/crawling, impact bracing, and clean state recovery (no leaked constraints).
- [ ] **GTA-Style Talking & Provoking NPC AI (4 Archetypes):**
  - **Hothead / Brawler:** Provokes you on bump/proximity or Taunt (`E`), squares up, throws punches, and grabs fallen props to fight back.
  - **Coward:** Nervous warnings, panics & flees from fire, vehicles, and fights.
  - **Paramedic / Medic:** Rushes to drag and stabilize downed ragdolls.
  - **Street Cop:** Reacts to fights (including NPC-started brawls!) and chases troublemakers.
  - **Hybrid 3D Spatial Voice:** Instant bark pool (`AudioPlayer` → 3D `AudioEmitter` on head, with Slow-Mo/pitch scaling) + throttled Roblox `AudioTextToSpeech` for personalized/context-aware trash talk + optional subtitles.
- [ ] **Core Player Combat & Physics Controls:** Punch/shove/ragdoll melee, Grab/Swing/Throw beam, **Taunt / Antagonize (`E`)**, Slow-Mo toggle (`T`), and **Mild Blood + Repeated Violence** VFX with optional Clean toggle.
- [ ] **Starter City Block + Connected Secret Physics Lab:** Bright 1-block street intersection (destructible stop signs, streetlights, trash cans, sidewalk crowds) seamlessly connected to your **Secret Lab** with physical control-room levers (**Zero-G, Drop Pit, Crusher, Wind Tunnel, Fire**) + **1-click Reset Block/Lab**.
- [ ] **Performance Guardrails:** Strict NPC/debris/VFX budgets and `Debris:AddItem` cleanup for smooth mobile & desktop play.

## Slice 2 — Vehicles, Wanted Stars, Combo Toybox & Fast Unlock Loop
**Skills:** `roblox-physics`, `roblox-game-design`, `roblox-player-psychology`, `roblox-gui`, `roblox-networking`, `roblox-data`
- [ ] **GTA Vehicles & Road Rage AI:** Drivable muscle car, police cruiser, SWAT van, and city traffic where blocked/kicked drivers yell out the window and **bail out to fight you** (leaving the car stealable!).
- [ ] **1–5 Wanted Star Escalation:** Escalates from patrol cops → SWAT vans → Helicopter → Heavy Juggernaut/Tank, plus circular minimap & cash counter.
- [ ] **Attachable Physics Gadgets:** Tether Rope Gun (tie dummies/cars to lampposts, fans, or each other), Stick-On Mini Rockets, Balloons, Magnets.
- [ ] **Systemic Combo Weapons:** Gravity Gun (pick up & smash cars/NPCs!), Oil + Flamethrower, Freeze Ray (slide/shatter), Shrink/Grow Ray, Vacuum Cannon.
- [ ] **Fast Progression Loop:** 3-minute early unlock cadence, **Lab Clipboard Stunts** (3 rotating micro-challenges), **Containment Supply Crates** (free trial drops of high-tier toys), and versioned DataStore schema (owner approval before lock-in).

## Slice 3 — Build-Your-Own Traps & Machines (Lab + Street Placement)
**Skills:** `roblox-physics`, `roblox-building`, `roblox-gui`, `roblox-input`, `roblox-data`
- [ ] **Modular Snap-Together Contraption Parts:** Spring launchers, conveyor belts, industrial fans, piston crushers, swinging wrecking balls, spinning hammers, launch ramps, explosive barrels, pressure-plate/tripwire triggers.
- [ ] **Lab AND Street Deployment:** Build Rube Goldberg chambers inside the Secret Lab OR drop portable ambush traps straight onto Main Street to launch pursuing SWAT vans.
- [ ] **Save & Load Chamber/Trap Presets:** Save 3–5 custom contraption builds to DataStore with 1-click spawn & reset.

## Slice 4 — Combinable Syringe Alchemy Codex & Cybernetic Prosthetics
**Skills:** `roblox-game-design`, `roblox-gui`, `roblox-physics`, `roblox-animation-vfx`, `roblox-data`
- [ ] **Serum Mixer Station:** 8 base serums (Giant, Tiny, Bouncy, Fire, Cryo, Aggressive, Magnet, Helium — with Helium/Giant live voice pitch shifts!) combinable in 2–3 blends → 20+ compound mutations you can unleash straight onto Main Street.
- [ ] **Mutation Codex UI:** Discoverable recipe journal with silhouette hints and milestone rewards.
- [ ] **Body Scan & Cybernetic Prosthetics Workbench:** Live limb/bone scanner + bolt-on chaotic prosthetics (**Spring Legs, Jetpack Arm, Magnet Head, Wrecking Arm, Thruster Pack**) that alter ragdoll physics and street AI behavior.

## Slice 5 — Expanded City Districts, Containment Breaches & Co-op Party Mode
**Skills:** `roblox-building`, `roblox-networking`, `roblox-server-data`, `roblox-npc-ai`, `roblox-camera`
- [ ] **Expanded Interactive City Zones:** Highway Overpass Pileup, Collapsible Skyscraper Construction Site, Destructible Suburban Cul-de-Sac (each with 1-click Reset).
- [ ] **City Chaos / Instability Breaches:** High chaos triggers city-wide events (Zero-G Outage, Giant Mutant Breach, Swarm Outbreak, Tornado/Meteor Strike) dropping rare blueprints.
- [ ] **Solo Default + Optional 2–4 Player Co-op City:** Private/party invites for co-op trap building, NPC Faction Wars, and 60s Chaos Score Attack rounds.

## Slice 6 — Viral Clip Polish, Monetization & Publish Readiness
**Skills:** `roblox-experience-designer`, `roblox-growth-design`, `roblox-security`, `roblox-publish-checklist`
- [ ] **Toggleable X-Ray Bone-Crack Impact Cam:** Brief dramatic slow-mo flash on huge hits (built for TikTok, YouTube Shorts & Roblox Moments).
- [ ] **Ethical Monetization:** Game Passes & Developer Products (server-verified, zero paywall anger), Daily Rewards streak.
- [ ] **Analytics & Publish Audit:** `AnalyticsService` retention funnels, full `roblox-publish-checklist`, and Roblox Mild Maturity Questionnaire verification.

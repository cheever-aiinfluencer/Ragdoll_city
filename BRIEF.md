# [🗣️TALKING] Realistic Ragdoll City — Game Design Brief

## Vision & Market Positioning ("Familiar Wrapper, Unmistakable Upgrade")
Players click experiences they immediately recognize from the current *Hyper Realistic Ragdoll* / *Bloody Ragdoll Physics* / *Ragdoll City* wave — and stay, favorite, and share when the exact frustrations of those games are fixed:
- **Way more free items + fast, rewarding unlocks** (zero paywall rage, 3-minute early escalation, free Supply Crate trials).
- **GTA-style Talking & Provoking NPCs** (3D spatial voices instead of silent text boxes).
- **A Connected Workshop / Bio-Lab Building right inside the City:** duck inside (or 1-click travel) to build custom traps/machines, mix Syringe Alchemy mutants, and bolt on Cybernetic Prosthetics — then pull the **big red "RELEASE TO THE STREET" bay-door lever** and watch your creations rampage through live traffic, talking pedestrians, and SWAT!

## Core Pillars
1. **Living Active-Ragdoll AI ("GTA-Style Talking NPCs That Provoke & Fight You")**
   - Euphoria-inspired reactive ragdolls: localized limb damage, limping, crawling, bracing for impact, grabbing ledges.
   - **GTA-Style Social Provocation & Emergent Street Fights:**
     - **Taunt / Antagonize button (`E`) & Bump Reactions:** Walk past or bump into NPCs and Hotheads/Brawlers will **provoke you first** (*"Watch where you're going!"*, *"You got a problem, [PlayerName]?!"*), square up, and throw punches or grab street props (stop signs, trash cans) to fight you!
     - **Bystander Crowd AI:** Nearby pedestrians cheer (*"FIGHT! FIGHT!"*), pull out phones, flee burning wrecks/cars, or yell *"I'm calling the cops!"*.
     - **Road Rage Drivers:** Block or kick a car and the driver yells out the window — push them again and they **bail out of their car to fight you** (leaving the car running!).
     - **NPC-vs-Cop Chaos:** Bait a provoked Hothead into swinging near a Cop (or hitting a Cop car) and watch the Police chase and ragdoll the NPC!
     - **4+ Distinct Archetypes:** **Coward, Hothead/Brawler, Medic/Paramedic, Cop/SWAT/Juggernaut**.
   - **Hybrid 3D Spatial Voice System (Huge Differentiator):**
     - *Layer 1 (Instant Zero-Latency Barks):* Pre-loaded voice lines routed through a 3D `AudioEmitter` in the dummy's head for provocations, screams, hits, road rage, fire panics, and chases — with live pitch modulation for **Slow-Mo, Helium, and Giant** mutations.
     - *Layer 2 (Dynamic Roblox `AudioTextToSpeech`):* Context-aware spoken lines (calling out the player's username, trash-talking during a fight, reacting to exact serum combos or custom traps) throttled cleanly within Roblox's `1 + 6 * CCU` requests/min quota.
2. **Build-Your-Own Traps & Machines (Signature Differentiator)**
   - Snap-together modular contraption builder: spring launchers, conveyor belts, industrial fans, crushers, wrecking balls, domino walls, launch pads, and trigger plates.
   - **Save & Load Chamber Presets** (DataStore-persisted) + **1-click Reset Room** for instant stunt iteration.
3. **Combinable Syringe Alchemy + Mutation Codex**
   - Mix **2–3 base serums** (e.g., Giant, Tiny, Bouncy, Fire, Cryo, Aggressive, Magnet, Helium) into compound mutations (*Flaming Rubber Titan*, *Ankle-Biter Swarm*, *Magnetic Balloon Bomb*).
   - Collectible **Mutation Codex** rewards players for discovering new recipes.
4. **Body Scan + Absurd Cybernetic Prosthetics**
   - Live anatomy/health scan showing broken bones and limb damage.
   - Repair dummies **or** bolt on chaotic prosthetics (**Spring Legs, Jetpack Arm, Magnet Head, Wrecking Arm, Thruster Pack**).
5. **Combo Weapons & Attachable Physics Gadgets**
   - Quality + systemic synergy over 100 reskinned guns: Oil + Fire, Freeze + Shatter/Slide, Shrink + Vacuum + Grow.
   - **Attachable Gadgets:** *Just Cause*-style Tether Rope Gun, Stick-On Mini Rockets, Balloons, Magnets, Springs.
6. **Fast Unlocks & Anti-Grind Progression**
   - **3-Minute Escalation:** unlocks at 30s, 90s, and 3 min so new players immediately feel powerful.
   - **Lab Clipboard Stunts:** 3 rotating micro-challenges (*"Attach 3 rockets to one dummy"*, *"Chain 3 hazards"*) that drive 15–20+ min sessions.
   - **Containment Supply Crates:** periodic drops granting free trial uses of late-game / premium tools.
7. **Solo Default + Optional 2–4 Player Co-op Labs**
   - **Solo by default** for ultra-crisp, zero-lag, zero-griefing physics.
   - **Optional 2–4 Player Party / Co-op Lab** to build machines together, spawn NPC faction wars, or compete in 60s Chaos Score Attacks.
8. **Built-In Viral Clip Engine**
   - Instant Slow-Mo toggle (`T`), optional brief **X-Ray Bone-Crack Impact Cam** on massive hits, and toggleable VFX intensity (Visceral vs. YouTube-Safe / Clean).

## Locked Decisions & Open Items
- [x] **Core Setting & Reference:** **GTA-Style Open City + Connected Secret Physics Lab** (inspired by *Ragdoll City* — `roblox.com/games/87240085704881` — combining bright street chaos, drivable vehicles, circular minimap, 1–5 Wanted Stars escalating to Police/SWAT/Heli/Tank, and destructible street props WITH a connected Physics Lab for custom traps, Syringe Alchemy, and Cybernetic Prosthetics).
- [x] **Gore / Maturity Tier:** **Mild Blood & Repeated Violence** (broader Roblox audience reach while keeping visceral impact + bone-crack effects + optional Clean toggle).
- [x] **Talking Ragdolls:** Hybrid 3D Spatial Audio (instant voice bark pool + dynamic Roblox `AudioTextToSpeech` for context-aware lines — huge upgrade over *Ragdoll City*'s silent text boxes).
- [x] **Server Mode:** Solo by default + optional 2–4 player Co-op.
- [x] **Character Art Direction (Option A — Iconic White R15 Ragdolls + Crisp Role Gear):**
  - **City Street NPCs:** Smooth matte-white R15 ragdolls wearing crisp, readable street gear & uniforms (hoodies/caps/shades/headphones for civilians, bandanas for Hotheads, full navy vests & caps for Cops, tactical helmets/vests for SWAT, cross vests for Medics) with expressive faces, full active-ragdoll physics, GTA micro-routines, and talking provocations.
  - **Workshop Bio-Lab Dummies:** Sleek matte-white crash-test R15 ragdolls (yellow/black crash-test decals & subject numbers) where Syringe Alchemy mutations, mild blood/X-ray impacts, and bolted-on Cybernetic Prosthetics pop visually when released through the Big Red Bay Door onto Main Street.
- [x] **Zero-Cost 3D Asset Pipeline (\$0):**
  - Hero cars, signature weapons, cybernetic prosthetics, and key street props built via **Code → Blender (`.py` / Blender MCP) → `.fbx`/`.glb` → Roblox Studio Import 3D** (stored in `ServerStorage/Assets` so Rojo scripts `:Clone()` them cleanly with procedural fallbacks), supplemented by Studio MCP `generate_mesh`/`generate_material` and free Creator Store assets.
- [x] **Title:** **`[🗣️TALKING] Realistic Ragdoll City`** *(A/B test variant: `[🗣️TALKING] Realistic Ragdoll Street`)*.

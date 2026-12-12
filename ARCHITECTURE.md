# Ragdoll Project — Modular Multi-Agent Architecture

Designed so multiple specialized agents can build in parallel without file collisions, giant monolith scripts, or broken cross-module references.

## Core Rules (Every Agent Must Follow)
1. **Strict File Ownership:** Each agent edits ONLY the folder(s) assigned to it. No two agents edit the same file.
2. **Small, Focused Modules:** Keep every `.luau` module under ~250 lines, focused on one responsibility.
3. **Locked Shared Contract First:** Before any parallel wave starts, the Coordinator locks `src/shared/` (`Types.luau`, `Remotes.luau`, `GameConfig.luau`, `WorldAnchors.luau`). Agents import from `ReplicatedStorage.Shared` and NEVER invent undocumented remotes or world coordinates.
4. **Sequential Thin Bootstraps:** Only the Coordinator edits `src/server/init.server.luau` and `src/client/init.client.luau`, wiring modules in explicit dependency order with bounded `WaitForChild`.
5. **Cleanup & Budgets:** Every module cleans up its own connections, constraints, sounds, and debris (`Debris:AddItem` + hard entity caps).

---

## Directory & Agent Ownership Map

```text
src/
├── shared/                     # OWNER: Coordinator (Locked BEFORE parallel waves)
│   ├── Types.luau              # Shared strict Luau types (DummyState, LimbId, SerumId, TrapSpec)
│   ├── Remotes.luau            # Single registry of RemoteEvent/RemoteFunction names + helpers
│   ├── GameConfig.luau         # Tunables: limb HP, entity caps, slow-mo scale, unlock thresholds
│   └── WorldAnchors.luau       # Exact CFrames/bounds: City block, Lab room, Bay Door, Spawns
│
├── server/
│   ├── init.server.luau        # OWNER: Coordinator (sequential startup)
│   ├── Ragdoll/                # OWNER: Agent 1 — Ragdoll & Physics Core
│   │   ├── RagdollRig.luau     # BallSocketConstraint rig, clean enter/exit recovery
│   │   ├── LimbDamage.luau     # Localized limb HP, fractures, limp/crawl flags, mild blood triggers
│   │   └── GrabService.luau    # Server-validated grab/swing/throw physics & impulse limits
│   ├── AI/                     # OWNER: Agent 2 — Talking GTA NPC AI
│   │   ├── DummySpawner.luau   # Pooled spawning for Coward, Hothead, Medic, Cop (hard cap)
│   │   ├── NpcBrain.luau       # State machine: stroll, panic/flee fire & cars, fight back, revive, arrest
│   │   └── ProvocationService.luau # Taunt (E) & bump detection, bystander reactions, Cop-vs-NPC aggro
│   ├── World/                  # OWNER: Agent 3 — City Block & Connected Workshop Lab
│   │   ├── CityBlockBuilder.luau   # 1-block sunny street, sidewalks, destructible stop signs/lamps/bins
│   │   ├── WorkshopLabBuilder.luau # Connected Bio-Lab, observation glass, Big Red "Release" Bay Door
│   │   ├── LabHazardController.luau # Physical working levers: Zero-G, Drop Pit, Crusher, Wind, Fire
│   │   └── WorldResetService.luau  # 1-click Reset Street / Lab (clears debris, rebuilds breakables)
│   ├── Combat/                 # OWNER: Agent 4 — Player Combat, Gadgets & Progression
│   │   ├── MeleeService.luau   # Punch, shove, prop-hit authority & knockback impulses
│   │   └── StuntClipboard.luau # Rotating 3-stunt challenges, fast unlock milestones, cash/XP
│   ├── Vehicles/               # OWNER: Slice 2 Agent — Cars, Road Rage Drivers & Wanted Stars
│   ├── Contraptions/           # OWNER: Slice 3 Agent — Snap-Together Trap Builder & Save Presets
│   └── Alchemy/                # OWNER: Slice 4 Agent — Syringe Mixer Codex & Cybernetic Prosthetics
│
└── client/
    ├── init.client.luau        # OWNER: Coordinator (sequential startup)
    ├── Physics/                # OWNER: Agent 1 — Ragdoll & Physics Core
    │   ├── GrabClient.luau     # Responsive grab beam visuals + raycast targeting
    │   └── SlowMoAndVfx.luau   # Slow-Mo (T), mild blood bursts / bone-crack VFX + Clean toggle
    ├── Voice/                  # OWNER: Agent 2 — Talking GTA NPC AI
    │   └── SpatialVoiceClient.luau # 3D AudioEmitter barks + AudioTextToSpeech + Slow-Mo/Helium pitch
    └── UI/                     # OWNER: Agent 4 — Player Combat, Gadgets & Progression
        ├── InputBinder.luau    # Cross-platform input (Desktop + Mobile buttons): Punch, Grab, Taunt (E), Slow-Mo (T)
        └── HudController.luau  # Clean HUD: Cash, Wanted Stars, Hotbar, Lab Clipboard, Reset & Clean-Mode toggles
```

---

## Execution Protocol Per Slice
1. **Step 0 (Coordinator — ~2 min):** Write & lock `src/shared/` contracts for the slice.
2. **Step 1 (Parallel Fan-Out):** Spawn 4 domain subagents simultaneously. Each reads ONLY `src/shared/` + its assigned folder and builds its small modules.
3. **Step 2 (Coordinator Integration):** Wire `init.server.luau` & `init.client.luau`, run static cross-check (every remote, function, anchor, and attribute verified to exist).
4. **Step 3 (Studio Verification):** Sync with `rojo serve default.project.json` and run a concrete Play checklist before moving to the next slice.

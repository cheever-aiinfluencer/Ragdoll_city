# Instructions for coding agents (Ragdoll Project, Roblox / Luau, synced with Rojo)

## Skills & Personas
Project skills and personas are in `.agents/skills/`:
- **Load `roblox-collaboration-mode` FIRST** for every Roblox task.
- Use `roblox-experience-designer` (loops/retention/monetization) and `roblox-scripter` (Luau architecture/security) when relevant.
- High-risk changes (DataStore schemas, migrations, wiping data, monetization setup, publishing) require explicit owner approval first.

## Token & Context Efficiency Rules (STRICT)
Do NOT waste tokens re-reading large docs or bloated files:
1. **Start from `STATUS.md` (not `RESEARCH.md`):** Read `STATUS.md` + `PLAN.md` (current slice only) + `src/shared/`. Never read `RESEARCH.md` during coding turns.
2. **Minimal skill reads:** Each subagent loads ONLY `roblox-collaboration-mode` + the **1** domain `SKILL.md` for its assigned folder. Read `references/full.md` ONLY if you hit a concrete bug or missing API detail.
3. **Small modules (< 220 lines each):** Split by functional responsibility per `ARCHITECTURE.md`. Use targeted `edit_file` patches instead of rewriting whole files.
4. **Tight parallel teams (2–4 agents max per wave):** Every agent owns strictly non-overlapping folders and never edits `src/shared/` or `init.*.luau` (Coordinator owns contracts & bootstraps).
5. **Update `STATUS.md` after every slice** (keep it under 35 lines) so `/compact` or a fresh chat can resume with near-zero context overhead.

## How the project runs
- Rojo serves this folder to Studio on **port 34873** (`rojo serve --port 34873 default.project.json`, or run `start-rojo.bat`) so it does not collide with other Rojo projects on 34872. Edit files on disk here, not only inside Studio.
- Studio MCP servers (`Roblox_Studio` and `robloxstudio`) are configured in `.agents/mcp_config.json`.
- Do not start or stop Play in Studio unless the owner asks to playtest.
- Never claim tests pass that were not actually run.

## Physics, World & Ragdoll Guardrails
- Keep ragdoll `BallSocketConstraint` setups and recovery state cleanly tracked; never leak constraints or soft-lock dummies.
- Keep stacked floor/road/sidewalk/pad layers >= 0.2 studs apart to prevent Z-fighting.
- Cap spawned dummies, debris, decals, and VFX strictly (`GameConfig.Limits`) and clean up with `Debris:AddItem`.
- Server decides damage, unlocks, stunts, and world state before clients show success toasts or permanent progress.

## Git
- Commit by listing exact file paths; never `git add -A`.
- Do not commit `.agents/` unless explicitly asked. Push only when the owner says so.

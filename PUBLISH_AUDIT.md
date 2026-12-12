# Pre-Publish Audit — `[🗣️TALKING] Realistic Ragdoll City`

**Audit Date:** 2026-12-09 | **Total Modules:** `128` | **Lune Specs:** `8/8 PASS` | **Selene:** `0 errors, 0 warnings` | **Rojo Build:** `PASS (exit 0)` | **Studio Playtest Errors:** `0` (excluding known harmless Roblox Studio `ContentId 203785492` baseline noise)

## Gate Checklist
- [x] **No Placeholders / Debug Shapes:** Giant `"AUTO"` circle replaced by 4-corner neon reticle; flat Bio-Lab boards replaced by industrial brushed-steel Serum Synthesizer & Cybernetic Workbench; all 4 downtown storefronts have real walk-in `[E]` doors and furnished interiors.
- [x] **Ragdoll & NPC Rig Integrity:** `Dummies = 24`, `badHeads = 0` (classic `Head` + `Neck` `Motor6D` intact across Civilians, Hotheads, Medics, Cops, Crimson Vipers, and Violet Kings; `SandboxRulesService` enforces post-swap integrity on live `NPC LOOK` changes).
- [x] **Server Authority & Security:** Purchases, weapon hits, lanyard constraints, store/bank robberies (distance + cooldown + rate limits), vehicle driving, and onboarding rewards validated server-side.
- [x] **Monetization Safety:** `MonetizationConfig.luau` audited — `NonZeroRobuxIds = 0` (all Game Passes and Developer Products, including the `9 R$` Starter Pack, remain placeholder `0` ready for owner IDs on Creator Dashboard). Place has **NOT** been published.
- [x] **4-Platform UI & Mutual Exclusion:** All 9 modals (`Arsenal`, `Store`, `Daily`, `Sandbox`, `Multiplayer`, `TrapBuilder`, `AlchemyLab`, `CityChaos`, `DoctorScan`) registered in `ModalManager` with strict 1-at-a-time exclusion, `Escape`/`ButtonB` close, `UITextSizeConstraint`, and `UiTheme.attachResponsiveScale`. Click-Only Doctor Mode never auto-opens on bump/touch.
- [x] **Cleanup:** Temporary `build_check.rbxl` removed; Roblox Studio stopped cleanly in Edit mode; `curio-shop` workspace untouched.

## Owner Action Items Before Live Publish
1. Create Game Passes & Developer Products on Roblox Creator Dashboard and paste the live IDs into `src/shared/MonetizationConfig.luau` (currently `0`).
2. (Optional) Upload the 3 custom face PNGs from `assets/faces/` if you want custom decals overriding the built-in official classic `FaceCatalog.luau` IDs.
3. Publish to Roblox and run a 2-player live server check to verify Private Lobby Codes, Safe PvP Shield, and Co-op Breach rewards across real clients.

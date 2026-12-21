# Astra handoff — multiplayer moving drive-by accuracy test only

## Owner request

Complete the interrupted multiplayer test proving that the normal vehicle firing path damages a target while the driver is simultaneously moving and steering, and that the second client sees the damage. Build whatever temporary instrumentation the test needs. Do not expand into other driving work or change gameplay behavior. If the test reveals a reproducible gameplay defect, capture the evidence and propose the smallest fix for owner review. Close the Studio sessions when finished.

## Workspace and current state

- Workspace C:\Projects\ragdoll-project. Place 75418939513887. Rojo port 34873.
- All Studio processes were closed at the end of the previous session.
- Read AGENTS.md first and load roblox-collaboration-mode before domain skills. Read the latest STATUS.md and IMPLEMENTATION_REMAINING.md, then the last two sections of DRIVING.md.
- Latest commit 230672e records the solo steering test. 5c83eb3 records the elevated lap and earlier multiplayer evidence. cbd778b contains traffic recovery and occupied Drive prompt fixes.
- Preserve existing changes in AGENTS.md and untracked CLAUDE.md, SESSION_PROMPTS.md and VM-sampler.txt. Recheck Git because other work may continue.
- Elevated lap and four stunt ramps already verified. Do not repeat them.
- No push, publish, cloud save, DataStore changes or monetization.
- PowerShell in the sandbox failed with CreateProcessWithLogonW error 3. Elevated exec_command worked. If needed, use require_escalated with a concise justification.
- Both Studio MCP bridges are available. Rediscover current Studio and peer IDs. Never reuse IDs from old tool history.
- Use normal test shutdown and close the editor afterwards. Preserve any unexpected unsaved owner work before closing it.

## What is actually missing

Solo Play proved server damage while moving and turning, with normal F firing and controlled camera tracking.

| Speed, studs/s | Yaw, rad/s | HP before | HP after |
|---|---|---|---|
| 18.54 | -0.26 | 64.90 | 53.20 |
| 29.91 | -0.26 | 53.20 | 41.50 |
| 42.75 | -0.26 | 41.50 | 29.80 |

Earlier two-client testing proved moving damage at 34.1 studs/s, and client 2 saw the damage and seated driver. A later multiplayer steering run missed repeatedly. We did not obtain a single trustworthy multiplayer sample combining nonzero speed, nonzero yaw, confirmed damage and observer replication.

The previous attempts did not isolate a gameplay bug. They mixed staged car pivots, client ownership, changing targets, camera tracking and input calls separated by tool latency. Some shots were blocked by gantry/clinic geometry, and some had no intersection. A diagnostic ray intersecting an NPC was sometimes separate from the actual damage ray and shot timestamp. This evidence cannot establish accuracy or a damage regression.

## Relevant source only

- src/client/Slice2UI/VehicleFire.luau — F or mouse input, torso assist, camera aim, RequestUseToy.
- src/client/Slice2UI/VehicleDriveClient.luau — throttle/steer and vehicle velocities.
- src/server/Toys/ComboWeaponService.luau — validation, cooldown, seated gun checks.
- src/server/Toys/WeaponCombatHelper.luau — UseGun and actual authoritative ray/damage.
- src/server/Toys/ToyPhysicsUtil.luau — ValidateAim and car exclusions.
- src/server/Ragdoll/LimbDamage.luau — limb damage and resulting Humanoid health.
- src/server/Vehicles/VehicleFactory.luau — ownership and seat handling only if necessary.

Pistol9mm has range 95 and cooldown 0.28 in the inspected GameConfig. Recheck before running. ValidateAim rebuilds origin from the server character root plus Y1.5. Sampled client/server origin differences were under 0.002 studs, so origin drift was not demonstrated.

## Controlled test procedure

1. Inspect Git status and reconnect the intended place. Verify the current disk project sync through Rojo 34873. Remove any temporary sync probe.
2. Start a two-player test and wait until the server AND both client peers are usable. A start call can time out before peers finish connecting. Discover peers again before declaring failure or starting another session.
3. Create one temporary, server-registered white mannequin target with a stable identity. Keep it stationary and within pistol range. Validate its hit parts are queryable and ordinary authoritative weapon damage works. Do not reset Humanoid health alone if internal limb/KO state remains damaged. Use the existing registration/healing path or a fresh fixture for each independent pass.
4. Select a straight, wide road segment with enough room for a slight turn. Ray-check the whole shot corridor for gantries, barriers, buildings, target cover and other NPCs. The target must be off the driven path. Avoid the gantry/clinic positions that confused earlier runs.
5. Seat client 1 in an ordinary sedan. Establish and verify network ownership before staging. Stage once, then wait for both server and client position agreement. Do not continue using stale server or client pivots.
6. Install a bounded test controller on client 1. Synchronize acceleration, steering, aiming and F input inside one timed test sequence or through one explicit start signal. Separate tool calls introduced enough latency for the car to pass the target before F began. Log actual time and position. Keep the production VehicleFire and authoritative UseGun path.
7. Aim at the torso with a controlled camera. Confirm the target is at the actual firing reticle, not merely screen center. Vehicle F aim uses viewport fractions approximately (0.5,0.32). Camera tracking is acceptable for this functional test. Record that manual aiming difficulty is outside scope.
8. First run a stationary baseline on a fresh target. Then run a straight moving baseline. Finally run movement plus a small sustained steering input. Arrange the steering pass so its first shot occurs after acceleration, avoiding a stationary first hit that alters the target before the measured shot.
9. For each measured shot, correlate the actual production shot with its server outcome. Capture weapon, timestamp, shooter, seat/occupant, network owner, speed, yaw, origin, direction, target range, actual authoritative first hit, validation/cooldown acceptance, target HP and relevant limb HP before/after. Include client 2's subsequent target HP. Observing RequestUseToy alone is insufficient because it includes rejected requests.
10. Prefer temporary diagnostic hooks around the existing authoritative execution so the recorded ray is the real ray for that shot. A separate later ray can disagree due to timing or changed filters. Remove hooks after collecting evidence. Do not weaken validation or alter damage to make the test pass.
11. Repeat a short successful steering pass with a fresh target to establish reproducibility. If it fails, classify the reason from matched shot data. Distinguish occlusion, aim error, range, cooldown, missing ownership, target lifecycle and actual server damage failure.
12. Read runtime logs on server and both clients. The existing PlaytestCopilot localhost 34874 ConnectFail warning is known and separate from gameplay damage. Do not claim a clean runtime solely from an empty filtered log.

## Required result

A short evidence table for baseline and steering shots, showing speed, yaw, actual hit, accepted/rejected reason, HP before/after and second-client HP. Prove at least one accepted shot damages the intended target at meaningful driving speed with nonzero yaw, then repeat the steering pass. Report missed/rejected shots honestly. If the test exposes a reproducible bug, leave a concise reproduction with the matched evidence instead of widening this assignment into gameplay fixes.

Update DRIVING.md, STATUS.md and IMPLEMENTATION_REMAINING.md with the result. Keep STATUS under 35 lines. Run run-tests.bat if code or test instrumentation files are changed, and remove temporary fixtures/hooks before the final check. Commit only exact task file paths locally. Do not include the owner's unrelated work.

End multiplayer with confirmed teardown, close the editor and clients, then verify no task Studio processes remain. Report any blocked closure or unsaved-work prompt accurately.

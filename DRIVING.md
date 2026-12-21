# Solo driving verification

Studio 75418939513887, baseline a8a6118. Rojo 34873 responded and a unique disk module arrived in Shared and was removed. Play fixtures were temporary. No quality changes.

## Sedan routes

The ground perimeter used a continuous VehicleSeat throttle and steer controller with no repositioning between checkpoints. The controller slowed before turns. Coordinates are X,Z in studs, times cumulative. This baseline lap preceded the traffic and prompt fixes.

| Road | End | Seconds |
|---|---|---|
| SouthCoastalBlvd from (-100,310) | 420,310 | 13 |
| EastExpresswayAve | 420,-220 | 27 |
| NorthUptownBlvd | -430,-220 | 49 |
| WestIndustrialAve | -430,310 | 63 |
| SouthCoastalBlvd | -100,310 within 10 | 72 |

3,038 client PreSimulation intervals averaged 41.93 Hz. P95 interval 39.14 ms, Stats.PhysicsStepTime p95 6.02 ms. Peak 44.01 studs/s, minimum chassis up Y 0.934. These measure simulation cadence and physics only. The initial X -420 line snagged near the visible WestAve ramp rail at Z138. X -430 cleared it. No sign or seam stopped the completed lap.

The earlier Outer_Z345 label corresponds here to Promenade/MainDrive (350 studs long). Drove X -161 to +124 at Z345 in 8 seconds. The separate elevated ring and full promenade endpoints remain unverified.

| Ramp | Staged start | Heading | Peak Y on seat input |
|---|---|---|---|
| MainEast | 134,-12.4 | west | 7.7 |
| MainWest | -112,12.4 | east | 7.4 |
| HighwayApproach | 67,8.2 | east | 7.2 |
| SuburbanAve | -6.2,38 | south | 8.1 |

Each registered RampLaunch via seat throttle and again with simulated W after settling. Immediate pivots sometimes produced airborne starts or missed launches. Six stationary MainEast trigger contacts over three cycles left the launch timestamp unchanged. The server gates payout behind that marker. Wallet totals were not sampled.

## Interactions

- Forward 40, hard turn lateral slip 21.4, opposing throttle braked into reverse at 22.1 studs/s. Server received Pistol9mm during W+D+F at 40.4 studs/s and yaw -3.23 rad/s. Hit accuracy remains open.
- Staged mannequin HP 100 to 85.17, StreetTree_1 TreeIntact false, three traffic chassis contacts, BlueHouse BrickBase stopped the car.
- Overturned up Y -0.999 enabled CanFlip. Begin and Finish 0.8 seconds apart restored +1 and cleared eligibility. RequestSpawnVehicle created owned CitySedan_13. Automatic replacement after destruction remains unverified.
- E failed repeatedly while Drive consumed input. Disabling just the occupied prompt fixed it. Fresh Play confirmed E cleared the occupant and restored Drive. HUD enabled while seated. ScreenGui remained enabled after exit, card visibility unverified.
- Main traffic sampled at Z4.399 and 24 studs/s. Coastal traffic wedged at the BlueHouse approach near (-10,197). Moved its loop to the boulevard, losing suburban coverage. Observed both directions near Z303 and Z317. A temporary wall stopped it at (-63,304) for five samples before recovery near (-4,303). Restart requires both ends away from players and a clear spawn.
- Final run-tests.bat passed 22 Lune tests, Selene clean and Rojo build OK. Available console output showed PlaytestCopilot localhost 34874 ConnectFail, no gameplay error seen. Solo only. Multiplayer, physical devices and GPU profiling remain open.

## Elevated loop and multiplayer follow-up

Baseline cbd778b. Same place and disk build, with no source changes during this follow-up.

The elevated ring completed continuously from (-100,15.4,310), using throttle and steering with no repositioning between corners. South-east (420,310) at 13 s, north-east (420,-220) at 27 s, north-west (-420,-220) at 49 s, south-west (-420,310) at 62 s, return within ten studs of start at 71 s. No seam, sign or barrier stopped the car. Minimum chassis up Y was 0.999996, peak speed 44.01 studs/s. 2,488 PreSimulation intervals averaged 34.75 Hz with p95 51.00 ms. Physics step p95 was 4.92 ms. This is simulation cadence, with no GPU capture. Access ramps were not traversed in this follow-up.

Two-client Studio testing eventually connected Player1, Player2 and the server despite an initial multiplayer_start_not_detected response. Player1 occupied CitySedan_1 on the elevated south straight. Player2 was placed nearby as an observer. The existing white NPC was temporarily anchored beside the road at (0,19,330), and the camera was continuously aimed at its torso. F input used the normal VehicleFire path while throttle drove the car. These fixtures test firing and replication with controlled aim, not manual aiming difficulty.

Server per-shot instrumentation recorded a hit at 34.1 studs/s, reducing NPC HP from 100 to 88.3. Earlier shots at 44 studs/s did not damage the target. Range and line-of-sight causes were not resolved. The observer client subsequently read NPC HP 0 after continued firing and the seated driver at vehicle position (18.01,15.22,310). This verifies replicated driving and damage. It does not establish a hit percentage or PvP damage correctness.

A second attempt added 0.15 steering input and recorded per-shot range, yaw and aim error, but the server and original Edit Studio process disconnected before results could be retrieved. Queries returned request_disconnected and unrecognized_instance_id. Process inspection found only the two client processes still running. Available log tails did not establish the cause. No application fix is justified by this evidence. The prior solo W+D+F test established firing during turning, while this follow-up established a moving target hit in multiplayer. A single measured shot combining steering, damage and movement remains unverified.

No source fixes were made. run-tests.bat passed 22 Lune tests, Selene 0 errors/warnings/parse errors and Rojo build. Outstanding verification includes expressway access ramps, physical controls, manual moving aim, the interrupted steering accuracy repeat, a sustained multiplayer soak and GPU profiling. Temporary fixtures belonged to the terminated test server. The original Studio process is no longer available, so return to Edit and orderly multiplayer shutdown could not be confirmed.

## Reconnected steering accuracy test

Reopened place 75418939513887 and verified Rojo 34873 using a temporary disk module, then removed it. Solo firing used normal F input with automated continuous throttle and steering 0.1. A staged white mannequin and tracked camera held a clear torso aim.

| Speed, studs/s | Yaw, rad/s | HP before | HP after |
|---|---|---|---|
| 18.54 | -0.26 | 64.90 | 53.20 |
| 29.91 | -0.26 | 53.20 | 41.50 |
| 42.75 | -0.26 | 41.50 | 29.80 |

These server samples complete the combined movement, steering and damage check in solo. Camera tracking was automated, so manual aim difficulty remains unverified.

A fresh two-client session connected successfully and ended with teardownConfirmed true. Multiplayer shots at about 44 studs/s and nonzero yaw repeatedly missed. Diagnostic rays sometimes intersected the target, and later samples identified gantry/clinic cover or no intersection. Repositioning and target replacement introduced additional uncertainty. No reliable combined moving-turning damage sample was obtained in multiplayer. Server-reconstructed firing origins differed from client origins by under 0.002 studs in sampled shots, ruling out material origin drift for those samples. Static shots damaged the staged target and replicated HP 88.3 to client 2. No source fix was made because the multiplayer miss cause was not isolated.

Runtime logs showed the existing PlaytestCopilot localhost 34874 warning, with no gameplay errors in the queried Error-filtered entries. All fixtures were confined to Play. After confirmed multiplayer teardown, clients closed normally. The remaining reopened editor did not exit after CloseMainWindow, so its known process was terminated. No source edits were made in Studio and no cloud save was requested. Process inspection confirmed zero RobloxStudioBeta processes remaining.

## Two-client controlled drive-by verification (322157e)

**Repeated steering hits verified. Moving accuracy was inconsistent.** This supersedes the earlier open steering check. No gameplay changes.

Player1 owned and occupied CitySedan_1.DriverSeat for all seven shots. The temporary controller called the normal VehicleFire begin handler once per pass with keyboard F input data. It tracked the torso at the firing reticle, so this tests aim calculation and damage with controlled inputs. Physical key delivery and manual aim were outside scope. Each Pistol9mm shot passed validation and cooldown and reached UseGun. The trace captured the actual first hit, server motion and immediate ApplyDamage result. Player2 independently read the matching shot timestamp and target health.

| Server time | Pass | Speed (studs/s) | Yaw (rad/s) | Range | First hit | Server HP | Player2 HP |
|---|---|---:|---:|---:|---|---|---:|
| 1797817871.524 | Stationary A | 0 | 0 | 61.2 | LeftUpperArm | 100 → 88.3 | 88.3 |
| 1797817910.154 | Straight A | 32.51 | 0 | 47.2 | Miss | 100 → 100 | 100 |
| 1797817939.905 | Turn A1 | 28.57 | -0.265 | 52.4 | Miss | 100 → 100 | 100 |
| 1797817959.474 | Turn A2 | 35.12 | -0.265 | 45.6 | Miss | 100 → 100 | 90.1 later |
| 1797817982.258 | Turn B1 | 18.88 | -0.371 | 77.5 | LeftLowerArm | 100 → 88.3 | 88.3 |
| 1797818004.660 | Turn B2 | 20.93 | -0.371 | 77.5 | LeftLowerArm | 100 → 88.3 | 88.3 |
| 1797818029.888 | Straight B | 30.84 | 0 | 71.8 | Miss | 100 → 100 | 100 |

All arm hits left 74/100 left arm HP and 100 torso HP. A2 had no gun hit or ApplyDamage trace. Both server and observer later showed 90.1 HP with arm and torso HP unchanged. Cause unconfirmed. Excluded from gun damage.

### Reproduction and recommendation

Use a flat temporary road at Y400. Face +X from (-60,401,-12), settle and confirm ownership and agreement. Register a fresh anchored mannequin clone for each pass. All 16 corridor samples reached the target. A placed it at (0,403,0), used full throttle, steer 0.10 after 0.55 s and fired at 1.15 s. B moved it to (22,403,0), steered 0.14 after 0.30 s and fired at 0.95 s. Straight controls used zero steer. The test changed timing and geometry together, so it cannot isolate the effect of speed alone.

Both A turns reproduced a mismatch between the shot direction calculated near the driver and the server origin. A1 client X/Z was (-38.28,-10.66) versus server (-51.08,-11.90), server direction (0.964,-0.006,0.266). A2 was (-34.99,-10.62) versus (-44.13,-11.63), direction (0.957,-0.007,0.288). At X0 both rays pass beyond the torso near Z0. The server origin lagged the client sample by about 12.9 and 9.2 studs. B1/B2 also had offsets but their shallower rays intersected the arm. These samples supersede any inference that origin drift was negligible throughout driving.

For owner review, test bounded server-side reconciliation of seated muzzle position against recent validated vehicle motion, retaining server cover and range checks. Do not trust arbitrary submitted origins. No fix applied.

Server and both client logs included asset 203785492 type mismatch. Server also logged PlaytestCopilot localhost 34874 ConnectFail. Player2 logged a CorePackages React script duration warning. Multiplayer teardown confirmed. Temporary hooks removed from disk and verified absent in Edit. Lune 22/22, Selene clean and Rojo build passed.
Closed the test editor without saving synced changes to the cloud. Verified zero RobloxStudioBeta processes remaining.

## Aim-point correction and multiplayer retest

The client now includes its requested aim point. For seated gun shots, after existing seat, ownership, category and equipped-weapon checks, the server rejects malformed/nonfinite/degenerate points and computes direction from its own validated character origin toward that point. The actual ray origin, weapon range, first-hit cover filter, cooldown and damage code remain server controlled. Submitted points select direction only and cannot award a hit. Older requests without a point retain the original direction behavior. This corrects the direction error caused by replication position lag. It does not remove replication lag itself.

Retested on the same temporary road and target-A geometry as the prior misses. Each row used a fresh registered mannequin and one firing-handler invocation with controlled camera tracking. Player1 owned the seated sedan. Actual UseGun ray and immediate damage were recorded before removing instrumentation. Player2 read matching shot timestamps and health.

| Server timestamp | Pass | Server speed | Yaw | First hit | HP on server and Player2 |
|---|---|---:|---:|---|---|
| 1797818522.952 | Stationary | 0 | 0 | LeftLowerArm | 100 → 88.3 |
| 1797818550.373 | Straight | 34.21 | 0 | LeftLowerArm | 100 → 88.3 |
| 1797818565.237 | Steering 1 | 33.41 | -0.265 | LeftLowerArm | 100 → 88.3 |
| 1797818586.214 | Steering 2 | 31.22 | -0.265 | LeftLowerArm | 100 → 88.3 |

Left arm HP fell 100 → 74. Torso stayed 100. For steering 1, client X/Z (-37.30,-10.83) and server (-45.36,-11.68) still differed, but corrected direction (0.9703,-0.0011,0.2418) hit the target. The original parallel translated ray had missed comparable target-A passes.

Validation checks in the two-client session
- At 31.90 studs/s, the actual ray hit Cover604 and target HP stayed 100 on server and observer.
- A direct request for the target at range 237.75 used the server ray range of 95, missed and left HP 100 on both peers.
- String, NaN and infinite aim points produced no UseGun trace or damage. Repeated cooldown, non-gun seat and unlock guards are unchanged in source. These guards were inspected, not individually bypass-tested again.

No gameplay error appeared in the collected server/client logs. Asset 203785492 type mismatch and PlaytestCopilot localhost 34874 warnings remained. There were zero dropped log entries in that read. Multiplayer teardown confirmed. Temporary hooks verified absent in Edit and disk. Manual aim and physical controller accuracy remain outside this controlled test.
Final run-tests.bat passed 23/23 Lune tests, Selene 0/0 and Rojo build. Editor closed without cloud save. Verified zero Studio processes remaining.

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

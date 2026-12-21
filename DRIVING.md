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

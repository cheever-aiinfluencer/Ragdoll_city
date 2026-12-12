REALISTIC RAGDOLL CITY — CUSTOM ASSETS DROP-IN GUIDE
====================================================

1. FOLDER MAP (Outside src/ so Rojo never touches your source art)
   - references\weapons\   -> Nano Banana 3 weapon cutouts & multi-view PNGs
   - references\vehicles\  -> Nano Banana 3 car cutouts & multi-view PNGs
   - models-3d\weapons\    -> Exported .glb / .fbx / .blend weapon models (2k-4k tris)
   - models-3d\vehicles\   -> Exported .glb / .fbx / .blend vehicle models (8k-12k tris)
   - ui-icons\             -> 256x256 transparent PNG HUD & item icons

2. EXACT IN-GAME MODEL NAMES (For ReplicatedStorage/CustomAssets/ in Roblox Studio)
   Vehicles (ReplicatedStorage/CustomAssets/Vehicles):
     CitySedan, MuscleCar, Lowrider, SuperCar, ArmoredSUV, PoliceCruiser, SwatVan

   Weapons & Gadgets (ReplicatedStorage/CustomAssets/Weapons):
     TetherRope, GravityGun, BaseballBat, SteelCrowbar, Pistol9mm, SMG,
     AssaultRifle, Shotgun, SniperRifle, RocketLauncher, MiniRocket,
     FlameThrower, FreezeRay, OilSlickCan, Balloon, SpringPunch

3. BLENDER -> STUDIO CHECKLIST
   - Face front/muzzle toward -Y in Blender (= -Z Forward in Roblox).
   - Right-click -> Set Origin -> Origin to Geometry, then Ctrl+A -> Apply All Transforms.
   - File -> Import 3D in Roblox Studio -> rename Model to the exact ID above -> drag into
     ReplicatedStorage/CustomAssets/Weapons or Vehicles.
   - For weapons, add a small invisible Part named "Handle" at the grip (and optional "Muzzle" at barrel tip).

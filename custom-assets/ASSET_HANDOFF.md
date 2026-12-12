# Realistic Ragdoll City — Custom Asset Generation Handoff

## 1. Visual Style Lock (Match Existing Approved Hero Renders!)
Always match the exact semi-realistic stylized PBR metal/polymer aesthetic established by our two approved hero renders:
- `C:\Users\admin\OneDrive\Desktop\ragdoll-project\custom-assets\references\weapons\TetherRope\TetherRope_hero.png`
- `C:\Users\admin\OneDrive\Desktop\ragdoll-project\custom-assets\references\weapons\GravityGun\GravityGun_hero.png`

**Style Suffix (3D-Ready Cars & Weapons):**
> stylized semi-realistic 3D PBR game asset, matte gunmetal and satin metallic materials, chunky bold readable silhouette, opaque dark tinted glass (for vehicles), subtle cyan/gold/orange energy or trim accents, soft even studio lighting from all sides, zero cast shadow, isolated centered full object on pure solid `#FFFFFF` white background (or `#00FF00` green chroma), no text, no watermark

**Style Suffix (GUI / HUD Icons):**
> stylized modern GTA-meets-Roblox 3D game UI icon, matching matte gunmetal and vibrant neon gold/cyan/emerald accents, crisp bold silhouette, thick subtle dark outline, high contrast readable at 64x64 pixels, centered square composition with 14% padding, isolated on pure solid `#FFFFFF` white background, no text, no watermark

## 2. Automated Cutout & `256x256` UI Icon Command
After generating any image, convert it to a razor-sharp transparent PNG cutout + optional `256x256` Roblox UI icon with:
```powershell
python "C:\Users\admin\OneDrive\Desktop\ragdoll-project\custom-assets\scripts\cutout_and_icon.py" "<input.png>" "<output_cutout.png>" --icon "C:\Users\admin\OneDrive\Desktop\ragdoll-project\custom-assets\ui-icons\<Name>_icon.png"
```

## 3. Asset Checklist & Output Folders

### Completed Weapons & Gadgets (16/16 — ALL DONE!)
- [x] `TetherRope` — 4-angle transparent cutouts + `ui-icons/TetherRope_icon.png` + `3d-concepts/TetherRope_3d_concept.png`
- [x] `GravityGun` — 4-angle transparent cutouts + `ui-icons/GravityGun_icon.png` + `3d-concepts/GravityGun_3d_concept.png`
- [x] `Pistol9mm` (tactical matte-black 9mm pistol)
- [x] `SMG` (compact submachine gun with extended mag + cyan reflex dot)
- [x] `AssaultRifle` (modern tactical carbine with red-dot optic)
- [x] `Shotgun` (heavy pump shotgun with red side shell carrier)
- [x] `SniperRifle` (heavy bolt-action marksman rifle with scope)
- [x] `RocketLauncher` (olive & hazard-yellow street RPG launcher)
- [x] `BaseballBat` (brushed-silver aluminum street bat with red band)
- [x] `SteelCrowbar` (heavy forged red-and-gunmetal prybar)
- [x] `MiniRocket` (handheld red-and-white strap-on booster rocket gadget)
- [x] `FlameThrower` (industrial pressurized twin-tank flamethrower)
- [x] `FreezeRay` (cryo canister cannon with glowing icy-cyan barrel coils)
- [x] `OilSlickCan` (heavy industrial yellow-and-black oil drum dispenser)
- [x] `Balloon` (tactical helium lift-balloon canister launcher with bright balloon)
- [x] `SpringPunch` (heavy mechanical coil-spring boxing glove gauntlet)

### Completed Vehicles (7/7 — ALL DONE!)
- [x] `CitySedan` (metallic silver-blue 4-door metro sedan)
- [x] `MuscleCar` (deep crimson muscle coupe with dual matte-black stripes & hood scoop)
- [x] `Lowrider` (royal purple 1960s boulevard lowrider, cream roof, gold wire rims)
- [x] `SuperCar` (low-slung crimson & carbon-black exotic supercar with rear wing)
- [x] `ArmoredSUV` (matte-black heavy tactical armored SUV with steel bullbar)
- [x] `PoliceCruiser` (black-and-white PD interceptor with red/blue roof lightbar & pushbar)
- [x] `SwatVan` (heavy dark-navy armored SWAT response truck)

### Completed HUD / GUI Icons (19/19 — ALL DONE!)
- [x] `CashStack`
- [x] `WantedStar`
- [x] `KevlarArmor`
- [x] `GarageKey`
- [x] `Safehouse`
- [x] `BurnerPhone`
- [x] `MissionTarget`
- [x] `PoliceBadge`
- [x] `SpawnRagdoll`
- [x] `SlowMoClock`
- [x] `ArsenalBag`
- [x] `DoctorMedkit`
- [x] `LabFlask`
- [x] `CitySkyline`
- [x] `SandboxSliders`
- [x] `BuildWrench`
- [x] `ShopCart`
- [x] `DailyGift`
- [x] `Multiplayer`

## 4. Studio Drop-In Target (Already Built!)
- 3D Models: `ReplicatedStorage/CustomAssets/Weapons/<Id>` and `ReplicatedStorage/CustomAssets/Vehicles/<Id>` (auto-loaded by `src/server/World/CustomAssetLoader.luau`).
- UI Icon Asset IDs: `src/shared/CustomAssetIds.luau`.

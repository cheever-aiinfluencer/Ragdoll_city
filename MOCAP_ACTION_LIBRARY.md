# Mocap Action Library (One-Pass Batch Mocap Master List)

This library prioritizes and catalogs realistic actions for batch capture and conversion using `yoru-mocap` and `animate-roblox-characters`. All animations should target the standard R15/Motor6D rigs used in Ragdoll City.

## Tier 1: Core Movement & Interaction (Highest Priority)
*Capture these first to establish the baseline feel of the game.*

### Locomotion
- **Idle (Action / Relaxed):** 2 clips (4-6s each), looping. Subtle weight shifts.
- **Walk / Jog / Sprint:** 3 clips (2-3s loop). Ensure smooth foot-planting and weight transfer.
- **Pivots (180° / 90° L&R):** 3 clips (0.8s - 1.2s). Snappy turn animations from idle and jog.
- **Crouch (Enter / Idle / Exit):** 3 clips. Smooth transitions, maintaining a low profile.
- **Get-Up (Front / Back):** 2 clips (1.2s - 1.8s). Frantic recovery animations for exiting ragdoll states.

### Basic Melee & Brawl
- **Jab / Cross / Haymaker:** 3 clips (0.4s - 0.8s). Snappy strikes with distinct wind-ups and follow-throughs (ActionPriority).
- **Shove:** 1 clip (0.5s). Two-handed push (ActionPriority).
- **Block (Enter / Loop / Hit Reaction):** 3 clips. Guarding stance and flinch response (ActionPriority).
- **Dodge (Duck / Weave L&R / Roll):** 4 clips (0.6s - 1.0s). Evasive maneuvers with clear i-frames (ActionPriority).

## Tier 2: Combat & Vehicle Mechanics
*Capture these to flesh out combat encounters and driving.*

### Gunplay (1H / 2H / Heavy)
- **Draw / Holster:** 6 clips (2 per class, 0.5s - 0.8s). Snappy weapon transitions.
- **Idle (Aimed / Low Ready):** 6 clips (2 per class, 3-5s loop).
- **Run with Gun (1H / 2H):** 2 clips (2-3s loop). Maintain upper-body aim posture while running.
- **ADS Strafe (L / R / B):** 9 clips (3 per class, 1.5s loop). Tactical movement while aiming.
- **Recoil / Firing (Single / Auto):** 6 clips (0.2s - 0.5s). Snappy procedural kickback (ActionPriority).
- **Reload (Tactical / Empty):** 6 clips (1.2s - 2.5s). Mag drop and insert animations per class.

### Vehicles (GTA-Style)
- **Entry / Exit (Driver / Passenger):** 4 clips (1.5s - 2.2s). Smooth door opening, sitting, and closing.
- **Carjacking (Pulling Driver Out):** 1 clip (2.5s). Aggressive grab and throw (ActionPriority).
- **Steering (L / R / Center Idle):** 3 clips (looping). Hand-over-hand steering wheel animation.
- **Shifting / Handbrake:** 2 clips (0.5s). Quick arm movements to center console.
- **Drive-By Lean (1H Aim):** 1 clip (looping). Leaning out the window to fire.
- **Bailout (Moving Exit):** 1 clip (1.2s). Tumble out of a moving vehicle, transitioning into a ragdoll/roll.

## Tier 3: Specials & Reactions (High Polish)
*Capture these for the spectacular moments and cinematic feel.*

### Anime Specials & Hand Control (The "Juice")
- **Quake Slam (Windup / Impact):** 2 clips (1.5s total). Massive overhead double-fist slam.
- **Whirling Vortex (Spin / Cast):** 2 clips (1.8s). Full body spin releasing a shockwave.
- **Phantom Flurry (Dash / Multi-Strike / Finisher):** 3 clips (2.5s total). Rapid teleporting strikes.
- **Skybreaker Uppercut:** 1 clip (0.8s). Twisting rising uppercut.
- **Ragdoll Tether (Yoink / Spin Hold / Whip-Throw):** 3 clips (1.2s - 3.0s). Pulling motion, leaning back to control a spinning body, and a violent forward throw.

### City NPC Reactions
- **Panic (Flinch / Flee / Cower):** 3 clips (1.0s - 3.0s). Exaggerated fear responses.
- **Provoked (Chest Bump / Pointing / Argument):** 3 clips (1.5s - 3.0s). Aggressive posturing for Gang/Hothead roles.
- **Cheering (Fist Pump / Clap / Jump):** 3 clips (2.0s - 4.0s). Stunt celebration loops.
- **Medic Stabilization (Kneel / Apply Aid):** 2 clips (3.0s loop). CPR/bandaging animations on downed targets.

## Capture Notes
- Use `ActionPriority` for all attacks, dodges, and impacts.
- Use `MovementPriority` for locomotion.
- Maintain consistent root positioning for clean blended transitions.
- Exaggerate wind-ups and follow-throughs slightly for better readability on Roblox avatars.
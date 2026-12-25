--!strict
-- Server-authoritative tether, KO launch and per-projectile Domino strikes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Launch = require(script.Parent.RagdollLaunch)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)

export type JuggleDeps = {
	RagdollRig: any?, LimbDamage: any?, NpcBrain: any?,
	StuntClipboard: any?,
	AwardXp: ((Player, number, string) -> ())?,
}

type ActiveTether = {
	Target: Model,
	ExpiresAt: number,
	StartedAt: number,
	Conn: RBXScriptConnection?,
}

local RagdollJugglePhysics = {}
local handCooldowns: { [Player]: number } = {}
local activeTethers: { [Player]: ActiveTether } = {}
local lastTargets: { [Player]: { Model: Model, Until: number } } = {}
local dominoTokens: { [Model]: {} } = {}

function RagdollJugglePhysics.ApplySpin(dummy: Model, spinKind: string?, spinSpeed: number?, dir: Vector3)
	local angVel, fwd, right = Launch.spin(spinKind, spinSpeed, dir)
	if angVel then Launch.whole(dummy, nil, angVel, fwd, right) end
end

local function releaseTether(player: Player, silent: boolean?)
	local active = activeTethers[player]
	if not active then return end
	activeTethers[player] = nil
	player:SetAttribute("PrismTetherActive", false)
	if active.Conn then active.Conn:Disconnect(); active.Conn = nil end
	if not silent then
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("HandTetherRelease", Vector3.zero, Vector3.zAxis, {
			Actor = player.Character, Target = active.Target,
		})
	end
end

function RagdollJugglePhysics.EnableDominoBowling(player: Player?, projectile: Model, deps: JuggleDeps)
	local torso = Launch.getTorso(projectile)
	if not torso then return end
	local tok, chain = {}, 0
	dominoTokens[projectile] = tok
	local alreadyHit: { [Model]: boolean } = { [projectile] = true }

	task.spawn(function()
		for _ = 1, 14 do
			task.wait(0.08)
			if dominoTokens[projectile] ~= tok or not projectile.Parent or not torso.Parent then break end
			local vel = torso.AssemblyLinearVelocity
			if vel.Magnitude < 20 then break end
			local dFolder = Workspace:FindFirstChild("Dummies")
			if not dFolder then break end
			for _, other in dFolder:GetChildren() do
				if not other:IsA("Model") or alreadyHit[other] then continue end
				local oTorso, oHum = Launch.getTorso(other), other:FindFirstChildOfClass("Humanoid")
				if not oTorso or oTorso.Anchored or not oHum or oHum.Health <= 0 then continue end
				if (oTorso.Position - torso.Position).Magnitude <= 4.8 then
					alreadyHit[other] = true
					chain += 1
					local push = vel * Vector3.new(1, 0, 1)
					local unit = if push.Magnitude > 0.1 then push.Unit else Vector3.new(0, 0, -1)
					local imp = (unit * 0.8 + Vector3.new(0, 0.55, 0)).Unit * math.clamp(vel.Magnitude * 0.9, 55, 110)
					if deps.LimbDamage and deps.LimbDamage.ApplyLimbDamage then deps.LimbDamage.ApplyLimbDamage(other, "Torso", 14, unit * 0.5, player) end
					if deps.RagdollRig and deps.RagdollRig.EnterRagdoll then deps.RagdollRig.EnterRagdoll(other, 3.0, imp, oTorso, oTorso.Position) end
					RagdollJugglePhysics.ApplySpin(other, "Cartwheel", 22, unit)
					Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterStomp", oTorso.Position, unit, {
						DominoChain = chain, Actor = if player then player.Character else nil,
					})
					local voiceRemote = Remotes.get(Remotes.Names.NpcVoiceEvent)
					if voiceRemote then voiceRemote:FireAllClients({ DummyId = tostring(other:GetAttribute("DummyId") or other.Name), Archetype = other:GetAttribute("Archetype") or "Coward", Category = "DominoStrike", Text = "STRIKE! WE'RE GOING DOWN!", UseTTS = true }) end
					if player and deps.AwardXp then deps.AwardXp(player, 10, "DominoStrike") end
					if player and deps.StuntClipboard and deps.StuntClipboard.RecordEvent then deps.StuntClipboard.RecordEvent(player, "BigThrow", { Dummy = other, Domino = true }) end
					if player then Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "DOMINO RAGDOLL STRIKE! +10 XP", "Reward") end
				end
			end
		end
		if dominoTokens[projectile] == tok then dominoTokens[projectile] = nil end
	end)
end

function RagdollJugglePhysics.TriggerKoOverdrive(player: Player?, dummy: Model, dir: Vector3, baseForce: number, mult: number?, deps: JuggleDeps)
	local torso = Launch.getTorso(dummy)
	if not torso or torso.Anchored then return end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	local fwd = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local launchVec = (fwd * 0.78 + Vector3.new(0, 0.58, 0)).Unit * math.clamp(baseForce * (mult or 1.75), 96, 170)
	if deps.RagdollRig and deps.RagdollRig.EnterRagdoll then deps.RagdollRig.EnterRagdoll(dummy, 4.5, launchVec, torso, torso.Position) end
	local angVel, fDir, rDir = Launch.spin("WildTumble", 36, fwd)
	Launch.whole(dummy, launchVec, angVel, fDir, rDir)
	RagdollJugglePhysics.EnableDominoBowling(player, dummy, deps)
	Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("RagdollKoLaunch", torso.Position, fwd, { Target = dummy, Actor = if player then player.Character else nil })
	local voiceRemote = Remotes.get(Remotes.Names.NpcVoiceEvent)
	if voiceRemote then voiceRemote:FireAllClients({ DummyId = tostring(dummy:GetAttribute("DummyId") or dummy.Name), Archetype = dummy:GetAttribute("Archetype") or "Coward", Category = "WhipThrow", Text = "AAAAH! INCOMING!", UseTTS = true }) end
end

function RagdollJugglePhysics.ExecuteHandControl(player: Player, mode: "PullToHand" | "WhipBounce", lookDir: unknown, deps: JuggleDeps): boolean
	if player.Parent ~= Players then return false end
	local now = os.clock()
	local minCd = if mode == "WhipBounce" and activeTethers[player] ~= nil then 0.2 else 0.75
	if now - (handCooldowns[player] or 0) < minCd then return false end
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	if not (ch and hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 and not hum.Sit) then return false end

	local dir = if typeof(lookDir) == "Vector3" and lookDir.Magnitude > 0.01 then lookDir.Unit else hrp.CFrame.LookVector
	local flat = Vector3.new(dir.X, 0, dir.Z)
	local fwd = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)

	if mode == "PullToHand" then
		local existing = activeTethers[player]
		local target = if existing and existing.Target.Parent then existing.Target else Launch.findTarget(hrp, dir, 52, lastTargets[player])
		if not target then
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Ragdoll an NPC first, then press [Z] Tether Spin & [V] Throw!", "Info")
			return false
		end
		local torso = Launch.getTorso(target)
		if not torso then return false end
		dominoTokens[target] = nil
		handCooldowns[player] = now
		lastTargets[player] = { Model = target, Until = now + 5.0 }
		releaseTether(player, true)

		if deps.RagdollRig and deps.RagdollRig.EnterRagdoll then deps.RagdollRig.EnterRagdoll(target, 6.0) end
		local catchPos = hrp.Position + fwd * 8.5 + Vector3.new(0, 4.2, 0)
		local pullVel = (catchPos - torso.Position) * 3.6 + Vector3.new(0, 18, 0)
		if pullVel.Magnitude > 125 then pullVel = pullVel.Unit * 125 end
		local spinAng, fDir, rDir = Launch.spin("Corkscrew", 24, -fwd)
		Launch.whole(target, pullVel, spinAng, fDir, rDir)

		local rec: ActiveTether = { Target = target, StartedAt = now, ExpiresAt = now + 5.0, Conn = nil }
		local voiceRemote = Remotes.get(Remotes.Names.NpcVoiceEvent)
		if voiceRemote then voiceRemote:FireAllClients({ DummyId = tostring(target:GetAttribute("DummyId") or target.Name), Archetype = target:GetAttribute("Archetype") or "Coward", Category = "Tether", Text = "Whoa, I'm stuck in a laser show!", UseTTS = true }) end
		activeTethers[player] = rec
		player:SetAttribute("PrismTetherActive", true)
		if RunService and RunService.Heartbeat and type((RunService.Heartbeat :: any).Connect) == "function" then
			rec.Conn = RunService.Heartbeat:Connect(function()
				local tNow = os.clock()
				if activeTethers[player] ~= rec or tNow >= rec.ExpiresAt or not ch.Parent or hum.Health <= 0 or hum.Sit or not target.Parent or not torso.Parent then
					releaseTether(player, false)
					return
				end
				local hLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
				local aimFwd = if hLook.Magnitude > 0.05 then hLook.Unit else fwd
				local elapsed = tNow - rec.StartedAt
				local hover = hrp.Position + aimFwd * 9.0 + Vector3.new(math.sin(elapsed * 4.5) * 1.6, 4.2 + math.cos(elapsed * 3.8) * 1.1, math.cos(elapsed * 4.5) * 1.6)
				local steer = (hover - torso.Position) * 5.8
				if steer.Magnitude > 95 then steer = steer.Unit * 95 end
				local sAng, sf, sr = Launch.spin("WildTumble", 24, aimFwd)
				Launch.whole(target, steer, sAng, sf, sr)
			end)
		end

		if deps.AwardXp then deps.AwardXp(player, 8, "KineticYoink") end
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("HandTetherControl", torso.Position, fwd, {
			Actor = ch, Target = target, Mode = "PullToHand", Duration = 5.0,
		})
	else
		local held = activeTethers[player]
		local target = if held and held.Target.Parent then held.Target else Launch.findTarget(hrp, dir, 36, lastTargets[player])
		if not target then
			Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Ragdoll or [Z]-Tether an NPC first, then press [V] to throw!", "Info")
			return false
		end
		local torso = Launch.getTorso(target)
		if not torso then return false end
		dominoTokens[target] = nil
		handCooldowns[player] = now
		lastTargets[player] = { Model = target, Until = now + 5.5 }
		releaseTether(player, false)

		if deps.RagdollRig and deps.RagdollRig.EnterRagdoll then deps.RagdollRig.EnterRagdoll(target, 4.4) end
		local isBounceSlam = dir.Y < -0.22
		if isBounceSlam then
			local slamAng, sf, sr = Launch.spin("Backflip", 28, fwd)
			Launch.whole(target, Vector3.new(fwd.X * 16, -92, fwd.Z * 16), slamAng, sf, sr)
			task.delay(0.18, function()
				if target.Parent and torso.Parent and not torso.Anchored then
					local bAng, bf, br = Launch.spin("Backflip", 34, fwd)
					Launch.whole(target, Vector3.new(fwd.X * 18, 68, fwd.Z * 18), bAng, bf, br)
					if deps.LimbDamage and deps.LimbDamage.ApplyLimbDamage then deps.LimbDamage.ApplyLimbDamage(target, "Torso", 16, Vector3.new(0, -1, 0), player) end
					Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("FighterStomp", torso.Position, fwd, { Actor = ch })
				end
			end)
		else
			local whipVel = (fwd * 0.82 + Vector3.new(0, 0.44, 0)).Unit * 124
			local wAng, wf, wr = Launch.spin("WildTumble", 38, fwd)
			Launch.whole(target, whipVel, wAng, wf, wr)
			if deps.LimbDamage and deps.LimbDamage.ApplyLimbDamage then deps.LimbDamage.ApplyLimbDamage(target, "Torso", 16, fwd, player) end
			RagdollJugglePhysics.EnableDominoBowling(player, target, deps)
		end
		if deps.AwardXp then deps.AwardXp(player, 10, if isBounceSlam then "BounceSlam" else "WhipFling") end
		Remotes.get(Remotes.Names.ToyFxEvent):FireAllClients("HandTetherControl", torso.Position, fwd, {
			Actor = ch, Target = target, Mode = if isBounceSlam then "BounceSlam" else "WhipFling",
		})
	end
	return true
end

function RagdollJugglePhysics.OnPlayerRemoving(player: Player)
	releaseTether(player, true)
	handCooldowns[player] = nil
	lastTargets[player] = nil
end

return RagdollJugglePhysics

--!strict
-- Presentation only. Only confirmed server events count, never attempted shots.
local names: { [string]: string } = {
	AirParkLaunch = "AIR PARK LAUNCH",
	VehicleRamp = "RAMP JUMP",
	VehicleHit = "ROAD HIT",
	DriverEject = "EJECTION",
	PropSmash = "SMASH",
	GrabThrow = "THROW",
	ThrowDummy = "THROW",
	MeleePunch = "PUNCH",
	MeleeShove = "SHOVE",
	MeleeHit = "STRIKE",
	Fracture = "FRACTURE",
	BoneBreak = "FRACTURE",
	Taunt = "TAUNT",
	Provoke = "TAUNT",
	BrawlStart = "BRAWL",
	TetherYank = "YANK",
	LabHazardHit = "LAB HIT",
	Explosion = "BLAST",
	GunShot = "DIRECT HIT",
}

type Chain = { start: number, last: number, steps: { string }, character: Model?, pos: Vector3?, retryCF: CFrame? }
local chains: { [Player]: Chain } = {}
local banners: { [Player]: Chain } = {}
local onFinishCb: ((Player, string, number, Vector3?, CFrame?) -> ())? = nil
local StuntChain = {}

function StuntChain.setOnFinish(cb: ((Player, string, number, Vector3?, CFrame?) -> ())?)
	onFinishCb = cb
end

local function finish(player: Player, chain: Chain)
	if chains[player] ~= chain then return end
	chains[player] = nil
	local n = #chain.steps
	if n < 2 or not player.Parent or player.Character ~= chain.character then return end
	local prefix = if n > 2 then string.format("%d×  ", n) else ""
	local headline = prefix .. chain.steps[1] .. " × " .. chain.steps[n] .. "!"
	banners[player] = chain
	player:SetAttribute("ChainRecap", headline)
	if onFinishCb then onFinishCb(player, headline, n, chain.pos, chain.retryCF) end
	task.delay(1.8, function()
		if banners[player] ~= chain then return end
		banners[player] = nil
		if player.Parent then player:SetAttribute("ChainRecap", nil) end
	end)
end

function StuntChain.clear(player: Player)
	chains[player] = nil
	banners[player] = nil
	if player.Parent then player:SetAttribute("ChainRecap", nil) end
end

function StuntChain.record(player: Player, event: string, data: { [string]: any }?)
	if event == "WorldReset" then StuntChain.clear(player); return end
	local label = names[event]
	if not label or not player.Parent then return end
	if event == "GunShot" or event == "Explosion" then
		if not data or type(data.Hits) ~= "number" or data.Hits < 1 then return end
		if data.Hits > 1 then label = "MULTI HIT" end
	end
	local now = os.clock()
	local chain = chains[player]
	if chain and (now - chain.last > 2.5 or now - chain.start >= 8 or chain.character ~= player.Character) then
		finish(player, chain)
		chain = nil
	end
	if not chain then
		chain = { start = now, last = now, steps = {}, character = player.Character }
		chains[player] = chain
	end
	-- Repeated contacts cannot extend the link window.
	if table.find(chain.steps, label) then return end
	if data then
		if typeof(data.Pos) == "Vector3" then chain.pos = data.Pos end
		if typeof(data.RetryCF) == "CFrame" then chain.retryCF = data.RetryCF end
	end
	table.insert(chain.steps, label)
	chain.last = now
	local count = #chain.steps
	if count == 6 then finish(player, chain); return end
	local pending = chain
	task.delay(math.min(2.5, chain.start + 8 - now), function()
		if #pending.steps == count then finish(player, pending) end
	end)
end

return StuntChain

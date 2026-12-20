--!strict
-- Distance-culls distant static/world Lights with hysteresis and caps unlimited SurfaceGui MaxDistance.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type CullerDeps = {
	Workspace: any?,
	RunService: any?,
	Players: any?,
}

local TICK_INTERVAL_SEC = 0.25
local SURFACE_GUI_MAX_DIST = 240

local WorldLightAndSignCuller = {}

local function hasAncestorNamed(inst: Instance, targetName: string, root: Instance): boolean
	local cur: Instance? = inst.Parent
	while cur and cur ~= root do
		if cur.Name == targetName and cur.Parent == root then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function isUnderPlayerCharacter(inst: Instance, playersSvc: any, root: Instance): boolean
	local cur: Instance? = inst.Parent
	while cur and cur ~= root do
		if cur:IsA("Model") and playersSvc:GetPlayerFromCharacter(cur) ~= nil then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function getLightPosition(light: Instance): Vector3?
	local parent = light.Parent
	if not parent then
		return nil
	end
	if parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	return nil
end

function WorldLightAndSignCuller.Init(deps: CullerDeps?): (() -> (), (camPos: Vector3) -> ())
	local ws: any = (deps and deps.Workspace) or workspace
	local runSvc: any = (deps and deps.RunService) or RunService
	local playersSvc: any = (deps and deps.Players) or Players

	local trackedLights: { [Light]: boolean } = {}
	local culledByUs: { [Light]: boolean } = {}
	local destroyConns: { [Light]: RBXScriptConnection } = {}
	local elapsed = 0

	local function untrackLight(light: Light)
		trackedLights[light] = nil
		culledByUs[light] = nil
		local conn = destroyConns[light]
		if conn then
			conn:Disconnect()
			destroyConns[light] = nil
		end
	end

	local function inspectInstance(inst: Instance)
		if inst:IsA("Light") then
			if trackedLights[inst] then
				return
			end
			if hasAncestorNamed(inst, "ClientToyFx", ws) or isUnderPlayerCharacter(inst, playersSvc, ws) then
				return
			end
			trackedLights[inst] = true
			destroyConns[inst] = inst.Destroying:Once(function()
				untrackLight(inst)
			end)
		elseif inst:IsA("SurfaceGui") then
			if hasAncestorNamed(inst, "Dummies", ws) or isUnderPlayerCharacter(inst, playersSvc, ws) then
				return
			end
			if inst.MaxDistance == 0 or inst.MaxDistance > SURFACE_GUI_MAX_DIST then
				inst.MaxDistance = SURFACE_GUI_MAX_DIST
			end
		end
	end

	for _, desc in ws:GetDescendants() do
		inspectInstance(desc)
	end

	local addedConn = ws.DescendantAdded:Connect(function(inst: Instance)
		if inst:IsA("Light") or inst:IsA("SurfaceGui") then
			inspectInstance(inst)
		end
	end)

	local function stepAt(camPos: Vector3)
		for light in trackedLights do
			if not light.Parent then
				untrackLight(light)
				continue
			end
			local pos = getLightPosition(light)
			if not pos then
				continue
			end
			local dist = (pos - camPos).Magnitude
			local range = (light :: any).Range or 30
			local onDist = math.max(95, range + 65)
			local offDist = math.max(115, range + 85)
			if light.Enabled and dist > offDist then
				culledByUs[light] = true
				light.Enabled = false
			elseif culledByUs[light] and dist < onDist then
				culledByUs[light] = nil
				light.Enabled = true
			end
		end
	end

	local hbConn = runSvc.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < TICK_INTERVAL_SEC then
			return
		end
		elapsed = 0
		local cam = ws.CurrentCamera
		if not cam then
			return
		end
		stepAt(cam.CFrame.Position)
	end)

	local function cleanup()
		addedConn:Disconnect()
		hbConn:Disconnect()
		for light in culledByUs do
			if light.Parent then
				light.Enabled = true
			end
		end
		for _, conn in destroyConns do
			conn:Disconnect()
		end
		table.clear(trackedLights)
		table.clear(culledByUs)
		table.clear(destroyConns)
	end

	return cleanup, stepAt
end

return WorldLightAndSignCuller

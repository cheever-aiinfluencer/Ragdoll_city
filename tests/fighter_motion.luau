--!strict
-- Run the presentation code against a small instance, tween and Debris harness.
return function(test: any, load: any, roblox: any, eq: any)
	local v, cf, color = roblox.Vector3, roblox.CFrame, roblox.Color3
	local function scene()
		local state: any = { motion = true, thumps = 0, parries = 0, clock = 0, delays = {}, debris = {}, made = {} }
		local services: any = {
			Players = { LocalPlayer = { Character = {} } },
			Workspace = { CurrentCamera = { CFrame = cf.new() } },
			ReplicatedStorage = { Shared = { GameConfig = { Limits = { MaxDebrisParts = 40 } } } },
			TweenService = { Create = function() return { Play = function() end } end },
			Debris = { AddItem = function(_, inst, ttl)
				assert(ttl > 0)
				table.insert(state.debris, inst)
			end },
		}
		local shared = services.ReplicatedStorage.Shared
		local catalog = { Catalog = {} }
		shared.WaitForChild = function() return catalog end
		services.ReplicatedStorage.WaitForChild = function() return shared end
		local function new(class)
			local callbacks = {}
			local obj: any = { ClassName = class, Destroying = { Once = function(_, fn) table.insert(callbacks, fn) end } }
			function obj:Destroy()
				self.Parent = nil
				for _, fn in callbacks do fn() end
				table.clear(callbacks)
			end
			function obj:Play() end
			table.insert(state.made, obj)
			return obj
		end
		local modules: any = {
			Parent = { Audio = { AudioMixController = { groups = {} } } },
			CombatGroundFx = {}, CombatSpirals = {}, CombatSpecialFx = { spawnSlashFlurry = function() end },
			PresentationView = { allowMotion = function() return state.motion end },
			CameraDirector = {
				domino = function() state.thumps += 1 end,
				parry = function() state.parries += 1 end,
			},
			PlayerMeleeAnim = { Parry = function() end },
		}
		local env = {
			game = { GetService = function(_, k) return services[k] end },
			script = { Parent = modules }, require = function(module) return module end,
			Instance = { new = new }, TweenInfo = { new = function() return {} end },
			os = { clock = function() return state.clock end },
			task = { delay = function(t, fn) table.insert(state.delays, { at = t, run = fn }) end },
		}
		for _, name in { "CombatFxBudget", "AnimeVfxPrimitives", "CombatPose", "RagdollJuggleVfx", "CombatVfxRenderer" } do
			modules[name] = load("src/client/Physics/" .. name .. ".luau", env)
		end
		state.actor = services.Players.LocalPlayer.Character
		state.render, state.fx, state.pose = modules.CombatVfxRenderer.HandleEvent, modules.CombatFxBudget, modules.CombatPose
		function state:expire()
			for _, inst in self.debris do inst:Destroy() end
			table.clear(self.debris)
		end
		return state
	end

	test("Whip collisions grow through four Domino tiers and thump only for nearby 3+ hits", function()
		local s = scene()
		local function strike(count, actor, pos)
			table.clear(s.made)
			s.render("FighterStomp", pos, v.zAxis, { Actor = actor, DominoChain = count })
			local size, rays, strokes, tint = 0, 0, 0, nil
			for _, inst in s.made do
				if inst.ClassName == "BillboardGui" then size = inst.Size.X.Scale end
				if inst.ClassName == "Frame" and inst.BackgroundTransparency ~= 1 then rays += 1 end
				if inst.ClassName == "UIStroke" then strokes += 1; tint = inst.Color end
			end
			eq(strokes, 1)
			s:expire()
			return size, rays, tint
		end
		local previous, lastColor = 0, nil
		for count = 1, 5 do
			local size, rays, tint = strike(count, s.actor, v.zero)
			eq(rays, 2 + math.min(count, 4) * 2)
			if count <= 4 then assert(size > previous and tint ~= lastColor)
			else eq(size, previous); eq(tint, lastColor) end
			previous, lastColor = size, tint
			eq(s.thumps, math.max(0, count - 2))
		end
		strike(4, {}, v.zero)
		strike(4, s.actor, v.xAxis * 80)
		s.motion = false
		local _, rays = strike(4, s.actor, v.zero)
		eq(rays, 0)
		eq(s.thumps, 3)
	end)

	test("Only a confirmed local timed guard kicks the camera, without cylinder parts", function()
		local s = scene()
		local function fire(actor, timed)
			s.render("FighterParry", v.zero, v.xAxis, { Actor = actor, TimedParry = timed })
		end
		fire(s.actor, nil)
		fire({}, true)
		eq(s.parries, 0)
		fire(s.actor, true)
		s.motion = false
		fire(s.actor, true)
		eq(s.parries, 1)
		local rings = 0
		for _, inst in s.made do
			if inst.ClassName == "UIStroke" then rings += 1 end
			assert(inst.Shape ~= roblox.Enum.PartType.Cylinder)
		end
		eq(rings, 3)
	end)

	test("Dodge and Phantom snapshots use three inert poses, respect the shared cap and release slots", function()
		local s = scene()
		local root = { Position = v.zero, CFrame = cf.new(), Size = v.one, IsA = function() return true end, Parent = true }
		s.actor.Parent = true
		s.actor.IsA = function(_, kind) return kind == "Model" end
		s.actor.FindFirstChild = function() return root end
		s.actor.GetAttribute = function() return false end
		local function dash(kind, evaded)
			root.Position = v.zero
			s.render(kind, v.zero, v.zAxis, {
				Actor = s.actor, Evaded = evaded, MoveId = "PhantomBarrage",
				Vfx = { Preset = "SlashFlurry", PrimaryColor = color.new(1, 0, 1) },
			})
			for _, sample in s.delays do
				root.Position = v.zAxis * sample.at * 42
				sample.run()
			end
			table.clear(s.delays)
		end
		local function parts()
			local n = 0
			for _, inst in s.debris do
				if inst.ClassName ~= "Part" then continue end
				eq(inst.Name, "DashEcho")
				assert(inst.Anchored and not inst.CanCollide and not inst.CanTouch and not inst.CanQuery and not inst.CastShadow)
				assert(inst.Transparency > 0 and inst.Transparency < 1)
				n += 1
			end
			return n
		end
		dash("FighterDodge", true)
		eq(parts(), 0)
		dash("FighterDodge")
		eq(parts(), 18)
		dash("FighterSpecial")
		eq(parts(), 36)
		dash("FighterDodge")
		eq(parts(), 36)
		s:expire()
		assert(s.fx.space(40) and not s.fx.space(41))
		s.motion = false
		dash("FighterDodge")
		dash("FighterSpecial")
		eq(parts(), 0)
	end)

	test("CameraDirector restores FOV and cancels in-flight parry and Domino motion", function()
		local now, allowed, render = 10, true, nil
		local event = { Connect = function() end }
		local base = cf.new(0, 3, 10)
		local camera = { CFrame = base, CameraType = roblox.Enum.CameraType.Custom, Focus = cf.new(), FieldOfView = 70 }
		local services = {
			RunService = { BindToRenderStep = function(_, _, _, fn) render = fn end },
			UserInputService = { InputBegan = event, InputEnded = event, GamepadDisconnected = event, WindowFocusReleased = event },
			Players = { LocalPlayer = { CharacterAdded = event, CharacterRemoving = event } },
			ReplicatedStorage = { Shared = { GameConfig = { Toys = { Catalog = {} } } } },
		}
		local director = load("src/client/Physics/CameraDirector.luau", {
			game = { GetService = function(_, name) return services[name] end },
			workspace = { CurrentCamera = camera, Spherecast = function() end, Raycast = function() end },
			script = { Parent = { Parent = { Audio = {} }, PresentationView = { allowMotion = function() return allowed end } } },
			RaycastParams = { new = function() return {} end },
			os = { clock = function() return now end }, require = function(m) return m end,
		})
		director.init()
		local function tickCamera(delta)
			now += delta
			camera.CFrame = base
			assert(render)(delta)
		end
		tickCamera(0)
		director.parry(v.xAxis)
		tickCamera(0.045)
		assert(camera.FieldOfView < 70 and camera.CFrame.Position.X < 0)
		tickCamera(0.18)
		eq(camera.FieldOfView, 70)
		director.domino()
		tickCamera(0.035)
		assert(camera.CFrame.Position.Y < 3)
		director.parry(-v.xAxis)
		tickCamera(0.03)
		assert(camera.FieldOfView < 70 and camera.CFrame.Position.X > 0)
		allowed = false
		tickCamera(0.01)
		eq(camera.FieldOfView, 70); eq(camera.CFrame, base)
		allowed = true
		tickCamera(0.01)
		eq(camera.CFrame, base)
	end)

	test("Finishers reach full extension at contact and settle to neutral", function()
		local pose = scene().pose
		for _, kind in { "Kick", "Stomp", "Uppercut" } do
			local wind, hit = pose.curve(pose.contactAt(kind), kind)
			eq(wind, 0); eq(hit, 1)
			local _, held = pose.curve(0.56, kind)
			eq(held, 1)
			local _, endHit = pose.curve(1, kind)
			eq(endHit, 0)
		end
	end)
end

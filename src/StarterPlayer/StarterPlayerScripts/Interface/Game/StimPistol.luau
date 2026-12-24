-- Our own Stim Pistol (the ability Soothe) while it is in hand: the pistol in front of the camera, its slide (pulled back
-- as it is drawn, thrown back by a shot, and held there until the next cartridge is in), its kick, its reload after every
-- dart, the crosshair with the darts left, and the health over our teammates' heads (TeamHealth). AbilityAim takes it out, fires it and puts it away; the server
-- (AgentAbilities) decides who a dart heals. How it looks in the world is Shared/StimLooks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared:WaitForChild("AbilityConfig"))
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local Held = require(Shared:WaitForChild("Held"))
local RackPose = require(Shared:WaitForChild("RackPose"))
local Slide = require(Shared:WaitForChild("Slide"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local StimLooks = require(Shared:WaitForChild("StimLooks"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Controllers = script.Parent.Parent.Parent:WaitForChild("Controllers")
local EffectsController = require(Controllers:WaitForChild("EffectsController"))
local ViewmodelController = require(Controllers:WaitForChild("ViewmodelController"))
local GunHud = require(script.Parent.GunHud)
local TeamHealth = require(script.Parent.TeamHealth)

local player = Players.LocalPlayer
local info = AbilityConfig.Soothe

local DRAW = StimLooks.Draw -- before it can fire or be reloaded
local LOWER = 0.45 -- after the last dart, before it goes away
-- Into ourselves: the pistol turns across to our other arm in INTO_US seconds, fires there, stays STAY and comes back.
local INTO_US, STAY, BACK = 0.2, 0.16, 0.28
local ACROSS = CFrame.new(-0.35, -0.12, 0.3) * CFrame.Angles(math.rad(-12), math.rad(78), math.rad(10))
local EXACT = { still = 0.1, moving = 0.1, all = 0.1, fire = 0, heat = 0 } -- GunSpread.Parts: darts go where the crosshair is

local StimPistol = {}

local rng = Random.new()
local view: any = nil
local springs: any = nil
local left = 0 -- darts, with the one in it
local loaded = true -- (kept while it is away: put away empty, it is still empty when taken out)
local readyAt = 0 -- os.clock(): drawn
local swapAt: number? = nil -- when the hand starts, or started, to change the cartridge
local swapping = false
local intoUs: { at: number, sent: boolean, done: () -> () }? = nil -- being put in ourselves: when that began
local emptyAt: number? = nil -- when the last dart went
local slide: any = nil -- Shared/Slide
local seated = true -- the next cartridge is in, so the slide goes forward
local racking = false -- drawn loaded: the slide is pulled back
local racked = false -- and the hand has begun to
local turned = CFrame.identity -- how the pistol turns toward the hand now

local function config(): any
	return (GunConfig :: any)[StimLooks.Gun]
end

-- Takes it out.
function StimPistol.show()
	StimPistol.hide()
	local cfg = config()
	local darts = player:GetAttribute("StimDarts")
	left = if type(darts) == "number" then darts else info.Shots
	if type(darts) ~= "number" then
		loaded = true -- a new one
	end
	readyAt, emptyAt, swapping, intoUs = os.clock() + DRAW, nil, false, nil
	swapAt = if loaded then nil else readyAt
	local s = cfg.Springs
	springs = {
		motion = ViewmodelMotion.new(s),
		pos = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping),
		rot = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping),
		tilt = Springs.new(0, s.Reload.Speed, s.Reload.Damping),
	}
	slide, seated, racking, racked, turned = Slide.new(), loaded, loaded, false, cfg.ReloadTilt
	local body, cartridge, top = GadgetLooks.stimPistol()
	if body and cartridge then
		local model = Instance.new("Model")
		body.Parent, cartridge.Parent = model, model
		if top then
			top.Parent = model
		end
		view = ViewmodelController:build(model :: any, player.Character, cfg.Arms)
		model:Destroy()
	end
	GunHud:show("", false)
	AbilityFx.sound(workspace.CurrentCamera.CFrame.Position, "GunSounds/Equip", 0.8, 1)
end

-- Puts it away.
function StimPistol.hide()
	if not springs then
		return
	end
	springs = nil
	TeamHealth.hide()
	if view then
		ViewmodelController:destroy(view)
		view = nil
	end
	local tool = Held.get(player)
	if not (tool and tool:HasTag("Gun")) then -- (a gun taken out instead has the crosshair already)
		GunHud:hide()
	end
end

-- Whether it can fire now.
function StimPistol.canFire(): boolean
	return springs ~= nil and loaded and left > 0 and os.clock() >= readyAt and intoUs == nil
end

local function spendDart()
	loaded, seated = false, false
	slide:fire()
	left -= 1
	if left > 0 then
		swapAt = os.clock() + info.Reload - info.Swap
	else
		emptyAt = os.clock()
	end
end

-- Puts a dart in ourselves; `done` is called as it goes in.
function StimPistol.inject(done: () -> ())
	intoUs = { at = os.clock(), sent = false, done = done }
end

-- How far the pistol is turned to our own arm by now, 0 to 1. Fires it when it is there.
local function injecting(now: number): number
	local dart = intoUs
	if not dart then
		return 0
	end
	local time = now - dart.at
	if not dart.sent and time >= INTO_US then
		dart.sent = true
		spendDart()
		if swapAt then
			swapAt = math.max(swapAt, now + STAY + BACK)
		end
		AbilityFx.sound(workspace.CurrentCamera.CFrame.Position, "GunSounds/SMG/Supressed", 0.6, 1.4)
		springs.pos:kick(Vector3.new(rng:NextNumber(0.5, 0.9), rng:NextNumber(0.2, 0.4), rng:NextNumber(0.4, 0.8)))
		springs.rot:kick(Vector3.new(rng:NextNumber(14, 20), rng:NextNumber(-8, 8), rng:NextNumber(-14, 14)))
		dart.done()
	end
	local back = (time - INTO_US - STAY) / BACK
	if back >= 1 then
		intoUs = nil
		return 0
	end
	return if back > 0 then 1 - TweenService:GetValue(back, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		else TweenService:GetValue(math.min(time / INTO_US, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-- Fires a dart that way, as we see it.
function StimPistol.fire(origin: Vector3, direction: Vector3)
	spendDart()
	local result = Ballistics.cast(origin, direction, info.Range, { player.Character :: any })
	local inBody = result ~= nil and Ballistics.humanoidFromPart(result.Instance) ~= nil
	local to = if result then result.Position else origin + direction * info.Range
	local from = if view then view.anchor.Position else origin
	StimLooks.shot(from, to, result ~= nil and not inBody)
	springs.pos:kick(Vector3.new(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0.2, 0.5), rng:NextNumber(2.4, 3)))
	springs.rot:kick(Vector3.new(rng:NextNumber(50, 65), rng:NextNumber(-12, 12), rng:NextNumber(-25, 25)))
end

-- Every frame while it is out. True once its last dart has gone and it should be put away.
function StimPistol.step(dt: number, root: BasePart?): boolean
	if not springs then
		return false
	end
	local cfg = config()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local tilt, step = 0, nil
	local across = injecting(now)
	if swapAt and now >= swapAt then
		if not swapping then
			swapping = true
			AbilityFx.sound(camera.CFrame.Position, "Pistol Reload", 0.9, 1)
		end
		local progress = (now - swapAt) / info.Swap
		if progress >= 1 then
			swapAt, swapping, loaded, seated = nil, false, true, true
		end
		if view then
			tilt, step = ViewmodelController:reload(view, if progress < 1 then progress else nil)
			turned = cfg.ReloadTilt
		end
	elseif racking then
		local progress = 1 - (readyAt - now) / DRAW
		if progress >= RackPose.Pull and not racked then
			racked = true
			AbilityFx.sound(camera.CFrame.Position, "Default Reload", 0.7, 1.15) -- the guns' own
		end
		racking = progress < 1
		if view then
			tilt = ViewmodelController:pullBack(view, if racking then progress else nil)
			turned = view.rackTurn
		end
	end
	if step == "in" then
		seated = true
	end
	if view then
		ViewmodelController:setSlide(view, slide:step(dt, not seated))
	end
	TeamHealth.step()
	springs.tilt.target = tilt
	local lowered, moved = springs.motion:step(dt, root, 0)
	local pos, rot = springs.pos:step(dt), springs.rot:step(dt)
	moved *= CFrame.new(pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
	local dip = lowered * CFrame.identity:Lerp(turned, springs.tilt:step(dt))
	dip = CFrame.identity:Lerp(ACROSS, across) * dip
	if view then
		ViewmodelController:pivotTo(view, camera.CFrame * cfg.HipOffset * dip * moved)
		if step == "out" then
			local velocity = camera.CFrame:VectorToWorldSpace(Vector3.new(-0.5, -2, 0))
			if root then
				velocity += root.AssemblyLinearVelocity
			end
			EffectsController:dropMagazine(view.mag, ViewmodelController:toWorld(view.mag.CFrame), velocity)
		elseif step == "in" then
			springs.pos:kick(Vector3.new(0, 1, 0))
			springs.rot:kick(Vector3.new(28, 0, rng:NextNumber(-12, 12)))
		end
	end
	local ammo = if loaded then 1 else 0
	GunHud:update(EXACT, 0, 0, ammo, left - ammo, not loaded, if swapAt then "RELOADING" else "", false)
	return emptyAt ~= nil and now - emptyAt >= LOWER
end

return StimPistol

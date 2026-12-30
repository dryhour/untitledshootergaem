-- What isn't a gun in the hands of whoever we watch through their eyes (SpectateController): a knife, a grenade, a gadget or
-- the bomb, used as they use it. What they hold is the copy in their hand (Shared/Held). That they have begun to use
-- it comes with it, as attributes the server puts on the tool ("PinPulled", "Using"); throws and swings from
-- CharacterPose.lastMove, which hears of everyone's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BombConfig = require(Shared:WaitForChild("BombConfig"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local GadgetPose = require(Shared:WaitForChild("GadgetPose"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local Held = require(Shared:WaitForChild("Held"))
local KnifeConfig = require(Shared:WaitForChild("KnifeConfig"))
local KnifeSwing = require(Shared:WaitForChild("KnifeSwing"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local BombController = require(script.Parent.BombController)
local GrenadeController = require(script.Parent.GrenadeController)
local KnifeController = require(script.Parent.KnifeController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local camera = workspace.CurrentCamera

local LATE = 0.15 -- seconds a grenade with its pin out stays after leaving the hand, for word of the throw to come
local REFUSED = 1.2 -- seconds after which a gadget still in hand wasn't used after all (as AbilityController)
local EYE_LOWEST = 1.6 -- studs above the floor the view stays, bending down

-- How big each gadget is drawn, and seconds until the hands are done using it.
local GADGETS = {
	Drone = { Scale = GadgetPose.DroneScale, Ends = GadgetPose.SetDown + 0.3 },
	C4 = { Scale = GadgetPose.C4Scale, Ends = GadgetPose.TossTime },
	Detonator = { Scale = GadgetPose.DetonatorScale, Ends = GadgetPose.PressTime },
}

type Item = {
	look: Model, -- the copy of it in their hand
	kind: string, -- "Knife", "Bomb", "Grenade" or one of GADGETS
	vm: any, -- from ViewmodelController
	motion: any, -- how it sways, from ViewmodelMotion (a grenade has its own)
	made: number, -- os.clock()
	usedAt: number?, -- when they began to use the gadget
	using: boolean,
	grenade: any, -- GrenadeController's view of it
	swinger: any, -- a knife's
	swungAt: number,
	goneAt: number?, -- when it left the hand
}

local SpectateItemController = {
	lowered = 0, -- studs their eyes are down, putting a drone on the floor
}

local owner: Model? = nil
local item: Item? = nil
local after: Item? = nil -- the arms finishing with what is no longer in hand
local dip = 0

local function destroy(old: Item?)
	if old then
		ViewmodelController:destroy(old.vm)
	end
end

function SpectateItemController.clear(_self)
	destroy(item)
	destroy(after)
	owner, item, after = nil, nil, nil
	SpectateItemController.lowered, dip = 0, 0
end

local function frameOf(kind: string, time: number?): GadgetPose.Frame
	return if kind == "Drone" then GadgetPose.drone(time) elseif kind == "C4" then GadgetPose.c4(time) else GadgetPose.detonator(time, true)
end

local function kindOf(look: Model): string?
	if Held.isA(look, "Bomb") then
		return "Bomb"
	elseif Held.isA(look, "Knife") then
		return if look:FindFirstChild("Blade") then "Knife" else nil
	elseif Held.isA(look, "Grenade") or Held.isA(look, "SmokeGrenade") then
		return "Grenade"
	elseif Held.isA(look, "Gadget") then
		return if look:GetAttribute("Kind") ~= "C4" then "Drone" elseif look:GetAttribute(Held.REFITS) then "Detonator" else "C4"
	end
	return nil
end

local function build(look: Model, character: Model): Item?
	local handle, kind = look:FindFirstChild("Handle") :: BasePart?, kindOf(look)
	if not handle or not kind then
		return nil
	end
	local vm, grenade, swinger = nil :: any, nil :: any, nil :: any
	if kind == "Grenade" then
		grenade = GrenadeController:newView(look, handle, character)
		vm = grenade and grenade.vm
	elseif kind == "Knife" then
		local held = KnifeController.Held
		vm = ViewmodelController:buildItem(look :: any, handle, held.Scale, held.Right, held.LeftOf(look), character)
		local skin = KnifeConfig.skin(look:GetAttribute(KnifeConfig.SkinAttribute))
		swinger = KnifeSwing.new(held.SwingOf(skin))
		if not skin.Spin then
			KnifeSwing.draw(swinger)
		end
	elseif kind == "Bomb" then
		local held = BombController.Held
		vm = ViewmodelController:buildItem(look :: any, handle, held.Scale, held.Right, held.Left, character)
	else
		local first = frameOf(kind, nil)
		vm = ViewmodelController:buildItem(look :: any, handle, GADGETS[kind].Scale, first.right, first.left, character)
	end
	if not vm then
		return nil
	end
	return {
		look = look,
		kind = kind,
		vm = vm,
		motion = ViewmodelMotion.new(GunConfig.Base.Springs),
		made = os.clock(),
		usedAt = nil,
		using = false,
		grenade = grenade,
		swinger = swinger,
		swungAt = 0,
		goneAt = nil,
	}
end

-- What they have begun to do with it since the last frame.
local function listen(now: Item, character: Model, clock: number)
	local move = CharacterPose.lastMove(character)
	if move and move.at < now.made then
		move = nil
	end
	local grenade = now.grenade
	if grenade then
		local pulled = now.look:GetAttribute("PinPulled")
		if pulled and not grenade.pulledAt then
			grenade.pulledAt, grenade.lob = clock, pulled == "Lob"
		end
		if move and move.kind == "throw" and not grenade.thrownAt then
			grenade.thrownAt, grenade.lob = move.at, move.lob == true
			grenade.pulledAt = grenade.pulledAt or move.at - 1 -- (long enough ago for the arm to be drawn back)
		end
	elseif now.swinger then
		if move and move.kind == "swing" and move.at ~= now.swungAt then
			now.swungAt = move.at
			local skin = KnifeConfig.skin(now.look:GetAttribute(KnifeConfig.SkinAttribute))
			KnifeSwing.swing(now.swinger, if move.style and move.style == skin.Heavy then skin.Heavy else KnifeController.Held.SwingOf(skin))
		end
	elseif GADGETS[now.kind] then
		local using = now.look:GetAttribute("Using") == true
		if using and not now.using then
			now.usedAt = clock
		elseif not now.usedAt and move and ((now.kind == "C4" and move.kind == "throw") or (now.kind == "Drone" and move.kind == "setDown")) then
			now.usedAt = move.at -- (bots do it all at once)
		end
		now.using = using
	end
end

-- Whether the hands are done with what they were doing with it, once it has left them.
local function finished(now: Item, clock: number): boolean
	local grenade = now.grenade
	if grenade then
		if grenade.thrownAt then
			return clock >= grenade.thrownAt + GadgetPose.ThrowTime
		end
		return not grenade.pulledAt or clock >= (now.goneAt or clock) + LATE
	end
	local info = GADGETS[now.kind]
	return not info or not now.usedAt or clock >= now.usedAt + info.Ends
end

local function draw(now: Item, character: Model, root: BasePart, dt: number, clock: number)
	if now.grenade then
		GrenadeController:drawView(now.grenade, dt, clock, root)
		return
	end
	local lowered, moved = now.motion:step(dt, root, 0)
	if now.swinger then
		local held = KnifeController.Held
		local pose = KnifeSwing.step(now.swinger, false)
		local knife, hand = held.Place(pose, now.swinger.style)
		local grip = now.vm.body:FindFirstChild("RightGrip")
		if grip then
			grip.CFrame = hand
		end
		held.Arms(now.vm, now.swinger, pose, knife)
		ViewmodelController:pivotTo(now.vm, camera.CFrame * knife * held.Forward:Inverse() * lowered * moved * held.Forward)
	elseif now.kind == "Bomb" then
		local since = character:GetAttribute(CharacterPose.PlantAttribute)
		local place = BombController.Held.At
		now.vm.right = nil
		if type(since) == "number" then
			place, now.vm.right = BombController.plantFrame(math.clamp((workspace:GetServerTimeNow() - since) / BombConfig.PlantTime, 0, 1))
		end
		ViewmodelController:pivotTo(now.vm, camera.CFrame * place * lowered * moved)
	else
		if now.usedAt and not now.goneAt and clock > now.usedAt + math.max(REFUSED, GADGETS[now.kind].Ends) then
			now.usedAt = nil -- it is still in hand: put it back up
			for _, part in now.vm.gun:GetChildren() do
				if part:IsA("BasePart") and now.vm.emptied then
					part.Transparency = 0
				end
			end
			now.vm.emptied = nil
		end
		ViewmodelController:handle(now.vm, frameOf(now.kind, if now.usedAt then clock - now.usedAt else nil), lowered * moved)
	end
end

-- Bending down with a drone, as AbilityController does for its own player.
local function bend(root: BasePart, dt: number, clock: number)
	local placing = if item and item.kind == "Drone" and item.usedAt then item elseif after and after.kind == "Drone" then after else nil
	local time = if placing and placing.usedAt then clock - placing.usedAt else math.huge
	if time < GadgetPose.SetDown + 0.3 then
		dip = GadgetPose.dip(time)
	else
		dip = math.max(dip - dt / GadgetPose.DipBack, 0)
	end
	if dip <= 0 then
		SpectateItemController.lowered = 0
		return
	end
	local eye = camera.CFrame.Position + Vector3.yAxis * SpectateItemController.lowered
	local floor = workspace:Raycast(eye, Vector3.yAxis * -8, GrenadeFlight.params())
	SpectateItemController.lowered = dip * math.clamp((if floor then floor.Distance else 8) - EYE_LOWEST, 0, GadgetPose.DipDown)
end

-- Every frame while we look out of `character`'s eyes, once the camera is there.
function SpectateItemController.step(self, dt: number, character: Model, root: BasePart)
	if owner ~= character then
		self:clear()
		owner = character
	end
	local clock = os.clock()
	local look = Held.look(character)
	if look and look:GetAttribute("GunType") then
		look = nil -- SpectateController's
	end
	local now = item
	if now then
		listen(now, character, clock)
		if now.look ~= look then
			item = nil
			now.goneAt = clock
			destroy(after)
			after = now
		end
	end
	local last = after
	if last then
		listen(last, character, clock)
		if finished(last, clock) then
			destroy(last)
			after = nil
		else
			draw(last, character, root, dt, clock)
		end
	end
	if look and not item and not after then -- (a C4's detonator comes up once it is thrown)
		item = build(look, character)
	end
	if item then
		draw(item, character, root, dt, clock)
	end
	bend(root, dt, clock)
end

return SpectateItemController

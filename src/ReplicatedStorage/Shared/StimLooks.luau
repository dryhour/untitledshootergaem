-- How the Stim Pistol (the ability Soothe) looks and sounds in the world, on each player's own screen: its shot, its dart,
-- the heal on whoever is hit, and the pistol in someone else's hand. The effects are Assets.Effects.StimPistol (Muzzle,
-- Hit and Heal: particles that each throw their EmitCount). What we see of our own is Interface/Game/StimPistol's.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local AbilityConfig = require(script.Parent.AbilityConfig)
local AbilityFx = require(script.Parent.AbilityFx)
local AbilityLooks = require(script.Parent.AbilityLooks)
local Bodies = require(script.Parent.Bodies)
local GadgetLooks = require(script.Parent.GadgetLooks)
local Held = require(script.Parent.Held)
local Slide = require(script.Parent.Slide)

local StimLooks = {}

StimLooks.Gun = "Klobb M1911" -- it is held and reloaded like this gun (GunConfig)
StimLooks.Draw = 0.65 -- seconds until it can fire: it comes up and its slide is pulled back (RackPose)

local GREEN = Color3.fromHex("8FE3B4")

-- One of its effects, once. `on`: a part it stays with.
local function burst(name: string, at: CFrame, on: BasePart?)
	local look = AbilityLooks.particles("StimPistol", name)
	if not look then
		return
	end
	look.CFrame = at
	if on then
		look.Anchored, look.Massless = false, true
		local joint = Instance.new("Weld")
		joint.Part0, joint.Part1 = on, look
		joint.C0 = on.CFrame:ToObjectSpace(at)
		joint.Parent = look
	end
	look.Parent = workspace.CurrentCamera
	local longest = 0
	for _, item in look:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item:Emit((item:GetAttribute("EmitCount") or 5) :: number)
			longest = math.max(longest, item.Lifetime.Max)
		end
	end
	Debris:AddItem(look, longest + 0.2)
end

-- The dart from `from` to `to`, with the shot's puff and sound. `struck`: it ends in a wall or the ground, and knocks
-- some dust off.
function StimLooks.shot(from: Vector3, to: Vector3, struck: boolean)
	local way = to - from
	if way.Magnitude < 0.05 then
		return
	end
	local facing = CFrame.lookAlong(from, way.Unit)
	burst("Muzzle", facing)
	AbilityFx.sound(from, "GunSounds/SMG/Supressed", 0.75, 1.25, 110)

	local dart = Instance.new("Part")
	dart.Name = "StimDart"
	dart.Size = Vector3.new(0.07, 0.07, 0.42)
	dart.Color, dart.Material = Color3.fromRGB(70, 78, 70), Enum.Material.Metal
	dart.Anchored, dart.CanCollide, dart.CanQuery, dart.CanTouch, dart.CastShadow = true, false, false, false, false
	dart.CFrame = facing
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 0.035, 0.2), Vector3.new(0, -0.035, 0.2)
	top.Parent, bottom.Parent = dart, dart
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color = ColorSequence.new(GREEN)
	trail.Transparency = NumberSequence.new(0.55, 1)
	trail.Lifetime, trail.FaceCamera, trail.LightEmission, trail.LightInfluence = 0.12, true, 0.3, 0.5
	trail.Parent = dart
	dart.Parent = workspace.CurrentCamera
	local seconds = way.Magnitude / AbilityConfig.Soothe.Dart
	TweenService:Create(dart, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { CFrame = facing + way }):Play()
	task.delay(seconds, function()
		dart.Transparency = 1
		if struck then
			burst("Hit", CFrame.lookAlong(to, -way.Unit))
			AbilityFx.sound(to, "CoverHit", 0.25, 1.6, 60)
		end
	end)
	Debris:AddItem(dart, seconds + 0.2)
end

-- The dart in `root`'s body gave it `amount` health (0: it had all of it).
function StimLooks.heal(root: BasePart, amount: number)
	AbilityFx.sound(root.Position, "BombTick", 0.35, 2, 70)
	if root.Parent == Players.LocalPlayer.Character then
		return -- we would be looking out through it
	end
	burst("Heal", root.CFrame, root)
	if amount > 0 then
		AbilityFx.healNumber(root, amount, GREEN)
	end
end

-- The pistol in `character`'s hand, as Shared/Held puts a gun there: a Model named LOOK with a GunType, so that
-- CharacterPose holds it in both hands, and ReloadController pulls its slide as it is drawn and swaps its cartridge.
-- Nil without the models.
function StimLooks.hold(character: Model, hand: BasePart): Model?
	local body, cartridge, slide = GadgetLooks.stimPistol()
	local grip = body and body:FindFirstChild("RightGrip")
	local palm = hand:FindFirstChild("RightGripAttachment")
	if not body or not cartridge or not grip or not grip:IsA("Attachment") then
		return nil
	end
	local look = Instance.new("Model")
	look.Name = Held.LOOK
	look:SetAttribute("GunType", StimLooks.Gun)
	look:SetAttribute("Ammo", 1) -- 0: its slide stays back
	look:SetAttribute("RackTime", StimLooks.Draw)
	look:SetAttribute("DrawnAt", workspace:GetServerTimeNow())
	local function join(from: BasePart, to: BasePart, at: CFrame)
		to.Anchored, to.CanCollide, to.CanQuery, to.CanTouch, to.Massless = false, false, false, false, true
		to.CFrame = from.CFrame * at
		local joint = Instance.new("Weld")
		joint.Name = "Hold"
		joint.Part0, joint.Part1, joint.C0 = from, to, at
		joint.Parent = to
		to.Parent = look
	end
	local seat = body.CFrame:ToObjectSpace(cartridge.CFrame)
	local at = if palm and palm:IsA("Attachment") then palm.Position else Vector3.new(0, -hand.Size.Y / 2, 0)
	join(hand, body, CFrame.new(at) * grip.CFrame:Inverse())
	join(body, cartridge, seat)
	local slides = slide and slide:FindFirstChild("SlideWeld") :: Weld?
	if slide and slides then -- on its own weld, which Shared/Slide moves
		slides.Part0, slides.Part1, slides.C0 = body, slide, body.CFrame:ToObjectSpace(slide.CFrame)
		slide.Parent = look
	end
	look.Parent = character
	return look
end

-- AbilityService "fx": `id` has fired. The dart ends at `to`: in `target` (a Bodies.partRef), healed by `healed`; or,
-- `struck`, in something else. `reloads`: there are more. (Into themselves is the same: `target` is their own body.)
function StimLooks.fired(id: number, to: Vector3, target: any, healed: number, struck: boolean, reloads: boolean)
	local character = Bodies.of(id)
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local from = if head then head.Position else to
	if id ~= Players.LocalPlayer.UserId then -- (ours was shown as we fired)
		local look = Held.look(character)
		local body = look and look:FindFirstChild("gun")
		local muzzle = body and body:FindFirstChild("Muzzle")
		if muzzle and muzzle:IsA("Attachment") then
			from = muzzle.WorldPosition
		end
		StimLooks.shot(from, to, struck and target == nil)
		if look then
			Slide.kick(look)
			look:SetAttribute("Ammo", 0)
		end
		if look and reloads then
			local info = AbilityConfig.Soothe
			task.delay(info.Reload, look.SetAttribute, look, "Ammo", 1)
			task.delay(info.Reload - info.Swap, look.SetAttribute, look, "Reloading", true)
			task.delay(info.Reload, look.SetAttribute, look, "Reloading", nil)
		end
	end
	if target ~= nil then
		task.delay((to - from).Magnitude / AbilityConfig.Soothe.Dart, function()
			local root = Bodies.partFrom(target)
			if root then
				StimLooks.heal(root, healed)
			end
		end)
	end
end

return StimLooks

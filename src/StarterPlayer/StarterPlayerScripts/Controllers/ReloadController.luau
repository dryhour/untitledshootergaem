-- Other players' reloads: the sounds, from their gun, and the magazine or shell in their hand. Also the slide or bolt of
-- a gun they have just drawn.
-- Their arms are posed by CharacterPose; our own reload is GunController's and ViewmodelController's.
-- It all goes by the Reloading and Ammo attributes that GunService keeps on every gun, which the copy of it in their
-- hand (Shared/Held) keeps too: that copy is what is watched here, and what "tool" means in this file.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunStats = require(Shared:WaitForChild("GunStats"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Held = require(Shared:WaitForChild("Held"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local RackPose = require(Shared:WaitForChild("RackPose"))
local Slide = require(Shared:WaitForChild("Slide"))
local ReloadPose = require(Shared:WaitForChild("ReloadPose"))
local EffectsController = require(script.Parent.EffectsController)
local RoundController = require(script.Parent.RoundController)
local byInstance = require(Shared:WaitForChild("Utils"):WaitForChild("byInstance"))

local ReloadController = {}

-- Whoever else is holding the gun, or nil.
local function holder(tool: Instance): Model?
	local character = tool.Parent
	return if character and Bodies.isPuppet(character) then character :: Model else nil -- (a puppet: Shared/Bodies)
end

local function play(tool: Instance, kind: string)
	local owner = Bodies.ownerOf(tool.Parent)
	if RoundController:isMuted(if owner and owner:IsA("Player") then owner else nil) then
		return
	end
	local cfg = GunStats.of(tool)
	local body = tool:FindFirstChild("gun")
	local sound = cfg and body and GunSounds.play(cfg, kind, body)
	if sound then
		ReplayLog.sound(sound, (body :: BasePart).Position, if tool.Parent then tool.Parent.Name else nil)
	end
end

-- Puts `part` in the left hand, at `offset` from the hand's grip.
local function putInHand(part: BasePart, hand: BasePart, offset: CFrame)
	local grip = hand:FindFirstChild("LeftGripAttachment")
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = part
	weld.C0 = CFrame.new(if grip and grip:IsA("Attachment") then grip.Position else Vector3.zero) * offset
	weld.Parent = part
	part.Parent = workspace.CurrentCamera
end

-- Waits until `when` (os.clock). False if the reload was cut off meanwhile.
local function waitUntil(when: number, going: () -> boolean): boolean
	while going() do
		local left = when - os.clock()
		if left <= 0 then
			return true
		end
		task.wait(math.min(left, 0.05))
	end
	return false
end

-- The gun's own magazine goes out of sight while a copy of it is in the hand.
local function swapMagazine(tool: Instance, cfg: any, hand: BasePart, going: () -> boolean)
	local body, mag = tool:FindFirstChild("gun") :: BasePart?, tool:FindFirstChild("Mag") :: BasePart?
	local left = body and body:FindFirstChild("LeftGrip")
	if not body or not mag or not left or not left:IsA("Attachment") then
		return
	end
	local start = os.clock()
	local function at(progress: number): boolean
		return waitUntil(start + progress * cfg.ReloadTime, going)
	end
	local poses = ReloadPose.magazine(left.CFrame, body.CFrame:ToObjectSpace(mag.CFrame), { Gun = tool:GetAttribute("GunType") :: string?, Size = mag.Size })
	local copy = mag:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	copy.Anchored = false
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.Massless = true

	if poses.falls then
		-- out of the grip it falls by itself, and the hand only brings the next one
		if at(0.2) then
			mag.LocalTransparencyModifier = 1
			EffectsController:dropMagazine(mag, mag.CFrame, hand.AssemblyLinearVelocity + Vector3.new(0, -3, 0))
			if at(ReloadPose.NewMag) then
				putInHand(copy, hand, poses.held)
				at(ReloadPose.Seated)
			end
		end
	elseif at(ReloadPose.Grab) then
		mag.LocalTransparencyModifier = 1
		putInHand(copy, hand, poses.held)
		if at(ReloadPose.LetGo) then
			EffectsController:dropMagazine(mag, copy.CFrame, hand.AssemblyLinearVelocity + Vector3.new(0, -2, 0))
			copy.LocalTransparencyModifier = 1
			if at(ReloadPose.NewMag) then
				copy.LocalTransparencyModifier = 0
				at(ReloadPose.Seated)
			end
		end
	end
	copy:Destroy()
	mag.LocalTransparencyModifier = 0
end

local function loadShells(tool: Instance, cfg: any, hand: BasePart, going: () -> boolean)
	local body = tool:FindFirstChild("gun")
	local left, right = body and body:FindFirstChild("LeftGrip"), body and body:FindFirstChild("RightGrip")
	if not left or not right or not left:IsA("Attachment") or not right:IsA("Attachment") then
		return
	end
	local gun = tool:GetAttribute("GunType") :: string?
	local poses = ReloadPose.shells(left.CFrame, right.CFrame, gun)
	local push = poses.push
	local start = os.clock() + cfg.ShellStart
	local shell = ReloadPose.newShell(cfg.CasingColor, gun)
	putInHand(shell, hand, push:Inverse() * ReloadPose.shellAt(push, if poses.slides then poses else nil))
	while going() and tool:GetAttribute("Reloading") do
		local loading = math.max(os.clock() - start, 0)
		ReloadPose.showShell(shell, ReloadPose.hasShell(loading / cfg.ShellTime % 1))
		task.wait()
	end
	shell:Destroy()
end

local reloads: { [Instance]: number } = byInstance() -- counts them, so a new one ends the last

local function reloading(tool: Instance)
	local character = holder(tool)
	local cfg = GunStats.of(tool)
	local hand = character and character:FindFirstChild("LeftHand")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not cfg or not hand or not humanoid then
		return
	end
	local this = (reloads[tool] or 0) + 1
	reloads[tool] = this
	local function going(): boolean
		return reloads[tool] == this and tool.Parent == character and hand.Parent ~= nil and humanoid.Health > 0
	end
	if cfg.ShellTime then
		loadShells(tool, cfg, hand :: BasePart, going)
	else
		local tactical = (tool:GetAttribute("Ammo") or 0) > 0 and cfg.Sounds.ReloadTactical ~= nil
		play(tool, if tactical then "ReloadTactical" else "Reload")
		swapMagazine(tool, cfg, hand :: BasePart, going)
	end
end

local function watch(tool: Instance)
	if tool.Name ~= Held.LOOK or not tool:IsA("Model") or not tool:GetAttribute("GunType") then
		return
	end
	tool:GetAttributeChangedSignal("Reloading"):Connect(function()
		if tool:GetAttribute("Reloading") then
			reloading(tool)
		end
	end)
	local function drawn()
		if RackPose.progress(tool) and tool.Parent ~= Players.LocalPlayer.Character then
			Slide.rack(tool)
		end
	end
	tool:GetAttributeChangedSignal("DrawnAt"):Connect(drawn)
	task.defer(drawn)
	local ammo = tool:GetAttribute("Ammo") or 0
	tool:GetAttributeChangedSignal("Ammo"):Connect(function()
		local before = ammo
		ammo = tool:GetAttribute("Ammo") or 0
		local cfg = GunStats.of(tool)
		if cfg and cfg.ShellTime and ammo > before and holder(tool) then
			play(tool, "Shell")
		end
	end)
end

function ReloadController.start(_self)
	workspace.DescendantAdded:Connect(watch)
	for _, item in workspace:GetDescendants() do
		watch(item)
	end
end

return ReloadController

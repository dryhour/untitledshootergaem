-- Riding a zipline (Shared/ZiplineRules): the pick up key takes hold of the cable whose start we stand under
-- (InventoryController offers it), and then it moves us, in place of ordinary movement, until we are there or let go
-- with a jump, which only works with a floor under us, not over the sea. The weapon stays in hand. Also draws the trolley over everyone who is on one, and its whirring.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Bots = require(Shared:WaitForChild("Bots"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Rules = require(Shared:WaitForChild("ZiplineRules"))
local Simulation = require(Shared:WaitForChild("MovementSimulation"))

local BEHIND = 9 -- studs we may hang back from where we should be
local STUCK = 0.5 -- seconds of that before we let go
local LOOK_EVERY = 0.1 -- seconds between looking for a cable to offer
local CARRY = 0.25 -- seconds the speed is kept after it

type Ride = { cable: Rules.Cable, character: Model, along: number, since: number, late: number? }
type Trolley = { model: Model, sound: AudioPlayer? }

local player = Players.LocalPlayer

local ZiplineController = { networker = nil :: any }

local ride: Ride? = nil
local offered: Rules.Cable? = nil
local nextLook = 0
local context: InputContext
local trolleys: { [Model]: Trolley } = {}

local function living(): (Model?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return character, root
end

-- The end of the ride; `velocity` is what we go on with.
local function finish(velocity: Vector3?)
	local was = ride
	if not was then
		return
	end
	ride = nil
	context.Enabled = false
	ZiplineController.networker:fire("leave")
	local character, root = living()
	if root and character == was.character then
		local v = velocity or root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = v
		root:SetAttribute("Velocity", Vector3.new(v.X, 0, v.Z)) -- ordinary movement goes on from here
		root:SetAttribute("Airborne", true)
		root:SetAttribute("CarryUntil", time() + CARRY)
	end
end

-- What there is to say about it, for the prompt: "ride" by a cable we may take, "leave" on one.
function ZiplineController.offering(_self): string?
	if ride then
		local _, root = living()
		return if root and Rules.floor(root.Position) then "leave" else nil
	end
	if os.clock() >= nextLook then
		nextLook = os.clock() + LOOK_EVERY
		local character, root = living()
		offered = nil
		if character and root and Rules.allowed(player) and not root:GetAttribute("Busy") and not root:GetAttribute("Frozen") then
			offered = Rules.near(root.Position, Rules.Reach)
		end
	end
	return if offered then "ride" else nil
end

-- The key: takes hold.
function ZiplineController.ride(self)
	local character, root = living()
	if self:offering() ~= "ride" or not offered or not character or not root then
		return
	end
	ride = { cable = offered, character = character, along = Rules.along(offered, root.Position), since = os.clock(), late = nil }
	context.Enabled = true
	self.networker:fire("ride", offered.name)
	Audio.play("ZipOn", root)
end

-- Called by ZiplineService: not that one.
function ZiplineController.refused(_self)
	finish(Vector3.zero)
end

local function drive(character: Model, humanoid: Humanoid, root: BasePart, dt: number): boolean
	local current = ride
	if not current then
		return false
	end
	-- (looking through a drone or a camera doesn't end it: there may be nothing under us)
	if current.character ~= character or root:GetAttribute("Frozen") or character:GetAttribute("Phased") then
		finish()
		return false
	end
	local cable = current.cable
	local way, length = (cable.to - cable.from).Unit, Rules.length(cable)
	local passed = Rules.along(cable, root.Position)
	local left = length - passed
	if left < 1.5 then
		finish(way * Rules.Arrive * 0.6)
		return false
	end
	-- up to speed smoothly, and slower again for the end
	local ease = math.clamp((os.clock() - current.since) / Rules.EaseIn, 0, 1)
	local speed = 10 + (Rules.Speed - 10) * ease * ease * (3 - 2 * ease)
	speed = math.min(speed, Rules.Arrive + (Rules.Speed - Rules.Arrive) * math.clamp(left / Rules.EaseOut, 0, 1))
	if current.along - passed > BEHIND then
		current.late = current.late or os.clock()
		if os.clock() - (current.late :: number) > STUCK then
			if Rules.floor(root.Position) then
				finish(Vector3.zero) -- against something
				return false
			end
			current.along, current.late = passed, nil -- over the sea we hold on, and go on from here
		end
	else
		current.late = nil
		current.along = math.min(current.along + speed * dt, length)
	end
	local off = Rules.hanging(cable, passed) - root.Position -- how far we are from under the cable
	local pull = off * 7
	if pull.Magnitude > 30 then
		pull = pull.Unit * 30
	end
	local velocity = way * speed + pull
	root.AssemblyLinearVelocity = velocity + Vector3.yAxis * workspace.Gravity * dt -- (the cable takes our weight)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	root:SetAttribute("Velocity", flat)
	root:SetAttribute("Airborne", true)
	humanoid.WalkSpeed = flat.Magnitude
	humanoid:Move(flat.Unit, false)
	return true
end

-- ---- what it looks like
local function piece(model: Model, size: Vector3, at: CFrame, color: Color3): Part
	local new = Instance.new("Part")
	new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = true, false, false, false, false
	new.Material = Enum.Material.Metal
	new.Color, new.Size, new.CFrame = color, size, at
	new.TopSurface, new.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	new.Parent = model
	return new
end

local function build(): Model
	local model = Instance.new("Model")
	model.Name = "ZipTrolley"
	local dark, yellow = Color3.fromRGB(48, 50, 54), Color3.fromRGB(196, 146, 38)
	local body = piece(model, Vector3.new(0.22, 0.7, 1.3), CFrame.new(0, -0.25, 0), yellow)
	for _, z in { -0.42, 0.42 } do
		local wheel = piece(model, Vector3.new(0.34, 0.5, 0.5), CFrame.new(0, 0.16, z), dark)
		wheel.Shape = Enum.PartType.Cylinder
	end
	piece(model, Vector3.new(0.12, 0.9, 0.12), CFrame.new(0, -0.95, 0), dark)
	piece(model, Vector3.new(1.1, 0.16, 0.16), CFrame.new(0, -1.4, 0), dark) -- what is held on to
	model.PrimaryPart = body
	body.PivotOffset = CFrame.new(0, 0.25, 0)
	return model
end

local function draw()
	local riding: { [Model]: string } = {}
	for _, character in Bots.allCharacters() do
		local name = character:GetAttribute(Rules.Attribute)
		if character == player.Character then
			name = if ride then ride.cable.name else nil -- ours, without waiting for the server
		end
		if type(name) == "string" then
			riding[character] = name
		end
	end
	for character, trolley in trolleys do
		if not riding[character] then
			trolleys[character] = nil
			if trolley.sound then
				Audio.fade(trolley.sound, 0.15)
			end
			task.delay(0.2, trolley.model.Destroy, trolley.model)
		end
	end
	for character, name in riding do
		local cable = Rules.named(name)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not cable or not root then
			continue
		end
		local trolley = trolleys[character]
		if not trolley then
			local model = build()
			model.Parent = workspace
			trolley = { model = model, sound = Audio.play("ZipLoop", model.PrimaryPart :: BasePart, { Loop = true }) }
			trolleys[character] = trolley
		end
		local at = Rules.hanging(cable, Rules.along(cable, root.Position)) + Vector3.yAxis * Rules.Hang
		trolley.model:PivotTo(CFrame.lookAlong(at, cable.to - cable.from))
	end
end

function ZiplineController.init(self)
	self.networker = Networker.client.new("ZiplineService", self)
end

function ZiplineController.start(_self)
	context = Instance.new("InputContext")
	context.Name = "ZiplineOut"
	context.Enabled = false
	local letGo = Instance.new("InputAction")
	letGo.Name = "LetGo"
	for _, code in { "Jump", Enum.KeyCode.ButtonA } :: { any } do
		Keybinds.binding(code, letGo)
	end
	letGo.Parent = context
	letGo.Pressed:Connect(function()
		local _, root = living()
		if ride and root and Rules.floor(root.Position) then
			local v = root.AssemblyLinearVelocity
			finish(Vector3.new(v.X, 0, v.Z) * 0.45 + Vector3.yAxis * 14)
		end
	end)
	context.Parent = script
	-- a Grapple comes first: being pulled by one ends the ride
	local grapple = Simulation.driver
	Simulation.driver = function(character, humanoid, root, dt)
		if grapple and grapple(character, humanoid, root, dt) then
			finish()
			return true
		end
		return drive(character, humanoid, root, dt)
	end
	RunService.PreRender:Connect(function()
		if ride and not living() then
			finish()
		end
		draw()
	end)
end

return ZiplineController

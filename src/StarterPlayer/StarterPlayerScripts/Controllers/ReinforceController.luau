-- Reinforcing cover (Graverobber's passive) as every screen shows it: the steel going up round the cover (Shared/ReinforceFx),
-- coming off again when they let go and falling when it is shot through; our own hands at it (Shared/ReinforcePose); and the
-- impact driver in other people's, whose arms CharacterPose has at the wall.
-- Our own goes up as soon as we hold the key (PassiveController). Others' cover is tagged Ballistics.Arming while they are at
-- it (PassiveService), and all of it Ballistics.Armored once it is up.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Reinforce
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local Held = require(Shared:WaitForChild("Held"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local ReinforceFx = require(Shared:WaitForChild("ReinforceFx"))
local ReinforcePose = require(Shared:WaitForChild("ReinforcePose"))

local PassiveController = require(script.Parent.PassiveController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local WAIT = 0.6 -- seconds we give the server to say that ours is up
local HANDS_UP = 0.14 -- seconds our hands take to get to it, and away
local SWAP = 0.1 -- seconds until the driver is in someone else's hand
local FROM = CFrame.new(-0.4, -0.5, -2) -- where the steel comes from, seen from our eyes

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local ReinforceController = {}

---------------------------------------------------------------------
-- The steel
---------------------------------------------------------------------
local looks: { [BasePart]: ReinforceFx.Look } = {}
local mine: { block: BasePart, since: number }? = nil -- what we hold the key at
local waiting: { [BasePart]: number } = {} -- ours that should be up: until when we wait to hear that it is
local letGo: { [BasePart]: true } = {} -- ours that we let go of, before the server knows

local function begin(block: BasePart, near: Vector3?, hands: Vector3?, late: number?)
	if looks[block] then
		return
	end
	local look = ReinforceFx.new(block, near, hands)
	if look then
		if near then
			look.time = late or 0
			look.heard = look.time
		end
		looks[block] = look
	end
end

local function drop(block: BasePart, broken: boolean)
	local look = looks[block]
	looks[block], waiting[block] = nil, nil
	if look and broken then
		ReinforceFx.shatter(look)
	elseif look then
		ReinforceFx.remove(look)
	end
end

local function arming(block: Instance)
	local near = block:GetAttribute("ArmingNear")
	if block:IsA("BasePart") and typeof(near) == "Vector3" and not (mine and mine.block == block) then
		local since = block:GetAttribute("ArmingAt")
		local late = if type(since) == "number" then workspace:GetServerTimeNow() - since else 0
		begin(block, near, block:GetAttribute("ArmingFrom") :: any, math.clamp(late, 0, 0.4))
	end
end

local function armored(block: Instance)
	if block:IsA("BasePart") then
		begin(block) -- (if we didn't see it go up)
	end
end

local function bared(block: Instance)
	if block:IsA("BasePart") then
		drop(block, block:IsDescendantOf(workspace) and block:GetAttribute("ArmorBroken") == true)
	end
end

local function updateLooks(dt: number)
	local now = os.clock()
	local current = PassiveController:reinforcing()
	if mine and (not current or current.block ~= mine.block) then
		if now - mine.since >= Config.Hold - 0.03 then
			waiting[mine.block] = now + WAIT
		else
			letGo[mine.block] = true
		end
	end
	if current and current ~= mine then
		letGo[current.block], waiting[current.block] = nil, nil
		local view = camera.CFrame
		local hit = Ballistics.cast(view.Position, view.LookVector, Config.Reach + 4, { player.Character :: any, camera })
		begin(current.block, if hit then hit.Position else current.block.Position, (view * FROM).Position)
	end
	mine = current
	for block, look in looks do
		local up = block:HasTag(Ballistics.Armored)
		if not up then
			if letGo[block] then
				letGo[block] = if block:HasTag(Ballistics.Arming) then true else nil
			elseif (current and current.block == block) or block:HasTag(Ballistics.Arming) then
				up = true
			else
				up = now < (waiting[block] or 0)
			end
		end
		if not ReinforceFx.step(look, dt, not up) then
			looks[block], waiting[block] = nil, nil
		end
	end
end

---------------------------------------------------------------------
-- Our hands
---------------------------------------------------------------------
local hands: any = nil -- a viewmodel with the driver
local raised = 0
local time = 0 -- how far along they are
local bolt = -Vector3.zAxis -- the one they are at, in camera space
local quiet = false -- it is us who hold our fire (UsingAbility), not an ability in hand

local function buildHands(): any
	local driver = GadgetLooks.model("ReinforceDriver")
	if not driver then
		return nil
	end
	local model = Instance.new("Model")
	driver.Name = "Handle"
	driver.Parent = model
	local made: any = ViewmodelController:buildItem(model :: any, driver, 1, ReinforcePose.Right, CFrame.identity)
	model:Destroy()
	if made then
		made.staysUp = true -- while what we hold goes down
	end
	return made
end

local function updateHands(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local busy = mine
	if busy and not quiet and not player:GetAttribute("UsingAbility") then
		quiet = true
		player:SetAttribute("UsingAbility", true) -- both hands are on it: no shooting meanwhile
	elseif not busy and quiet then
		quiet = false
		player:SetAttribute("UsingAbility", nil)
	end
	if busy and not hands then
		hands = buildHands()
	end
	if not hands then
		return
	end
	raised = math.clamp(raised + (if busy then dt else -dt) / HANDS_UP, 0, 1)
	if raised <= 0 or not humanoid or humanoid.Health <= 0 then
		raised = 0
		ViewmodelController.putDown = 0
		ViewmodelController:destroy(hands)
		hands = nil
		return
	end
	local up = raised * raised * (3 - 2 * raised)
	ViewmodelController.putDown = up
	local look = busy and looks[busy.block]
	if busy and look then
		time = os.clock() - busy.since
		bolt = camera.CFrame:PointToObjectSpace(ReinforceFx.bolt(look, time))
	end
	local frame: any = ReinforcePose.frame(time, bolt)
	frame.middle = 1
	frame.at = CFrame.new(0, -1.5 * (1 - up), 0.4 * (1 - up)) * frame.at
	ViewmodelController:handle(hands, frame, CFrame.identity)
end

---------------------------------------------------------------------
-- Everyone else's
---------------------------------------------------------------------
local drivers: { [Model]: BasePart } = {}

-- Whether what they really hold is out of sight.
local function hideHeld(body: Model, hidden: boolean)
	local look = Held.look(body)
	for _, item in if look then look:GetDescendants() else {} do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function give(body: Model): BasePart?
	local hand = body:FindFirstChild("RightHand") :: BasePart?
	local palm = hand and hand:FindFirstChild("RightGripAttachment")
	local driver = GadgetLooks.model("ReinforceDriver")
	if not hand or not palm or not palm:IsA("Attachment") or not driver then
		return nil
	end
	local at = (ReinforcePose.Right * CFrame.new(-palm.Position)):Inverse()
	driver.CFrame = hand.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = hand, driver, at
	weld.Parent = driver
	driver.Parent = body
	return driver
end

local function updateOthers()
	for body, driver in drivers do
		if not body.Parent or not driver.Parent or not body:GetAttribute(CharacterPose.WallAttribute) then
			drivers[body] = nil
			driver:Destroy()
			if body.Parent then
				hideHeld(body, false)
				PlayerBody.bend(body, "Right", nil)
				PlayerBody.bend(body, "Left", nil)
			end
		end
	end
	for _, body in Bodies.all() do
		if not body:GetAttribute(CharacterPose.WallAttribute) or not Bodies.isPuppet(body) then
			continue
		end
		if not drivers[body] and workspace:GetServerTimeNow() - ((body:GetAttribute("ReinforcingAt") or 0) :: number) >= SWAP then
			drivers[body] = give(body) :: any
		end
		if drivers[body] then
			hideHeld(body, true) -- (they may have taken something else out)
			PlayerBody.bend(body, "Right", ReinforcePose.RightFingers)
			PlayerBody.bend(body, "Left", ReinforcePose.LeftFingers)
		end
	end
end

function ReinforceController.start(_self)
	CollectionService:GetInstanceAddedSignal(Ballistics.Arming):Connect(arming)
	CollectionService:GetInstanceAddedSignal(Ballistics.Armored):Connect(armored)
	CollectionService:GetInstanceRemovedSignal(Ballistics.Armored):Connect(bared)
	for _, block in CollectionService:GetTagged(Ballistics.Armored) do
		armored(block)
	end
	-- before SpectateController, which hides all of whoever we look out of
	RunService:BindToRenderStep("ReinforceOthers", Enum.RenderPriority.Camera.Value, updateOthers)
	RunService:BindToRenderStep("ReinforceController", Enum.RenderPriority.Camera.Value + 6, function(dt: number)
		updateLooks(dt)
		updateHands(dt)
	end)
end

return ReinforceController

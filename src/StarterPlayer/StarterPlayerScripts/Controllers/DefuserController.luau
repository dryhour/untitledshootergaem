-- The defuse kit in other people's hands while they defuse the bomb, in place of what they held. CharacterPose has their
-- arms and body at it; our own is BombController's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local BombConfig = require(Shared:WaitForChild("BombConfig"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local DefusePose = require(Shared:WaitForChild("DefusePose"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local Held = require(Shared:WaitForChild("Held"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))

local SWAP = 0.12 -- seconds from starting to it being in hand: the arms are on their way down by then

type Kit = { model: Model, bar: BasePart, weld: Weld }
local kits: { [Model]: Kit } = {}

local DefuserController = {}

local function hold(part: BasePart, to: BasePart, at: CFrame): Weld
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
	part.CFrame = to.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = to, part, at
	weld.Parent = part
	return weld
end

local function build(body: Model): Kit?
	local hand = body:FindFirstChild("LeftHand") :: BasePart?
	local palm = hand and hand:FindFirstChild("LeftGripAttachment")
	local case = GadgetLooks.model("Defuser")
	if not hand or not palm or not palm:IsA("Attachment") or not case then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "DefuseKit"
	-- its pivot is the middle of its case, which is what the hand's place is from
	hold(case, hand, (DefusePose.Left * CFrame.new(-palm.Position)):Inverse() * case.PivotOffset:Inverse())
	case.Parent = model
	local bar = DefusePose.newBar()
	local weld = hold(bar, case, case.PivotOffset * bar.CFrame)
	bar.Parent = model
	model.Parent = body
	return { model = model, bar = bar, weld = weld }
end

-- Whether what they really hold is out of sight.
local function hideHeld(body: Model, hidden: boolean)
	local look = Held.look(body)
	for _, item in if look then look:GetDescendants() else {} do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function putAway(body: Model, kit: Kit)
	kits[body] = nil
	kit.model:Destroy()
	if body.Parent then
		hideHeld(body, false)
		PlayerBody.bend(body, "Right", nil)
		PlayerBody.bend(body, "Left", nil)
	end
end

local function update()
	for body, kit in kits do
		if not body.Parent or not kit.model.Parent or not body:GetAttribute(CharacterPose.DefuseAttribute) then
			putAway(body, kit)
		end
	end
	for _, body in Bodies.all() do
		local since = body:GetAttribute(CharacterPose.DefuseAttribute)
		if type(since) ~= "number" or not Bodies.isPuppet(body) then
			continue
		end
		local time = workspace:GetServerTimeNow() - since
		local kit = kits[body]
		if not kit and time >= SWAP then
			kit = build(body) :: any
			kits[body] = kit
		end
		if kit then
			hideHeld(body, true) -- (they may have taken something else out)
			PlayerBody.bend(body, "Right", DefusePose.RightFingers)
			PlayerBody.bend(body, "Left", DefusePose.LeftFingers)
			local case = kit.weld.Part0 :: BasePart
			kit.weld.C0 = case.PivotOffset * DefusePose.fill(kit.bar, math.clamp(time / BombConfig.DefuseTime, 0, 1), time)
		end
	end
end

function DefuserController.start(_self)
	-- before SpectateController, which hides all of whoever we look out of
	RunService:BindToRenderStep("DefuserController", Enum.RenderPriority.Camera.Value, update)
end

return DefuserController

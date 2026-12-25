-- The bear traps (Graverobber's gadget), as every screen draws them: the plate and two jaws, which open as it is set, snap
-- shut on whoever steps in it (or on a bullet) and are pulled apart again. Where they are and what they are doing comes
-- from the server's unseen parts, tagged BearTrap (Modules/BearTrap).
-- And being caught in one: it says what to hold, for how long, and our hands do it. And with one in our own hand: where it
-- would go, and how far along putting it down we are.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("AbilityConfig")).BearTrap
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local GadgetPose = require(Shared:WaitForChild("GadgetPose"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local BombController = require(script.Parent.BombController)
local ControlHints = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local TAG = "BearTrap"
local OPEN = math.rad(88) -- how far each jaw lies over when it is open
local LEG = math.rad(14) -- shut on a leg
local PRIED = math.rad(62) -- pulled far enough to step out of
local SNAP = 0.06 -- seconds to shut
local SHAKE = 0.35 -- seconds it rattles after
local TURN = CFrame.Angles(0, math.pi, 0) -- the other jaw
local HANDS_UP = 0.2 -- seconds our hands take to get to it, and away

type Look = {
	mark: BasePart, -- the server's
	parts: { BasePart },
	jaws: { BasePart },
	angle: number,
	from: number, -- its angle when it began to do what it does now
	since: number, -- os.clock() then
	state: string,
	clicks: number,
}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local looks: { [Instance]: Look } = {}
local folder: Folder? = nil

local send: (...any) -> () = function() end -- to AbilityService

local BearTrapController = {}

-- Called by AbilityController, whose service this is part of.
function BearTrapController.connect(fire: (...any) -> ())
	send = fire
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

---------------------------------------------------------------------
-- Drawing them
---------------------------------------------------------------------
local function drop(mark: Instance)
	local look = looks[mark]
	looks[mark] = nil
	if look then
		for _, part in look.parts do
			part:Destroy()
		end
	end
end

local function pose(look: Look, shake: number)
	local at = look.mark.CFrame * CFrame.new(0, GadgetPose.TrapHinge, 0)
	if shake > 0 then
		at *= CFrame.Angles(math.noise(os.clock() * 40, 1) * 0.12 * shake, 0, math.noise(1, os.clock() * 40) * 0.12 * shake)
	end
	look.parts[1]:PivotTo(at)
	look.jaws[1]:PivotTo(at * CFrame.Angles(look.angle, 0, 0))
	look.jaws[2]:PivotTo(at * TURN * CFrame.Angles(look.angle, 0, 0))
end

-- It has begun to do something else.
local function change(look: Look, first: boolean?)
	local state = look.mark:GetAttribute("State") or "open"
	local late = math.max(workspace:GetServerTimeNow() - ((look.mark:GetAttribute("StateAt") or 0) :: number), 0)
	look.state, look.from, look.since, look.clicks = state, look.angle, os.clock() - (if first then late else math.min(late, 0.1)), 0
	if first then
		look.from = if state == "open" then OPEN else 0
	end
	if first and late > 1 then
		return -- (it only came near us: nothing of it is heard)
	end
	local at = look.mark.Position
	if state == "opening" then
		Audio.play("TrapOpen", at)
	elseif state == "shut" and look.from > LEG * 2 then
		Audio.play("TrapSnap", at)
	elseif state == "free" then
		Audio.play("TrapOff", at)
	end
end

local function add(mark: Instance)
	if not mark:IsA("BasePart") or looks[mark] or not mark:IsDescendantOf(workspace) then
		return
	end
	local base, jaw = GadgetLooks.model("TrapBase"), GadgetLooks.model("TrapJaw")
	if not base or not jaw then
		return
	end
	local home = folder
	if not home or not home.Parent then
		home = Instance.new("Folder")
		home.Name = "BearTraps"
		home.Parent = workspace
		folder = home
	end
	local other = jaw:Clone()
	local look: Look = { mark = mark, parts = { base, jaw, other }, jaws = { jaw, other }, angle = 0, from = 0, since = 0, state = "", clicks = 0 }
	for _, part in look.parts do
		part.Anchored = true
	end
	looks[mark] = look
	change(look, true)
	pose(look, 0)
	for _, part in look.parts do
		part.Parent = home
	end
	mark:GetAttributeChangedSignal("StateAt"):Connect(function()
		if looks[mark] == look then
			task.defer(change, look) -- (State comes right after it)
		end
	end)
end

local function draw(look: Look)
	local since = os.clock() - look.since
	local caught = look.mark:GetAttribute("VictimId") ~= nil
	local angle, shake = look.angle, 0
	if look.state == "opening" then
		angle = OPEN * smooth((since - 0.12) / (Config.Open - 0.3))
	elseif look.state == "open" then
		angle = OPEN
	elseif look.state == "shut" then
		local to = if caught then LEG else 0
		angle = look.from + (to - look.from) * math.clamp(since / SNAP, 0, 1)
		shake = math.clamp(1 - since / SHAKE, 0, 1)
	elseif look.state == "pry" then
		-- by jerks, a little back between them
		local part = math.clamp(since / Config.Pry, 0, 1)
		local jerks = part * 5
		angle = LEG + (PRIED - LEG) * ((math.floor(jerks) + smooth(jerks % 1 / 0.6)) / 5 - math.sin(jerks * math.pi * 2) * 0.03)
		if math.floor(jerks) >= look.clicks and part < 1 then
			look.clicks = math.floor(jerks) + 1
			Audio.play("TrapPry", look.mark.Position)
		end
	elseif look.state == "free" then
		angle = look.from + (OPEN - look.from) * smooth(since / 0.25)
	end
	if angle == look.angle and shake == 0 then
		return
	end
	look.angle = angle
	pose(look, shake)
end

-- Whether ours, just put down, is there to be seen yet, and for how long (AbilityController: until then it is in our hands).
function BearTrapController.placedFor(_self, since: number): number?
	for mark, look in looks do
		if mark:GetAttribute("OwnerId") == player.UserId and look.state == "opening" and look.since > since then
			return os.clock() - look.since
		end
	end
	return nil
end

---------------------------------------------------------------------
-- One in our own hand
---------------------------------------------------------------------
local ghost: any = nil -- a white one, open, where ours would go
local hint: any = nil
local placing: number? = nil -- how far along putting it down we are, 0 to 1

local function buildGhost()
	local base, jaw = GadgetLooks.model("TrapBase"), GadgetLooks.model("TrapJaw")
	if not base or not jaw then
		return
	end
	local other = jaw:Clone()
	local model = Instance.new("Folder")
	model.Name = "TrapPreview"
	for _, part in { base, jaw, other } do
		for _, item in part:GetChildren() do
			if item:IsA("SurfaceAppearance") then
				item:Destroy()
			end
		end
		part.TextureID = ""
		part.Color, part.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
		part.Transparency, part.CastShadow, part.Anchored = 0.45, false, true
		part.Parent = model
	end
	ghost = { folder = model, mark = { CFrame = CFrame.identity }, parts = { base, jaw, other }, jaws = { jaw, other }, angle = OPEN }
end

-- Called by AbilityController each frame with one in our hand: where it would go (nil: nowhere) and how far along we are (nil:
-- not at it). With `held` false there is none in our hand.
function BearTrapController.holding(_self, held: boolean, at: CFrame?, part: number?)
	placing = if held then part else nil
	if hint then
		hint.set(if not held then nil elseif part then { { "LET GO", "CANCEL" } } else { { "HOLD LMB", "PLACE UNDER YOU" } })
	end
	if held and at and not ghost then
		buildGhost()
	end
	if ghost then
		if held and at then
			ghost.mark.CFrame = at
			pose(ghost, 0)
			ghost.folder.Parent = workspace.CurrentCamera
		else
			ghost.folder.Parent = nil
		end
	end
end

---------------------------------------------------------------------
-- Caught in one
---------------------------------------------------------------------
local prying: BasePart? = nil -- our root, while we pull at it
local pryStart = 0
local quiet = false -- it is us who hold our fire (UsingAbility), not an ability in hand
local hands: any = nil -- a viewmodel with nothing in it
local up = 0

local function trapped(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") and root:GetAttribute("Trapped") then
		return root
	end
	return nil
end

local function ours(): Look?
	for mark, look in looks do
		if mark:GetAttribute("VictimId") == player.UserId and look.state ~= "free" then
			return look
		end
	end
	return nil
end

local function stop(tell: boolean)
	local root = prying
	if not root then
		return
	end
	prying = nil
	root:SetAttribute("Busy", nil)
	root:SetAttribute("KeepCrouch", nil)
	root:SetAttribute("LookAt", nil)
	if quiet then
		player:SetAttribute("UsingAbility", nil)
		quiet = false
	end
	if tell then
		send("pry", false)
	end
end

local function start()
	local root = trapped()
	local look = ours()
	if prying or not root or not look or MouseController.free then
		return
	end
	prying, pryStart = root, os.clock()
	root:SetAttribute("Busy", true)
	root:SetAttribute("KeepCrouch", true)
	root:SetAttribute("LookAt", look.mark.Position) -- (BombController turns the view)
	quiet = not player:GetAttribute("UsingAbility")
	player:SetAttribute("UsingAbility", true) -- both hands are on it: no shooting meanwhile
	send("pry", true)
end

local function buildHands(): any
	local model = Instance.new("Model")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.1
	handle.Transparency = 1
	handle.Parent = model
	local first = GadgetPose.pry(0)
	local made: any = ViewmodelController:buildItem(model :: any, handle, 1, first.right, first.left)
	model:Destroy()
	if made then
		made.staysUp = true -- while what we hold goes down
	end
	return made
end

local function updateHands(dt: number)
	if prying and not hands then
		hands = buildHands()
	end
	if not hands then
		return
	end
	up = math.clamp(up + (if prying then dt else -dt) / HANDS_UP, 0, 1)
	ViewmodelController.putDown = smooth(up)
	if up <= 0 then
		ViewmodelController:destroy(hands)
		hands = nil
		return
	end
	local look = ours()
	local frame = GadgetPose.pry(if look then look.angle else PRIED)
	if look then
		-- where it is on the floor, as near as things in our hands are drawn
		local seen = camera.CFrame:ToObjectSpace(look.mark.CFrame * CFrame.new(0, GadgetPose.TrapHinge, 0))
		frame.at = GadgetPose.near(seen, GadgetPose.PryScale, camera.FieldOfView, ViewmodelController.fov())
	end
	frame.at = CFrame.new(0, -1.6 * (1 - smooth(up)), 0.4 * (1 - smooth(up))) * frame.at
	ViewmodelController:handle(hands, frame, CFrame.identity)
end

local function update(dt: number)
	for _, look in looks do
		draw(look)
	end
	local root = trapped()
	if prying and (prying ~= root or MouseController.free) then
		stop(root ~= nil)
	end
	updateHands(dt)
	-- what to hold, in the middle where the bomb's is
	BombController.other = if not root
		then (if placing then { text = "PLACING THE BEAR TRAP", part = placing } else nil)
		elseif prying then { text = "TAKING THE TRAP OFF", part = math.clamp((os.clock() - pryStart) / Config.Pry, 0, 1) }
		else { text = `HOLD {Keybinds.label("Use")} TO TAKE THE TRAP OFF` }
end

function BearTrapController.start(_self)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(drop)
	for _, mark in CollectionService:GetTagged(TAG) do
		add(mark)
	end
	local context = Instance.new("InputContext")
	context.Name = "BearTrapContext"
	local use = Instance.new("InputAction")
	use.Name = "PryTrap"
	for _, key in { "Use", Enum.KeyCode.DPadUp } :: { any } do
		Keybinds.binding(key, use)
	end
	use.Parent = context
	use.Pressed:Connect(start)
	use.Released:Connect(function()
		stop(true)
	end)
	context.Parent = script
	local gui = Instance.new("ScreenGui")
	gui.Name = "TrapHint"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	hint = ControlHints.new(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	RunService:BindToRenderStep("BearTrapController", Enum.RenderPriority.Camera.Value + 6, update)
end

return BearTrapController

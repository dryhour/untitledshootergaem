-- The player's side of the bomb, with FLAGS.TEAMS_ENABLED. Hold E on a site to plant it (or the left
-- button with it in hand), and hold E next to it to defuse it. Shows who has it and how long is left,
-- but not where: that takes looking, or listening for the ticking. BombService decides what really happens.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bomb = require(Shared:WaitForChild("Bomb"))
local Config = require(Shared:WaitForChild("BombConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GrenadeController = require(script.Parent.GrenadeController)
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local HELD = CFrame.new(0.4, -0.95, -2.2) * CFrame.Angles(math.rad(15), math.rad(3), math.rad(-3)) -- the bomb in hand, in camera space
local HELD_SCALE = 0.6 -- and how big it is drawn there
-- One hand on each end of it
local RIGHT_HAND = ViewmodelController.gripPose(Vector3.new(0.54, 0.05, 0.05), Vector3.new(0.35, -0.6, 0.8), Vector3.new(-0.2, 1, 0.5))
local LEFT_HAND = ViewmodelController.gripPose(Vector3.new(-0.54, 0.05, 0.05), Vector3.new(-0.35, -0.6, 0.8), Vector3.new(0.2, 1, 0.5))
local NOTICE_TIME = 5

local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 80, 80)
local BLUE = Color3.fromRGB(90, 160, 255)

type Snapshot = {
	phase: string,
	position: Vector3,
	result: string,
	ends: number, -- workspace:GetServerTimeNow() when it explodes
	carrierId: number?,
	carrier: string?,
}
local bomb: Snapshot? = nil
local endsAt = 0 -- os.clock() when it explodes
local nextTick = 0

type Using = { kind: "plant" | "defuse", since: number, root: BasePart, input: InputAction }
local using: Using? = nil

local heldTool: Tool? = nil -- the bomb in our own hand
local viewmodel: any = nil -- from ViewmodelController
local motion: any = nil -- how it sways, from ViewmodelMotion
local notice, noticeColor, noticeUntil = "", WHITE, 0

local plantAction: InputAction -- the left button
local banner: TextLabel, prompt: TextLabel, barBack: Frame, barFill: Frame

local BombController = { networker = nil :: any }

local function isOn(side: string): boolean
	return player.Team ~= nil and player.Team.Name == side
end

local function notify(text: string, color: Color3)
	notice, noticeColor, noticeUntil = text, color, os.clock() + NOTICE_TIME
end

local function livingRoot(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function findBombTool(): Tool?
	for _, place in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, item in if place then place:GetChildren() else {} do
			if item:IsA("Tool") and CollectionService:HasTag(item, "Bomb") then
				return item
			end
		end
	end
	return nil
end

---------------------------------------------------------------------
-- Planting and defusing
---------------------------------------------------------------------
-- What holding E would do here.
local function available(root: BasePart?): ("plant" | "defuse")?
	local now = bomb
	if not now or not root then
		return nil
	end
	if now.phase == "carried" and now.carrierId == player.UserId and Bomb.plantSpot(root.Position) then
		return "plant"
	end
	if now.phase == "planted" and isOn("Defenders") and (root.Position - now.position).Magnitude < Config.DefuseRange then
		return "defuse"
	end
	return nil
end

-- Stops what we were doing here. The server is told by whoever calls this, if it doesn't know.
local function release()
	if using then
		using.root:SetAttribute("Busy", nil)
		using = nil
	end
end

local function letGo()
	if using then
		release()
		BombController.networker:fire("stopUse")
	end
end

local function begin(input: InputAction)
	local root = livingRoot()
	local kind = available(root)
	if using or not root or not kind or MouseController.free then
		return
	end
	if input == plantAction and (kind ~= "plant" or not heldTool) then
		return -- the left button shoots, unless the bomb is out
	end
	local tool = findBombTool()
	local humanoid = (root.Parent :: Model):FindFirstChildOfClass("Humanoid")
	if kind == "plant" and tool and humanoid and not heldTool then
		humanoid:EquipTool(tool)
	end
	root:SetAttribute("Busy", true) -- MovementSimulation stands still
	using = { kind = kind, since = os.clock(), root = root, input = input }
	BombController.networker:fire("startUse")
end

local function watchUse()
	local now = using
	if not now then
		return
	end
	if livingRoot() ~= now.root or (now.kind == "plant" and not heldTool and os.clock() - now.since > 0.2) then
		letGo() -- died, or put the bomb away
	end
end

-- Called by BombService: it is over, or never started.
function BombController.stopped(_self)
	release()
end

---------------------------------------------------------------------
-- The bomb
---------------------------------------------------------------------
-- Called by BombService whenever something happens to it.
function BombController.changed(_self, now: Snapshot)
	local before = bomb
	bomb = now
	release()
	if now.phase == "carried" then
		if now.carrierId == player.UserId then
			notify("YOU HAVE THE BOMB  ·  PLANT IT ON A SITE", RED)
		elseif isOn("Attackers") then
			notify(`{now.carrier} HAS THE BOMB`, WHITE)
		end
	elseif now.phase == "dropped" then
		if isOn("Attackers") then
			notify("THE BOMB WAS DROPPED  ·  WALK OVER IT TO PICK IT UP", RED)
		end
	elseif now.phase == "planted" then
		endsAt = os.clock() + now.ends - workspace:GetServerTimeNow()
		nextTick = 0
	elseif now.phase == "over" and before then -- not for whoever has just joined
		if now.result == "defused" then
			notify("BOMB DEFUSED  ·  DEFENDERS WIN", BLUE)
		elseif now.result == "attackersDead" then
			notify("ATTACKERS ELIMINATED  ·  DEFENDERS WIN", BLUE)
		elseif now.result == "defendersDead" then
			notify("DEFENDERS ELIMINATED  ·  ATTACKERS WIN", RED)
		elseif now.result == "timeUp" then
			notify("TIME UP  ·  DEFENDERS WIN", BLUE)
		elseif now.result == "restart" then
			notify("BOTH TEAMS ARE HERE  ·  NEW ROUND STARTING", WHITE)
		else
			notify("BOMB EXPLODED  ·  ATTACKERS WIN", RED)
			GrenadeController:bombExploded(now.position)
		end
	end
end

-- Called by BombService: the carrier has started planting it.
function BombController.planting(_self, position: Vector3)
	WorldSound.play("BombPlanted", position, 0, 1000, 2000) -- the whole map hears it
end

-- Called by BombService: a defender has started on it.
function BombController.defusing(_self, position: Vector3)
	WorldSound.play("BombDefuse", position, 0, 15, 100)
end

---------------------------------------------------------------------
-- The bomb in our own hand
---------------------------------------------------------------------
local function putAway()
	heldTool = nil
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
end

local function watch(character: Model)
	putAway()
	release()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(putAway)
	character.ChildAdded:Connect(function(child)
		if humanoid.Health <= 0 or not child:IsA("Tool") or not CollectionService:HasTag(child, "Bomb") then
			return
		end
		putAway()
		heldTool = child
		local handle = child:WaitForChild("Handle", 5) :: BasePart?
		if not handle or heldTool ~= child then
			return
		end
		viewmodel = ViewmodelController:buildItem(child, handle, HELD_SCALE, RIGHT_HAND, LEFT_HAND)
		motion = ViewmodelMotion.new(GunConfig.Base.Springs)
	end)
	character.ChildRemoved:Connect(function(child)
		if child == heldTool then
			putAway()
		end
	end)
end

---------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------
local function updateTick(now: Snapshot?, time: number)
	if not now or now.phase ~= "planted" or time < nextTick or time >= endsAt then
		return
	end
	local rush = math.clamp((endsAt - time) / Config.RushTime, 0, 1)
	nextTick = time + Config.FastestTick + (Config.TickTime - Config.FastestTick) * rush
	WorldSound.play("BombTick", now.position, 0, 15, 140)
end

local function update(dt: number)
	local time = os.clock()
	local now = bomb
	watchUse()
	updateTick(now, time)

	if viewmodel then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lowered, moved = motion:step(dt, root, 0)
		ViewmodelController:pivotTo(viewmodel, camera.CFrame * HELD * lowered * moved)
	end

	-- at the top: what just happened, or how long is left
	local planted = now ~= nil and now.phase == "planted"
	if planted and now then
		local left = if time < endsAt then math.ceil(endsAt - time) else 0
		banner.Text = `BOMB PLANTED  ·  {left // 60}:{string.format("%02d", left % 60)}`
		banner.TextColor3 = if left <= 10 then RED else WHITE
	else
		banner.Text = notice
		banner.TextColor3 = noticeColor
	end
	banner.Visible = planted or time < noticeUntil

	-- in the middle: what holding the button does, and how far along it is
	local current = using
	local kind = if current then current.kind else available(livingRoot())
	prompt.Visible = kind ~= nil
	barBack.Visible = current ~= nil
	if current then
		local total = if current.kind == "plant" then Config.PlantTime else Config.DefuseTime
		prompt.Text = if current.kind == "plant" then "PLANTING" else "DEFUSING"
		barFill.Size = UDim2.fromScale(math.clamp((time - current.since) / total, 0, 1), 1)
	elseif kind then
		prompt.Text = if kind == "plant" then "HOLD E TO PLANT THE BOMB" else "HOLD E TO DEFUSE THE BOMB"
	end
end

---------------------------------------------------------------------

local function action(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = new
	end
	new.Parent = context
	new.Pressed:Connect(function()
		begin(new)
	end)
	new.Released:Connect(function()
		if using and using.input == new then
			letGo()
		end
	end)
	return new
end

local function text(name: string, size: number, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = size
	label.TextColor3 = WHITE
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Parent = parent
	return label
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BombHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4

	banner = text("Banner", 22, gui)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 112) -- under the mouse hint
	banner.Size = UDim2.fromOffset(700, 30)
	banner.Visible = false

	prompt = text("Prompt", 16, gui)
	prompt.AnchorPoint = Vector2.new(0.5, 0.5)
	prompt.Position = UDim2.fromScale(0.5, 0.68)
	prompt.Size = UDim2.fromOffset(400, 24)
	prompt.Visible = false

	barBack = Instance.new("Frame")
	barBack.Name = "Progress"
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.new(0.5, 0, 0.68, 16)
	barBack.Size = UDim2.fromOffset(260, 8)
	barBack.BackgroundColor3 = Color3.new(0, 0, 0)
	barBack.BackgroundTransparency = 0.4
	barBack.BorderSizePixel = 0
	barBack.Visible = false
	barBack.Parent = gui
	barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = WHITE
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function welcome()
	if isOn("Attackers") then
		notify("ATTACKERS  ·  PLANT THE BOMB ON A SITE", RED)
	elseif isOn("Defenders") then
		notify("DEFENDERS  ·  PROTECT THE SITES", BLUE)
	end
end

function BombController.init(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	buildGui()
	self.networker = Networker.client.new("BombService", self)
end

function BombController.start(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	local context = Instance.new("InputContext")
	context.Name = "BombContext"
	action(context, "Use", { Enum.KeyCode.E, Enum.KeyCode.DPadUp })
	plantAction = action(context, "Plant", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 })
	context.Parent = script
	MouseController:onChanged(function(free)
		if free then
			letGo()
		end
	end)

	welcome()
	player:GetPropertyChangedSignal("Team"):Connect(welcome)
	self.networker:fire("ready")
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
	RunService:BindToRenderStep("BombController", Enum.RenderPriority.Camera.Value + 5, update)
end

return BombController

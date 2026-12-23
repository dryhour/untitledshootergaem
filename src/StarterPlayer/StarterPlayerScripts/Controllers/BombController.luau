-- The player's side of the bomb, with FLAGS.TEAMS_ENABLED. 4 takes it out; hold 4 on a site to plant it
-- (the mouse does nothing), and hold 4 next to it to defuse it. Shows who has it and how long is left,
-- but not where: that takes looking, or listening for the ticking. BombService decides what really happens.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local Bomb = require(Shared:WaitForChild("Bomb"))
local Config = require(Shared:WaitForChild("BombConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GrenadeController = require(script.Parent.GrenadeController)
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local BuyTimer = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("BuyTimer"))
local BombHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("BombHud"))
local SiteOutline = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("SiteOutline"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local HELD = CFrame.new(0.4, -0.95, -2.2) * CFrame.Angles(math.rad(15), math.rad(3), math.rad(-3)) -- the bomb in hand, in camera space
local HELD_SCALE = 0.6 -- and how big it is drawn there
-- One hand round each of its side handles
local RIGHT_HAND = ViewmodelController.gripPose(Vector3.new(0.43, -0.1, 0.02), Vector3.new(0.35, -0.35, 0.9), Vector3.new(-0.1, 1, 0.3))
local LEFT_HAND = ViewmodelController.gripPose(Vector3.new(-0.43, -0.1, 0.02), Vector3.new(-0.35, -0.35, 0.9), Vector3.new(0.1, 1, 0.3))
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
	waiting: boolean?, -- dropped where it starts the round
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

-- Dropped ones on the ground (tagged DroppedBomb by BombService): where the server put them, and the outline
-- attackers see them by through walls. `base` is where it hovers, nil while it is falling; then it rises there from
-- `lying`, since `landed` (os.clock()).
type Floating = { base: CFrame?, lying: CFrame?, landed: number, thud: boolean, highlight: Highlight }
local floating: { [BasePart]: Floating } = {}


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
	for _, place in { player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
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

-- Whether we are an attacker standing beside a dropped one, so F picks it up (InventoryController asks).
function BombController.canPickUp(_self): boolean
	local now = bomb
	local root = livingRoot()
	if not now or now.phase ~= "dropped" or not root or not isOn("Attackers") then
		return false
	end
	for _, info in floating do
		if not info.base then
			return false -- not until it has landed
		end
	end
	return (root.Position - now.position).Magnitude < Config.PressRange
end

-- Called by InventoryController when F is pressed with nothing else on offer.
function BombController.pickUp(self)
	if self:canPickUp() then
		self.networker:fire("pickUp")
	end
end

-- Whether pressing 4 here plants or defuses (so InventoryController leaves it to us).
function BombController.claims(_self): boolean
	return available(livingRoot()) ~= nil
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
	local tool = findBombTool()
	local humanoid = (root.Parent :: Model):FindFirstChildOfClass("Humanoid")
	if kind == "plant" and tool and humanoid and not heldTool then
		Held.equip(player, tool)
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
		if isOn("Attackers") and not (before and before.phase == "dropped") then -- (told again once it has landed)
			notify(if now.waiting then "THE BOMB IS AT SPAWN  ·  PRESS F BESIDE IT TO PICK IT UP" else "THE BOMB WAS DROPPED  ·  PRESS F BESIDE IT TO PICK IT UP", RED)
		end
	elseif now.phase == "planted" then
		endsAt = os.clock() + now.ends - workspace:GetServerTimeNow()
		nextTick = 0
		if before and before.phase ~= "planted" then -- not for whoever has just joined
			WorldSound.play("BombPlanted", now.position, 0, SoundConfig.BombPlanted.Near, SoundConfig.BombPlanted.Far)
		end
	elseif now.phase == "over" and before then -- not for whoever has just joined
		local winner = "Attackers" -- who won the round; the line says it from our side
		local reason = "BOMB EXPLODED"
		if now.result == "defused" then
			winner, reason = "Defenders", "BOMB DEFUSED"
		elseif now.result == "attackersDead" then
			winner, reason = "Defenders", "ATTACKERS ELIMINATED"
		elseif now.result == "defendersDead" then
			reason = "DEFENDERS ELIMINATED"
		elseif now.result == "timeUp" then
			winner, reason = "Defenders", "TIME UP"
		end
		if now.result == "restart" then
			notify("BOTH TEAMS ARE HERE  ·  NEW ROUND STARTING", WHITE)
		else
			local won = isOn(winner)
			if player.Team == nil then
				BuyTimer.result(`{winner:upper()} WIN  ·  {reason}`, WHITE, NOTICE_TIME)
			else
				BuyTimer.result(`{if won then "ROUND WON" else "ROUND LOST"}  ·  {reason}`, if won then BLUE else RED, NOTICE_TIME)
			end
			if now.result ~= "defused" and now.result ~= "attackersDead" and now.result ~= "defendersDead" and now.result ~= "timeUp" then
				GrenadeController:bombExploded(now.position)
			end
		end
	end
end

-- Where the bomb is while it is planted, for SpectateController.
function BombController.plantedAt(_self): Vector3?
	return if bomb and bomb.phase == "planted" then bomb.position else nil
end

-- Called by BombService: the carrier has started planting it. Two quiet beeps, for whoever is near; the whole map only hears
-- it once it is planted (changed).
function BombController.planting(_self, position: Vector3)
	local heard = SoundConfig.BombPlanting
	WorldSound.play("BombTick", position, 0, heard.Near, heard.Far)
	task.delay(0.18, WorldSound.play, "BombTick", position, 0, heard.Near, heard.Far)
end

-- Called by BombService: a defender has started on it.
function BombController.defusing(_self, position: Vector3)
	WorldSound.play("BombDefuse", position, 0, SoundConfig.BombDefuse.Near, SoundConfig.BombDefuse.Far, SoundConfig.BombDefuse.Volume)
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

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	putAway()
	release()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(putAway)
	if stopHeld then
		stopHeld()
	end
	-- what we hold (Shared/Held): tools stay in the Backpack
	stopHeld = Held.onChanged(function(who, child, was)
		if who ~= player or player.Character ~= character then
			return
		end
		if was and was == heldTool then
			putAway()
		end
		if not child or humanoid.Health <= 0 or not CollectionService:HasTag(child, "Bomb") then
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
	WorldSound.play("BombTick", now.position, 0, SoundConfig.BombTick.Near, SoundConfig.BombTick.Far)
end

-- A dropped one floats, bobbing and turning, and attackers see it through walls.
local function addFloating(part: Instance)
	if not part:IsA("BasePart") or floating[part] then
		return
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "SeeBomb"
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillTransparency = 1 -- just the outline
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.OutlineTransparency = 0
	highlight.Enabled = isOn("Attackers")
	highlight.Parent = part
	floating[part] = {
		base = part:GetAttribute("Hover") :: CFrame?,
		landed = 0,
		thud = part:GetAttribute("Hit") == true, -- (streamed in after it hit the floor: not heard)
		highlight = highlight,
	}
end

local function updateFloating(time: number)
	local attacker = isOn("Attackers")
	for part, info in floating do
		if not part.Parent then
			floating[part] = nil
			continue
		end
		info.highlight.Enabled = attacker
		if not info.thud and part:GetAttribute("Hit") then
			info.thud = true
			GunSounds.playDrop(part)
		end
		if not info.base then
			info.base = part:GetAttribute("Hover") :: CFrame?
			if not info.base then
				info.lying = part.CFrame -- still falling: the server moves it
				continue
			end
			info.landed = time
		end
		local bob = math.sin(time * 2.2) * Config.Bob
		local hover = (info.base :: CFrame) * CFrame.new(0, bob, 0) * CFrame.Angles(0, (time * Config.Spin) % (2 * math.pi), 0)
		local risen = if info.lying then math.clamp((time - info.landed) / Config.Rise, 0, 1) else 1
		part.CFrame = if risen < 1 then (info.lying :: CFrame):Lerp(hover, risen * risen * (3 - 2 * risen)) else hover
	end
end

local function update(dt: number)
	local time = os.clock()
	local now = bomb
	watchUse()
	updateTick(now, time)
	updateFloating(time)
	SiteOutline.update(dt, heldTool ~= nil) -- where it can be planted, while we hold it

	if viewmodel then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lowered, moved = motion:step(dt, root, 0)
		ViewmodelController:pivotTo(viewmodel, camera.CFrame * HELD * lowered * moved)
	end

	-- the bomb's time left goes in the clock at the top (TopBar); the banner is for what just happened
	local planted = now ~= nil and now.phase == "planted"
	BombHud.left = if planted then math.max(endsAt - time, 0) else nil
	BombHud.banner(if time < noticeUntil then notice else nil, noticeColor)

	-- in the middle: what holding the button does, and how far along it is
	local current = using
	local kind = if current then current.kind else available(livingRoot())
	if current then
		local total = if current.kind == "plant" then Config.PlantTime else Config.DefuseTime
		BombHud.prompt(if current.kind == "plant" then "PLANTING" else "DEFUSING")
		BombHud.progress(math.clamp((time - current.since) / total, 0, 1))
	else
		BombHud.prompt(if kind == "plant" then "HOLD 4 TO PLANT THE BOMB" elseif kind then "HOLD 4 TO DEFUSE THE BOMB" else nil)
		BombHud.progress(nil)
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
	self.networker = Networker.client.new("BombService", self)
end

function BombController.start(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	local context = Instance.new("InputContext")
	context.Name = "BombContext"
	action(context, "Use", { Enum.KeyCode.Four, Enum.KeyCode.DPadUp })
	context.Parent = script
	MouseController:onChanged(function(free)
		if free then
			letGo()
		end
	end)

	CollectionService:GetInstanceAddedSignal("DroppedBomb"):Connect(addFloating)
	for _, part in CollectionService:GetTagged("DroppedBomb") do
		addFloating(part)
	end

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

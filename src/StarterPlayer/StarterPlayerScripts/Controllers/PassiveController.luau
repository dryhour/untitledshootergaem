-- The passives that have a key (PassiveService). Graverobber: holding the pick up key while looking at whole cover armors it;
-- InventoryController, which has that key, asks here what it would do. Ace: pressing fire just after dying blows up.
-- Also the steel straps around armored cover, for everyone, and the bodies that blow up.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Config = require(Shared:WaitForChild("AbilityConfig"))
local CoverBreak = require(Shared:WaitForChild("CoverBreak"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Passives = require(Shared:WaitForChild("Passives"))
local SelfDestructFx = require(Shared:WaitForChild("SelfDestructFx"))

local DeathController = require(script.Parent.DeathController)
local MouseController = require(script.Parent.MouseController)
local Hud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Hud"))

local GUARD = 0.25 -- seconds after dying that fire doesn't count: they were still shooting
local STRAP = 0.55 -- studs wide
local STEEL = Color3.fromRGB(72, 80, 92)

local player = Players.LocalPlayer

local PassiveController = {}

local holding: { block: BasePart, since: number }? = nil
local explodeUntil = 0 -- os.clock()
local diedAt = 0
local context: InputContext
local wasShown = false
local straps: { [Instance]: Folder } = {}
local charges: { [number]: () -> () } = {} -- bodies about to blow up: what ends the show

---------------------------------------------------------------------
-- Reinforce
---------------------------------------------------------------------
-- The cover we are looking at that could be armored now.
local function target(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local map = CurrentMap.get()
	local cover = map and map:FindFirstChild("Cover")
	if not character or not humanoid or humanoid.Health <= 0 or not head or not cover or not Passives.has(player, "Reinforce") then
		return nil
	end
	if ((player:GetAttribute("Reinforced") or 0) :: number) >= Config.Reinforce.Max then
		return nil
	end
	local view = workspace.CurrentCamera.CFrame
	local hit = Ballistics.cast(view.Position, view.LookVector, Config.Reinforce.Reach + 4, { character, workspace.CurrentCamera })
	local block = hit and hit.Instance
	if
		not hit
		or not block:IsDescendantOf(cover)
		or block:GetAttribute(CoverBreak.Piece) -- what is left of broken cover
		or block:HasTag(Ballistics.Armored)
		or (hit.Position - head.Position).Magnitude > Config.Reinforce.Reach
	then
		return nil
	end
	return block :: BasePart
end

-- What the pick up key would do, for its prompt; nil if nothing.
function PassiveController.offering(_self): string?
	if MouseController.free or not target() then
		return nil
	end
	local left = Config.Reinforce.Max - ((player:GetAttribute("Reinforced") or 0) :: number)
	return `HOLD {Keybinds.label("PickUp")}  REINFORCE  ({left} LEFT)`
end

function PassiveController.hold(self)
	local block = target()
	if block then
		holding = { block = block, since = os.clock() }
		self.networker:fire("reinforce", block)
	end
end

function PassiveController.release(self)
	if holding then
		holding = nil
		self.networker:fire("stop")
	end
end

-- Straps of steel around a block: two along it and some up it, just proud of its faces.
local function strap(block: Instance)
	if straps[block] or not block:IsA("BasePart") then
		return
	end
	local size = block.Size
	-- which of its own sides is the height, and which the length
	local axes = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
	table.sort(axes, function(a, b)
		return math.abs(block.CFrame:VectorToWorldSpace(a).Y) > math.abs(block.CFrame:VectorToWorldSpace(b).Y)
	end)
	local up, long, thin = axes[1], axes[2], axes[3]
	if size:Dot(thin) > size:Dot(long) then
		long, thin = thin, long
	end
	local folder = Instance.new("Folder")
	folder.Name = "Armor"
	local function add(across: Vector3, along: Vector3, other: Vector3, at: number, proud: number)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.AudioCanCollide = false
		part.Color = STEEL
		part.Material = Enum.Material.DiamondPlate
		part.Size = across * math.min(STRAP, size:Dot(across)) + along * (size:Dot(along) + proud) + other * (size:Dot(other) + proud)
		part.CFrame = block.CFrame * CFrame.new(across * at)
		part.Parent = folder
	end
	local height, length = size:Dot(up), size:Dot(long)
	add(up, long, thin, height * 0.32, 0.36)
	add(up, long, thin, -height * 0.32, 0.36)
	local count = math.clamp(math.round(length / 3) + 1, 3, 8)
	for i = 0, count - 1 do
		add(long, up, thin, (i / (count - 1) - 0.5) * (length - STRAP), 0.26)
	end
	folder.Parent = workspace
	straps[block] = folder
	Audio.play("CoverShot", block.Position, { Sound = "GunSounds/GunHits/HitMetal" })
end

local function unstrap(block: Instance)
	local folder = straps[block]
	if folder then
		straps[block] = nil
		folder:Destroy()
	end
end

---------------------------------------------------------------------
-- Self-destruct
---------------------------------------------------------------------
-- Called by PassiveService: we died, and can blow up for `seconds`.
function PassiveController.canExplode(_self, seconds: number)
	diedAt = os.clock()
	explodeUntil = diedAt + seconds
end

-- Whether fire would blow us up (for the button on the screen).
function PassiveController.primed(_self): boolean
	return os.clock() < explodeUntil
end

-- Called by PassiveService: a body blows up in `seconds`. `at` is where it fell.
function PassiveController.charge(_self, who: number, at: Vector3, seconds: number)
	local stop = charges[who]
	if stop then
		stop()
	end
	charges[who] = SelfDestructFx.charge(DeathController:bodyOf(who), at, seconds)
end

-- Called by PassiveService: a body blows up.
function PassiveController.burst(_self, who: number, blown: any)
	local stop = charges[who]
	if stop then
		charges[who] = nil
		stop()
	end
	DeathController:burst(who, blown)
end

local function update()
	local parts = Hud.parts()
	local now = os.clock()
	local current = holding
	if current then
		if target() ~= current.block then
			PassiveController:release()
		elseif now - current.since >= Config.Reinforce.Hold then
			holding = nil -- the server finishes it by itself
		end
	end
	local primed = PassiveController:primed()
	context.Enabled = primed and not MouseController.free
	local progress: number? = nil
	if holding then
		progress = (now - holding.since) / Config.Reinforce.Hold
	elseif primed then
		progress = (explodeUntil - now) / Config.SelfDestruct.Time
	end
	if progress or wasShown then
		parts.passiveProgress.set(progress)
		parts.passivePrompt.set(if primed then `{Keybinds.label("Fire")}  SELF-DESTRUCT` else nil)
	end
	wasShown = progress ~= nil
end

function PassiveController.init(self)
	self.networker = Networker.client.new("PassiveService", self)
end

function PassiveController.start(self)
	context = Instance.new("InputContext")
	context.Name = "SelfDestructContext"
	context.Enabled = false
	local fire = Instance.new("InputAction")
	fire.Name = "SelfDestruct"
	Keybinds.binding("Fire", fire)
	Keybinds.binding(Keybinds.Pad.Fire, fire)
	fire.Parent = context
	fire.Pressed:Connect(function()
		if PassiveController:primed() and os.clock() - diedAt > GUARD then
			explodeUntil = 0
			self.networker:fire("selfDestruct")
		end
	end)
	context.Parent = script
	player.CharacterAdded:Connect(function()
		explodeUntil = 0
	end)
	CollectionService:GetInstanceAddedSignal(Ballistics.Armored):Connect(strap)
	CollectionService:GetInstanceRemovedSignal(Ballistics.Armored):Connect(unstrap)
	for _, block in CollectionService:GetTagged(Ballistics.Armored) do
		strap(block)
	end
	RunService.PreRender:Connect(update)
end

return PassiveController

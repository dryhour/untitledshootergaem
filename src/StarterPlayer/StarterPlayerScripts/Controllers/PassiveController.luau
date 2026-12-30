-- The passives that have a key (PassiveService). Graverobber: holding the pick up key while looking at whole cover armors it;
-- InventoryController, which has that key, asks here what it would do. Ace: pressing fire just after dying blows up.
-- Also the bodies that blow up. (The steel around armored cover, and the hands putting it there, are ReinforceController's.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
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

local player = Players.LocalPlayer

local PassiveController = {}

local holding: { block: BasePart, since: number }? = nil
local explodeUntil = 0 -- os.clock()
local diedAt = 0
local context: InputContext
local wasShown = false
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

-- What we hold the key at, and since when (os.clock()), or nil (ReinforceController).
function PassiveController.reinforcing(_self): { block: BasePart, since: number }?
	return holding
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
	RunService.PreRender:Connect(update)
end

return PassiveController

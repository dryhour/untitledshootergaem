-- Flying, for admins (the "fly" command). Only while FLAGS.SERVER_AUTHORITY is off: with it on, SelfService would put
-- a flier back and flag them. Who flies is the Flying attribute on their real root, which their own client is told of
-- (PuppetService) and moves them by (MovementSimulation). It goes with the body, so a new life starts on foot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared.FLAGS)
local Config = require(Shared.MovementConfig)

local SelfService = require(script.Parent.SelfService)

local SLOWING = 2 -- seconds in which reports sent before their client heard they had stopped are still let through

local FlyService = {}

local function living(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil, nil
	end
	return root, humanoid
end

-- Why nobody can fly now, or nil if they can.
local function refusal(): string?
	if FLAGS.SERVER_AUTHORITY then
		return "Can't fly: server authority is on, so the server would put you back. Turn it off first: flag SERVER_AUTHORITY false"
	elseif workspace.AuthorityMode == Enum.AuthorityMode.Server then
		return "Can't fly: Roblox's own server authority is on. In Studio, set Workspace.AuthorityMode to Automatic and publish."
	end
	return nil
end

-- Puts `player` back on foot. They fall from where they are, unhurt (FallService).
function FlyService.stop(_self, player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:GetAttribute("Flying") then
		SelfService:boost(player, Config.FlySpeed, SLOWING)
		root:SetAttribute("SoftLanding", true)
		root:SetAttribute("Flying", nil)
	end
end

-- Starts or stops `player` flying. Returns what to tell them.
function FlyService.toggle(self, player: Player): string
	local root, humanoid = living(player)
	if root and root:GetAttribute("Flying") then
		self:stop(player)
		return "Flying off."
	end
	local why = refusal()
	if why then
		return why
	elseif player:GetAttribute("Admin") ~= true then
		return "Only admins can fly."
	elseif not root or not humanoid then
		return "You need to be alive to fly."
	end
	root:SetAttribute("SoftLanding", nil)
	root:SetAttribute("Flying", true)
	humanoid.Died:Once(function()
		root:SetAttribute("Flying", nil)
	end)
	return "Flying on: move where you look, jump goes up, crouch goes down, walk is slower. \"fly\" again to stop."
end

function FlyService.init(self)
	Shared.FLAGS:GetAttributeChangedSignal("SERVER_AUTHORITY"):Connect(function()
		if FLAGS.SERVER_AUTHORITY then
			for _, player in Players:GetPlayers() do
				self:stop(player)
			end
		end
	end)
	local function onPlayer(player: Player)
		player:GetAttributeChangedSignal("Admin"):Connect(function()
			if player:GetAttribute("Admin") ~= true then -- (takeadmin)
				self:stop(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return FlyService

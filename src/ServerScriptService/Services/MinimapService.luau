-- Works out what each side can see, and tells their minimaps (the Minimap screen). Teammates and the
-- attackers' bomb always show; enemies, and the bomb to defenders, only while a teammate has them in view.
-- Enemy positions that shouldn't show are never sent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoverBreak = require(Shared.CoverBreak)
local CurrentMap = require(Shared.CurrentMap)
local GrenadeFlight = require(Shared.GrenadeFlight)
local Networker = require(ReplicatedStorage.Packages.Networker)
local FLAGS = require(Shared.FLAGS)

local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local GrenadeService = require(script.Parent.GrenadeService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local EVERY = 0.15
local HALF_VIEW = math.cos(math.rad(55)) -- how far to the side of where they face they see
local REACH = 320
local MAP_FOLDERS = { "Floor", "Walls", "Cover", "Ramps" }

local MinimapService = {}

local function eye(player: Player): (CFrame?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root or not head then
		return nil
	end
	return CFrame.lookAlong(head.Position, root.CFrame.LookVector), root
end

-- `reaches`: for eyes that see less far than REACH (a drone), how far, by index.
local function inView(eyes: { CFrame }, point: Vector3, params: RaycastParams, reaches: { [number]: number }?): boolean
	for i, from in eyes do
		local to = point - from.Position
		local flat = Vector3.new(to.X, 0, to.Z)
		local look = Vector3.new(from.LookVector.X, 0, from.LookVector.Z)
		if to.Magnitude > (reaches and reaches[i] or REACH) or (flat.Magnitude > 4 and look.Magnitude > 0.01 and flat.Unit:Dot(look.Unit) < HALF_VIEW) then
			continue
		end
		if CoverBreak.raycast(from.Position, to, params) then
			continue
		end
		if not GrenadeService:smokeBetween(from.Position, point) and not AbilityService:blocksSight(from.Position, point) then
			return true
		end
	end
	return false
end

-- Deathmatch (no teams): everyone is on their own, so each player sees themselves and whoever they have in view
-- (or a scan has caught), bots too.
local function tellEach(self: any)
	local params = GrenadeFlight.params()
	for _, player in Players:GetPlayers() do
		local from, root = eye(player)
		local allies, enemies = {}, {}
		local eyes = {}
		if from and root then
			table.insert(eyes, from)
			table.insert(allies, { id = player.UserId, position = root.Position, look = from.LookVector })
		end
		for _, other in Roster.all() do
			if other == player then
				continue
			end
			local theirs, theirRoot = eye(other)
			if theirs and theirRoot then
				if AbilityService:isRevealed(other) or inView(eyes, theirs.Position, params) or inView(eyes, theirRoot.Position, params) then
					table.insert(enemies, { id = other.UserId, position = theirRoot.Position })
				end
			end
		end
		self.networker:fire(player, "seen", allies, enemies, nil, {})
	end
end

local function tell(self: any)
	if not FLAGS.TEAMS_ENABLED then
		tellEach(self)
		return
	end
	local params = GrenadeFlight.params()
	local bomb, carrier = BombService:where()
	local bySide: { [Team]: { any } } = {}
	for _, player in Roster.all() do -- bots show, and see, like players
		if player.Team then
			local list = bySide[player.Team] or {}
			table.insert(list, player)
			bySide[player.Team] = list
		end
	end
	for team, members in bySide do
		local eyes, reaches = AbilityService:observers(team)
		local allies = {}
		for _, player in members do
			local from, root = eye(player)
			if from and root then
				table.insert(eyes, from)
				table.insert(allies, { id = player.UserId, position = root.Position, look = from.LookVector })
			end
		end
		local enemies = {}
		local carrierSeen = false
		for _, player in Roster.all() do
			if player.Team ~= team then
				local from, root = eye(player)
				if from and root then
					local scanned = AbilityService:isRevealed(player)
					if scanned or inView(eyes, from.Position, params, reaches) or inView(eyes, root.Position, params, reaches) then
						table.insert(enemies, { id = player.UserId, position = root.Position })
						carrierSeen = carrierSeen or player == carrier
					end
				end
			end
		end
		-- our side's drones, cameras and charges always; theirs only while one of ours has them in view
		local abilities = {}
		for _, found in AbilityService:markers() do
			local ours = found.team == team
			if ours or inView(eyes, found.position, params, reaches) then
				table.insert(abilities, { id = `{found.owner.UserId}{found.kind}`, kind = found.kind, position = found.position, ally = ours })
			end
		end
		local shown: Vector3? = nil
		if bomb and (team.Name == "Attackers" or carrierSeen or (not carrier and inView(eyes, bomb + Vector3.yAxis, params, reaches))) then
			shown = bomb
		end
		for _, player in members do
			self.networker:fire(player, "seen", allies, enemies, shown, abilities)
		end
	end
end

function MinimapService.init(self)
	-- a copy of the map that is always there, whatever has streamed in
	local copy = Instance.new("Model")
	copy.Name = "MinimapMap"
	local map = CurrentMap.get()
	for _, name in MAP_FOLDERS do
		local folder = map and map:FindFirstChild(name)
		for _, item in if folder then folder:GetDescendants() else {} do
			if item:IsA("BasePart") and item.Transparency < 1 then
				local clone = item:Clone()
				clone:ClearAllChildren()
				clone.Anchored = true
				clone:SetAttribute("Folder", name)
				clone.Parent = copy
			end
		end
	end
	copy.Parent = ReplicatedStorage

	self.networker = Networker.server.new("MinimapService", self, {})
	local waiting = 0
	RunService.Heartbeat:Connect(function(dt)
		waiting += dt
		if waiting >= EVERY then
			waiting = 0
			tell(self)
		end
	end)
end

return MinimapService

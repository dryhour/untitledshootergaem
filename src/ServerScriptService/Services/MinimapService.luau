-- Works out what each side can see, and tells their minimaps (the Minimap screen). Teammates and the
-- attackers' bomb always show; enemies, and the bomb to defenders, only while a teammate has them in view.
-- Enemy positions that shouldn't show are never sent. Where anyone died shows to everyone (the kill feed already
-- says who), as a cross until that player is back (the next round) or, for a dummy, a while.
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
local KillFeedService = require(script.Parent.KillFeedService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local EVERY = 0.15
local HALF_VIEW = math.cos(math.rad(55)) -- how far to the side of where they face they see
local REACH = 320
local MAP_FOLDERS = { "Floor", "Walls", "Cover", "Ramps", "Spawns" }
local SPAWN_NAMES = { AttackerSpawn = "Attacker Spawn", DefenderSpawn = "Defender Spawn" }

local DUMMY_DEATH = 30 -- seconds a dummy's cross stays (it never comes back)

local MinimapService = {}

type Death = { id: number, victim: any, body: Model, position: Vector3, team: Team?, at: number }
local deaths: { Death } = {}
local lastDeath = 0

-- The crosses still up: a player's goes once they have a new character.
local function liveDeaths(): { Death }
	for i = #deaths, 1, -1 do
		local death = deaths[i]
		local victim = death.victim
		local back = victim ~= nil and victim.Character ~= nil and victim.Character ~= death.body
		local gone = victim ~= nil and victim.Parent == nil
		local old = victim == nil and os.clock() - death.at > DUMMY_DEATH
		if back or gone or old then
			table.remove(deaths, i)
		end
	end
	return deaths
end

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

-- The names written on the minimap, in a folder of Vector3Values (named what they say, at where they go, with
-- the attribute Kind): each bomb site's letter, the two spawns, and the map's signs ("Sign CATWALK") as callouts.
local function labels(map: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Labels"
	local said: { [string]: boolean } = {}
	local function add(text: string, position: Vector3, kind: string)
		if said[string.lower(text)] then
			return
		end
		said[string.lower(text)] = true
		local value = Instance.new("Vector3Value")
		value.Name = text
		value.Value = position
		value:SetAttribute("Kind", kind)
		value.Parent = folder
	end
	local floor = map:FindFirstChild("Floor")
	for _, part in if floor then floor:GetDescendants() else {} do
		local letter = string.match(part.Name, "^(%w+)Site$")
		if letter and part:IsA("BasePart") then
			add(`{string.upper(letter)} Site`, part.Position, "Site")
		end
	end
	local spawns = map:FindFirstChild("Spawns")
	for name, text in SPAWN_NAMES do
		local pad = spawns and spawns:FindFirstChild(name)
		if pad and pad:IsA("BasePart") then
			add(text, pad.Position, name)
		end
	end
	-- the map's named areas ("A Main", "Mid"): each part in its Callouts folder, named for the area it is in
	local callouts = map:FindFirstChild("Callouts")
	for _, spot in if callouts then callouts:GetChildren() else {} do
		if spot:IsA("BasePart") then
			add(spot.Name, spot.Position, "Callout")
		end
	end
	for _, sign in map:GetDescendants() do
		local text = string.match(sign.Name, "^Sign%s+(.+)$")
		-- (a sign that only names a site, "Sign A", is already written: "A Site")
		if text and not said[string.lower(text)] and not said[string.lower(`{text} Site`)] and (sign:IsA("BasePart") or sign:IsA("Model")) then
			-- written like the other names: "CATWALK" is "Catwalk"
			local words = string.gsub(string.lower(text), "(%a)([%w']*)", function(first, rest)
				return string.upper(first) .. rest
			end)
			add(words, if sign:IsA("Model") then sign:GetPivot().Position else sign.Position, "Callout")
		end
	end
	return folder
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

-- One of AbilityService's markers as the map wants it.
local function marked(found: any): any
	return {
		id = found.id or `{found.owner.UserId}{found.kind}`,
		kind = found.kind,
		position = found.position,
		ally = true,
		radius = found.radius,
		points = found.points,
	}
end

-- Deathmatch (no teams): everyone is on their own, so each player sees themselves, what they have thrown or put down, and
-- whoever they have in view (or a scan has caught), bots too.
local function tellEach(self: any)
	local params = GrenadeFlight.params()
	local markers = AbilityService:markers()
	for _, player in Players:GetPlayers() do
		local from, root = eye(player)
		local allies, enemies = {}, {}
		local crosses = {}
		for _, death in liveDeaths() do
			table.insert(crosses, { id = death.id, position = death.position, ally = death.victim == player })
		end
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
		local abilities = {}
		for _, found in markers do
			if found.owner == player then
				table.insert(abilities, marked(found))
			end
		end
		self.networker:fire(player, "seen", allies, enemies, nil, abilities, crosses)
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
	local live = liveDeaths()
	for team, members in bySide do
		local crosses = {}
		for _, death in live do
			table.insert(crosses, { id = death.id, position = death.position, ally = death.team == team })
		end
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
		-- our side's abilities and gadgets; theirs never, not even the ones we can see
		local abilities = {}
		for _, found in AbilityService:markers() do
			if found.team == team then
				table.insert(abilities, marked(found))
			end
		end
		local shown: Vector3? = nil
		if bomb and (team.Name == "Attackers" or carrierSeen or (not carrier and inView(eyes, bomb + Vector3.yAxis, params, reaches))) then
			shown = bomb
		end
		for _, player in members do
			self.networker:fire(player, "seen", allies, enemies, shown, abilities, crosses)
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
	if map then
		labels(map).Parent = copy
		-- where the ziplines go, for the map to draw (ZiplineRules: a folder each, with its two ends)
		local lines = Instance.new("Folder")
		lines.Name = "Lines"
		local cables = map:FindFirstChild("Ziplines")
		for _, cable in if cables then cables:GetChildren() else {} do
			local from, to = cable:FindFirstChild("From"), cable:FindFirstChild("To")
			if from and to and from:IsA("BasePart") and to:IsA("BasePart") then
				local line = Instance.new("Configuration")
				line.Name = cable.Name
				line:SetAttribute("From", from.Position)
				line:SetAttribute("To", to.Position)
				line.Parent = lines
			end
		end
		lines.Parent = copy
	end
	copy.Parent = ReplicatedStorage

	self.networker = Networker.server.new("MinimapService", self, {})
	KillFeedService:onKilled(function(victim: any, _killer: any, body: Model)
		local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
		lastDeath += 1
		table.insert(deaths, {
			id = lastDeath,
			victim = victim,
			body = body,
			position = if root then root.Position else body:GetPivot().Position,
			team = victim and victim.Team,
			at = os.clock(),
		})
	end)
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

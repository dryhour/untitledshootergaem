-- Reaper's two smokes.
-- Shroud (E): one smoke grenade's cloud, called down on the map as Fire Crackers are, but much further off.
-- Fog (Q): a steel canister stood on the floor. A thick white fog, no higher than the knee, runs out of it over the floor and
-- round the walls, and stays. The key then turns it pink: for as long as its supply lasts every enemy in it is outlined
-- for Reaper's team, through walls. White, it fills up again, as the Water Wall does. The canister can be shot, and the
-- fog goes with it; it goes with its owner too.
-- Here are where the fog reaches and who is in it; every screen draws it (FogController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aim = require(Shared.AbilityAim)
local Bodies = require(Shared.Bodies)
local Config = require(Shared.AbilityConfig)
local CoverBreak = require(Shared.CoverBreak)
local GadgetLooks = require(Shared.GadgetLooks)

local Services = script.Parent.Parent:WaitForChild("Services")
local GrenadeService = require(Services.GrenadeService)
local TeamService = require(Services.TeamService)
local Roster = require(script.Parent.Roster)
local AgentAbilities = require(script.Parent.AgentAbilities)

local CAN = Vector3.new(1.1, 1.14, 1.1) -- the canister, as bullets see it
local OVER = 1.2 -- studs over the floor the fog feels its way at: what is lower it runs over
local STEP = 2.5 -- the most the floor may rise or fall from one place to the next
local WAYS = {}
for x = -1, 1 do
	for z = -1, 1 do
		if x ~= 0 or z ~= 0 then
			table.insert(WAYS, Vector3.new(x, 0, z))
		end
	end
end
local LOOK_EVERY = 0.1

type Cell = { at: Vector3, far: number } -- the floor there, and how far the fog ran to get to it
type Fog = {
	id: string,
	key: string,
	body: BasePart,
	cells: { Cell },
	pink: boolean,
	supply: number,
	toggled: number,
	started: number?, -- os.clock() when it began to come out
	inside: { [Model]: any }, -- enemies in it now, while it is pink
	nextLook: number,
	once: boolean, -- a stolen one: it goes once its supply has been used
}

local ReaperAbility = {}

local kit: any
local round = 0
local fogs: { [any]: Fog } = {}
local count = 0

local function living(who: any): boolean
	local character = who.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function fx(name: string, ...)
	kit.networker:fireAll("fx", name, ...)
end

---------------------------------------------------------------------
-- E: the smoke
---------------------------------------------------------------------
AgentAbilities.handlers.Shroud = function(phase: string, cast: AgentAbilities.Cast)
	if phase ~= "use" or not cast.ready() or type(cast.b) ~= "table" then
		return
	end
	local info = Config.Shroud
	local spot = cast.b[1]
	if typeof(spot) ~= "Vector3" or spot.X ~= spot.X or spot.Y ~= spot.Y or spot.Z ~= spot.Z then
		return
	end
	local player = cast.player
	local character = player.Character
	local floor = Aim.floorAt(spot)
	local feet = Aim.feet(cast.root, character and character:FindFirstChildOfClass("Humanoid"))
	if not floor or not Aim.mapCheck(feet, floor.Position, 4, info) or not Aim.clearAbove(floor.Position, info.Anywhere) then
		return
	end
	cast.spend(nil)
	fx("sound", cast.head.Position, "GrenadeThrow", 1, 0.8)
	local this = round
	task.delay(info.Delay, function()
		if round == this then
			GrenadeService:smokeAt(player, floor.Position + Vector3.yAxis * 0.35)
		end
	end)
end

---------------------------------------------------------------------
-- Q: the fog
---------------------------------------------------------------------
-- Everywhere the fog gets to from `from`: over the floor in steps of Cell studs, round what is in the way, no more than
-- Radius studs along its way. The nearest first.
local function spread(from: Vector3): { Cell }
	local info = Config.Fog
	local params = Aim.params()
	local cells: { Cell } = {}
	local open = { { at = from, far = 0, place = Vector2.zero } }
	local seen: { [string]: boolean } = {}
	while #open > 0 do
		local nearest = 1
		for index, cell in open do
			if cell.far < open[nearest].far then
				nearest = index
			end
		end
		local cell = table.remove(open, nearest) :: any
		local name = `{cell.place.X},{cell.place.Y}`
		if seen[name] then
			continue
		end
		seen[name] = true
		table.insert(cells, { at = cell.at, far = cell.far })
		local high = cell.at + Vector3.yAxis * OVER
		for _, way in WAYS do
			local place = cell.place + Vector2.new(way.X, way.Z)
			local step = way * info.Cell
			local far = cell.far + step.Magnitude
			if far > info.Radius or seen[`{place.X},{place.Y}`] or CoverBreak.raycast(high, step, params) then
				continue -- (a wall: it may still come round to there from somewhere else)
			end
			local floor = CoverBreak.raycast(high + step + Vector3.yAxis * (STEP - OVER), Vector3.yAxis * -STEP * 2, params)
			if floor and floor.Normal.Y > 0.5 then
				table.insert(open, { at = floor.Position, far = far, place = place })
			end
		end
	end
	return cells
end

-- Tells the owner's side that someone is in the pink fog, or out of it.
local function mark(owner: any, body: Model, on: boolean)
	for _, other in Players:GetPlayers() do
		if other == owner or TeamService:areTeammates(owner, other) then
			kit.networker:fire(other, "fx", "fogMark", Bodies.idOfBody(body) or body, on)
		end
	end
end

local function letOut(owner: any, fog: Fog)
	for body in fog.inside do
		mark(owner, body, false)
	end
	table.clear(fog.inside)
end

local function turn(owner: any, fog: Fog, pink: boolean)
	fog.pink = pink
	fog.toggled = os.clock()
	owner:SetAttribute("FogOn", pink)
	fx("fogPink", fog.id, pink)
	fx("sound", fog.body.Position, "FireWhoosh", if pink then 0.7 else 0.4, if pink then 0.8 else 0.6, 70)
	if not pink then
		letOut(owner, fog)
	end
end

-- The canister is gone, and the fog thins out.
local function clear(owner: any, fog: Fog)
	if fogs[owner] ~= fog then
		return
	end
	fogs[owner] = nil
	letOut(owner, fog)
	owner:SetAttribute("FogLeft", nil)
	owner:SetAttribute("FogOn", nil)
	fx("fogOff", fog.id)
	if fog.body.Parent then
		fog.body:Destroy()
	end
end

-- Whether someone at `feet` is in it.
local function within(fog: Fog, feet: Vector3): boolean
	local half = Config.Fog.Cell / 2 + 0.6
	local reached = if fog.started then (os.clock() - fog.started) * Config.Fog.Speed else -1
	for _, cell in fog.cells do
		local off = feet - cell.at
		if math.abs(off.X) <= half and math.abs(off.Z) <= half and off.Y > -2 and off.Y < Config.Fog.High and cell.far <= reached then
			return true
		end
	end
	return false
end

AgentAbilities.handlers.Fog = function(phase: string, cast: AgentAbilities.Cast)
	local info = Config.Fog
	local player = cast.player
	local fog = fogs[player]
	if phase == "toggle" then
		if fog and fog.started and os.clock() - fog.toggled >= info.Toggle and not GrenadeService:isLocked(player) and (fog.pink or fog.supply >= info.Least) then
			turn(player, fog, not fog.pink)
		end
		return
	end
	if phase ~= "use" or fog or not cast.ready() then
		return
	end
	local origin, direction = cast.a, cast.b
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or not (math.abs(direction.Magnitude - 1) < 0.01) or not ((origin - cast.head.Position).Magnitude < 8) then
		return
	end
	local spot = Aim.standSpot(origin, direction, info.Reach)
	if not spot then
		return
	end
	cast.spend(nil)
	count += 1
	local id = tostring(count)
	local facing = Aim.flat(direction) or Vector3.zAxis
	local body: BasePart
	body = kit.device(player, CFrame.lookAlong(spot + Vector3.yAxis * CAN.Y / 2, facing), CAN, Color3.fromRGB(80, 88, 60), info.Health, function()
		local mine = fogs[player]
		if mine and mine.body == body then
			fx("sparks", body.Position, Color3.fromRGB(255, 220, 170), 24, 8) -- shot to pieces
			fx("sound", body.Position, "GrenadeBounce", 1.2, 0.6, 90)
			clear(player, mine)
		end
	end)
	if GadgetLooks.fix(body, "FogCanister", CFrame.new(0, -CAN.Y / 2, 0)) then
		body.Transparency = 1
	end
	body:SetAttribute("MapMark", "FogCanister")
	local seen = kit.devices[body]
	if seen then
		seen.sees = false
	end
	local new: Fog = {
		id = id,
		key = cast.key,
		body = body,
		cells = {},
		pink = false,
		supply = info.Supply,
		toggled = os.clock(),
		started = nil,
		inside = {},
		nextLook = 0,
		once = AgentAbilities.borrowed(player, cast.key),
	}
	fogs[player] = new
	kit.pickUp(body, player, "Fog", cast.key, function()
		clear(player, new)
	end)
	player:SetAttribute("FogLeft", info.Supply)
	player:SetAttribute("FogOn", false)
	kit.networker:fireAll("handled", Bodies.idOf(player), "Fog", spot)
	fx("sound", spot, "GrenadeBounce", 0.8, 0.7, 60)
	local this = round
	task.delay(info.Delay, function()
		-- (put there in the buy phase, it only starts when that is over: the barriers would hold it in)
		while GrenadeService:isLocked(player) and round == this and fogs[player] == new do
			task.wait(0.1)
		end
		if round ~= this or fogs[player] ~= new then
			return
		end
		new.cells = spread(spot)
		new.started = os.clock()
		local points, far = {}, {}
		for index, cell in new.cells do
			points[index], far[index] = cell.at, cell.far
		end
		fx("fogOn", id, points, far)
	end)
end

local function updateFog(owner: any, fog: Fog, dt: number)
	local info = Config.Fog
	if not living(owner) then
		clear(owner, fog)
		return
	end
	if fog.pink then
		fog.supply = math.max(fog.supply - dt, 0)
		if fog.supply <= 0 then
			turn(owner, fog, false)
		end
		if not fog.pink and fog.once then
			clear(owner, fog)
			return
		end
	else
		if fog.once and fog.supply < info.Supply then
			clear(owner, fog) -- (a stolen one, turned off early)
			return
		end
		fog.supply = math.min(fog.supply + dt * info.Supply / info.Recharge, info.Supply)
	end
	owner:SetAttribute("FogLeft", math.ceil(fog.supply * 10) / 10)
	if os.clock() < fog.nextLook or not fog.started then
		return
	end
	fog.nextLook = os.clock() + LOOK_EVERY
	local bot = Roster.isBot(owner)
	if not fog.pink and not bot then
		return
	end
	local found: { [Model]: boolean } = {}
	for _, target in AgentAbilities.bodies() do
		if AgentAbilities.isFoe(owner, target) and not target.character:GetAttribute("Phased") and within(fog, Aim.feet(target.root, target.humanoid)) then
			found[target.character] = true
			if fog.pink and target.player then
				kit.reveal(target.player, 0.5) -- first, so whoever could not see them is sent their body to outline
			end
			if not fog.pink then
				if fog.supply >= info.Least and os.clock() - fog.toggled >= info.Toggle and not GrenadeService:isLocked(owner) then
					turn(owner, fog, true) -- a bot's: as soon as someone is in it
				end
				return
			end
			if not fog.inside[target.character] then
				fog.inside[target.character] = target.player or true
				mark(owner, target.character, true)
				if target.player then
					kit.networker:fire(target.player, "scannedMe", 1)
				end
			end
		end
	end
	for body in fog.inside do
		if not found[body] then
			fog.inside[body] = nil
			mark(owner, body, false)
		end
	end
end

function ReaperAbility.update(dt: number)
	for owner, fog in fogs do
		updateFog(owner, fog, dt)
	end
end

-- Whether they have one out (AgentAbilities.busy).
function ReaperAbility.has(who: any): boolean
	return fogs[who] ~= nil
end

-- For the minimap (AgentAbilities.mapMarks).
function ReaperAbility.mapMarks(list: { any })
	for owner, fog in fogs do
		if fog.started then
			table.insert(list, { id = "fog" .. fog.id, kind = if fog.pink then "FogPink" else "Fog", owner = owner, position = fog.body.Position, radius = Config.Fog.Radius })
		end
	end
end

function ReaperAbility.reset()
	round += 1
	for owner, fog in table.clone(fogs) do
		clear(owner, fog)
	end
end

function ReaperAbility.forget(who: any)
	if fogs[who] then
		clear(who, fogs[who])
	end
end

function ReaperAbility.init(given: any)
	kit = given
end

return ReaperAbility

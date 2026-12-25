-- Fog of war: works out, ten times a second, whose bodies each player may be sent (PuppetService draws them on
-- their screen, MotionService moves them). A side sees an enemy if the map's PVS (Modules/Pvs) says a cell one of
-- them stands in, or will in a moment, could see the cell the enemy is in, or will be in; or a drone or dropcam of
-- theirs could; or one of them has a clear line to any of the enemy's body right now, whatever the PVS says; or a Scan
-- caught them. Teammates are always seen, and with no teams everyone is their own side.
-- Once seen, someone stays seen a second, so nobody flickers at a corner; and whoever is shown when they are dead
-- stays shown until that body is gone, so it goes on lying where it fell. With FLAGS.FOG_OF_WAR off, everyone is
-- sent everyone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage.Shared.FLAGS)

local AbilityService = require(script.Parent.AbilityService)
local PuppetService = require(script.Parent.PuppetService)
local Pvs = require(script.Parent.Parent.Modules.Pvs)
local Roster = require(script.Parent.Parent.Modules.Roster)

local EVERY = 0.1 -- seconds
local AHEAD = 0.25 -- seconds: where they will be by then counts too, so nobody comes round a corner before they show
local LINGER = 1 -- seconds someone stays seen

local VisibilityService = {}

local until_: { [Player]: { [number]: number } } = {} -- for each player, whose bodies they are sent, until when

-- `eyes`: where it sees from, now and in a moment. `points`: the middle and the edges of it, now and then.
type Body = { who: any, id: number, cells: { number? }, alive: boolean, eyes: { Vector3 }, points: { Vector3 } }

local function bodies(): { Body }
	local list = {}
	for _, who in Roster.all() do
		local character = who.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or not character:IsDescendantOf(workspace) then
			continue
		end
		local velocity = root.AssemblyLinearVelocity
		local head = character:FindFirstChild("Head") :: BasePart?
		local eye = if head then head.Position else root.Position + Vector3.yAxis * 1.5
		local side = root.CFrame.RightVector * 1.3
		local eyes = { eye }
		local points = { eye, root.Position, root.Position + side, root.Position - side, root.Position - Vector3.yAxis * 2.5 }
		local ahead = velocity * AHEAD
		if ahead.Magnitude > 0.5 and Pvs.clear(root.Position, root.Position + ahead) then -- (not into a wall)
			table.insert(eyes, eye + ahead)
			for index = 1, #points do
				table.insert(points, points[index] + ahead)
			end
		end
		table.insert(list, {
			who = who,
			id = who.UserId,
			cells = { Pvs.cellAt(root.Position), Pvs.cellAt(root.Position + velocity * AHEAD) },
			alive = humanoid.Health > 0,
			eyes = eyes,
			points = points,
		})
	end
	return list
end

-- Whether any of `eyes` could see any of `cells`. A missing cell is anywhere, so seen.
local function anySees(eyes: { number? }, cells: { number? }): boolean
	for _, a in eyes do
		for _, b in cells do
			if Pvs.sees(a, b) then
				return true
			end
		end
	end
	return false
end

-- Whether any of `from` has a clear line to any of `points`: what the PVS says no to can still be in plain view.
local function inView(from: { Vector3 }, points: { Vector3 }): boolean
	for _, eye in from do
		for _, point in points do
			if Pvs.clear(eye, point) then
				return true
			end
		end
	end
	return false
end

local function fogOn(): boolean
	return FLAGS.FOG_OF_WAR ~= false and Pvs.isReady()
end

local function sideOf(who: any): any
	return if FLAGS.TEAMS_ENABLED then who.Team else who
end

local lastEyes: { [any]: { number? } } = {} -- the last look's, for the `pvs` command

local function update()
	local now = os.clock()
	local list = bodies()
	local fog = fogOn()
	local dead: { [number]: boolean } = {}
	for _, body in list do
		dead[body.id] = not body.alive
	end
	-- what each side's eyes are: its living members' cells, and its devices'
	local eyesOf: { [any]: { number? } } = {}
	local viewsOf: { [any]: { Vector3 } } = {} -- and where exactly those are
	if fog then
		for _, body in list do
			local side = sideOf(body.who)
			if body.alive and side ~= nil then
				local eyes = eyesOf[side] or {}
				for _, cell in body.cells do
					table.insert(eyes, cell)
				end
				eyesOf[side] = eyes
				local views = viewsOf[side] or {}
				table.move(body.eyes, 1, #body.eyes, #views + 1, views)
				viewsOf[side] = views
			end
		end
		if FLAGS.TEAMS_ENABLED then
			for side, eyes in eyesOf do
				for _, device in (AbilityService:observers(side)) do
					table.insert(eyes, Pvs.cellAt(device.Position + Vector3.yAxis * 3))
					table.insert(viewsOf[side], device.Position)
				end
			end
		end
	end
	lastEyes = eyesOf
	-- each side's verdict on each body, shared by its players
	local verdicts: { [any]: { [number]: boolean } } = {}
	for _, viewer in Players:GetPlayers() do
		local side = sideOf(viewer)
		if side == nil then
			continue -- on nobody's side (in the tutorial): they are sent nobody
		end
		local verdict = verdicts[side]
		if not verdict then
			verdict = {}
			local eyes = eyesOf[side]
			for _, body in list do
				local own = sideOf(body.who) == side
				verdict[body.id] = not fog
					or own
					or not eyes -- nobody of theirs is alive to see with: dead players see everyone, as spectators
					or anySees(eyes, body.cells)
					or AbilityService:isRevealed(body.who)
					or inView(viewsOf[side], body.points)
			end
			verdicts[side] = verdict
		end
		local times = until_[viewer] or {}
		until_[viewer] = times
		for _, body in list do
			if body.who ~= viewer and verdict[body.id] then
				times[body.id] = now + LINGER
			end
		end
		for id, ends in times do
			if ends > now then
				PuppetService:setShown(viewer, id, true)
			elseif not (dead[id] and PuppetService:isShown(viewer, id)) then
				PuppetService:setShown(viewer, id, false)
				times[id] = nil
			end
		end
	end
end

-- The cells `viewer`'s side saw from at the last look (nil: everyone is shown to it), for the `pvs` command.
function VisibilityService.eyes(_self, viewer: Player): { number? }?
	if not fogOn() then
		return nil
	end
	return lastEyes[sideOf(viewer)]
end

-- Whether `viewer` is sent `id`'s body now.
function VisibilityService.sees(_self, viewer: Player, id: number): boolean
	if viewer.UserId == id or not fogOn() then
		return true
	end
	return PuppetService:isShown(viewer, id)
end

function VisibilityService.init(_self)
	task.defer(Pvs.build)
	Players.PlayerRemoving:Connect(function(player)
		until_[player] = nil
	end)
	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited >= EVERY then
			waited %= EVERY
			update()
		end
	end)
end

return VisibilityService

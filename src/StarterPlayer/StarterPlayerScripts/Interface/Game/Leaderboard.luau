-- The leaderboard, while Tab is held: both teams with everyone's kills, deaths, assists, credits and ping. In a match it
-- shows from the first round to the end; in the other modes (1v1, practice) it is you against everyone else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local GameModes = require(Shared:WaitForChild("GameModes"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local LeaderboardState = require(Shared:WaitForChild("Leaderboard"):WaitForChild("LeaderboardState"))
local BombHud = require(script.Parent.BombHud)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local Components = script.Parent.Parent:WaitForChild("Components")
local Window = require(Components:WaitForChild("Leaderboard"):WaitForChild("Window"))

local PRIORITY = 3000
local REFRESH = 0.25 -- seconds between looks at everyone's numbers, while it is open

local player = Players.LocalPlayer

local Leaderboard = {}

local state: any = nil
local window: any = nil
local context: InputContext
local disconnect: (() -> ())? = nil
local clock: RBXScriptConnection? = nil
local isOpen = false
local readAt = 0 -- os.clock() of the next look

local function modeName(): string
	for _, mode in GameModes do
		if mode.Id == FLAGS.MODE then
			return mode.Name
		end
	end
	return tostring(FLAGS.MODE)
end

-- `who`: a player, or a bot's folder (Shared/Bots).
local function row(who: Instance, team: number, alive: boolean): any
	local stats = who:FindFirstChild("leaderstats")
	local ping = stats and stats:FindFirstChild("Ping")
	return {
		id = if who:IsA("Player") then who.UserId else who:GetAttribute("UserId") or 0,
		name = Bots.nameOf(who),
		team = team,
		agent = who:GetAttribute("Agent"),
		alive = alive,
		kills = who:GetAttribute("Kills") or 0,
		deaths = who:GetAttribute("Deaths") or 0,
		assists = who:GetAttribute("Assists") or 0,
		credits = who:GetAttribute("Credits"),
		ping = if ping and ping:IsA("IntValue") then ping.Value else nil,
	}
end

-- What the match's clock is counting down to, as the bar at the top shows it (TopBar).
local function endOf(match: any): number?
	local now = workspace:GetServerTimeNow()
	if match.phase == "ended" or match.roundOver then
		return nil
	elseif match.planted then
		return if BombHud.left then now + BombHud.left else match.roundEnds
	end
	return if now < match.buyEnds then match.buyEnds else match.roundEnds
end

-- Everything it shows, or nil while there is nothing to (before a match's first round).
local function read(): any
	local map = CurrentMap.get()
	local players = {}
	local shown = { mode = modeName(), map = if map then map.Name else "" } :: any
	if MatchController.networker then
		local match = MatchController.current
		if not match or (match.phase ~= "playing" and match.phase ~= "ended") then
			return nil
		end
		for squad = 1, 2 do
			for _, who in Bots.squad(squad) do
				table.insert(players, row(who, squad, who:GetAttribute("Alive") == true))
			end
		end
		-- a round that has been won is in the history already
		local won = match.phase == "ended" or (match.roundOver and match.lastWinner ~= 0)
		shown.round = math.max(match.scores[1] + match.scores[2] + (if won then 0 else 1), 1)
		shown.scores = match.scores
		shown.endsAt = endOf(match)
	else
		-- no teams: the gun they have got to in a gun game, or else their kills, against the best of the others
		local best = { 0, 0 }
		local everyone: { Instance } = Players:GetPlayers() :: any
		for _, folder in Bots.folders() do
			table.insert(everyone, folder)
		end
		for _, who in everyone do
			local team = if who == player then 1 else 2
			local body = Bodies.of(who)
			local humanoid = body and body:FindFirstChildOfClass("Humanoid")
			local entry = row(who, team, not humanoid or humanoid.Health > 0)
			table.insert(players, entry)
			best[team] = math.max(best[team], (who:GetAttribute("GunGameLevel") or entry.kills) :: number)
		end
		shown.scores = best
	end
	return { localId = player.UserId, match = shown, players = players }
end

local function render()
	if isOpen then
		window.set(state:view())
	end
end

-- Reads everything again. Without anything to show, Tab is left alone.
function Leaderboard.refresh(self)
	readAt = os.clock() + REFRESH
	local data = read()
	if data and state then
		state:set(data)
	elseif data or state then
		self:setState(if data then LeaderboardState.new(data) else nil)
	end
end

local function updateClock()
	if os.clock() >= readAt then
		Leaderboard:refresh()
	end
	if state then
		local ends = state.data.match.endsAt
		window.setTime(if ends then ends - workspace:GetServerTimeNow() else nil)
	end
end

function Leaderboard.setOpen(self, open: boolean)
	if open then
		self:refresh()
	end
	open = open and state ~= nil
	if open == isOpen then
		return
	end
	isOpen = open
	if clock then
		clock:Disconnect()
		clock = nil
	end
	if open then
		render()
		updateClock()
		clock = RunService.PreRender:Connect(updateClock)
	end
	window.setOpen(open)
end

function Leaderboard.setState(self, newState: any)
	if disconnect then
		disconnect()
		disconnect = nil
	end
	state = newState
	context.Enabled = state ~= nil
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, state == nil)
	if state then
		disconnect = state:onChanged(render)
		render()
	else
		self:setOpen(false)
	end
end

local PAD_HOLD = 0.3 -- seconds
local function bindInput()
	context = Instance.new("InputContext")
	context.Name = "LeaderboardContext"
	context.Priority = PRIORITY
	context.Sink = true
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "ShowLeaderboard"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	Keybinds.binding("Leaderboard", action)
	context.Parent = script

	-- on a controller, held: the same button tapped is the map's (MinimapController), so it isn't kept from it
	local padContext = Instance.new("InputContext")
	padContext.Name = "LeaderboardPad"
	local pad = Instance.new("InputAction")
	pad.Name = "ShowLeaderboard"
	Keybinds.binding(Keybinds.Pad.Leaderboard, pad)
	pad.Parent = padContext
	padContext.Parent = script
	local presses = 0
	pad.Pressed:Connect(function()
		presses += 1
		local this = presses
		task.delay(PAD_HOLD, function()
			if this == presses and pad:GetState() then
				Leaderboard:setOpen(true)
			end
		end)
	end)
	pad.Released:Connect(function()
		Leaderboard:setOpen(false)
	end)

	action.StateChanged:Connect(function(held)
		Leaderboard:setOpen(held)
	end)
	context:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not context.Enabled then
			Leaderboard:setOpen(false)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		Leaderboard:setOpen(false)
	end)
end

function Leaderboard.init(_self)
	window = Window.new(player:WaitForChild("PlayerGui"))
	bindInput()
end

function Leaderboard.start(self)
	if MatchController.networker then
		MatchController:onChanged(function()
			self:refresh() -- it can be opened once the first round starts
		end)
	else
		self:refresh()
	end
end

return Leaderboard

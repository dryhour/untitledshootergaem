-- Makes players' and bots' bodies in place of Roblox's LoadCharacterAsync. A body lives in the server's own Camera,
-- which Roblox never sends to any client, so no client can see where anyone is but from what the server chooses to
-- tell it (PuppetService, MotionService). Nothing in there gets physics: a player's body is moved to where their own
-- client says they are (SelfService), a bot's by BotMover. Its root is anchored and its limbs hang off it on joints.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local Roster = require(script.Parent.Roster)

local Spawner = {
	held = false, -- nobody gets a new body (DeathmatchService, as it ends)
}

-- Where bodies are kept.
function Spawner.folder(): Instance
	return workspace.CurrentCamera
end

-- A body like everyone's, not yet anywhere.
function Spawner.newBody(name: string): Model?
	local source = StarterPlayer:FindFirstChild("StarterCharacter") :: Model?
	if not source then
		warn("Spawner: no StarterPlayer.StarterCharacter to make a body from")
		return nil
	end
	local body = source:Clone()
	body.Name = name
	for _, script in StarterPlayer:WaitForChild("StarterCharacterScripts"):GetChildren() do
		script:Clone().Parent = body -- (its own client adds these to the copy it makes: SelfController)
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		body:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	root.Anchored = true
	return body
end

-- Somewhere to stand until SpawnService (or whoever) puts it where it belongs.
local function startSpot(): CFrame
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return if spawn then spawn.CFrame + Vector3.new(0, spawn.Size.Y / 2 + 3, 0) else CFrame.new(0, 10, 0)
end

-- A new body for `who` (a player or a bot), in place of the one they had: their LoadCharacterAsync.
function Spawner.spawn(who: any)
	if Spawner.held then
		return
	end
	if Roster.isBot(who) then
		who:LoadCharacterAsync() -- BotService makes it, the same way
		return
	end
	local player = who :: Player
	if not player.Parent then
		return
	end
	local body = Spawner.newBody(player.Name)
	if not body then
		return
	end
	body:PivotTo(startSpot())
	local old = player.Character
	body.Parent = Spawner.folder()
	player.Character = body -- CharacterAdded, as from LoadCharacterAsync
	if old and old ~= body then
		old:Destroy()
	end
end

-- Takes `player`'s body away (they left, or the match is over).
function Spawner.remove(player: Player)
	local body = player.Character
	player.Character = nil
	if body then
		body:Destroy()
	end
end

-- Roblox makes no bodies of its own from now on: everything goes through Spawner.spawn.
function Spawner.start()
	Players.CharacterAutoLoads = false
	Players.PlayerRemoving:Connect(function(player)
		local body = player.Character
		if body then
			task.defer(body.Destroy, body)
		end
	end)
end

return Spawner

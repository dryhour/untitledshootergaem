-- What happens to someone with enough hidden flags (Modules/CheatFlags): they are banned from the whole game for a
-- while, and the match ends for everyone else, who are kicked and told why.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local CheatFlags = require(script.Parent.Parent.Modules.CheatFlags)

local BAN = 60 * 60 -- seconds
local ADMIN_BAN = 60 -- admins try the checks out on themselves
local TRIES = 3

local TO_THEM = "You were removed for cheating. You can play again when this ban runs out."
local TO_OTHERS = "This match was ended because a cheater was caught in it. They have been banned. You did nothing wrong and can join a new match."

local PunishService = {}

local closing = false
local bannedUntil: { [number]: number } = {} -- [user id] = os.clock(): kept out of this server even if the ban itself failed

local function ban(player: Player, seconds: number, why: string)
	bannedUntil[player.UserId] = os.clock() + seconds
	local admin = seconds == ADMIN_BAN
	for try = 1, TRIES do
		local ok, problem = pcall(Players.BanAsync, Players, {
			UserIds = { player.UserId },
			ApplyToUniverse = true,
			Duration = seconds,
			DisplayReason = TO_THEM,
			PrivateReason = string.sub(`Cheat checks: {why}`, 1, 1000),
			ExcludeAltAccounts = admin,
		})
		if ok then
			break
		end
		warn(`[cheat] couldn't ban {player.Name}: {problem}`)
		if try < TRIES then
			task.wait(try)
		end
	end
	if player.Parent then
		player:Kick(TO_THEM)
	end
end

-- Ends the match for everyone but the cheater, who `ban` kicks.
local function close()
	closing = true
	for _, player in Players:GetPlayers() do
		if not bannedUntil[player.UserId] then
			player:Kick(TO_OTHERS)
		end
	end
end

local function caught(player: Player, why: string)
	local seconds = if player:GetAttribute("Admin") == true and player:GetAttribute("GrantedAdmin") ~= true
		then ADMIN_BAN
		else BAN -- (access given in one server by giveadmin doesn't count)
	if not FLAGS.PUNISH_CHEATERS or RunService:IsStudio() then
		warn(`[cheat] would have banned {player.Name} for {seconds} seconds and kicked the {#Players:GetPlayers() - 1} others: {why}`)
		return
	end
	warn(`[cheat] banning {player.Name} for {seconds} seconds: {why}`)
	task.spawn(ban, player, seconds, why)
	close()
end

-- Whether the match was ended because of a cheater, so leaving it is nobody's doing.
function PunishService.isClosing(_self): boolean
	return closing
end

-- For the `unban` command. Returns how it went.
function PunishService.unban(_self, userId: number): string
	bannedUntil[userId] = nil
	local ok, problem = pcall(Players.UnbanAsync, Players, { UserIds = { userId }, ApplyToUniverse = true })
	return if ok then `{userId} can play again.` else `That didn't work: {problem}`
end

function PunishService.init(_self)
	CheatFlags.onCaught = caught
	Players.PlayerAdded:Connect(function(player)
		if (bannedUntil[player.UserId] or 0) > os.clock() then
			player:Kick(TO_THEM)
		elseif closing then
			player:Kick(TO_OTHERS)
		end
	end)
end

return PunishService

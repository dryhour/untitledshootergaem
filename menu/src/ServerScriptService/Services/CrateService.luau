-- Crates: buying them (Seige Points or Robux), keeping them and opening them (CrateConfig has the crates). Everything
-- is decided here; the menu only says which crate, and plays the opening once the reward is already the player's.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.CrateConfig)
local Skins = require(ReplicatedStorage.Shared.Skins)
local AnnounceService = require(script.Parent.AnnounceService)
local DataService = require(script.Parent.DataService)
local Policies = require(script.Parent.Policies)

local MAX_RECEIPTS = 100 -- how many past Robux purchases are remembered, so that none is given twice

local CrateService = {}

local random = Random.new()

-- How each type of reward is given, and how many of it the player then has.
local GRANT: { [string]: (Player, Config.Reward, number) -> number } = {
	skin = function(player, reward, condition)
		return DataService:give(player, Skins.inCondition(reward.Id, condition))
	end,
}

for _, crate in Config.List do
	for _, reward in crate.Rewards do
		assert(GRANT[reward.Type], `No way to give a {reward.Type}`)
	end
end

local function crateOf(id: unknown): Config.Crate?
	return if type(id) == "string" then Config.ById[id] else nil
end

-- Which of the crate's rewards comes out, for a number from 0 up to 100.
local function pick(crate: Config.Crate, roll: number): number
	for index, reward in crate.Rewards do
		roll -= reward.Chance
		if roll < 0 then
			return index
		end
	end
	return 1 -- only if rounding left a sliver over: the first is never the rarest
end

local function give(self, player: Player, crate: Config.Crate)
	local crates = DataService:crates(player) :: { [string]: number }
	crates[crate.Id] = (crates[crate.Id] or 0) + 1
	self.networker:fire(player, "owned", crates)
end

-- What the menu needs to start: the crates they own, and whether they may buy any.
function CrateService.ready(_self, player: Player): ({ [string]: number }?, boolean)
	Policies.load(player)
	return DataService:crates(player), Policies.randomItems(player)
end

-- Buys one with Seige Points. Returns whether it worked, and if not, why.
function CrateService.buy(self, player: Player, id: unknown): (boolean, string?)
	local crate = crateOf(id)
	Policies.load(player)
	-- nothing from here on yields, so two requests at once can't spend the same points
	if not crate or not DataService:crates(player) then
		return false, "TRY AGAIN IN A MOMENT"
	elseif not Policies.randomItems(player) then
		return false, "CASES AREN'T AVAILABLE IN YOUR REGION"
	end
	local short = crate.Points - DataService:get(player, "SeigePoints")
	if short > 0 then
		return false, `NOT ENOUGH SEIGE POINTS: {short} MORE NEEDED`
	end
	DataService:add(player, "SeigePoints", -crate.Points)
	give(self, player, crate)
	return true
end

-- Asks Roblox to sell them one for Robux. What was bought arrives in `receipt`.
function CrateService.buyRobux(_self, player: Player, id: unknown): (boolean, string?)
	local crate = crateOf(id)
	Policies.load(player)
	if not crate or crate.ProductId == 0 then
		return false, "NOT SOLD FOR ROBUX"
	elseif not Policies.randomItems(player) then
		return false, "CASES AREN'T AVAILABLE IN YOUR REGION"
	end
	MarketplaceService:PromptProductPurchase(player, crate.ProductId)
	return true
end

-- Tells everyone about a rare one, once the player has seen it themselves.
local function announce(player: Player, crate: Config.Crate, reward: Config.Reward, condition: number)
	local shown = Config.describe(reward)
	if Config.Announced[Skins.All[reward.Id].Rarity] then
		local text = `{player.DisplayName} unboxed a {Skins.Conditions[condition].Name} {shown.Weapon} | {shown.Name} from {crate.Name} ({Config.percent(Config.chanceIn(reward, condition))} chance)`
		task.delay(Config.AnnounceAfter, AnnounceService.tell, AnnounceService, text)
	end
end

-- Opens one they own. Returns which of its Rewards came out, in which of Skins.Conditions, how many of that they have
-- now, and how many more of the crate are left; or nothing.
function CrateService.open(self, player: Player, id: unknown): (number?, number?, number?, number?)
	local crate = crateOf(id)
	local crates = DataService:crates(player)
	local count = crate and crates and crates[crate.Id] or 0
	if not crate or not crates or count < 1 then
		return nil
	end
	crates[crate.Id] = if count > 1 then count - 1 else nil
	local index = pick(crate, random:NextNumber() * 100)
	local reward = crate.Rewards[index]
	local condition = Skins.rollCondition(random:NextNumber() * 100)
	local have = GRANT[reward.Type](player, reward, condition)
	self.networker:fire(player, "owned", crates)
	announce(player, crate, reward, condition)
	return index, condition, have, count - 1
end

-- Roblox calls this for every Robux purchase, and again later (even in another server) until it is told that the
-- purchase was granted. So the crate and the purchase's id are saved together, and only a save counts as granted.
local function receipt(self, info: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local crate = Config.ByProduct[info.ProductId]
	local receipts = player and DataService:receipts(player)
	if not player or not crate or not receipts then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not table.find(receipts, info.PurchaseId) then
		table.insert(receipts, info.PurchaseId)
		if #receipts > MAX_RECEIPTS then
			table.remove(receipts, 1)
		end
		give(self, player, crate)
		self.networker:fire(player, "bought", crate.Id)
	end
	return if DataService:saveNow(player)
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

function CrateService.init(self)
	self.networker = Networker.server.new("CrateService", self, { self.ready, self.buy, self.buyRobux, self.open })
	-- the experience can only have one of these: other products have to be handled in `receipt` too
	MarketplaceService.ProcessReceipt = function(info)
		return receipt(self, info)
	end
end

return CrateService

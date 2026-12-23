-- Seige Points bought with Robux (MenuConfig.Bundles). The menu opens Roblox's prompt; the points are given here when
-- the receipt arrives, and Roblox is only told so once that is saved.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.MenuConfig)
local DataService = require(script.Parent.DataService)

local MAX_RECEIPTS = 100 -- the same list, and length, as CrateService's

local PointsService = {}

function PointsService.init(_self)
	local points: { [number]: number } = {} -- by product
	local products = {}
	for _, bundle in Config.Bundles do
		if bundle.ProductId ~= 0 then
			points[bundle.ProductId] = bundle.Points
			table.insert(products, bundle.ProductId)
		end
	end
	if #products == 0 then
		return
	end
	-- only for these products: CrateService's ProcessReceipt still gets the others
	MarketplaceService:BindReceiptHandler(Enum.ReceiptType.DeveloperProduct, function(info)
		local player = Players:GetPlayerByUserId(info.PlayerId)
		local receipts = player and DataService:receipts(player)
		if not player or not receipts then
			return Enum.ReceiptDecision.NotProcessedYet
		end
		if not table.find(receipts, info.PurchaseId) then
			table.insert(receipts, info.PurchaseId)
			if #receipts > MAX_RECEIPTS then
				table.remove(receipts, 1)
			end
			DataService:add(player, "SeigePoints", points[info.ProductId])
		end
		return if DataService:saveNow(player)
			then Enum.ReceiptDecision.Processed
			else Enum.ReceiptDecision.NotProcessedYet
	end, products)
end

return PointsService

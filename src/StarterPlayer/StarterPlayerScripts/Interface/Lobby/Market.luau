-- The market page: a copy of the MarketItem template for each listing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local player = Players.LocalPlayer

local Market = {}

local list: ScrollingFrame, template: Frame
local shown: { Instance } = {}

function Market.listings(self, listings: { any })
	for _, item in shown do
		item:Destroy()
	end
	table.clear(shown)
	for _, listing in listings do
		local item = template:Clone() :: any
		item.Name = "Listing"
		item.SkinName.Text = listing.skin
		item.Uploader.Text = listing.seller
		item.Price.Value = listing.price
		item.PurchaseButton.Text = if listing.sellerId == player.UserId then "Cancel" else `{listing.price} SP`
		item.PurchaseButton.Activated:Connect(function()
			self.networker:fire("buy", listing.id)
		end)
		item.Visible = true
		item.Parent = list
		table.insert(shown, item)
	end
end

function Market.notice(_self, text: string)
	game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Market", Text = text })
end

function Market.start(self)
	if not player:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	local main = player:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main")
	list = main:WaitForChild("Body"):WaitForChild("MarketPlace"):WaitForChild("Frame"):WaitForChild("ScrollingFrame") :: any
	template = list:WaitForChild("MarketItem") :: any
	self.networker = Networker.client.new("MarketService", self)
	local postButton = list:WaitForChild("TextButton") :: TextButton
	postButton.Activated:Connect(function()
		self.networker:fire("post")
	end)
	self.networker:fire("ready")
end

return Market

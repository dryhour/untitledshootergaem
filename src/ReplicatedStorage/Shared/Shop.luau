-- What the shop sells besides guns (those are in Agents): attachments for each gun, by kind. The same rules
-- on the server (MatchService, which sells) and the client (ShopController, which shows).
local Attachments = require(script.Parent:WaitForChild("Attachments"))
local GunConfig = require(script.Parent:WaitForChild("GunConfig"))
local GunModels = require(script.Parent:WaitForChild("GunModels"))

local Shop = {}

-- In the order the shop shows them. Slot is the gun's slot it goes in (see Attachments).
Shop.Attachments = {
	{ Key = "Holo", Name = "Red Dot", Slot = "Sight", Price = 150 },
	{ Key = "Scope", Name = "Scope", Slot = "Sight", Price = 350 },
	{ Key = "Suppressor", Name = "Suppressor", Slot = "Muzzle", Price = 250 },
}

-- Shields: extra points on top of health that soak up Absorb of each hit until they run out.
Shop.Absorb = 0.66
Shop.Armor = {
	{ Key = "light", Name = "25 HP Shield", Amount = 25, Price = 200 },
	{ Key = "heavy", Name = "50 HP Shield", Amount = 50, Price = 500 },
}

function Shop.armor(key: string): any
	for _, entry in Shop.Armor do
		if entry.Key == key then
			return entry
		end
	end
	return nil
end

local function category(gun: string): string?
	local guns = GunModels.folder()
	local model = guns and guns:FindFirstChild(gun, true)
	return model and model.Parent and model.Parent.Name
end

-- The attachment (in Shared/Attachments) that `key` puts on this gun, or nil if the shop doesn't sell it for
-- this gun: no scope on a pistol, a shotgun or a gun that has one already.
function Shop.attachmentFor(gun: string, key: string): string?
	local cfg = GunConfig[gun]
	if not cfg then
		return nil
	end
	local kind = category(gun)
	if key == "Holo" then
		local own = GunModels.Guns[gun]
		local meant = own and own.Sight
		if meant and Attachments.All[meant] and Attachments.All[meant].Optic then
			return meant -- the one it is meant to have
		end
		return if kind == "Pistols" then "RMR" else "Aimpoint T2"
	elseif key == "Scope" then
		return if cfg.Scope or cfg.Pellets or kind == "Pistols" then nil else "RC Scope"
	elseif key == "Suppressor" then
		return if kind == "Pistols" or kind == "SMGs" then "Hi-Power Suppressor" else "ACR Suppressor"
	end
	return nil
end

-- The model in Assets.Models.Guns to show for a gun, or for an attachment (by its name in Attachments): its model in
-- Assets.Models.Attachments, or its optic in Assets.Models.Optics.
function Shop.modelOf(name: string): Instance?
	local guns = GunModels.folder()
	if not guns then
		return nil
	end
	local attachment = Attachments.All[name]
	if attachment then
		local models = guns.Parent :: Instance
		if attachment.Optic then
			local optics = models:FindFirstChild("Optics")
			return optics and optics:FindFirstChild(attachment.Optic)
		end
		local folder = models:FindFirstChild("Attachments") or guns:FindFirstChild("Attachments")
		return if attachment.Model and folder then folder:FindFirstChild(attachment.Model) else nil
	end
	return guns:FindFirstChild(name, true)
end

function Shop.attachment(key: string): any
	for _, entry in Shop.Attachments do
		if entry.Key == key then
			return entry
		end
	end
	return nil
end

return Shop

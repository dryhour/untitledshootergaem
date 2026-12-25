-- The sky, light and air of the map being played. ReplicatedStorage.Assets.Skyboxes holds a Sky for each look, with an
-- Atmosphere and a Configuration under it (Brightness, AmbientColor, Exposure). A map uses the look named after it, or
-- the one in its "Skybox" attribute, or Default. Whatever sky and air Lighting starts with is replaced by it. Only this player sees it, so it is set here, not on the server.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))

local SkyboxController = {}

local function pick(map: Instance): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local skies = assets and assets:FindFirstChild("Skyboxes")
	if not skies then
		warn("No Skyboxes in ReplicatedStorage.Assets: the map keeps the sky it has")
		return nil
	end
	local named = map:GetAttribute("Skybox")
	local chosen = (type(named) == "string" and skies:FindFirstChild(named))
		or skies:FindFirstChild(map.Name)
		or skies:FindFirstChild("Default")
	if not chosen then
		warn(`No sky called {map.Name} or Default in Assets.Skyboxes`)
	end
	return chosen
end

local function apply(map: Instance)
	local look = pick(map)
	if not look then
		return
	end
	-- the sky and air already in Lighting are replaced by this map's
	for _, item in Lighting:GetChildren() do
		if item:IsA("Sky") or item:IsA("Atmosphere") then
			item:Destroy()
		end
	end
	local sky = look:Clone()
	local config = sky:FindFirstChild("Configuration")
	local atmosphere = sky:FindFirstChildOfClass("Atmosphere")
	if config then
		local brightness = config:GetAttribute("Brightness")
		local ambient = config:GetAttribute("AmbientColor")
		local exposure = config:GetAttribute("Exposure")
		if type(brightness) == "number" then
			Lighting.Brightness = brightness
		end
		if typeof(ambient) == "Color3" then
			Lighting.Ambient = ambient
			Lighting.OutdoorAmbient = ambient
		end
		if type(exposure) == "number" then
			Lighting.ExposureCompensation = exposure
		end
		config:Destroy()
	end
	if atmosphere then
		atmosphere.Parent = Lighting -- an Atmosphere only counts directly in Lighting
	end
	sky.Parent = Lighting
end

function SkyboxController.start(_self)
	apply(CurrentMap.wait())
end

return SkyboxController

-- The lighting extras of Settings for strong devices (Shared/ComfortSettings, all off until turned on), beside GI
-- (Experimental): stronger lamps near us with shadows, richer colours and a blur far away. (The fourth, the light of a muzzle
-- flash on what is around it, is in EffectsController.)
-- Only on our own screen. Each puts back what it changed when it is turned off, and none of them touches what the sky
-- (SkyboxController), the storm (StormController) or the vision of an ability (AbilityController) sets in Lighting.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))

local LOOK_EVERY = 0.5 -- seconds
local LAMPS = 8 -- how many lamps cast shadows at once: the nearest ones, since each is a whole set of shadows to draw
local LAMPS_NEAR = 120 -- studs
local LAMP_BRIGHTER, LAMP_WIDER = 3, 1.3 -- times what the map gives them: they are dim, since they shine through walls without this
local LAMP_KEEP = 0.8 -- one that casts them already counts as this much nearer, so they don't swap back and forth

local LightingExtrasController = {}

-- The lamps near us --------------------------------------------------------------------------------------------------

local lamps: { [Light]: true } = {} -- the map's, while it is on
local lit: { [Light]: { brightness: number, range: number } } = {} -- those we changed, and how they were
local lampMap: Instance? = nil
local lampLinks: { RBXScriptConnection } = {}

local function lampAdded(item: Instance)
	if item:IsA("Light") and not item.Shadows then
		lamps[item] = true
	end
end

local function light(lamp: any)
	lit[lamp] = { brightness = lamp.Brightness, range = lamp.Range }
	lamp.Brightness *= LAMP_BRIGHTER
	lamp.Range *= LAMP_WIDER
	lamp.Shadows = true
end

local function unlight(lamp: any)
	local was = lit[lamp]
	if was then
		lit[lamp] = nil
		lamp.Brightness, lamp.Range, lamp.Shadows = was.brightness, was.range, false
	end
end

local function lampLight(on: boolean)
	local map = if on then CurrentMap.get() else nil
	if map ~= lampMap then
		for _, link in lampLinks do
			link:Disconnect()
		end
		table.clear(lampLinks)
		for lamp in lit do
			unlight(lamp)
		end
		table.clear(lamps)
		lampMap = map
		if map then
			table.insert(lampLinks, map.DescendantAdded:Connect(lampAdded))
			table.insert(lampLinks, map.DescendantRemoving:Connect(function(item)
				local lamp = item :: any
				unlight(lamp)
				lamps[lamp] = nil
			end))
			for _, item in map:GetDescendants() do
				lampAdded(item)
			end
		end
	end
	if not map then
		return
	end
	local from = workspace.CurrentCamera.CFrame.Position
	local near = {}
	for lamp in lamps do
		local holder = lamp.Parent
		local at = if not holder
			then nil
			elseif holder:IsA("Attachment") then holder.WorldPosition
			elseif holder:IsA("BasePart") then holder.Position
			else nil
		if at and lamp.Enabled then
			local away = (at - from).Magnitude
			if away < LAMPS_NEAR then
				table.insert(near, { lamp = lamp, away = if lit[lamp] then away * LAMP_KEEP else away })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.away < b.away
	end)
	local wanted = {}
	for i = 1, math.min(LAMPS, #near) do
		wanted[near[i].lamp] = true
	end
	for lamp in lit do
		if not wanted[lamp] then
			unlight(lamp)
		end
	end
	for lamp in wanted do
		if not lit[lamp] then
			light(lamp)
		end
	end
end

-- Effects over the whole picture: our own, beside those the place has ------------------------------------------------

local function effect(class: string, values: { [string]: any }): (boolean) -> ()
	local item: any = nil
	return function(on)
		if on and not item then
			item = Instance.new(class)
			item.Name = "LightingExtra"
			for name, value in values do
				item[name] = value
			end
			item.Parent = Lighting
		end
		if item then
			item.Enabled = on
		end
	end
end

local EXTRAS: { [string]: (boolean) -> () } = {
	lamplight = lampLight,
	richcolors = effect("ColorCorrectionEffect", { Contrast = 0.12, Saturation = 0.14, Brightness = 0.01 }),
	-- sharp up to 220 studs, so whoever one can fight is never blurred
	farblur = effect("DepthOfFieldEffect", { FocusDistance = 20, InFocusRadius = 200, FarIntensity = 0.18, NearIntensity = 0 }),
}

function LightingExtrasController.start(_self)
	local settings = ComfortSettings :: { [string]: boolean }
	while true do
		for key, apply in EXTRAS do
			local ok, err = pcall(apply, settings[key] == true)
			if not ok then
				warn(`Lighting extra {key}: {err}`)
			end
		end
		task.wait(LOOK_EVERY)
	end
end

return LightingExtrasController

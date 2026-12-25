--!native

local AMBX = {}

--
--This copy of AMBX is built for use with vagabond, it doesnt (Directly) support radian.
--
--It is also valid to note while the ligthing data provided by AMBX is relatively high quality
--It does not support shadows for pointlights, and it assumes all custom lights (including spot/surface lights)
--Are pointlights. Basically its a super simplistic model which makes it faster than the old AMBI system.
--


--local Vagabond = require(script.Parent.Raytrace)
local Lighting = game:GetService("Lighting")
function NormalizeC3(Color)
	--Normalizes the brightness of a color3 value so only hue and saturation are factored into the output
	local Lum = math.clamp(0.5/((0.299 * Color.r) + (0.587 * Color.g) + (0.114 * Color.b)), 1, 2) --Funky math that works somehow.
	return Color3.new(math.clamp(Color.R*Lum, 0, 1), math.clamp(Color.G*Lum, 0, 1), math.clamp(Color.B*Lum, 0, 1))
end

function CalculateLightIntensity(lightIntensity, distance)
	-- Apply the inverse square law
	return lightIntensity / (distance^2)
end

-- What the sky, the sun and the moon reach, by cells of CELL studs, kept for CELL_LIFE seconds or until the sun moves.
-- Only whether they reach it is kept, so brightness and colours still follow Lighting at once.
local CELL = 2
local CELL_LIFE = 15
local MOST_CELLS = 30000
local params = RaycastParams.new()
local sunDirection, moonDirection = Lighting:GetSunDirection(), Lighting:GetMoonDirection()

local function reachCache(cast: (Vector3) -> boolean)
	local known: { [Vector3]: number } = {} -- until when: positive for reached, negative for not
	local count = 0
	return {
		clear = function()
			table.clear(known)
			count = 0
		end,
		get = function(position: Vector3): boolean
			local cell = (position / CELL):Floor()
			local now = os.clock()
			local value = known[cell]
			if value and math.abs(value) > now then
				return value > 0
			end
			if not value then
				if count >= MOST_CELLS then
					table.clear(known)
					count = 0
				end
				count += 1
			end
			local reached = cast(position)
			known[cell] = if reached then now + CELL_LIFE else -(now + CELL_LIFE)
			return reached
		end,
	}
end

local sky = reachCache(function(position)
	return workspace:Raycast(position, Vector3.yAxis * 40, params) == nil
end)
local sun = reachCache(function(position)
	return workspace:Raycast(position, sunDirection * 400, params) == nil
end)
local moon = reachCache(function(position)
	return workspace:Raycast(position, moonDirection * 400, params) == nil
end)

-- Lighting's numbers, read again only when it changes
local ambient, outdoor, skyBrightness, brightness, isDay
local function readLighting()
	ambient = Lighting.Ambient
	outdoor = NormalizeC3(Lighting.OutdoorAmbient)
	skyBrightness = (ambient.R + ambient.G + ambient.B) / 3 * 0.25
	brightness = Lighting.Brightness
	isDay = Lighting.ClockTime >= 6.5 and Lighting.ClockTime <= 18
	local newSun, newMoon = Lighting:GetSunDirection(), Lighting:GetMoonDirection()
	if newSun:Dot(sunDirection) < 0.9999 then
		sunDirection = newSun
		sun.clear()
	end
	if newMoon:Dot(moonDirection) < 0.9999 then
		moonDirection = newMoon
		moon.clear()
	end
end
readLighting()
Lighting.Changed:Connect(readLighting)

function CalculateSkylight(Position)
	return if sky.get(Position) then skyBrightness else 0
end

function CalculateSunlight(Position)
	return if isDay and sun.get(Position) then brightness else 0
end

function CalculateMoonlight(Position)
	return if moon.get(Position) then brightness * 0.1 else 0
end

function AMBX.CreateLightmap()
	local obj = {}
	
	obj.RawEmitters = {}
	obj.Exclude = {}
	
	local function blacklisted(dec)
		
		for i,exdec in pairs(obj.Exclude) do
			if dec:IsDescendantOf(exdec) == true then
				return true
			end
		end
		
		return false
	end
	
	-- Every light, by itself: one entry each, kept up to date, and gone when the light is. The probes' own (Exclude, set
	-- before they are put in the workspace) are never listed, so no lookup has to pass over them.
	local connections = {}

	local function ProcessDescendantToEmitters(dec)
		if dec.ClassName ~= "PointLight" and dec.ClassName ~= "SpotLight" and dec.ClassName ~= "SurfaceLight" then
			return
		end
		local parent = dec.Parent
		if connections[dec] or not parent or (parent.ClassName ~= "Part" and parent.ClassName ~= "Attachment") or blacklisted(dec) then
			return
		end
		local Entry = { Object = dec }
		local function read()
			local holder = dec.Parent
			if holder and (holder:IsA("BasePart") or holder:IsA("Attachment")) then
				Entry.Power = dec.Range * dec.Brightness
				Entry.Position = if holder:IsA("Attachment") then holder.WorldPosition else holder.Position
				Entry.Color = dec.Color
			end
		end
		read()
		obj.RawEmitters[dec] = Entry
		connections[dec] = dec.Changed:Connect(read)
	end

	--PreProcess all objects into light map then add any new objects
	for i,v in pairs(workspace:GetDescendants()) do ProcessDescendantToEmitters(v) end
	workspace.DescendantAdded:Connect(ProcessDescendantToEmitters)
	workspace.DescendantRemoving:Connect(function(dec)
		local connection = connections[dec]
		if connection then
			connection:Disconnect()
			connections[dec] = nil
			obj.RawEmitters[dec] = nil
		end
	end)
	
	function obj.GetSkylight(Position)
		local brightness = 0
		local color = Color3.new(0,0,0)

		local SkyLightContribution = CalculateSkylight(Position)
		local Normalized = outdoor
		color = Color3.new(0,0,0):Lerp(Color3.new(
			math.clamp(Normalized.R+color.R, 0,1),
			math.clamp(Normalized.G+color.G, 0,1),
			math.clamp(Normalized.B+color.B, 0,1)
		), SkyLightContribution)

		return color, brightness
	end

	function obj.GetSunlight(Position)
		local brightness = 0
		local color = Color3.new(0,0,0)
		
		local SunlightContribution = CalculateSunlight(Position)
		brightness += SunlightContribution
		color = color:Lerp(Color3.new(1,1,1), SunlightContribution)

		return color, brightness
	end

	function obj.GetMoonlight(Position)
		local brightness = 0
		local color = Color3.new(0,0,0)

		local MoonlightContribution = CalculateMoonlight(Position)
		brightness += MoonlightContribution
		color = color:Lerp(Color3.new(1,1,1), MoonlightContribution)

		return color, brightness
	end
	
	function obj.GetPointLight(Position)
		local brightness = 0
		local color = Color3.new(0,0,0)

		for i,v in pairs(obj.RawEmitters) do 
			if v.Power > 0 then
				local Emitterbrightness = CalculateLightIntensity(v.Power, (v.Position - Position).Magnitude) 
				local EmitterColor = Color3.new(0,0,0):Lerp(v.Color, math.clamp(Emitterbrightness,0,1))
				brightness += Emitterbrightness
				color =	color:Lerp(EmitterColor, Emitterbrightness)
			end
		end

		return color, brightness
	end
	
	function obj.GetFull(Position)
		local brightness = 0
		local color = ambient

		--Skylight
		local SkyLightCol, SkylightBright = obj.GetSkylight(Position)

		--Sunlight
		local SunlightCol, SunlightBright = obj.GetSunlight(Position)

		--Moonlight
		local MoonlightCol, MoonlightBright = obj.GetMoonlight(Position)

		--Pointlight
		local PointLightCol, PointLightBright = obj.GetPointLight(Position)
		
		--Merge in order
		color = color:Lerp(SunlightCol, SunlightBright)
		color = color:Lerp(MoonlightCol, MoonlightBright)
		color = color:Lerp(SkyLightCol, SkylightBright)
		color = color:Lerp(PointLightCol, PointLightBright)
		brightness = (SunlightBright + MoonlightBright + SkylightBright + PointLightBright)/4

		return color, brightness
	end
	
	return obj
end

return AMBX

--!native
local Voxel = require(script.Parent.Parent.lib.tracers.Voxel)
local Legacy = require(script.Parent.Parent.lib.tracers.Legacy)

-- each set of probes: its parts, and those shown at the last step (ShowProbes shows one only for the step it changes in)
local sets = setmetatable({}, { __mode = "k" })

return function(Probes, Config, TPGIObject, Lightmap)
	
	local set = sets[Probes]
	if not set then
		set = { parts = Probes:GetChildren(), shown = {} }
		sets[Probes] = set
		for _, part in set.parts do
			part.Transparency = 1
		end
	end
	local ProbeInstances = set.parts
	for _, part in set.shown do
		part.Transparency = 1
	end
	table.clear(set.shown)
	local every = Config.Update.DifferedFrames
	local first = TPGIObject.FrameData.Frames % every
	if first == 0 then
		first = every
	end
	
	local function Lerp(a,b,t)
		--Lerp a and b by t
		return a * (1 - t) + b * t
	end
	
	local function RandomDirection()
		return Vector3.new(math.random(-180,180),math.random(-180,180),math.random(-180,180))
	end
	
	local function NormalizeColor(Color)
		--Normalizes the brightness of a color3 value so only hue and saturation are factored into the output
		local Lum = math.clamp(0.5/((0.299 * Color.r) + (0.587 * Color.g) + (0.114 * Color.b)), 1, 2) --Funky math that works somehow.
		return Color3.new(math.clamp(Color.R*Lum, 0, 1), math.clamp(Color.G*Lum, 0, 1), math.clamp(Color.B*Lum, 0, 1))
	end
	
	local function ColorDifference(color1, color2)
		--Gets the difference between two colors
		local rDiff = color1.r - color2.r
		local gDiff = color1.g - color2.g
		local bDiff = color1.b - color2.b

		local difference = math.sqrt(rDiff^2 + gDiff^2 + bDiff^2)
		return difference
	end
	
	local function Gain(X, Gain, Midpoint)
		-- Apply sigmoid function
		return 1 / (1 + math.exp(-Gain * (X - Midpoint)))
	end
	
	for i = first, #ProbeInstances, every do
		
		do
			local ColorChannel = Color3.new(1, 0, 0.0156863) -- RGB
			local DataChannel = Color3.new(0,0,0) -- Brightness, Cost, Depth
			local Probe = ProbeInstances[i]
			
			for i2 = 1, Config.Update.Samples do
				
				local Color = Color3.new(0,0,0)
				local Brightness = 0
				local Trace

				if Config.Raytrace.UseLegacyTracer == false then
					Trace = Voxel.Trace.Bounced(RandomDirection(), Probe.Position, Config.Raytrace.VoxelMaxTraverse, Config.Raytrace.VoxelResolution, Config.Raytrace.Bounces)
				else
					Trace = Legacy.BaseCast(Config.Raytrace.Bounces, Probe.Position, RandomDirection())
				end

				for i3,Segment in pairs(Trace) do
					
					Color = Color:Lerp(NormalizeColor(Segment.Col), Segment.Num)

					if Config.Raytrace.SampleLighting == true then
						local LightmapColor, LightmapBrightness = Lightmap.GetFull(Segment.Pos)
						Brightness = (Brightness+LightmapBrightness)/#Trace
						Color = LightmapColor:Lerp(Color, math.clamp(Brightness,0,1))
					else
						Brightness = Config.Probes.DefaultBrightness
					end
				end
				
				if #Trace == 0 then
					Color = Color3.new(1,1,1)
					Brightness = 0
				end
				
				ColorChannel = ColorChannel:Lerp(Color, 1/Config.Update.Samples)
				DataChannel = Color3.new(Brightness,DataChannel.G,DataChannel.B)
			end
			
			--Janky af denoiser carried from RE4+
			local OutputColor = Probe.Color
			local OutputBrightness = Probe.PointLight.Brightness
			
			local ColorDiff = Gain(ColorDifference(ColorChannel, OutputColor), Config.Denoiser.Gain/DataChannel.R, Config.Denoiser.Threshold)
			local ColorBias =  math.clamp(ColorDiff, Config.Denoiser.MinBias/100, Config.Denoiser.MaxBias/100)
			
			local BrightnessDiff = Gain(DataChannel.R - OutputBrightness, Config.Denoiser.Gain/DataChannel.R, Config.Denoiser.Threshold)
			local BrightnessBais = math.clamp(BrightnessDiff, Config.Denoiser.MinBias/100, Config.Denoiser.MaxBias/100)
			
			OutputColor = OutputColor:Lerp(ColorChannel, ColorBias)
			OutputBrightness = Lerp(OutputBrightness, DataChannel.R*(Config.Raytrace.LightingIntensity/100), 0.2) -- a fifth of the way each time: by BrightnessDiff it never left 0
			
			Probe.PointLight.Color = NormalizeColor(OutputColor)
			Probe.PointLight.Brightness = OutputBrightness
			Probe.PointLight.Enabled = true
			
			if Config.Debug.ShowProbes == true then
				Probe.Color = Probe.PointLight.Color
				Probe.Transparency = 1-(OutputBrightness/3)
				table.insert(set.shown, Probe)
			end
			
		end
	
	end
	
end

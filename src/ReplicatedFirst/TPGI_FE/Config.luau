return {
	
	Autostart = true,
	
	["Probes"] = {
		
		--
		Resolution = Vector3.new(12,6,12),
		--
		-- A v3 representing the amount of probes
		-- in each direction
		--
		
		--
		Scale = 15,
		--
		-- The distance between probes
		-- Max : 30
		--
		
		--
		DefaultBrightness = 0.5,
		--
		-- If lighting isnt sampled this is the
		-- default brightness
		--
		
	},
	
	["Raytrace"] = {
		
		--
		Bounces = 2,
		--
		-- Bounces done per raytrace
		--
		
		--
		UseLegacyTracer = false,
		--
		-- Determines whether the voxel tracer
		-- or legacy raycast-based tracer is used
		--
		-- Note neither tracer supports terrain
		-- In this version of TPGI
		--
		
		--
		VoxelResolution = 0.5,
		--
		-- The resolution of voxel checks in studs
		--
		
		--
		VoxelMaxTraverse = 96,
		--
		-- The max amount of voxels that can be traversed
		--
		-- Total distance traversed is Resolution times MaxTraverse
		--
		
		--
		SampleLighting = true,
		--
		-- Samples lighting at each bounce
		--
		
		--
		LightingIntensity = 10,
		--
		-- Tweak overall brightness in percentage
		--
		
	},
	
	["Update"] = {
		
		--
		Samples = 1,
		--
		-- How many samples to take
		-- Improves Stability with faster Denoising config
		--
		
		--
		DifferedFrames = 64,
		--
		-- How many frames it takes to update all probes,
		-- Differs frames via interlacing
		--
		
	},
	
	["Debug"] = {
		
		--
		ShowProbes = true,
		--
		-- Renders Probes
		--
		-- Transparency is Brightness contribution
		-- Color is Color
		-- 
		
		--
		Hints = true,
		--
		-- Warns you if you do a goofy or if Frametime is too high
		--
		
	},
	
	["Denoiser"] = {
		
		-- 
		-- Denoiser effectively generates a curve
		-- Then performs a linear interpolation along the curve.
		--
		-- Options shift the curve
		--
		
		--
		Threshold = 0.8,
		--
		-- Threshold for Gain
		--
		
		--
		Gain = 40,
		--
		-- Gain Intensity in percent
		--
		
		--
		MinBias = 0,
		MaxBias = 10,
		--
		-- Min+Max amount a frame can change in percent
		--
		
	}
	
}

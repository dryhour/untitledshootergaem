local TPGIPublic, TPGIPrivate = {}, {}

TPGIPrivate.Events = {}
TPGIPrivate.Events.Update = game:GetService("RunService").RenderStepped
TPGIPrivate.Events.ConfigChanged = Instance.new("BindableEvent")

TPGIPrivate.FrameData = {}
TPGIPrivate.FrameData.FrameDT = 0
TPGIPrivate.FrameData.LastFrame = os.clock()
TPGIPrivate.FrameData.Frames = 0

TPGIPrivate.LightingSim = {}
TPGIPrivate.LightingSim.Object = require(script.src.lib.lighting.Resim)
TPGIPrivate.LightingSim.Lightmap = TPGIPrivate.LightingSim.Object.CreateLightmap()

TPGIPrivate.Config = require(script.Config)

return {
	
	Initialize = function(SafeMode)

		TPGIPrivate.Events.Update:Connect(function()
			local Frame = os.clock()
			TPGIPrivate.FrameData.FrameDT = Frame - TPGIPrivate.FrameData.LastFrame
			TPGIPrivate.FrameData.LastFrame = Frame

			TPGIPrivate.FrameData.Frames +=1
			if TPGIPrivate.FrameData.Frames >= TPGIPrivate.Config.Update.DifferedFrames then
				TPGIPrivate.FrameData.Frames = 0
			end
		end)

		TPGIPrivate.Events.ConfigChanged.Event:Connect(function()
			TPGIPrivate.Config = require(script.Config)
		end)

		function TPGIPublic.SpawnProbes()
			local ProbePublic, ProbePrivate = {}, {}

			local function SpawnModel(Res:Vector3, Scale:number)
				local Model = Instance.new("Model")

				local function NewPart()
					local part = Instance.new("Part")
					part.Size = Vector3.one*2
					part.Color = Color3.new(1,1,1)
					part.Shape = Enum.PartType.Ball

					local light = Instance.new("PointLight")
					light.Parent = part
					light.Brightness = 0
					light.Range = Scale*2

					return part
				end

				for X = 1, Res.X do
					for Y = 1, Res.Y do
						for Z = 1, Res.Z do

							local part = NewPart()
							part.Position = Vector3.new(X,Y,Z) * Scale
							part.Parent = Model
							part.Anchored = true
							part.CanQuery = false
							part.CanCollide = false
							part.CanTouch = false

						end
					end
				end

				local CFPos, Size = Model:GetBoundingBox()
				Model.WorldPivot = CFPos

				return Model
			end

			local function UpdateObjects(Probes)
				local Target = workspace.CurrentCamera

				local newcf = Target.CFrame:Lerp(CFrame.new(Probes:GetPivot().Position), 0.9)

				if not newcf:FuzzyEq(Probes:GetPivot(), 0.001) then -- moving them all is slow: not while the camera is still
					Probes:PivotTo(newcf)
				end
			end

			ProbePrivate.Probes = SpawnModel(TPGIPrivate.Config.Probes.Resolution, TPGIPrivate.Config.Probes.Scale)
			TPGIPrivate.LightingSim.Lightmap.Exclude = {ProbePrivate.Probes}
			ProbePrivate.Probes.Parent = workspace:WaitForChild("Camera")

			ProbePublic.AutomaticUpdate = true
			ProbePrivate.Update = require(script.src.obj.Update)

			function ProbePublic.Step()
				UpdateObjects(ProbePrivate.Probes)
				coroutine.wrap(ProbePrivate.Update)(ProbePrivate.Probes, TPGIPrivate.Config, TPGIPrivate, TPGIPrivate.LightingSim.Lightmap)
			end

			function ProbePublic.Delete()
				ProbePrivate.Probes.Parent = nil
				ProbePrivate = nil
				ProbePublic = nil
			end

			function TPGIPublic.RebuildProbes()
				TPGIPrivate.Events.ConfigChanged:Fire()
				ProbePrivate.Probes.Parent = nil
				ProbePrivate.Probes = SpawnModel(TPGIPrivate.Config.Probes.Resolution, TPGIPrivate.Config.Probes.Scale)
				TPGIPrivate.LightingSim.Lightmap.Exclude = {ProbePrivate.Probes}
				ProbePrivate.Probes.Parent = workspace:WaitForChild("Camera")
			end

			TPGIPrivate.Events.Update:Connect(function()
				if ProbePublic.AutomaticUpdate == true then
					ProbePublic.Step()
				end
			end)

			if SafeMode == true then return ProbePublic else return ProbePublic, ProbePrivate end
		end

		if SafeMode == true then return TPGIPublic else return TPGIPublic, TPGIPrivate end
	end,
	
	Tooling = {
		Lighting = {
			FullResim = function(v3:Vector3) return TPGIPrivate.LightingSim.Lightmap.GetFull(v3) end,
			PointResim = function(v3:Vector3) return TPGIPrivate.LightingSim.Lightmap.GetFull(v3) end,
			SunResim = function(v3:Vector3) return TPGIPrivate.LightingSim.Lightmap.GetFull(v3) end,
			MoonResim = function(v3:Vector3) return TPGIPrivate.LightingSim.Lightmap.GetFull(v3) end,
			SkyResim = function(v3:Vector3) return TPGIPrivate.LightingSim.Lightmap.GetFull(v3) end,
		},
	}
}

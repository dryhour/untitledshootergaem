-- Saves the PVS of Quickplay's small maps (ServerStorage.PvsSaved, "<map> Small"), which Modules/Pvs loads for them. Run in
-- Studio (Edit) in the game place whenever such a map, or its line in Shared/SmallMaps, has changed. It goes on in the
-- background; _G.SmallPvs says how far it is.
local Maps = game:GetService("ReplicatedStorage").Assets.Maps
local Modules = game:GetService("ServerScriptService").Modules
local Saved = game:GetService("ServerStorage").PvsSaved
local SmallMaps = require(game:GetService("ReplicatedStorage").Shared.SmallMaps:Clone())

task.spawn(function()
	for _, name in require(game:GetService("ReplicatedStorage").Shared.MapPools).quickplay do
		local map = Maps[name]:Clone()
		SmallMaps.apply(map)
		local world = Instance.new("WorldModel") -- (in the camera, so nobody else in Studio gets it)
		world.Name = "ZZ_pvs"
		map.Parent = world
		world.Parent = workspace.CurrentCamera
		task.wait(0.5)
		local module = Modules.Pvs:Clone()
		module.Name = "ZZ_Pvs"
		module.Parent = Modules
		local folder = require(module).save(map, world, function(part: number)
			_G.SmallPvs = `{name} {math.floor(part * 100)}%`
		end)
		module:Destroy()
		world:Destroy()
		folder.Name = `{name} Small`
		local old = Saved:FindFirstChild(folder.Name)
		if old then
			old:Destroy()
		end
		folder.Parent = Saved
	end
	_G.SmallPvs = "done"
end)

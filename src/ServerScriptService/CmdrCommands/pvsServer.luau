local ServerScriptService = game:GetService("ServerScriptService")

local Pvs = require(ServerScriptService:WaitForChild("Modules"):WaitForChild("Pvs"))
local VisibilityService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("VisibilityService"))

local SEEN = Color3.fromRGB(60, 220, 90)
local UNSEEN = Color3.fromRGB(220, 50, 50)
local EYE = Color3.fromRGB(80, 160, 255)

local drawing: { viewer: Player, folder: Folder }? = nil

local function draw(viewer: Player, folder: Folder)
	local marks: { BasePart } = {}
	for index, position in Pvs.cellPositions() do
		local mark = Instance.new("Part")
		mark.Name = tostring(index)
		mark.Anchored = true
		mark.CanCollide, mark.CanQuery, mark.CanTouch = false, false, false
		mark.Material = Enum.Material.Neon
		mark.Size = Vector3.new(6, 0.2, 6)
		mark.Position = position + Vector3.yAxis * 0.15
		mark.Parent = folder
		marks[index] = mark
	end
	while drawing and drawing.folder == folder and viewer.Parent do
		local eyes = VisibilityService:eyes(viewer)
		local isEye = {}
		for _, cell in eyes or {} do
			isEye[cell :: number] = true
		end
		for index, mark in marks do
			local seen = eyes == nil
			if not seen then
				for _, eye in eyes :: { number? } do
					if Pvs.sees(eye, index) then
						seen = true
						break
					end
				end
			end
			mark.Color = if isEye[index] then EYE elseif seen then SEEN else UNSEEN
			mark.Transparency = if seen then 0.35 else 0.75
		end
		task.wait(0.5)
	end
	folder:Destroy()
end

return function(context): string
	if drawing then
		drawing.folder:Destroy()
		drawing = nil
		return "Stopped drawing the PVS."
	end
	if not Pvs.isReady() then
		return "The PVS isn't worked out yet for this map; try again in a few seconds."
	end
	local folder = Instance.new("Folder")
	folder.Name = "PvsView"
	folder.Parent = workspace
	drawing = { viewer = context.Executor, folder = folder }
	task.spawn(draw, context.Executor, folder)
	return `Drawing {Pvs.count()} cells: blue where your side sees from, green what it sees, red what it doesn't. "pvs" again to stop.`
end

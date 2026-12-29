-- What stops people at low things (a folder "Ledges" of invisible parts in the map). A body only touches the world from its hips
-- up (2.72 studs: CharacterCollider), so it walked through the edge of B, crates and sandbags; and the rock behind the attackers'
-- camp and the pots on B had nothing solid in them. Only people meet these (CharacterCollider.fitMap): shots, grenades, sight and
-- the bots' paths are as they were. `TOP` is over the hips and under what a jump clears, so all of it can still be jumped onto.
-- Studio, Edit mode; safe to run again. The small Nuked Town gets it from install.luau; for the full one, run this with
-- ledges(game.ReplicatedStorage.Assets.Maps["Nuked Town"]) after it. Another map needs its own B, POTS and ROCK.
local TOP, FLOOR = 4.15, 1
local B = { -- the edge of B, but for its ramp: x, z from, to
	{ 105, 115, -360.6, -360 }, { 114.4, 115, -400, -360.6 }, { 95, 114.4, -400, -399.4 },
}
local POTS = { -- on B: x, z from, to
	{ 75.1, 77, -384.9, -383 }, { 77.3, 78.5, -384.7, -383.6 }, { 113.1, 114.9, -399.8, -398 }, { 111.8, 113, -399.8, -398.6 }, { 113.7, 114.8, -398, -396.6 },
	{ 95.1, 96.9, -399.9, -398.1 }, { 97, 98.2, -399.9, -398.7 }, { 75.2, 76.8, -361.9, -360.3 }, { 75.4, 76.6, -363.6, -362.3 }, { 75, 75.8, -374.6, -370.4 },
}
local ROCK = { -- the small map's, by the attackers' camp
	{ -90, -86, -235.1, -229 }, { -86, -78, -234, -229 }, { -78, -70, -234.2, -229 }, { -70, -66, -234, -229 }, { -66, -64, -231.9, -225 },
}
local function ledges(map: Instance)
	local old = map:FindFirstChild("Ledges")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Ledges"
	local function add(cframe: CFrame, size: Vector3, through: boolean)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency, p.CastShadow, p.CanTouch, p.AudioCanCollide = "Ledge", true, 1, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size, p.CFrame = size, cframe
		if through then -- (paths go by what is there already)
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = p
		end
		p.Parent = folder
	end
	local function boxes(list: { { number } }, from: number, to: number, through: boolean)
		for _, b in list do
			add(CFrame.new((b[1] + b[2]) / 2, (from + to) / 2, (b[3] + b[4]) / 2), Vector3.new(b[2] - b[1], to - from, b[4] - b[3]), through)
		end
	end
	boxes(B, FLOOR, TOP, true)
	boxes(POTS, 3.4, 6.6, false)
	if map:GetAttribute("Small") then
		boxes(ROCK, FLOOR, 14, false)
	end
	for _, p in map:FindFirstChild("Walls"):GetChildren() do -- crates, barrels, sandbags: the same box, up to TOP
		if p.Name == "Prop" and p.ClassName == "Part" and p.CFrame.UpVector.Y > 0.99 then
			local top, bottom = p.Position.Y + p.Size.Y / 2, p.Position.Y - p.Size.Y / 2
			if top >= FLOOR + 1.75 and top <= FLOOR + 3 and bottom < FLOOR + 0.3 then
				add(p.CFrame + Vector3.yAxis * ((FLOOR + TOP) / 2 - p.Position.Y), Vector3.new(p.Size.X - 0.1, TOP - FLOOR, p.Size.Z - 0.1), true)
			end
		end
	end
	folder.Parent = map
	return #folder:GetChildren()
end

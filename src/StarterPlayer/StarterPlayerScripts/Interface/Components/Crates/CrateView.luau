-- A crate in 3D on a see-through background: the weapon case, painted in the crate's colour. CrateView.new(crate, props)
-- returns { frame, open }: open(seconds, opening) shakes it, then flips its latches and swings its lid back (yields).
-- `opening` is run as the latches start to flip.
-- The case is ReplicatedStorage.CaseMenu in the menu place: assets/weapon-case/WeaponCase.glb, imported in Studio with its
-- orange paint. A place without it gets a plain box in the crate's picture instead.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)

local CrateView = {}

-- The case stands on 0 with its front toward +Z. Studio imports it with its front the other way.
local FRONT = CFrame.Angles(0, math.pi, 0)
local TURNS = { -- what turns, around where, and how far when open
	Lid = { around = CFrame.new(0, 1.4925, -1.15), angle = math.rad(-105) },
	Latch_L = { around = CFrame.new(-1.1, 0.97, 1.145), angle = math.rad(160) },
	Latch_R = { around = CFrame.new(1.1, 0.97, 1.145), angle = math.rad(160) },
}
local MIDDLE = CFrame.new(0, -1, 0) -- puts the case's middle on 0
local PAINTED = { Body_Shell = true, Lid_Shell = true } -- the rest is bare metal and rubber
local STEEL = { Latch_L = true, Latch_R = true, Hinge_Body = true, Hinge_Lid = true, Lock_Hasp = true } -- the lighter metal
local ORANGE = Color3.fromRGB(222, 150, 70) -- the crate colour its paint was made for

local LATCHES, LID, OPENED = 0.22, 0.55, 0.95 -- seconds: the latches, then the lid, and when open() is over
local FIELD = 30
local SHUT_VIEW = CFrame.lookAt(Vector3.new(4.2, 3.6, 7.2), Vector3.new(0, 0, 0))
local OPEN_VIEW = CFrame.lookAt(Vector3.new(3.6, 6.4, 9.4), Vector3.new(0, 0.7, -0.3))

type Built = { whole: Model, turn: (latches: number, lid: number) -> () }

local function box(size: Vector3, color: Color3, at: CFrame, parent: Instance): Part
	return New "Part" { Size = size, Color = color, CFrame = at, Anchored = true, Material = Enum.Material.SmoothPlastic, Parent = parent }
end

-- What to tint the orange paint with to get a colour. A tint can only darken, so blue comes out deeper than asked for.
local function tint(color: Color3): Color3
	local r, g, b = color.R / ORANGE.R, color.G / ORANGE.G, color.B / ORANGE.B
	local over = math.sqrt(math.max(1, r, g, b))
	return Color3.new(math.min(r / over, 1), math.min(g / over, 1), math.min(b / over, 1))
end

local function case(crate: any): Built?
	local source = ReplicatedStorage:FindFirstChild("CaseMenu")
	if not source then
		return nil
	end
	local whole = New "Model" {}
	local origin = source:GetPivot():Inverse()
	local turning: { { part: BasePart, at: CFrame, turn: any, lid: boolean } } = {}
	for _, found in source:GetDescendants() do
		if not found:IsA("MeshPart") then
			continue
		end
		local at = FRONT * origin * found.CFrame
		local part = found:Clone()
		part.Anchored = true
		part.CFrame = MIDDLE * at
		-- seen for a moment, until the pictures are loaded
		part.Color = if PAINTED[part.Name] then crate.Color:Lerp(Color3.new(), 0.3) else Color3.fromHex(if STEEL[part.Name] then "8c8c91" else "2e3034")
		local look = part:FindFirstChildOfClass("SurfaceAppearance")
		if look and PAINTED[part.Name] then
			look.Color = tint(crate.Color)
		end
		part.Parent = whole
		local lid = found:FindFirstAncestor("Lid") ~= nil
		local turn = if lid then TURNS.Lid else TURNS[part.Name]
		if turn then
			table.insert(turning, { part = part, at = at, turn = turn, lid = lid })
		end
	end
	local glow = box(Vector3.new(3, 0.8, 1.6), Color3.new(1, 1, 1), MIDDLE * CFrame.new(0, 0.62, 0), whole)
	glow.Material = Enum.Material.Neon
	glow.Transparency = 1 -- until it opens: the case around it may not have loaded yet

	return {
		whole = whole,
		turn = function(latches, lid)
			glow.Transparency = 0
			for _, piece in turning do
				local around = piece.turn.around
				local angle = piece.turn.angle * (if piece.lid then lid else latches)
				piece.part.CFrame = MIDDLE * around * CFrame.Angles(angle, 0, 0) * around:Inverse() * piece.at
			end
		end,
	}
end

local function plain(crate: any): Built
	local whole = New "Model" {}
	local lidAt = CFrame.new(0, 1.1, 0)
	local lid = box(Vector3.new(3.5, 0.5, 2.3), crate.Color, lidAt, whole)
	for _, part in { box(Vector3.new(3.4, 1.7, 2.2), crate.Color, CFrame.new(), whole), lid } do
		for _, face in Enum.NormalId:GetEnumItems() do
			New "Decal" { Texture = crate.Image, Face = face, Parent = part }
		end
	end
	local hinge = CFrame.new(0, 0.85, -1.15)
	return {
		whole = whole,
		turn = function(_, amount)
			lid.CFrame = hinge * CFrame.Angles(math.rad(-105) * amount, 0, 0) * hinge:Inverse() * lidAt
		end,
	}
end

function CrateView.new(crate: any, props: { [string]: any })
	local camera = New "Camera" { FieldOfView = FIELD, CFrame = SHUT_VIEW }
	local frame = New "ViewportFrame" {
		Name = "Crate",
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 175),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -1.5, -1),
		CurrentCamera = camera,
		camera,
	}
	for key, value in props do
		frame[key] = value
	end
	local built = case(crate) or plain(crate)
	built.whole.WorldPivot = CFrame.new()
	built.whole.Parent = frame

	local view = { frame = frame }

	function view.open(seconds: number, opening: (() -> ())?)
		local start = os.clock()
		while os.clock() - start < seconds do
			local amount = (os.clock() - start) / seconds -- harder and harder
			local turn = math.sin(os.clock() * 45) * 0.07 * amount
			built.whole:PivotTo(CFrame.Angles(0, turn / 2, turn))
			task.wait()
			if not frame.Parent then
				return
			end
		end
		built.whole:PivotTo(CFrame.new())
		if opening then
			opening()
		end
		start = os.clock()
		local passed = 0
		while passed < OPENED and frame.Parent do
			passed = os.clock() - start
			local lid = math.clamp((passed - LATCHES * 0.8) / LID, 0, 1)
			built.turn(
				TweenService:GetValue(math.min(passed / LATCHES, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				TweenService:GetValue(lid, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			)
			camera.CFrame = SHUT_VIEW:Lerp(OPEN_VIEW, TweenService:GetValue(lid, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
			task.wait()
		end
	end

	return view
end

-- ready before the page is first looked at
task.spawn(function()
	local source = ReplicatedStorage:FindFirstChild("CaseMenu")
	if source then
		ContentProvider:PreloadAsync({ source })
	end
end)

return CrateView

-- Turns the models in ReplicatedStorage.Assets.Models.Guns into tools that the gun code can run.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunModels = require(Shared.GunModels)
local GunConfig = require(Shared.GunConfig)
local Reticles = require(Shared.Reticles)
local Attachments = require(Shared.Attachments)
local RackPose = require(Shared.RackPose)

-- How the character holds the handle, and where the gun sits on it (at the right hand)
local TOOL_GRIP = CFrame.new(-0.189, -0.1645, -0.0645) * CFrame.Angles(0, math.rad(-158.56), 0)
local HAND = CFrame.new(0.0133, -0.1852, -0.0111) * CFrame.Angles(0, math.rad(178.49), 0)
-- Hand rotations in the gun's space: +Y toward the wrist, -Z toward the thumb. The left one
-- holds an upright foregrip; ForeRoll turns it palm up to hold a handguard from below.
local RIGHT_HAND = CFrame.new(0, 0, 0, 0.98480773, 0.145633623, 0.094575569, 0, 0.544638991, -0.838670552, -0.173648179, 0.825929284, 0.536364675)
local LEFT_HAND = CFrame.new(0, 0, 0, 0.939692616, -0.340718627, 0.029809026, 0, -0.0871557668, -0.996194661, 0.342020124, 0.936116815, -0.081899628)
local SIGHT_BEHIND_GRIP = 0.31 -- studs
local HANDGUARD_DROP = 0.07 -- studs a palm-up hand sits lower, so the thumb stays beside the gun
local MUZZLE_OVERLAP = 0.03 -- studs of the barrel that go into what is put on it
local SLIDE_TRAVEL = 0.12 -- how far a slide goes back, as a share of the gun's length
local BOLT_TRAVEL = 0.07 -- and a bolt (it is inside the gun, and has less room)
local BOLT_ACTION_TRAVEL = 0.11 -- a bolt a hand works
local BOLT_ACTION_DELAY = 0.28 -- seconds after the shot that it is worked
local BOLT_NAMES = { "Bolt", "Bolt Mechanism", "BoltCenter" }
local HANDLE_MOVES = { FAL = true } -- guns whose charging handle goes back and forth with the bolt
-- The holo sights, in studs. What it shows is in Reticles.
local HOLO = {
	Length = 0.34,
	Window = Vector2.new(0.16, 0.15),
	Wall = 0.022,
	Mount = 0.04, -- the clamp under it
	Body = 0.065, -- between the clamp and the window
	RingSegments = 24, -- in a full ring
	Metal = Color3.fromRGB(45, 45, 48),
}

local GunBuilder = {}

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.CanCollide = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- The model's box in world axes, and how far along Z its longest part (the barrel) sits.
local function measure(parts: { BasePart }): (Vector3, Vector3, number)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local longest, middle = 0, 0
	for _, part in parts do
		local cf, size = part.CFrame, part.Size / 2
		local right, up, look = cf.RightVector:Abs() * size.X, cf.UpVector:Abs() * size.Y, cf.LookVector:Abs() * size.Z
		local reach = right + up + look
		low = low:Min(cf.Position - reach)
		high = high:Max(cf.Position + reach)
		if reach.X > longest then
			longest, middle = reach.X, cf.Position.Z
		end
	end
	return low, high, middle
end

-- Builds a holo sight on the gun at base (the gun's space) with make(name, size, cframe), the reticle
-- sized for an eye at eyeZ. Returns the height of the middle of its window, where the sight line goes.
local function buildHolo(
	base: Vector3,
	riser: number,
	reticle: any,
	eyeZ: number,
	make: (string, Vector3, CFrame) -> BasePart
): number
	local window, wall, length = HOLO.Window, HOLO.Wall, HOLO.Length
	local width = window.X + 2 * wall
	local mount = HOLO.Mount + riser
	local bottom = base.Y + mount + HOLO.Body -- of the window
	local axis = bottom + window.Y / 2

	local function metal(size: Vector3, cframe: CFrame)
		local part = make("Piece", size, cframe)
		part.Transparency = 0
		part.Color = HOLO.Metal
		part.Material = Enum.Material.Metal
	end
	metal(Vector3.new(0.11, mount, length * 0.8), CFrame.new(0, base.Y + mount / 2, base.Z)) -- the clamp
	metal(Vector3.new(width, HOLO.Body, length), CFrame.new(0, base.Y + mount + HOLO.Body / 2, base.Z))
	for _, side in { -1, 1 } do
		metal(Vector3.new(wall, window.Y, length), CFrame.new(side * (window.X + wall) / 2, axis, base.Z))
	end
	metal(Vector3.new(width, wall, length), CFrame.new(0, bottom + window.Y + wall / 2, base.Z))

	local glassZ = base.Z - length / 2 + 0.03
	local glass = make("Piece", Vector3.new(window.X, window.Y, 0.006), CFrame.new(0, axis, glassZ))
	glass.Transparency = 0.82
	glass.Color = Color3.fromRGB(170, 215, 255)
	glass.Material = Enum.Material.SmoothPlastic
	glass.CastShadow = false

	-- the reticle sits just behind the glass
	local reticleZ = glassZ + 0.006
	local function span(degrees: number): number
		return (eyeZ - reticleZ) * math.tan(math.rad(degrees))
	end
	local function glow(size: Vector3, cframe: CFrame): BasePart
		local part = make("Piece", size, cframe)
		part.Transparency = 0
		part.Color = reticle.Color
		part.Material = Enum.Material.Neon
		part.CastShadow = false
		return part
	end
	local function line(x1: number, y1: number, x2: number, y2: number)
		local from, to = Vector3.new(span(x1), span(y1)), Vector3.new(span(x2), span(y2))
		local along, thickness = to - from, span(Reticles.LineWidth)
		glow(
			Vector3.new(along.Magnitude + thickness, thickness, 0.002), -- a little over, so corners close
			CFrame.new((from + to) / 2 + Vector3.new(0, axis, reticleZ)) * CFrame.Angles(0, 0, math.atan2(along.Y, along.X))
		)
	end
	local function dot(x: number, y: number)
		local width = span(reticle.Dot) * 2
		local at = CFrame.new(span(x), axis + span(y), reticleZ) * CFrame.Angles(0, math.pi / 2, 0)
		local part = glow(Vector3.new(0.002, width, width), at) :: any
		part.Shape = Enum.PartType.Cylinder
	end
	if reticle.Dot then
		dot(0, 0)
	end
	for _, at in reticle.Dots or {} do
		dot(at[1], at[2])
	end
	for _, l in reticle.Lines or {} do
		line(l[1], l[2], l[3], l[4])
	end
	for _, ring in reticle.Rings or {} do
		local radius, from, to = ring[1], math.rad(ring[2] or 0), math.rad(ring[3] or 360)
		local count = math.ceil((to - from) / (2 * math.pi) * HOLO.RingSegments)
		for k = 1, count do
			local a, b = from + (to - from) * (k - 1) / count, from + (to - from) * k / count
			line(math.cos(a) * radius, math.sin(a) * radius, math.cos(b) * radius, math.sin(b) * radius)
		end
	end
	return axis
end

local function isMagazine(part: BasePart, name: string?): boolean
	if name then
		return part.Name == name
	end
	return part.Name == "Mag" or part.Name:find("Magazine") ~= nil
end

-- Whether a part, or a model it is in, has one of these names.
local function isNamed(part: BasePart, names: { string }, model: Model): boolean
	local at: Instance? = part
	while at and at ~= model do
		if table.find(names, at.Name) then
			return true
		end
		at = at.Parent
	end
	return false
end

-- Whether a part is the one the hand pulls (GunModels' Rack).
local function isRack(part: BasePart, rack: any, model: Model): boolean
	return rack ~= nil
		and (isNamed(part, { rack.Part }, model) or (part:IsA("MeshPart") and part.MeshId:match("%d+") == rack.Part))
end

-- Where the left hand takes hold of that part, in the space of a gun's body in the middle of `center`.
local function rackGrip(part: BasePart, rack: any, center: Vector3): CFrame
	local low, high = measure({ part })
	local hand = RackPose.Hands[rack.Side]
	local at = low:Lerp(high, 0.5) - center
	local x = -at.Z
	if rack.Side == "Right" then
		x = center.Z - low.Z
	elseif rack.Side == "Left" then
		x = center.Z - high.Z
	end
	local y = low.Y + (high.Y - low.Y) * rack.At[2] - center.Y
	local z = low.X + (high.X - low.X) * rack.At[1] - center.X
	local up = hand.Wrist.Unit
	local back = -(hand.Thumb - up * hand.Thumb:Dot(up)).Unit
	return CFrame.fromMatrix(Vector3.new(x, y, z) + hand.At, up:Cross(back), up, back)
end

-- What a model comes with, in the form `build` takes.
local function standard(gunType: string): { [string]: string }
	local own = GunModels.Guns[gunType]
	return { Sight = own and own.Sight }
end

-- Builds the tool for a model, by name. Returns nil when there is no such model. `fitted` is the name
-- of the attachment in each slot; without it the gun has what it comes with.
function GunBuilder.build(_self, gunType: string, fitted: { [string]: string }?): Tool?
	local source = ReplicatedStorage.Assets.Models.Guns:FindFirstChild(gunType, true)
	local cfg = GunConfig[gunType]
	if not source or not source:IsA("Model") or not cfg then
		warn(`Can't build the gun "{gunType}"`)
		return nil
	end

	local category = GunModels.Categories[source.Parent.Name]
	local own = GunModels.Guns[gunType] or {}
	local grip = own.Grip or category.Grip
	local fore = own.Fore or category.Fore
	local muzzleHeight = own.Muzzle or category.Muzzle
	local foreRoll = own.ForeRoll or category.ForeRoll or 0
	local rack = own.Rack or category.Rack
	local foreSide = own.ForeSide or category.ForeSide or 0
	local on = fitted or standard(gunType)
	local sightOn = on.Sight and Attachments.All[on.Sight]
	local muzzleOn = on.Muzzle and Attachments.All[on.Muzzle]

	local model = source:Clone()
	model:ScaleTo(model:GetScale() * cfg.ModelScale)
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local low, high, middle = measure(parts)
	-- parts in the way of a sight; measured first, so the points don't move
	if own.Remove and sightOn then
		local kept = {}
		for _, part in parts do
			if isNamed(part, own.Remove, model) then
				part.Parent = nil
			else
				table.insert(kept, part)
			end
		end
		parts = kept
	end
	local size = high - low
	-- the gun's own space: -Z out of the barrel, +Y up
	local center = Vector3.new((low.X + high.X) / 2, (low.Y + high.Y) / 2, middle)
	local frame = CFrame.lookAlong(center, -Vector3.xAxis)
	local function point(at: { number }): Vector3
		return Vector3.new(0, (at[2] - 0.5) * size.Y, (at[1] - 0.5) * size.X)
	end

	local tool = Instance.new("Tool")
	tool.Name = gunType
	tool.CanBeDropped = false
	tool.Grip = TOOL_GRIP
	tool:SetAttribute("GunType", gunType)
	local handle = newPart("Handle", Vector3.new(0.22, 0.86, 0.72)) -- what the character holds
	handle.Parent = tool

	-- an unseen body that carries the attachments; the model's parts go around it
	local body = newPart("gun", Vector3.new(0.2, size.Y, size.X))
	local gripPoint = point(grip)
	body.CFrame = handle.CFrame * HAND * CFrame.new(-gripPoint)
	local function addAttachment(name: string, cframe: CFrame)
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.CFrame = cframe
		attachment.Parent = body
	end
	local drop = if foreRoll > 0 then -HANDGUARD_DROP else 0
	addAttachment("RightGrip", RIGHT_HAND + gripPoint)
	addAttachment("LeftGrip", CFrame.Angles(0, 0, math.rad(foreRoll)) * LEFT_HAND + point(fore) + Vector3.new(foreSide, drop, 0))

	local function attach(part: BasePart, travel: number?, byHand: boolean?)
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.Parent = tool
		if travel then
			-- a slide can move on its weld (Shared/Slide): back is the way it goes, in the handle's space
			local weld = Instance.new("Weld")
			weld.Name = "SlideWeld"
			weld.Part0 = handle
			weld.Part1 = part
			weld.C0 = handle.CFrame:ToObjectSpace(part.CFrame)
			weld:SetAttribute("Back", handle.CFrame:VectorToObjectSpace(body.CFrame.ZVector))
			weld:SetAttribute("Travel", size.X * travel)
			weld:SetAttribute("ByHand", byHand) -- goes back only when the hand pulls it, not on firing
			weld.Parent = part
			return
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end
	attach(body)
	for _, slot in Attachments.Slots do
		local name = Attachments.attribute(slot)
		tool:SetAttribute(name, on[slot]) -- what should be on it
		body:SetAttribute(name, on[slot]) -- and what is
	end

	-- Puts an attachment's own model on the gun, at place(its size), which gives where its middle goes.
	local function mount(attachment: any, place: (Vector3) -> Vector3): Vector3
		local source = ReplicatedStorage.Assets.Models.Guns.Attachments:FindFirstChild(attachment.Model)
		if not source then
			warn(`No model called "{attachment.Model}" in Assets.Models.Guns.Attachments`)
			return Vector3.zero
		end
		local holder = Instance.new("Model")
		source:Clone().Parent = holder
		holder:ScaleTo(cfg.ModelScale)
		local pieces: { BasePart } = {}
		for _, d in holder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(pieces, d)
			end
		end
		local from, to = measure(pieces)
		local extent = Vector3.new(to.Z - from.Z, to.Y - from.Y, to.X - from.X) -- in the gun's space
		local its = CFrame.lookAlong((from + to) / 2, -Vector3.xAxis)
		local at = CFrame.new(place(extent))
		for _, piece in pieces do
			piece.CFrame = body.CFrame * at * its:ToObjectSpace(piece.CFrame)
			piece.Name = "Piece"
			attach(piece)
		end
		holder:Destroy()
		return extent
	end

	local muzzle = point({ 0, muzzleHeight })
	if muzzleOn then
		local length = mount(muzzleOn, function(extent)
			return muzzle + Vector3.new(0, 0, MUZZLE_OVERLAP - extent.Z / 2)
		end).Z
		muzzle += Vector3.new(0, 0, MUZZLE_OVERLAP - length)
	end
	addAttachment("Muzzle", CFrame.new(muzzle))

	-- what the eye lines up when aiming: the line over the gun's iron sights or through the middle of the
	-- sight on it, or level with the top for a gun with neither measured
	local sight = CFrame.new(0, size.Y / 2, gripPoint.Z + SIGHT_BEHIND_GRIP)
	local base = point(own.Mount or category.Mount)
	local riser = own.MountRiser or 0
	if sightOn and sightOn.Reticle then
		local eyeZ = sight.Z - cfg.AimOffset.Position.Z
		local axis = buildHolo(base, riser, Reticles[sightOn.Reticle], eyeZ, function(name, partSize, cframe)
			local part = newPart(name, partSize)
			part.CFrame = body.CFrame * cframe
			attach(part)
			return part
		end)
		sight = CFrame.new(0, axis, sight.Z)
	elseif sightOn then
		local eye = base
		mount(sightOn, function(extent)
			eye += Vector3.new(0, extent.Y / 2, 0)
			return eye
		end)
		sight = CFrame.new(0, eye.Y, sight.Z)
	elseif own.Irons then
		local side = Vector3.xAxis * (own.IronsSide or 0)
		local rear, front = point(own.Irons[1]) + side, point(own.Irons[2]) + side
		local slope = (front - rear) / (front.Z - rear.Z)
		sight = CFrame.lookAlong(rear + slope * (sight.Z - rear.Z), front - rear)
	end
	addAttachment("Sight", sight)

	local hasMagazine = false
	local slides: { [BasePart]: number } = {} -- how far the parts that go back on firing do, as a share of the gun's length
	local handles: { [BasePart]: number } = {} -- and those that only the hand moves
	local boltAction = (cfg.FireInterval or 0) >= 0.8 -- worked by hand after every shot
	tool:SetAttribute("SlideDelay", if boltAction then BOLT_ACTION_DELAY else nil)
	local port = Vector3.new(0, size.Y * 0.25, gripPoint.Z - 0.4) -- where casings come out
	for _, part in parts do
		local magazine = isMagazine(part, own.Mag)
		if isNamed(part, { "Slide" }, model) then
			slides[part] = SLIDE_TRAVEL
		elseif isNamed(part, BOLT_NAMES, model) or (HANDLE_MOVES[gunType] and isNamed(part, { "Charging Handle" }, model)) then
			slides[part] = if boltAction then BOLT_ACTION_TRAVEL else BOLT_TRAVEL
		end
		if isRack(part, rack, model) then
			if not slides[part] then
				if rack.Side == "Slide" then
					slides[part] = SLIDE_TRAVEL
				elseif boltAction then
					slides[part] = BOLT_ACTION_TRAVEL
				else
					handles[part] = BOLT_TRAVEL
				end
			end
			if not body:FindFirstChild("Rack") then
				addAttachment("Rack", rackGrip(part, rack, center))
				local at = body:FindFirstChild("Rack") :: Attachment
				at:SetAttribute("Travel", size.X * (slides[part] or handles[part]))
				at:SetAttribute("Side", rack.Side)
				tool:SetAttribute("RackTime", cfg.RackTime)
			end
		end
		if part.Name == "Bolt" then
			port = frame:PointToObjectSpace(part.Position)
		end
		part.CFrame = body.CFrame * frame:ToObjectSpace(part.CFrame)
		for _, child in part:GetChildren() do
			if child:IsA("JointInstance") or child:IsA("WeldConstraint") or child:IsA("LuaSourceContainer") then
				child:Destroy()
			end
		end
		part.Name = if magazine and not hasMagazine then "Mag" else "Piece" -- nothing else may clash with our names
		hasMagazine = hasMagazine or magazine
	end
	for _, part in parts do
		attach(part, slides[part] or handles[part], handles[part] ~= nil)
	end

	-- unseen too: only a template for the casings that fly out
	local shell = newPart("shell", Vector3.new(0.18, 0.076, 0.076))
	shell.Shape = Enum.PartType.Cylinder
	shell.CFrame = body.CFrame * CFrame.new(port) * CFrame.Angles(0, math.pi / 2, 0)
	attach(shell)

	model:Destroy()
	local count = 0
	for _, child in tool:GetChildren() do
		count += if child:IsA("BasePart") then 1 else 0
	end
	body:SetAttribute("Parts", count) -- so clients know when they have all of it
	CollectionService:AddTag(tool, "Gun")
	return tool
end

-- Changes the attachments on a gun that is in use: all of it but the handle, which the hand is welded
-- to, makes way for a new one.
function GunBuilder.refit(self, tool: Tool, fitted: { [string]: string })
	local handle = tool:FindFirstChild("Handle") :: BasePart?
	local fresh = self:build(tool:GetAttribute("GunType"), fitted)
	if not handle or not fresh then
		return
	end
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") and child ~= handle then
			child:Destroy()
		end
	end
	for _, child in fresh:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "Handle" then
			local offset = fresh.Handle.CFrame:ToObjectSpace(child.CFrame)
			local old = child:FindFirstChildOfClass("WeldConstraint")
			if old then
				old:Destroy()
			end
			child.CFrame = handle.CFrame * offset
			local slide = child:FindFirstChild("SlideWeld")
			if slide and slide:IsA("Weld") then
				slide.Part0 = handle
			else
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = handle
				weld.Part1 = child
				weld.Parent = child
			end
			child.Parent = tool
		end
	end
	fresh:Destroy()
end

-- Turns a gun in the hand of whoever holds it, so the hand sits on RightGrip the way the first-person
-- one does. Avatars' hands differ, so this is done each time it is drawn.
function GunBuilder.fitToHand(_self, tool: Tool, character: Instance?)
	local hand = character and character:FindFirstChild("RightHand")
	local attachment = hand and hand:FindFirstChild("RightGripAttachment")
	if attachment and attachment:IsA("Attachment") then
		tool.Grip = HAND * RIGHT_HAND * attachment.CFrame.Rotation
	end
end

return GunBuilder

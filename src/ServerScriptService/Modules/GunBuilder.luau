-- Turns the models in ReplicatedStorage.Assets.Models.Guns into tools that the gun code can run.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunModels = require(Shared.GunModels)
local GunConfig = require(Shared.GunConfig)
local Attachments = require(Shared.Attachments)
local BodyGrips = require(Shared.BodyGrips)
local RackPose = require(Shared.RackPose)
local Held = require(Shared.Held)
local SkinLook = require(script.Parent.SkinLook)

-- How the character holds the handle, and where the gun sits on it (at the right hand)
local TOOL_GRIP = CFrame.new(-0.189, -0.1645, -0.0645) * CFrame.Angles(0, math.rad(-158.56), 0)
local HAND = BodyGrips.Handle
-- Hand rotations in the gun's space: +Y toward the wrist, -Z toward the thumb. The left one
-- holds an upright foregrip; ForeRoll turns it palm up to hold a handguard from below.
local RIGHT_HAND = BodyGrips.RightHand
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
-- The guns' own black (their Gun Steel parts), which everything put on one is in until a skin covers it
local GUN_BLACK = Color3.fromRGB(27, 42, 53)
local function blacken(part: BasePart)
	part.Color = GUN_BLACK
	part.Material = Enum.Material.Metal
	part.MaterialVariant = "Gun Steel" -- (MaterialService.GunSurfaces)
	part.Reflectance = 0
end
local OPTIC_SCALE = 1.4 -- the optics' models are made smaller than the guns', next to real ones

local GunBuilder = {}

-- A red dot's reticle drawn by a SurfaceGui (an image on its ProjectorSight part's back face) becomes a decal of the
-- same image, colour and size: the first-person gun is drawn in a ViewportFrame, which draws decals but no
-- SurfaceGuis. The part shrinks about its middle to the image's size, so the sight line stays where it was.
local function reticleAsDecal(part: BasePart)
	local gui = part:FindFirstChildOfClass("SurfaceGui")
	local image = gui and gui:FindFirstChildWhichIsA("ImageLabel", true)
	if not gui or not image then
		return
	end
	local canvas = gui.CanvasSize
	local share = Vector2.new(image.Size.X.Offset / canvas.X, image.Size.Y.Offset / canvas.Y)
	part.Size = Vector3.new(part.Size.X * share.X, part.Size.Y * share.Y, part.Size.Z)
	local decal = Instance.new("Decal")
	decal.Name = "Reticle"
	decal.Face = gui.Face
	decal.Texture = image.Image
	decal.Color3 = image.ImageColor3
	decal.Parent = part
	gui:Destroy()
end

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

local function isMagazine(part: BasePart, name: string?): boolean
	if name then
		return part.Name == name or (part:IsA("MeshPart") and part.MeshId:find(name, 1, true) ~= nil)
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
	local at = low:Lerp(high, 0.5) - center
	local x = -at.Z
	if rack.Side == "Right" then
		x = center.Z - low.Z
	elseif rack.Side == "Left" then
		x = center.Z - high.Z
	end
	local y = low.Y + (high.Y - low.Y) * rack.At[2] - center.Y
	local z = low.X + (high.X - low.X) * rack.At[1] - center.X
	if rack.Side == "Lever" then
		return CFrame.new(x, y, z) -- its hinge
	end
	local hand = RackPose.Hands[rack.Side]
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
	tool:SetAttribute("RackTime", cfg.RackTime) -- how long drawing it takes (RackPose)
	tool:SetAttribute("RackByHand", cfg.RackByHand) -- and whether its bolt is worked by hand meanwhile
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

	-- Puts a copy of `source` on the gun at place(its size), which gives where its middle goes; `alongZ` when it
	-- points along -Z (the optics) rather than -X. Its size is of what can be seen. Not attached yet: returns the
	-- pieces, which the caller can still move, then attaches.
	local function put(source: Instance, alongZ: boolean, place: (Vector3) -> Vector3, scale: number?): (Vector3, { BasePart })
		local holder = Instance.new("Model")
		source:Clone().Parent = holder
		holder:ScaleTo(cfg.ModelScale * (if alongZ then OPTIC_SCALE else 1) * (scale or 1))
		local pieces: { BasePart } = {}
		local seen: { BasePart } = {}
		for _, d in holder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(pieces, d)
				if d.Transparency < 1 then
					table.insert(seen, d)
				end
			elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		local from, to = measure(if #seen > 0 then seen else pieces)
		local extent, its
		if alongZ then
			extent, its = to - from, CFrame.new((from + to) / 2)
		else
			extent = Vector3.new(to.Z - from.Z, to.Y - from.Y, to.X - from.X) -- in the gun's space
			its = CFrame.lookAlong((from + to) / 2, -Vector3.xAxis)
		end
		local at = CFrame.new(place(extent))
		for _, piece in pieces do
			piece.CFrame = body.CFrame * at * its:ToObjectSpace(piece.CFrame)
			piece.Parent = nil
		end
		holder:Destroy()
		return extent, pieces
	end

	local function attachAll(pieces: { BasePart })
		for _, piece in pieces do
			if piece.Transparency == 0 and piece.Material ~= Enum.Material.Glass then
				blacken(piece)
				piece:SetAttribute(SkinLook.Fitted, true)
			end
			if piece.Name ~= "ProjectorSight" then -- (the red dots' reticle: kept by name)
				piece.Name = "Piece"
			end
			attach(piece)
		end
	end

	-- Puts an attachment's own model on the gun, as put does. Returns its size.
	local function mount(attachment: any, place: (Vector3) -> Vector3): Vector3
		local models = ReplicatedStorage.Assets.Models
		local folder = models:FindFirstChild("Attachments") or models.Guns:FindFirstChild("Attachments")
		local source = folder and folder:FindFirstChild(attachment.Model)
		if not source then
			warn(`No model called "{attachment.Model}" in Assets.Models.Attachments`)
			return Vector3.zero
		end
		local extent, pieces = put(source, false, place)
		attachAll(pieces)
		return extent
	end

	-- Puts a block `riser` studs high on the gun at `base` for a sight to stand on. Returns where its top is.
	local function raise(base: Vector3, riser: number): Vector3
		if riser > 0 then
			local block = newPart("Piece", Vector3.new(0.11, riser, 0.26))
			block.Transparency = 0
			blacken(block)
			block:SetAttribute(SkinLook.Fitted, true)
			block.CFrame = body.CFrame * CFrame.new(base + Vector3.new(0, riser / 2, 0))
			attach(block)
		end
		return base + Vector3.new(0, riser, 0)
	end

	-- Puts a red dot on the gun with its underside at `base`, `riser` studs up on a block, on whatever mount it stands
	-- on, with its reticle over the middle of the gun. Returns the height of the reticle, where the sight line goes
	-- (nil without one).
	local function mountOptic(attachment: any, base: Vector3, riser: number): number?
		local optics = ReplicatedStorage.Assets.Models:FindFirstChild("Optics")
		local source = optics and optics:FindFirstChild(attachment.Optic)
		if not source then
			warn(`No optic called "{attachment.Optic}" in Assets.Models.Optics`)
			return nil
		end
		base = raise(base, riser)
		local riserSource = attachment.Mount and optics:FindFirstChild("Mounts")
		riserSource = riserSource and riserSource:FindFirstChild(attachment.Mount)
		if riserSource then
			local extent, pieces = put(riserSource, true, function(extent)
				return base + Vector3.new(0, extent.Y / 2, 0)
			end)
			attachAll(pieces)
			base += Vector3.new(0, extent.Y, 0)
		end
		local _, pieces = put(source, true, function(extent)
			return base + Vector3.new(0, extent.Y / 2, 0)
		end, attachment.Size)
		local eye: number? = nil
		for _, piece in pieces do
			if piece.Name == "ProjectorSight" then
				reticleAsDecal(piece)
				local at = body.CFrame:PointToObjectSpace(piece.Position)
				-- the reticle over the middle of the gun's top, which the body of the sight needn't be
				local shift = body.CFrame:VectorToWorldSpace(Vector3.new(base.X - at.X, 0, 0))
				for _, other in pieces do
					other.CFrame += shift
				end
				eye = at.Y
				break
			end
		end
		attachAll(pieces)
		return eye
	end

	-- some models' barrel and top sit a little to one side of the middle, as their irons do
	local side = Vector3.xAxis * (own.IronsSide or 0)
	local muzzle = point({ 0, muzzleHeight }) + side + Vector3.new(0, 0, own.MuzzleBack or 0)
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
	local base = point(own.Mount or category.Mount) + side
	local riser = own.MountRiser or 0
	if sightOn and sightOn.Optic then
		local eye = mountOptic(sightOn, base, riser)
		sight = CFrame.new(base.X, eye or base.Y + riser, sight.Z)
	elseif sightOn then
		-- its tube over the middle of the gun, and the eye in the middle of that
		local tube = (sightOn.Tube or Vector2.zero) * cfg.ModelScale
		local eye = raise(base, own.ScopeRiser or 0)
		mount(sightOn, function(extent)
			eye += Vector3.new(-tube.X, extent.Y / 2, 0)
			return eye
		end)
		sight = CFrame.new(base.X, eye.Y + tube.Y, sight.Z)
	elseif own.Irons then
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
				if rack.Side == "Lever" then
					handles[part] = 0 -- turns instead
				elseif rack.Side == "Slide" then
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
		local weld = part:FindFirstChild("SlideWeld")
		if weld and handles[part] == 0 then -- a lever: its hinge, in the handle's space
			weld:SetAttribute("Hinge", handle.CFrame:ToObjectSpace(body.CFrame * (body:FindFirstChild("Rack") :: Attachment).CFrame))
		end
	end

	-- a model whose magazine can't come out has one of ours inside its grip, to be seen in a reload
	local made = own.Magazine
	if made and not hasMagazine then
		local mag = newPart("Mag", made.Size)
		mag.Transparency = 0
		mag.Material = Enum.Material.Metal
		mag.Color = Color3.fromRGB(38, 38, 40)
		mag.CFrame = body.CFrame * made.At
		attach(mag)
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
	local skin = tool:GetAttribute(SkinLook.Attribute)
	if skin then
		SkinLook.apply(fresh, skin :: number)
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
	-- last, after its new parts: copies of it in hands are made again (Shared/Held)
	tool:SetAttribute(Held.REFITS, ((tool:GetAttribute(Held.REFITS) or 0) :: number) + 1)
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

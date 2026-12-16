-- Turns the models in ReplicatedStorage.Assets.Guns into tools that the gun code can run.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunModels = require(Shared.GunModels)
local GunConfig = require(Shared.GunConfig)

-- How the character holds the handle, and where the gun sits on it (at the right hand)
local TOOL_GRIP = CFrame.new(-0.189, -0.1645, -0.0645) * CFrame.Angles(0, math.rad(-158.56), 0)
local HAND = CFrame.new(0.0133, -0.1852, -0.0111) * CFrame.Angles(0, math.rad(178.49), 0)
-- Hand rotations in the gun's space: +Y toward the wrist, -Z toward the thumb. The left one
-- holds an upright foregrip; ForeRoll turns it palm up to hold a handguard from below.
local RIGHT_HAND = CFrame.new(0, 0, 0, 0.98480773, 0.145633623, 0.094575569, 0, 0.544638991, -0.838670552, -0.173648179, 0.825929284, 0.536364675)
local LEFT_HAND = CFrame.new(0, 0, 0, 0.939692616, -0.340718627, 0.029809026, 0, -0.0871557668, -0.996194661, 0.342020124, 0.936116815, -0.081899628)
local SIGHT_BEHIND_GRIP = 0.31 -- studs
local HANDGUARD_DROP = 0.07 -- studs a palm-up hand sits lower, so the thumb stays beside the gun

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

local function isMagazine(part: BasePart, name: string?): boolean
	if name then
		return part.Name == name
	end
	return part.Name == "Mag" or part.Name:find("Magazine") ~= nil
end

-- Builds the tool for a model, by name. Returns nil when there is no such model.
function GunBuilder.build(_self, gunType: string): Tool?
	local source = ReplicatedStorage.Assets.Guns:FindFirstChild(gunType, true)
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
	local foreSide = own.ForeSide or category.ForeSide or 0

	local model = source:Clone()
	model:ScaleTo(model:GetScale() * cfg.ModelScale)
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local low, high, middle = measure(parts)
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
	addAttachment("Muzzle", CFrame.new(point({ 0, muzzleHeight })))
	addAttachment("Sight", CFrame.new(0, size.Y / 2, gripPoint.Z + SIGHT_BEHIND_GRIP)) -- level with the top

	local function attach(part: BasePart)
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.Parent = tool
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end
	attach(body)

	local hasMagazine = false
	local port = Vector3.new(0, size.Y * 0.25, gripPoint.Z - 0.4) -- where casings come out
	for _, part in parts do
		local magazine = isMagazine(part, own.Mag)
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
		attach(part)
	end

	-- unseen too: only a template for the casings that fly out
	local shell = newPart("shell", Vector3.new(0.18, 0.076, 0.076))
	shell.Shape = Enum.PartType.Cylinder
	shell.CFrame = body.CFrame * CFrame.new(port) * CFrame.Angles(0, math.pi / 2, 0)
	attach(shell)

	model:Destroy()
	CollectionService:AddTag(tool, "Gun")
	return tool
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

-- How the gadgets look: the models in Assets.Models.Gadgets (Flashbang, Smoke, Drone, Dropcam and the DropcamWheel, StimPistol with its StimSlide and StimCartridge, C4 and the C4Detonator, BearTrap (whole and shut) and its TrapBase and TrapJaw, FogCanister), each
-- one mesh. Made on the server for the tool and what is put down, and on the client for the loadout's picture.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- what stands in for one without a model, by item key: size and colour
local Looks = {
	Flash = { Vector3.new(0.6, 1, 0.6), Color3.fromRGB(230, 230, 235) },
	Drone = { Vector3.new(1.4, 0.5, 1.4), Color3.fromRGB(60, 175, 120) },
	C4 = { Vector3.new(1.2, 0.5, 0.9), Color3.fromRGB(200, 170, 90) },
	BearTrap = { Vector3.new(3.8, 0.4, 1.8), Color3.fromRGB(90, 80, 72) },
}

local GadgetLooks = {}

GadgetLooks.WHEEL = "RollingWheel" -- the tag of a wheel that turns as what it is on drives (WheelController)

-- How a body holds one (Tool.Grip), by model name, for those not simply held by the middle.
GadgetLooks.Grips = {
	-- its end in the palm
	C4 = CFrame.new(0.4, -0.1, 0.1, -0.282216, 0.928463, 0.241476, 0.188144, 0.300385, -0.935078, -0.940721, -0.218462, -0.259458),
	-- upright in the fist, the fingers round its grooves and the thumb over its button (as Shared/GadgetPose has our own)
	C4Detonator = CFrame.new(-0.163, -0.006, 0.006, -1, 0, 0, 0, -0.139173, -0.990268, 0, -0.990268, 0.139173),
	-- by one of its side handles
	Spike = CFrame.new(0.7, -0.07, 0, -0.340755, 0.93828, 0.059309, 0.340755, 0.182054, -0.922357, -0.876226, -0.294088, -0.381759),
	-- by one end, hanging from the hand
	BearTrap = CFrame.new(1.7, -0.45, 0, -0.340755, 0.93828, 0.059309, 0.340755, 0.182054, -0.922357, -0.876226, -0.294088, -0.381759),
} :: { [string]: CFrame }

-- A copy of the model called `name`, loose and touching nothing, or nil without one.
function GadgetLooks.model(name: string): MeshPart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = assets and assets:FindFirstChild("Models")
	local folder = models and models:FindFirstChild("Gadgets")
	local source = folder and folder:FindFirstChild(name)
	if not source or not source:IsA("MeshPart") then
		return nil
	end
	local copy = source:Clone()
	copy.Anchored = false
	copy.CanCollide = false
	copy.CanTouch = false
	copy.CanQuery = false
	copy.Massless = true
	return copy
end

-- The Stim Pistol (the ability Soothe): its body, named "gun" with the attachments a gun's has, its cartridge, named
-- "Mag", where it locks in, and its slide, named "Slide", with a SlideWeld like a gun's (not joined to anything yet).
-- Loose, for whoever asks to put in a hand. Nil without the models.
function GadgetLooks.stimPistol(): (MeshPart?, MeshPart?, MeshPart?)
	local body, cartridge = GadgetLooks.model("StimPistol"), GadgetLooks.model("StimCartridge")
	local at = body and body:FindFirstChild("Cartridge")
	if not body or not cartridge or not at or not at:IsA("Attachment") then
		return nil, nil, nil
	end
	body.Name, cartridge.Name = "gun", "Mag"
	cartridge.CFrame = body.CFrame * at.CFrame
	local slide = GadgetLooks.model("StimSlide")
	local rest = body:FindFirstChild("Slide")
	if slide and rest and rest:IsA("Attachment") then
		slide.Name = "Slide"
		slide.CFrame = body.CFrame * rest.CFrame
	end
	return body, cartridge, slide
end

-- Holds `wheel` where it is on `body`, by a weld each screen can turn (WheelController).
-- The coffin wall is COFFINS of its model side by side, every other one turned round. Puts number `which` of them in its place
-- in a wall of `size` whose foot's middle is at `foot`. They are never stretched: under a low ceiling they stand deeper.
GadgetLooks.COFFINS = 2
local COFFIN_STEP, COFFIN_HIGH = 9.6, 7.7 -- (each is 10 wide: they run into each other a little, so there is no gap)
function GadgetLooks.coffin(model: MeshPart, foot: CFrame, size: Vector3, which: number)
	local along = (which - (GadgetLooks.COFFINS + 1) / 2) * COFFIN_STEP
	local turn = CFrame.Angles(0, if which % 2 == 0 then math.pi else 0, 0)
	model.CFrame = foot * CFrame.new(along, math.min(size.Y - COFFIN_HIGH, 0), 0) * turn * CFrame.new(-model.PivotOffset.Position)
end

function GadgetLooks.axle(body: BasePart, wheel: BasePart)
	for _, child in wheel:GetChildren() do
		if child:IsA("WeldConstraint") then
			child:Destroy()
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "Axle"
	weld.Part0, weld.Part1 = body, wheel
	weld.C0 = body.CFrame:ToObjectSpace(wheel.CFrame)
	weld.Parent = wheel
	wheel.Anchored = false
	wheel.CanCollide = false
	wheel.CanQuery = false
	wheel.CanTouch = false
	wheel.Massless = true
	CollectionService:AddTag(wheel, GadgetLooks.WHEEL)
end

-- Welds the model called `name` onto `body`, `offset` from its middle. Returns it, or nil without one.
function GadgetLooks.fix(body: BasePart, name: string, offset: CFrame?): MeshPart?
	local copy = GadgetLooks.model(name)
	if copy then
		copy:PivotTo(body.CFrame * (offset or CFrame.identity))
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = body, copy
		weld.Parent = copy
		for _, piece in copy:GetDescendants() do
			if piece:IsA("BasePart") and string.find(string.lower(piece.Name), "wheel") then
				GadgetLooks.axle(body, piece) -- a wheel of its own, inside the model
			end
		end
		copy.Parent = body
	end
	return copy
end

-- A new part that looks like the gadget `item` ("Drone", "C4", ...), or nil.
function GadgetLooks.part(item: string): BasePart?
	local model = GadgetLooks.model(if item == "Flash" then "Flashbang" else item)
	if model then
		return model
	end
	local look = Looks[item]
	if not look then
		return nil
	end
	local part = Instance.new("Part")
	part.Size = look[1]
	part.Color = look[2]
	part.Material = Enum.Material.Metal
	part.CanCollide = false
	part.Massless = true
	return part
end

return GadgetLooks

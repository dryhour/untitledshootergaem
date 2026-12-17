-- The player's side of the abilities (TowerAbilities and AbilityService on the server decide everything).
-- Q or E takes an ability out like a gadget: the weapon goes away and an orb sits in the hand while its
-- aiming preview shows. The left button uses it (Scan: hold to charge, let go to send it), the right button,
-- the same key again or taking out a weapon puts it away. Soothe and Flame Armor go off on the key.
-- Also: the warp of a Voltage Rift, the Dropcam (E looks through it; then F drops it, G sets it off, the mouse
-- looks around and steers it), being scanned, and what the HUD says about each key.
-- While an ability is in use the player has the local attribute UsingAbility, and GunController won't fire.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("AbilityConfig"))
local Aim = require(Shared:WaitForChild("AbilityAim"))
local Lightning = require(Shared:WaitForChild("Lightning"))

local Controllers = script.Parent.Parent.Parent:WaitForChild("Controllers")
local MouseController = require(Controllers:WaitForChild("MouseController"))
local ViewmodelController = require(Controllers:WaitForChild("ViewmodelController"))

local player = Players.LocalPlayer

local NAMES = {
	Rift = "VOLTAGE RIFT",
	Shock = "SHOCK",
	FlameArmor = "FLAME ARMOR",
	WaterWall = "WATER WALL",
	Soothe = "SOOTHE",
	Crackers = "FIRE CRACKERS",
	Dropcam = "DROPCAM",
	Mud = "MUD PUDDLE",
	Scan = "SCAN",
	FlameWall = "FLAME WALL",
	Breach = "BREACH",
}
local INSTANT = { Soothe = true, FlameArmor = true } -- go off on the key, no orb
local OLD = { FlameWall = true, Breach = true } -- one use a charge; aimed only by where you look
local ORB_COLORS = {
	Rift = Color3.fromHex("00D9FF"),
	Shock = Color3.fromHex("FFE23D"),
	WaterWall = Color3.fromHex("33E6FF"),
	Crackers = Color3.fromHex("FF7829"),
	Dropcam = Color3.fromHex("36E4FF"),
	Mud = Color3.fromHex("976039"),
	Scan = Color3.fromHex("FF9D27"),
	FlameWall = Color3.fromRGB(255, 120, 30),
}
local GOOD = Color3.fromHex("33E6FF")
local BAD = Color3.fromRGB(255, 70, 70)
local MUD = Color3.fromHex("976039")
local SCAN_GUIDE = Color3.fromHex("FFD67A")
local SCAN_OUTLINE = Color3.fromHex("FF6045")
local HELD = CFrame.new(0.45, -0.85, -2) * CFrame.Angles(math.rad(12), math.rad(3), math.rad(-3)) -- the orb, in camera space
local RIGHT_HAND = ViewmodelController.gripPose(Vector3.new(0.5, 0.05, 0.05), Vector3.new(0.35, -0.6, 0.8), Vector3.new(-0.2, 1, 0.5))
local LEFT_HAND = ViewmodelController.gripPose(Vector3.new(-0.5, 0.05, 0.05), Vector3.new(-0.35, -0.6, 0.8), Vector3.new(0.2, 1, 0.5))
local LOOK_SPEED = 0.004 -- radians per pixel of mouse movement, in the Dropcam
local STEER_EVERY = 0.05

local AbilityAim = {}

local send: (...any) -> () = function() end

-- the ability in hand
type Held = { key: string, name: string, previous: Tool?, charging: number? }
local held: Held? = nil
local orbView: any = nil
local target: { any }? = nil -- what using it now would send, if it may go there
local preview: Folder? = nil
local nextArc = 0
local waitRelease = false -- the button that used it is still down
local warpingUntil = 0
local nudged: { [string]: number } = {} -- a key pressed while it can't be used: the HUD shows why, for a moment
local using = false
local useContext: InputContext

-- Dropcam
local cam: BasePart? = nil
local camMode: string? = nil
local camEnds: number? = nil
local viewing = false
local viewPrevious: Tool? = nil
local lensYaw = 0
local lookYaw, lookPitch = 0, 0
local sentYaw = 0
local nextSteer = 0
local overlay: ScreenGui? = nil
local camHint: ScreenGui? = nil
local lamps: { Frame } = {}
local timer: TextLabel? = nil
local viewContext: InputContext

-- being scanned
local scannedGui: ScreenGui? = nil
local scannedUntil = 0

local function living(): (Model?, Humanoid?, BasePart?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root or not head then
		return nil
	end
	return character, humanoid, root, head
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Bought (or paid for this round) and off cooldown.
local function ready(key: string): boolean
	local paid = ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0 or player:GetAttribute("Owned" .. key) == true
	return paid and now() >= ((player:GetAttribute("Cooldown" .. key) or 0) :: number)
end

-- Where an ability starts from, and which way.
local function aimRay(): (Vector3, Vector3)
	local camera = workspace.CurrentCamera
	local _, _, _, head = living()
	local origin = camera.CFrame.Position
	if head and (origin - head.Position).Magnitude > 6 then
		origin = head.Position
	end
	return origin, camera.CFrame.LookVector
end

local function playSound(name: string, volume: number, pitch: number)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local source = sounds and sounds:FindFirstChild(name, true)
	if source and source:IsA("Sound") then
		local copy = source:Clone()
		copy.Volume *= volume
		copy.PlaybackSpeed = pitch
		copy.Parent = workspace.CurrentCamera
		copy:Play()
		task.delay(3, copy.Destroy, copy)
	end
end

function AbilityAim.connect(fire: (...any) -> ())
	send = fire
end

function AbilityAim.handles(name: string?): boolean
	return name ~= nil and NAMES[name] ~= nil
end

---------------------------------------------------------------------
-- The preview, drawn only for us
---------------------------------------------------------------------
local function clearPreview()
	if preview then
		preview:Destroy()
		preview = nil
	end
	target = nil
end

local function ghost(props: { [string]: any }): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	new.Transparency = 0.35
	for key, value in props do
		(new :: any)[key] = value
	end
	new.Parent = preview
	return new
end

local function ring(at: Vector3, radius: number, color: Color3, transparency: number?)
	local anchor = ghost({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	local adorn = Instance.new("CylinderHandleAdornment")
	adorn.Adornee = anchor
	adorn.Radius = radius
	adorn.InnerRadius = math.max(radius - 0.3, 0)
	adorn.Height = 0.06
	adorn.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	adorn.Color3 = color
	adorn.Transparency = transparency or 0.3
	adorn.Parent = anchor
end

local function disc(at: Vector3, normal: Vector3, radius: number, color: Color3)
	ghost({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, radius * 2, radius * 2),
		CFrame = CFrame.lookAlong(at + normal * 0.05, normal) * CFrame.Angles(0, math.pi / 2, 0),
		Color = color,
	})
end

local function label(at: Vector3, text: string)
	local holder = ghost({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at + Vector3.yAxis * 1.5), Transparency = 1 })
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(140, 24)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	local words = Instance.new("TextLabel")
	words.Size = UDim2.fromScale(1, 1)
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.GothamBold
	words.TextScaled = true
	words.TextColor3 = BAD
	words.TextStrokeTransparency = 0.3
	words.Text = text
	words.Parent = board
	board.Parent = holder
end

-- A red X on the floor where it can't go.
local function crossed(at: Vector3, why: string)
	for _, angle in { 45, -45 } do
		ghost({ Size = Vector3.new(0.25, 0.06, 2.4), CFrame = CFrame.new(at + Vector3.yAxis * 0.06) * CFrame.Angles(0, math.rad(angle), 0), Color = BAD })
	end
	label(at, why)
end

-- Rebuilds the preview for this frame; sets `target` when using it now would work.
local function drawPreview(name: string)
	clearPreview()
	local _, humanoid, root, head = living()
	if not root or not head then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "AbilityPreview"
	folder.Parent = workspace.CurrentCamera
	preview = folder
	local origin, direction = aimRay()
	local feet = Aim.feet(root, humanoid)

	if name == "Rift" then
		local spot = Aim.riftPick(origin, direction)
		local ok, why, landing = Aim.riftCheck(feet, spot)
		if ok and landing then
			local params = Aim.params()
			local seen = workspace:Raycast(head.Position, landing + Vector3.yAxis * 2.5 - head.Position, params) == nil
				or workspace:Raycast(head.Position, landing + Vector3.yAxis * 4.5 - head.Position, params) == nil
			if not seen then
				ok, why = false, "NOT IN SIGHT"
			end
		end
		ring(feet + Vector3.yAxis * 0.05, Config.Rift.Range, GOOD, 0.75) -- how far it reaches
		local at = landing or spot
		if at then
			disc(at, Vector3.yAxis, 1.4, if ok then GOOD else BAD)
			ghost({ Size = Vector3.new(0.12, 5, 0.12), CFrame = CFrame.new(at + Vector3.yAxis * 2.5), Color = if ok then GOOD else BAD, Transparency = 0.6 })
			if not ok and why then
				label(at, why)
			end
			-- little arcs jump from the hand toward the marker
			local hand = (player.Character :: Model):FindFirstChild("RightHand") :: BasePart?
			if hand and os.clock() >= nextArc then
				nextArc = os.clock() + 0.2 + math.random() * 0.25
				local toward = (at - hand.Position)
				if toward.Magnitude > 1 then
					Lightning.bolt(folder, hand.Position, hand.Position + toward.Unit * math.min(3, toward.Magnitude), { color = GOOD, width = 0.04, life = 0.06, pieces = 4, jag = 0.4 })
				end
			end
		end
		target = if ok then { landing } else nil
	elseif name == "Shock" then
		local hit = Aim.wall(origin, direction, Config.Shock.Reach)
		if hit then
			disc(hit.Position, hit.Normal, 0.5, Color3.fromHex("FFE23D"))
			local ground = Aim.below(hit.Position, 40)
			if ground then
				ring(ground.Position + Vector3.yAxis * 0.05, Config.Shock.Radius, Color3.fromHex("FFAA22"), 0.6)
			end
			target = { origin, direction }
		else
			local miss = workspace:Raycast(origin, direction * Config.Shock.Reach, Aim.params())
			if miss then
				disc(miss.Position, miss.Normal, 0.5, BAD)
				label(miss.Position, "NOT A WALL")
			end
		end
	elseif name == "Crackers" then
		local landing, floor = Aim.floorPick(origin, direction, Config.Crackers.Reach)
		local ok = floor and Aim.floorAt(landing) ~= nil
		local path = Aim.arc(origin, landing)
		for i = 3, 18 do
			ghost({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.22, CFrame = CFrame.new(path(i / 18)), Color = if ok then Color3.fromHex("FF7829") else BAD })
		end
		ring(landing + Vector3.yAxis * 0.05, Config.Crackers.Radius, if ok then Color3.fromHex("FF7829") else BAD, 0.4)
		if not ok then
			label(landing, "NO FLOOR")
		end
		target = if ok then { origin, landing } else nil
	elseif name == "WaterWall" then
		local level = Aim.flat(direction)
		if level then
			local ground = Aim.below(feet + Vector3.yAxis * 0.5, 4)
			local base = (if ground then ground.Position else feet) + level * 1
			local length = Config.WaterWall.Length
			ghost({ Size = Vector3.new(0.3, 0.08, length), CFrame = CFrame.lookAlong(base + level * length / 2 + Vector3.yAxis * 0.06, level), Color = GOOD })
			ghost({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.2, CFrame = CFrame.new(base + level * length + Vector3.yAxis * 0.4), Color = Color3.fromHex("E5FCFF") })
			target = { origin, direction }
		end
	elseif name == "Dropcam" then
		local hit = Aim.wall(origin, direction, Config.Dropcam.Reach)
		if hit then
			local mount = Aim.mount(hit)
			ghost({ Size = Vector3.new(0.9, 0.8, 0.7), CFrame = mount, Color = Color3.fromHex("36E4FF"), Transparency = 0.5 })
			local below = Aim.below(mount.Position, 80)
			if below then
				disc(below.Position, below.Normal, 0.6, Color3.fromHex("B18AFF")) -- where it will land
				ghost({ Size = Vector3.new(0.05, (mount.Position - below.Position).Magnitude, 0.05), CFrame = CFrame.new((mount.Position + below.Position) / 2), Color = Color3.fromHex("B18AFF"), Transparency = 0.7 })
			end
			target = { origin, direction }
		else
			local miss = workspace:Raycast(origin, direction * Config.Dropcam.Reach, Aim.params())
			if miss then
				disc(miss.Position, miss.Normal, 0.4, BAD)
				label(miss.Position, "NOT A WALL")
			end
		end
	elseif name == "Mud" then
		local points, floor, why = Aim.mudPath(origin, direction)
		for i = 3, #points, 2 do
			ghost({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.2, CFrame = CFrame.new(points[i]), Color = if floor then MUD else BAD })
		end
		if floor then
			local at = floor.Position
			disc(at, Vector3.yAxis, 0.6, MUD)
			-- the splash area, stopping at the platform's edges
			local params = Aim.params()
			local radius = Config.Mud.Radius
			for i = 1, 40 do
				local angle = (i / 40) * math.pi * 2
				local spot = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
				local under = workspace:Raycast(spot + Vector3.yAxis, Vector3.yAxis * -2, params)
				if under and math.abs(under.Position.Y - at.Y) < 1 then
					ghost({ Size = Vector3.new(0.25, 0.06, radius * 0.17), CFrame = CFrame.lookAlong(under.Position + Vector3.yAxis * 0.05, Vector3.new(-math.sin(angle), 0, math.cos(angle))), Color = MUD, Transparency = 0.2 })
				end
			end
			target = { origin, direction }
		else
			crossed(points[#points], why or "NO LANDING")
		end
	elseif name == "Scan" then
		local level = Aim.flat(direction)
		if level then
			local charging = held and held.charging
			local range = if charging then Aim.scanRange(os.clock() - charging) else Config.Scan.MinRange
			local right = level:Cross(Vector3.yAxis).Unit
			local base = feet + Vector3.yAxis * 0.08
			for _, side in { -1, 1 } do
				ghost({ Size = Vector3.new(0.15, 0.06, range), CFrame = CFrame.lookAlong(base + level * range / 2 + right * side * Config.Scan.Width / 2, level), Color = SCAN_GUIDE, Transparency = 0.2 })
			end
			ghost({ Size = Vector3.new(Config.Scan.Width, 0.06, 0.15), CFrame = CFrame.lookAlong(base + level * range, level), Color = SCAN_GUIDE, Transparency = 0.4 })
			target = { origin, direction }
		end
	end
end

---------------------------------------------------------------------
-- Taking it out, using it, putting it away
---------------------------------------------------------------------
local function putAway(restore: boolean)
	local was = held
	held = nil
	clearPreview()
	if orbView then
		ViewmodelController:destroy(orbView)
		orbView = nil
	end
	useContext.Enabled = false
	-- back to the weapon it was out instead of
	local _, humanoid = living()
	local backpack = player:FindFirstChildOfClass("Backpack")
	if restore and was and was.previous and humanoid and was.previous.Parent == backpack then
		humanoid:EquipTool(was.previous)
	end
end

local function cancel(restore: boolean)
	if held then
		send("cast", held.key, "cancel")
	end
	putAway(restore)
end

local function takeOut(key: string, name: string, previous: Tool?)
	local character, humanoid = living()
	if not character or not humanoid then
		return
	end
	held = { key = key, name = name, previous = previous or character:FindFirstChildOfClass("Tool") }
	humanoid:UnequipTools()
	-- our own orb, in front of the camera
	local tool = Instance.new("Tool")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Ball
	handle.Size = Vector3.one * 0.7
	handle.Material = Enum.Material.Neon
	handle.Color = ORB_COLORS[name] or Color3.new(1, 1, 1)
	handle.Parent = tool
	orbView = ViewmodelController:buildItem(tool, handle, 1, RIGHT_HAND, LEFT_HAND)
	tool:Destroy()
	useContext.Enabled = true
	send("cast", key, "equip")
end

-- Used: the weapon comes back, but doesn't fire until the button has come up.
local function finish()
	waitRelease = true
	putAway(true)
end

local function usePressed()
	local current = held
	if not current or MouseController.free then
		return
	end
	if current.name == "Scan" then
		current.charging = os.clock() -- let go to send it
		return
	end
	if OLD[current.name] then
		local origin, direction = aimRay()
		send("cast", current.key, "use", origin, direction)
		finish()
		return
	end
	drawPreview(current.name)
	local chosen = target
	if not chosen then
		return -- nowhere it can go: it stays in hand, nothing spent
	end
	send("cast", current.key, "use", chosen[1], chosen[2])
	finish()
end

local function useReleased()
	local current = held
	if not current or not current.charging then
		return
	end
	local origin, direction = aimRay()
	send("cast", current.key, "use", origin, direction, os.clock() - current.charging)
	finish()
end

local setViewing: (boolean) -> () -- below, with the Dropcam

-- Q or E went down. Returns false when it isn't an ability, for AbilityController to deal with.
function AbilityAim.press(key: string): boolean
	local name = player:GetAttribute("Ability" .. key) :: string?
	if not name or not NAMES[name] then
		return false
	end
	if not living() then
		return true
	end
	-- the key works what is already out
	if name == "Dropcam" and cam then
		setViewing(not viewing)
		return true
	end
	if name == "WaterWall" and player:GetAttribute("WaterLeft") ~= nil then
		send("cast", key, "toggle")
		return true
	end
	if held and held.key == key then
		cancel(true) -- the same key again puts it away
		return true
	end
	if not ready(key) then
		nudged[key] = os.clock() + 0.8
		return true
	end
	if INSTANT[name] then
		send("cast", key, "use")
		return true
	end
	-- from one ability straight to the other: the weapon to go back to stays the same
	local previous = nil
	if held then
		previous = held.previous
		cancel(false)
	end
	takeOut(key, name, previous)
	return true
end

-- Nothing to do when Q or E comes up any more; kept for AbilityController.
function AbilityAim.release(_key: string) end

---------------------------------------------------------------------
-- Voltage Rift: the trip itself
---------------------------------------------------------------------
function AbilityAim.warp(_self, seconds: number, _from: Vector3, _to: Vector3)
	warpingUntil = os.clock() + seconds + Config.Rift.Recover + 0.1
	local camera = workspace.CurrentCamera
	local normal = camera.FieldOfView
	-- the world goes dark blue and the view widens
	local tint = Instance.new("ColorCorrectionEffect")
	tint.TintColor = Color3.fromRGB(150, 175, 255)
	tint.Brightness = -0.12
	tint.Saturation = -0.4
	tint.Contrast = 0.15
	tint.Parent = camera
	TweenService:Create(camera, TweenInfo.new(math.max(seconds * 0.5, 0.1)), { FieldOfView = Config.Rift.Fov }):Play()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Warp"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Parent = player:WaitForChild("PlayerGui")
	-- white streaks race past
	for _ = 1, 22 do
		local angle = math.random() * math.pi * 2
		local streak = Instance.new("Frame")
		streak.AnchorPoint = Vector2.new(0.5, 0.5)
		streak.BorderSizePixel = 0
		streak.BackgroundColor3 = Color3.new(1, 1, 1)
		streak.BackgroundTransparency = 0.3
		streak.Size = UDim2.fromOffset(math.random(60, 160), 2)
		streak.Rotation = math.deg(angle)
		local out = 0.08 + math.random() * 0.1
		streak.Position = UDim2.fromScale(0.5 + math.cos(angle) * out, 0.5 + math.sin(angle) * out)
		streak.Parent = gui
		TweenService:Create(streak, TweenInfo.new(seconds * (0.6 + math.random() * 0.4), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.8, 0.5 + math.sin(angle) * 0.8),
			BackgroundTransparency = 1,
		}):Play()
	end
	-- arcs crackle around the edges of the screen
	local arcs = {}
	for _ = 1, 10 do
		local arc = Instance.new("Frame")
		arc.AnchorPoint = Vector2.new(0.5, 0.5)
		arc.BorderSizePixel = 0
		arc.BackgroundColor3 = Color3.fromHex("00D9FF")
		arc.Parent = gui
		table.insert(arcs, arc)
	end
	local running = true
	task.spawn(function()
		while running do
			for _, arc in arcs do
				local edge = math.random(1, 4)
				local along = math.random()
				local x = if edge == 1 then 0.02 elseif edge == 2 then 0.98 else along
				local y = if edge == 3 then 0.03 elseif edge == 4 then 0.97 else along
				arc.Position = UDim2.fromScale(x, y)
				arc.Size = UDim2.fromOffset(math.random(30, 90), 3)
				arc.Rotation = math.random(0, 180)
				arc.BackgroundTransparency = math.random() * 0.5
			end
			task.wait(0.05)
		end
	end)
	task.delay(seconds + 0.1, function()
		running = false
		gui:Destroy()
		TweenService:Create(camera, TweenInfo.new(0.25), { FieldOfView = normal }):Play()
		local fade = TweenService:Create(tint, TweenInfo.new(0.25), { Brightness = 0, Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) })
		fade:Play()
		fade.Completed:Once(function()
			tint:Destroy()
		end)
	end)
end

---------------------------------------------------------------------
-- Dropcam: looking through it
---------------------------------------------------------------------
local function text(parent: Instance, size: UDim2, position: UDim2, font: Enum.Font, textSize: number, color: Color3, align: Enum.TextXAlignment): TextLabel
	local new = Instance.new("TextLabel")
	new.Size = size
	new.Position = position
	new.BackgroundTransparency = 1
	new.Font = font
	new.TextSize = textSize
	new.TextXAlignment = align
	new.TextColor3 = color
	new.TextStrokeTransparency = 0.5
	new.Text = ""
	new.Parent = parent
	return new
end

local function buildOverlay()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DropcamFeed"
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	local border = Instance.new("Frame")
	border.Size = UDim2.new(1, -16, 1, -16)
	border.Position = UDim2.fromOffset(8, 8)
	border.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("36E4FF")
	stroke.Thickness = 4
	stroke.Parent = border
	border.Parent = gui
	local title = text(gui, UDim2.fromOffset(300, 26), UDim2.fromOffset(24, 20), Enum.Font.GothamBold, 20, Color3.fromHex("36E4FF"), Enum.TextXAlignment.Left)
	title.Name = "Title"
	timer = text(gui, UDim2.fromOffset(200, 26), UDim2.new(1, -224, 0, 20), Enum.Font.GothamBold, 20, Color3.fromHex("B18AFF"), Enum.TextXAlignment.Right)
	for i = 1, 4 do
		local lamp = Instance.new("Frame")
		lamp.Size = UDim2.fromOffset(14, 14)
		lamp.Position = UDim2.new(0.5, (i - 2.5) * 24 - 7, 1, -44)
		lamp.BackgroundColor3 = Color3.fromHex("B18AFF")
		lamp.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = lamp
		lamp.Parent = gui
		table.insert(lamps, lamp)
	end
	-- the controls, along the bottom
	local hint = text(gui, UDim2.fromOffset(700, 24), UDim2.new(0.5, -350, 1, -84), Enum.Font.GothamBold, 18, Color3.new(1, 1, 1), Enum.TextXAlignment.Center)
	hint.Name = "Hint"
	gui.Parent = player:WaitForChild("PlayerGui")
	overlay = gui
	-- while one is out and we aren't looking through it
	local small = Instance.new("ScreenGui")
	small.Name = "DropcamHint"
	small.Enabled = false
	small.ResetOnSpawn = false
	local words = text(small, UDim2.fromOffset(400, 22), UDim2.new(0.5, -200, 1, -150), Enum.Font.GothamBold, 16, Color3.fromHex("36E4FF"), Enum.TextXAlignment.Center)
	words.Name = "Words"
	small.Parent = player:WaitForChild("PlayerGui")
	camHint = small
end

local function lookAt(cframe: CFrame): (number, number)
	local look = cframe.LookVector
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function camKey(): string?
	for _, key in { "Q", "E" } do
		if player:GetAttribute("Ability" .. key) == "Dropcam" then
			return key
		end
	end
	return nil
end

setViewing = function(on: boolean)
	if viewing == on or (on and not cam) then
		return
	end
	viewing = on
	local camera = workspace.CurrentCamera
	local character, humanoid, root = living()
	if on then
		cancel(false)
		viewPrevious = character and character:FindFirstChildOfClass("Tool")
		camera.CameraType = Enum.CameraType.Scriptable
		if humanoid then
			humanoid:UnequipTools()
		end
		if root then
			root:SetAttribute("Busy", true) -- the character stays where it is
		end
		-- start out looking the way the lens faces
		lensYaw = lookAt((cam :: BasePart).CFrame)
		lookYaw, lookPitch = lensYaw, 0
		sentYaw = lookYaw
	else
		camera.CameraType = Enum.CameraType.Custom
		if root then
			root:SetAttribute("Busy", nil)
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if humanoid and viewPrevious and viewPrevious.Parent == backpack then
			humanoid:EquipTool(viewPrevious)
		end
		viewPrevious = nil
	end
	viewContext.Enabled = on
	if overlay then
		overlay.Enabled = on
	end
end

-- Called by AbilityService (through AbilityController): our Dropcam is `mode`, or gone with nil.
function AbilityAim.dropcam(_self, part: BasePart?, mode: string?, ends: number?)
	cam, camMode, camEnds = part, mode, ends
	if not part then
		setViewing(false)
	elseif mode == "falling" or mode == "driving" then
		setViewing(true) -- dropped: the view goes with it
	end
end

local function updateFeed()
	local part = cam
	if camHint then
		camHint.Enabled = part ~= nil and not viewing
		local words = camHint:FindFirstChild("Words") :: TextLabel
		words.Text = `{camKey() or "E"}  LOOK THROUGH DROPCAM`
	end
	if not viewing or not part then
		return
	end
	if not part.Parent then
		setViewing(false)
		return
	end
	local camera = workspace.CurrentCamera
	part.LocalTransparencyModifier = 1
	for _, child in part:GetChildren() do
		if child:IsA("BasePart") then
			child.LocalTransparencyModifier = 1
		end
	end
	-- look around with the mouse, as normal
	if not MouseController.free then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		local mouse = UserInputService:GetMouseDelta()
		lookYaw -= mouse.X * LOOK_SPEED
		lookPitch = math.clamp(lookPitch - mouse.Y * LOOK_SPEED, -1.35, 1.35)
	end
	if camMode == "mounted" then
		-- it can't see through the wall behind it
		local turn = (lookYaw - lensYaw + math.pi) % (2 * math.pi) - math.pi
		lookYaw = lensYaw + math.clamp(turn, -1.75, 1.75)
		camera.CFrame = CFrame.new(part.Position + part.CFrame.LookVector * 0.35) * CFrame.fromOrientation(lookPitch, lookYaw, 0)
	else
		-- it drives on by itself, turning to where we look
		camera.CFrame = CFrame.new(part.Position + Vector3.yAxis * 0.35) * CFrame.fromOrientation(lookPitch, lookYaw, 0)
		if os.clock() >= nextSteer and math.abs(lookYaw - sentYaw) > 0.005 then
			nextSteer = os.clock() + STEER_EVERY
			sentYaw = lookYaw
			send("drive", lookYaw)
		end
	end
	if overlay then
		local title = overlay:FindFirstChild("Title") :: TextLabel
		local hint = overlay:FindFirstChild("Hint") :: TextLabel
		local key = camKey() or "E"
		local left = if camEnds then camEnds - now() else nil
		title.Text = if camMode == "mounted" then "DROPCAM  ·  WALL" else "DROPCAM  ·  DRONE"
		hint.Text = if camMode == "mounted"
			then `MOUSE  look      F  drop      G  detonate      {key}  leave`
			else `MOUSE  steer      G  detonate      {key}  leave`
		if timer then
			timer.Text = if left then string.format("%.1f", math.max(left, 0)) else ""
		end
		for i, lamp in lamps do
			lamp.Visible = left ~= nil
			if left then
				local lit = if left > 1 then i <= math.ceil(left / (Config.Dropcam.Fuse / 4)) else i == 1 and math.floor(os.clock() * 8) % 2 == 0
				lamp.BackgroundColor3 = if left > 1 then Color3.fromHex("B18AFF") else Color3.fromHex("FFB12E")
				lamp.BackgroundTransparency = if lit then 0 else 0.8
			end
		end
	end
end

---------------------------------------------------------------------
-- Scan: someone it caught, and being caught
---------------------------------------------------------------------
-- Called by AbilityService: our side's scan caught `character` moving. A live outline, through walls.
function AbilityAim.scanned(_self, character: Model?, seconds: number)
	if not character or not character.Parent then
		return
	end
	local old = character:FindFirstChild("ScanOutline")
	if old then
		old:Destroy()
	end
	local outline = Instance.new("Highlight")
	outline.Name = "ScanOutline"
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	outline.FillColor = SCAN_OUTLINE
	outline.FillTransparency = 0.85
	outline.OutlineColor = SCAN_OUTLINE
	outline.OutlineTransparency = 0
	outline.Parent = character
	-- a double ping
	playSound("BombTick", 0.7, 2.2)
	task.delay(0.12, playSound, "BombTick", 0.7, 2.6)
	task.delay(seconds, function()
		if outline.Parent then
			local fade = TweenService:Create(outline, TweenInfo.new(0.3), { OutlineTransparency = 1, FillTransparency = 1 })
			fade:Play()
			fade.Completed:Once(function()
				outline:Destroy()
			end)
		end
	end)
end

-- Called by AbilityService: an enemy scan caught us.
function AbilityAim.scannedMe(_self, seconds: number)
	scannedUntil = os.clock() + seconds
	playSound("BombTick", 0.6, 1.4)
end

local function buildScanned()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Scanned"
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	local words = text(gui, UDim2.fromOffset(300, 30), UDim2.new(0.5, -150, 0, 120), Enum.Font.GothamBlack, 26, SCAN_OUTLINE, Enum.TextXAlignment.Center)
	words.Name = "Words"
	gui.Parent = player:WaitForChild("PlayerGui")
	scannedGui = gui
end

---------------------------------------------------------------------
-- The HUD's words for a key
---------------------------------------------------------------------
function AbilityAim.label(key: string): string?
	local name = player:GetAttribute("Ability" .. key) :: string?
	if not name or not NAMES[name] then
		return nil
	end
	local textNow = `{key} {NAMES[name]}`
	local paid = ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0 or player:GetAttribute("Owned" .. key) == true
	local wait = ((player:GetAttribute("Cooldown" .. key) or 0) :: number) - now()
	if held and held.key == key then
		textNow = `[{textNow}]` -- in hand
		if held.charging then
			textNow ..= ` {math.floor(Aim.scanRange(os.clock() - held.charging))}/{Config.Scan.MaxRange}`
		end
	elseif name == "WaterWall" and player:GetAttribute("WaterLeft") ~= nil then
		textNow ..= string.format(" WATER %.1fs", player:GetAttribute("WaterLeft") :: number)
	elseif name == "Dropcam" and player:GetAttribute("Dropcam") then
		textNow ..= " " .. string.upper(player:GetAttribute("Dropcam") :: string)
	elseif not paid then
		textNow ..= " x0"
	elseif wait > 0 then
		textNow ..= ` {math.ceil(wait)}s`
	else
		textNow ..= " READY"
	end
	if name == "FlameArmor" then
		local character = player.Character
		local untilTime = character and character:GetAttribute("FlameArmorUntil")
		if character and character:GetAttribute("FlameArmor") and type(untilTime) == "number" then
			textNow ..= ` (ON {math.max(math.ceil(untilTime - now()), 0)}s)`
		end
	end
	if (nudged[key] or 0) > os.clock() then
		textNow = `>> {textNow} <<` -- pressed while it can't be used
	end
	return textNow
end

---------------------------------------------------------------------
local function action(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	for _, code in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = code.Name
		binding.KeyCode = code
		binding.Parent = new
	end
	new.Parent = context
	return new
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		putAway(false)
		setViewing(false)
	end)
	-- taking out a weapon puts the ability away; looking away from the Dropcam too
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			if held then
				cancel(false)
			end
			if viewing then
				viewPrevious = nil
				setViewing(false)
			end
		end
	end)
end

function AbilityAim.start(_self)
	buildOverlay()
	buildScanned()

	-- with an ability in hand: the left button uses it, the right puts it away. Above the guns, and they
	-- don't get these buttons while it is out.
	useContext = Instance.new("InputContext")
	useContext.Name = "AbilityInHand"
	useContext.Priority = 2000
	useContext.Sink = true
	useContext.Enabled = false
	local use = action(useContext, "Use", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 })
	use.Pressed:Connect(usePressed)
	use.Released:Connect(useReleased)
	action(useContext, "PutAway", { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 }).Pressed:Connect(function()
		if held and not MouseController.free then
			cancel(true)
		end
	end)
	useContext.Parent = script

	-- looking through the Dropcam: E leaves, F drops it, G sets it off. Above everything else, so F and G
	-- don't pick up or drop a weapon meanwhile.
	viewContext = Instance.new("InputContext")
	viewContext.Name = "DropcamView"
	viewContext.Priority = 3000
	viewContext.Sink = true
	viewContext.Enabled = false
	for key, code in { Q = Enum.KeyCode.Q, E = Enum.KeyCode.E } do
		action(viewContext, "Leave" .. key, { code }).Pressed:Connect(function()
			if camKey() == key then
				setViewing(false)
			end
		end)
	end
	action(viewContext, "Drop", { Enum.KeyCode.F, Enum.KeyCode.ButtonX }).Pressed:Connect(function()
		local key = camKey()
		if key and cam and camMode == "mounted" then
			send("cast", key, "drop")
		end
	end)
	action(viewContext, "Detonate", { Enum.KeyCode.G, Enum.KeyCode.ButtonB }).Pressed:Connect(function()
		local key = camKey()
		if key and cam then
			send("cast", key, "blow")
		end
	end)
	viewContext.Parent = script

	player.CharacterAdded:Connect(function(character)
		putAway(false)
		waitRelease = false
		viewPrevious = nil
		setViewing(false)
		watch(character)
	end)
	if player.Character then
		task.spawn(watch, player.Character)
	end

	RunService:BindToRenderStep("AbilityAim", Enum.RenderPriority.Camera.Value + 45, function()
		local current = held
		if current then
			if not living() then
				putAway(false)
			else
				drawPreview(current.name)
				if orbView then
					ViewmodelController:pivotTo(orbView, workspace.CurrentCamera.CFrame * HELD)
				end
			end
		end
		-- everyone else sees the orb in our hand; we see the one in front of the camera
		local character = player.Character
		local orb = character and character:FindFirstChild("AbilityOrb") :: BasePart?
		if orb then
			orb.LocalTransparencyModifier = 1
		end
		-- the button that used it has to come up before the gun fires
		if waitRelease and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2) then
			waitRelease = false
		end
		local busy = held ~= nil or waitRelease or viewing or os.clock() < warpingUntil
		if busy ~= using then
			using = busy
			player:SetAttribute("UsingAbility", busy or nil)
		end
		if scannedGui then
			local left = scannedUntil - os.clock()
			scannedGui.Enabled = left > 0
			if left > 0 then
				(scannedGui:FindFirstChild("Words") :: TextLabel).Text = string.format("SCANNED  %.1f", left)
			end
		end
		updateFeed()
	end)
end

return AbilityAim

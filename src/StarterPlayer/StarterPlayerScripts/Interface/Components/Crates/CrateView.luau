-- A crate in 3D, wrapped in its picture, on a see-through background. CrateView.new(crate, props) returns
-- { frame, open }: open(seconds) shakes it and then throws its lid off (yields).
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)

local CrateView = {}

local BODY = Vector3.new(3.4, 1.7, 2.2)
local LID = Vector3.new(3.5, 0.5, 2.3)
local BAR = 0.22 -- how thick the metal edges are
local METAL = Color3.fromRGB(38, 40, 45)
local LID_AT = CFrame.new(0, (BODY.Y + LID.Y) / 2, 0)

local function box(size: Vector3, color: Color3, at: CFrame, parent: Instance): Part
	return New "Part" { Size = size, Color = color, CFrame = at, Anchored = true, Material = Enum.Material.SmoothPlastic, Parent = parent }
end

local function wrap(part: Part, image: string)
	for _, face in Enum.NormalId:GetEnumItems() do
		New "Decal" { Texture = image, Face = face, Parent = part }
	end
end

function CrateView.new(crate: any, props: { [string]: any })
	local frame = New "ViewportFrame" {
		Name = "Crate",
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 175),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -1.5, -1),
	}
	for key, value in props do
		frame[key] = value
	end
	local whole = New "Model" { Parent = frame }
	local lid = New "Model" { Parent = whole }

	wrap(box(BODY, crate.Color, CFrame.new(), whole), crate.Image)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(Vector3.new(BAR, BODY.Y + 0.04, BAR), METAL, CFrame.new(x * BODY.X / 2, 0, z * BODY.Z / 2), whole)
		end
	end
	box(Vector3.new(BODY.X + BAR, BAR, BODY.Z + BAR), METAL, CFrame.new(0, -BODY.Y / 2, 0), whole)

	local top = box(LID, crate.Color, LID_AT, lid)
	wrap(top, crate.Image)
	box(Vector3.new(LID.X + 0.06, BAR, LID.Z + 0.06), METAL, LID_AT * CFrame.new(0, -LID.Y / 2, 0), lid)
	box(Vector3.new(0.6, 0.55, 0.16), METAL, LID_AT * CFrame.new(0, -LID.Y / 2, -LID.Z / 2), lid) -- the latch
	lid.PrimaryPart = top

	local camera = New "Camera" { FieldOfView = 30, CFrame = CFrame.lookAt(Vector3.new(4.2, 3.6, -7.2), Vector3.new(0, 0.2, 0)), Parent = frame }
	frame.CurrentCamera = camera

	local view = { frame = frame }

	function view.open(seconds: number)
		local start = os.clock()
		while os.clock() - start < seconds do
			local amount = (os.clock() - start) / seconds -- harder and harder
			local turn = math.sin(os.clock() * 45) * 0.07 * amount
			whole:PivotTo(CFrame.Angles(0, turn / 2, turn))
			task.wait()
			if not frame.Parent then
				return
			end
		end
		whole:PivotTo(CFrame.new())
		local value = New "CFrameValue" { Value = lid:GetPivot() }
		value.Changed:Connect(function(at)
			lid:PivotTo(at)
		end)
		local fly = TweenService:Create(value, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Value = LID_AT * CFrame.new(-0.6, 3.2, 0.8) * CFrame.Angles(math.rad(-50), 0, math.rad(35)),
		})
		fly:Play()
		fly.Completed:Wait()
		value:Destroy()
	end

	return view
end

return CrateView

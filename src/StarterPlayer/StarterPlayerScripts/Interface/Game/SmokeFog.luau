-- The grey that fills the view inside a smoke cloud (SmokeController).
local Players = game:GetService("Players")

local SmokeFog = {}

local fog: Frame

local built = false
local function build()
	if built then
		return
	end
	built = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "SmokeHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -2 -- behind the gun in hand
	fog = Instance.new("Frame")
	fog.Name = "Fog"
	fog.Size = UDim2.fromScale(1, 1)
	fog.BorderSizePixel = 0
	fog.Visible = false
	fog.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- `thickness` 0 is clear, 1 hides everything.
function SmokeFog.set(thickness: number, color: Color3)
	build()
	fog.Visible = thickness > 0
	fog.BackgroundColor3 = color
	fog.BackgroundTransparency = 1 - thickness
end

function SmokeFog.init(_self)
	build()
end

return SmokeFog

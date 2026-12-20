-- A picture of a model (a gun, an attachment), from the side, as a white silhouette.
--   view.set(model, name, aspect): shows a copy of it; the same `name` again changes nothing, nil clears it.
--   `aspect` is the picture's width over its height.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.New)
local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))

local ModelView = {}

-- Makes every part in `view` plain white.
function ModelView.whiten(view: Instance, material: Enum.Material)
	for _, item in view:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = Color3.fromRGB(248, 248, 248)
			item.Material = material
			item.Transparency = if item.Transparency < 1 then 0 else 1
			if item:IsA("MeshPart") then
				item.TextureID = ""
			elseif item:IsA("PartOperation") then
				item.UsePartColor = true -- or it keeps the colours it was made out of
			end
		elseif item:IsA("SurfaceAppearance") or item:IsA("Texture") or item:IsA("Decal") then
			item:Destroy()
		end
	end
end

function ModelView.new(aspect: number, spec: { [any]: any })
	spec.Ambient = Color3.fromRGB(165, 165, 170)
	spec.LightColor = Color3.new(1, 1, 1)
	spec.LightDirection = Vector3.new(-0.3, -1, 0.5)
	local frame: ViewportFrame = New "ViewportFrame" (spec)
	local shown: string? = nil
	local function set(model: Instance?, name: string?)
		local key = if model then name else nil
		if key == shown then
			return
		end
		shown = key
		frame:ClearAllChildren()
		if model then
			UI.frameModel(frame, model, aspect)
			ModelView.whiten(frame, Enum.Material.Neon)
		end
	end
	return { frame = frame, set = set }
end

return ModelView

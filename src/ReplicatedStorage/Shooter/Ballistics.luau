-- Shared bullet raycast, used by the client (prediction) and the server (the real hit).
local Ballistics = {}

-- Casts a bullet. Hats and held tools don't stop bullets.
function Ballistics.cast(origin: Vector3, direction: Vector3, range: number, ignore: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	for _ = 1, 8 do
		local result = workspace:Raycast(origin, direction * range, params)
		if not result then
			return nil
		end
		local skip = result.Instance:FindFirstAncestorOfClass("Accessory") or result.Instance:FindFirstAncestorOfClass("Tool")
		if not skip then
			return result
		end
		params:AddToFilter(skip)
	end
	return nil
end

function Ballistics.humanoidFromPart(part: Instance): (Humanoid?, Model?)
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			return humanoid, model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

-- "Head", "Limb" or "Body"; works for R6 and R15 part names.
function Ballistics.zone(part: Instance): string
	local name = part.Name
	if name == "Head" then
		return "Head"
	end
	if name:find("Arm") or name:find("Leg") or name:find("Hand") or name:find("Foot") then
		return "Limb"
	end
	return "Body"
end

return Ballistics

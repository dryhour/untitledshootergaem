-- The other side's fire burns blue on our screen, ours and our teammates' orange, so each screen colours it for
-- itself: who it belongs to is told by id (a bot's is below zero, see Bodies). The blue pictures are the orange ones
-- with their red and blue swapped (art/vfx/blue.py), and so are the colours; smoke stays as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = require(script.Parent:WaitForChild("Bodies"))

local BLUE = { -- each fire picture's blue one
	["rbxassetid://72076577821256"] = "rbxassetid://96040202376144",
	["rbxassetid://102250054586428"] = "rbxassetid://84352695185611",
	["rbxassetid://80343578159483"] = "rbxassetid://136514237494161",
	["rbxassetid://124814907243351"] = "rbxassetid://129294212611132",
}

local EnemyFlames = {
	Pictures = BLUE, -- fetched ahead of time (ContentController)
	Ours = "OwnFlames", -- on a body that is nobody's, but shown as ours: agent select's
	Tag = "EnemyFlames", -- on what the server makes of fire itself (the armor's orb), with its owner's id as Owner
}

-- Whether this id is somebody on the other side (with no teams, anybody else). Nobody's: no.
function EnemyFlames.isEnemy(id: any): boolean
	local me = Players.LocalPlayer
	if type(id) ~= "number" or not me or id == me.UserId then
		return false
	end
	local owner = Bodies.ownerById(id)
	if not owner then
		return false
	end
	local team: any = if owner:IsA("Player") then owner.Team and owner.Team.Name else owner:GetAttribute("Team")
	if not me.Team then
		return team == nil -- no teams; or we are only watching, and nobody is against us
	end
	return team ~= me.Team.Name
end

-- The same for whoever this body belongs to; a target dummy is an enemy.
function EnemyFlames.isEnemyBody(body: Instance?): boolean
	if not body then
		return false
	end
	if body:GetAttribute(EnemyFlames.Ours) then
		return false
	end
	return body:HasTag("Dummy") or EnemyFlames.isEnemy(Bodies.idOfBody(body))
end

local function swapped(color: Color3): Color3
	return Color3.new(color.B, math.min(color.G + color.R * 0.15, 1), color.R) -- (a little lighter: blue looks darker)
end

local turned: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- blue already

local function recolor(item: Instance)
	if turned[item] then
		return
	end
	turned[item] = true
	if item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
		if item.Name == "Smoke" then
			return
		end
		item.Texture = BLUE[item.Texture] or item.Texture
		local points = {}
		for i, point in item.Color.Keypoints do
			points[i] = ColorSequenceKeypoint.new(point.Time, swapped(point.Value))
		end
		item.Color = ColorSequence.new(points)
	elseif item:IsA("Light") then
		item.Color = swapped(item.Color)
	elseif item:IsA("SurfaceAppearance") then
		-- the Flame Wall's ball: the same metal, glowing blue (made in Studio beside it)
		local effects = ReplicatedStorage.Assets:FindFirstChild("Effects")
		local folder = effects and effects:FindFirstChild("FlameWall")
		local surface = folder and folder:FindFirstChild("BlueSurface")
		local parent = item.Parent
		if surface and parent then
			item:Destroy()
			surface:Clone().Parent = parent
		end
	end
end

-- Turns a copy of a fire look (never the look itself) blue: everything in it, and itself.
function EnemyFlames.blue(root: Instance)
	recolor(root)
	for _, item in root:GetDescendants() do
		recolor(item)
	end
end

return EnemyFlames

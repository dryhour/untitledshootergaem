-- The inventory's slots down the right (the first three always, 4 only with the bomb in it; gadgets go on the ability bar), the ability bar with
-- the abilities and the gadget, the line above it, the pickup prompt and the white of a flashbang. InventoryController
-- and AbilityController fill it in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local GadgetLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GadgetLooks"))
local Bomb = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bomb"))
local KnifeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KnifeConfig"))
local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))
local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents"))
local ModelView = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("ModelView"))
local CombatReport = require(script.Parent.CombatReport)
local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)

local FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- of a slot dimming or lighting up
local STAYS = 4 -- seconds the loadout shows after a change of weapon, before it fades away
local AWAY = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BACK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GADGET_SLOT = 4 -- and up: gadgets and the bomb
local ALWAYS = 3 -- slots up to this one are shown even when empty; after them only the bomb's is
local STROKE_SHRINK = 0.35 -- the stroke gradient's Scale of the slot in hand, times its normal one (as a hovered button's)

local InventoryHud = {}

local loadout: Frame
local lastLook = "" -- what was in the slots and in hand (see fadeLoadout)
local changedAt = 0 -- os.clock() when that last changed
local faded = false
local rests: { [Instance]: { [string]: number } } = {} -- how see-through each piece of it is, when it isn't faded
local wantLoadout = false -- whether there is anything to show; it also waits for the agent to be picked
local rows: { { frame: Frame, name: TextLabel, stroke: UIStroke, texture: ImageLabel, scale: UIScale, active: boolean?, shown: boolean?, gradient: UIGradient, icon: ViewportFrame?, iconOf: string? } } = {}
local status: TextLabel
local bar: any -- the AbilityBar
local white: Frame

local built = false

local function build()
	if built then
		return
	end
	built = true
	local parts = Hud.parts()
	loadout, status, bar = parts.loadout.frame, parts.status, parts.abilityBar
	rows = parts.loadout.slots
	HudSway.add(loadout, 1)
	Players.LocalPlayer:GetAttributeChangedSignal("Locked"):Connect(function()
		loadout.Visible = wantLoadout and Hud.picked()
	end)
	local over = UI.gui("Flash", 50, Players.LocalPlayer:WaitForChild("PlayerGui"))
	over.IgnoreGuiInset = true
	white = Instance.new("Frame")
	white.BackgroundColor3 = Color3.new(1, 1, 1)
	white.BackgroundTransparency = 1
	white.BorderSizePixel = 0
	white.Size = UDim2.fromScale(1, 1)
	white.Parent = over
end

-- What to draw for an item of that name: a gun or attachment from the shop's models, or the knife, the
-- grenades (all of them made from the one model) and the bomb.
local function modelFor(name: string): Instance?
	local models = ReplicatedStorage.Assets:FindFirstChild("Models")
	if name == "Knife" then
		local knives = models and models:FindFirstChild("Knives")
		-- theirs, as chosen in Settings
		local backpack = Players.LocalPlayer:FindFirstChildOfClass("Backpack")
		local theirs = backpack and backpack:FindFirstChild("Knife")
		local skin = KnifeConfig.skin(theirs and theirs:GetAttribute(KnifeConfig.SkinAttribute))
		return knives and knives:FindFirstChild(skin.Model)
	elseif name == "Grenade" or name == "Flashbang" or name == "Smoke" then
		return models and models:FindFirstChild("Grenade")
	elseif name == "Bomb" then
		return Bomb.part()
	end
	for item, tool in { Drone = "Drone", C4 = "C4", BearTrap = "Bear Trap" } do
		if name == tool then
			return GadgetLooks.part(item)
		end
	end
	return Shop.modelOf(name)
end

-- The picture of what is in a slot (the first of them, if there are several) in place of its name, when there is a
-- model for it; otherwise the name stays as text.
local function setIcon(row: any, name: string)
	local key = name
	if name == "Knife" then -- and which one
		local backpack = Players.LocalPlayer:FindFirstChildOfClass("Backpack")
		local knife = backpack and backpack:FindFirstChild("Knife")
		key ..= "|" .. tostring(knife and knife:GetAttribute(KnifeConfig.SkinAttribute))
	end
	if row.iconOf == key then
		return
	end
	row.iconOf = key
	if row.icon then
		row.icon:Destroy()
		row.icon = nil
	end
	local model = if name ~= "" then modelFor((string.split(name, " + "))[1]) else nil
	local label: TextLabel = row.name
	if model then
		local size = label.AbsoluteSize
		local aspect = if size.X > 4 and size.Y > 4 then size.X / size.Y else 3
		local icon = UI.viewport(label.Parent :: Instance, model, aspect, {
			Name = "GunIcon",
			AnchorPoint = label.AnchorPoint,
			Position = label.Position,
			Size = label.Size,
			ZIndex = label.ZIndex,
			LayoutOrder = label.LayoutOrder,
		})
		-- tinted white: plain white parts, no textures, so it is a white silhouette lit from the side
		icon.Ambient = Color3.fromRGB(190, 190, 190)
		icon.ImageColor3 = Color3.new(1, 1, 1)
		ModelView.whiten(icon, Enum.Material.SmoothPlastic)
		row.icon = icon
	end
	label.Visible = model == nil
end

-- The gadget for the ability bar: the first one in slots 4 and up (the bomb isn't one), by its tool's name.
local gadgetItems: { [string]: any } = {}
for _, agent in Agents.All do
	gadgetItems[agent.Gadget.Name] = agent.Gadget
	gadgetItems[agent.Gadget.Item] = agent.Gadget
end
local function gadgetState(slots: { { name: string, active: boolean } }?): any
	if not slots then
		return nil
	end
	for slot, info in slots do
		local gadget = if slot >= GADGET_SLOT then gadgetItems[(string.split(info.name, " + "))[1]] else nil
		if gadget then
			return { item = gadget.Item, name = gadget.Name, key = tostring(slot), ready = true, held = info.active }
		end
	end
	return nil
end

-- Which of a piece's properties say how see-through it is.
local function sheerness(piece: Instance): { string }
	if piece:IsA("TextLabel") then
		return { "TextTransparency", "BackgroundTransparency" }
	elseif piece:IsA("ImageLabel") or piece:IsA("ViewportFrame") then
		return { "ImageTransparency", "BackgroundTransparency" }
	elseif piece:IsA("GuiObject") then
		return { "BackgroundTransparency" }
	elseif piece:IsA("UIStroke") or piece.ClassName == "UIShadow" then
		return { "Transparency" }
	end
	return {}
end

-- Fades every piece of the loadout out, or back in. One by one, as a CanvasGroup does nothing in the HUD (its ZIndexBehavior
-- is Global). The picture, texture and stroke of each slot come back by themselves (InventoryHud.set).
local function fadePieces(away: boolean)
	local own = {}
	for _, row in rows do
		own[row.stroke], own[row.texture] = true, true
		if row.icon then
			own[row.icon] = true
		end
	end
	for _, piece in loadout:GetDescendants() do
		local names = sheerness(piece)
		if #names == 0 or (own[piece] and not away) then
			continue
		end
		local rest = rests[piece]
		if not rest and away then
			rest = {}
			for _, name in names do
				rest[name] = (piece :: any)[name]
			end
			if not own[piece] then -- (those come and go, and are not put back from here)
				rests[piece] = rest
			end
		end
		if not rest then
			continue
		end
		local goal: { [string]: any } = {}
		for name, value in rest do
			if value < 1 then
				goal[name] = if away then 1 else value
			end
		end
		if next(goal) then
			TweenService:Create(piece, if away then AWAY else BACK, goal):Play()
		end
	end
end

-- The loadout fades away STAYS seconds after the weapon in hand (or anything in the slots) last changed, and is back at
-- once with the next change. Called every frame.
local function fadeLoadout(slots: { { name: string, active: boolean } })
	local look = ""
	for slot, info in slots do
		look ..= `{slot}{info.name}{info.active}|`
	end
	if look ~= lastLook or not loadout.Visible or not ComfortSettings.fadeloadout then
		lastLook, changedAt = look, os.clock()
	end
	local away = os.clock() - changedAt > STAYS
	if away ~= faded then
		faded = away
		fadePieces(away)
	end
end

-- What is in each slot, or nil to hide it all; and the pickup prompt.
function InventoryHud.set(slots: { { name: string, active: boolean } }?, pickup: string?)
	build()
	wantLoadout = slots ~= nil
	bar.frame.Visible = wantLoadout and Hud.picked()
	-- (the combat report is where it goes, and so are the buttons on a touch screen)
	loadout.Visible = bar.frame.Visible and not CombatReport.top() and Keybinds.device() ~= "Touch"
	bar.Gadget.set(gadgetState(slots))
	status.Visible = bar.frame.Visible and status.Text ~= ""
	Hud.parts().pickupPrompt.set(pickup)
	if not slots then
		lastLook = "" -- it shows again when it is next there
		return
	end
	fadeLoadout(slots)
	for slot, info in slots do
		local row = rows[slot]
		local visible = slot <= ALWAYS or (string.split(info.name, " + "))[1] == "Bomb"
		row.frame.Visible = visible
		if not visible then
			row.shown, row.active = false, false
			continue
		end
		local swell = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		if row.shown == false then
			-- a slot that has just got something in it: from small
			row.scale.Scale = 0.7
			TweenService:Create(row.scale, swell, { Scale = 1 }):Play()
		elseif info.active and row.active == false then
			-- taken out: it swells and settles
			row.scale.Scale = 1.12
			TweenService:Create(row.scale, swell, { Scale = 1 }):Play()
		end
		row.shown, row.active = true, info.active
		row.name.Text = string.upper(info.name)
		setIcon(row, info.name)
		if faded then
			continue
		end
		local dim = if info.active then 0 else 0.5
		if row.icon and row.icon.ImageTransparency ~= dim then
			TweenService:Create(row.icon, FADE, { ImageTransparency = dim }):Play()
		end
		-- the see-through part of the stroke closes up on the slot in hand, as a hovered button's does
		local goal = if info.active then STROKE_SHRINK else 1
		if (row.gradient :: any).Scale ~= goal then
			TweenService:Create(row.gradient, FADE, { Scale = goal } :: any):Play()
		end
		if row.texture.ImageTransparency ~= dim then
			TweenService:Create(row.texture, FADE, { ImageTransparency = dim }):Play()
		end
		if row.stroke.Transparency ~= dim then
			TweenService:Create(row.stroke, FADE, { Transparency = dim }):Play()
		end
	end
end

-- The Q and E abilities (an AbilityBar State each; nil hides one), and the line above them: the shield, and what an
-- ability in use is doing.
function InventoryHud.abilities(q: any, e: any, text: string)
	build()
	bar.Q.set(q)
	bar.E.set(e)
	if status.Text ~= text then
		local lines = select(2, string.gsub(text, "\n", "")) + 1
		status.Text = text
		status.Size = UDim2.fromScale(0.4, 0.024 * lines) -- (as tall as Labels.status makes one line)
	end
end

-- Blinded: white for `seconds`, then it clears.
function InventoryHud.flash(seconds: number)
	build()
	white.BackgroundTransparency = 0
	TweenService:Create(white, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.In, 0, false, seconds), {
		BackgroundTransparency = 1,
	}):Play()
end

return InventoryHud

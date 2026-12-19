-- The inventory's slots down the right (the first four always, 5 to 7 only with something in them), the two abilities and the shield under them, the pickup prompt
-- and the white of a flashbang. InventoryController and AbilityController fill it in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)

local SLOT_NAMES = { "MAIN", "SIDEARM", "-", "GADGET", "GADGET", "GADGET", "GADGET" }
local FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- of a slot dimming or lighting up
local ALWAYS = 4 -- slots up to this one are shown even when empty

local InventoryHud = {}

local loadout: Frame
local wantLoadout = false -- whether there is anything to show; it also waits for the agent to be picked
local rows: { { frame: Frame, name: TextLabel, stroke: UIStroke?, thickness: number, texture: ImageLabel?, scale: UIScale, active: boolean?, shown: boolean? } } = {}
local abilities: TextLabel
local prompt: TextLabel
local white: Frame

local built = false

-- The slots are MainHud.Loadout.SlotArea.SlotList.Slot1.. (the design has the first few; the rest are copies of
-- the last), and the prompt and the ability line are MainHud's too (see Hud).
local function build()
	if built then
		return
	end
	built = true
	local list = Hud.need("Loadout.SlotArea.SlotList")
	loadout = Hud.need("Loadout") :: Frame
	HudSway.add(loadout, 1)
	local grid = list:FindFirstChildOfClass("UIGridLayout")
	if grid then
		grid.SortOrder = Enum.SortOrder.LayoutOrder
	end
	local selector = (loadout:FindFirstChild("SlotArea") :: Instance):FindFirstChild("SlotSelector") :: GuiObject?
	if selector then
		selector.Visible = false -- the active slot is shown on the slot itself
	end
	local last: Frame? = nil
	for slot, name in SLOT_NAMES do
		local slotFrame = list:FindFirstChild(`Slot{slot}`) :: Frame?
		if not slotFrame then
			assert(last, "StarterGui.MainHud has no Slot1")
			local copy = last:Clone()
			copy.Name = `Slot{slot}`
			copy.Parent = list
			slotFrame = copy
		end
		local made = slotFrame :: Frame
		last = made
		made.LayoutOrder = slot
		local key = Hud.child(made, "SlotKey") :: TextLabel?
		if key then
			key.Text = tostring(slot)
		end
		local kind = Hud.child(made, "SlotType") :: TextLabel?
		if kind then
			kind.Text = name
		end
		local nameRow = made:FindFirstChild("NameRow")
		local label = nameRow and Hud.child(nameRow, "GunName")
		local outline = made:FindFirstChildOfClass("UIStroke")
		if outline then
			outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- around the frame, not its text
			-- its thickness stays as MainHud designed it
		end
		local pop = Instance.new("UIScale")
		pop.Name = "Pop"
		pop.Parent = made
		rows[slot] = {
			scale = pop,
			frame = made,
			name = label :: TextLabel,
			stroke = outline,
			thickness = if outline then outline.Thickness else 0,
			texture = made:FindFirstChild("Texture") :: ImageLabel?,
		}
	end
	loadout.Visible = false
	Players.LocalPlayer:GetAttributeChangedSignal("Locked"):Connect(function()
		loadout.Visible = wantLoadout and Hud.picked()
	end)

	abilities = Hud.find("AbilitiesStatus") :: TextLabel
		or UI.text(Hud.gui(), "", 13, {
			Name = "AbilitiesStatus",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -24, 0.5, -4),
			Size = UDim2.fromOffset(230, 20),
			TextColor3 = UI.White,
			TextStrokeTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	prompt = Hud.find("PickupPrompt") :: TextLabel
		or UI.text(Hud.gui(), "", 16, {
			Name = "PickupPrompt",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.62, 0),
			Size = UDim2.fromOffset(500, 22),
			TextColor3 = UI.White,
			TextStrokeTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	prompt.Text = ""
	local over = UI.gui("Flash", 50, Players.LocalPlayer:WaitForChild("PlayerGui"))
	over.IgnoreGuiInset = true
	white = Instance.new("Frame")
	white.BackgroundColor3 = Color3.new(1, 1, 1)
	white.BackgroundTransparency = 1
	white.BorderSizePixel = 0
	white.Size = UDim2.fromScale(1, 1)
	white.Parent = over
end

-- What is in each slot, or nil to hide it all; and the pickup prompt.
function InventoryHud.set(slots: { { name: string, active: boolean } }?, pickup: string?)
	build()
	wantLoadout = slots ~= nil
	loadout.Visible = wantLoadout and Hud.picked()
	abilities.Visible = slots ~= nil
	prompt.Text = pickup or ""
	prompt.Visible = pickup ~= nil and pickup ~= ""
	if not slots then
		return
	end
	for slot, info in slots do
		local row = rows[slot]
		local visible = slot <= ALWAYS or info.name ~= ""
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
		local dim = if info.active then 0 else 0.5
		if row.texture and row.texture.ImageTransparency ~= dim then
			TweenService:Create(row.texture, FADE, { ImageTransparency = dim }):Play()
		end
		if row.stroke then
			row.stroke.Thickness = row.thickness -- always the designed size: only how bright it is says which one is active
			if row.stroke.Transparency ~= dim then
				TweenService:Create(row.stroke, FADE, { Transparency = dim }):Play()
			end
		end
	end
end

-- The line under the slots: ability charges and shield.
function InventoryHud.status(text: string)
	build()
	abilities.Text = text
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

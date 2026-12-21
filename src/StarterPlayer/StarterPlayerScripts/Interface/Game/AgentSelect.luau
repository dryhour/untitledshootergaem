-- The agent select screen at the start of a match (MatchService's "select" phase): click an agent to see its
-- kit, then LOCK IN. Agents a teammate has locked in can't be picked. Your team's picks are along the bottom, with
-- its bots, who pick once every player has.
-- The game is seen through it from Workspace.CharacterSelect.Camera, looking at its Character, which takes on a
-- little of the colour of the agent we are looking at. Styled like the shop: see-through black, Roboto, square.
-- The agents are only their pictures; the kit beside them says who it is, what they are and what they carry.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Bots = require(Shared:WaitForChild("Bots"))
local Shop = require(Shared:WaitForChild("Shop"))
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local ItemIcon = require(Components:WaitForChild("ItemIcon"))
local Hud = require(script.Parent.Hud)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)

local TILE = 96
local GAP = 8
local SHEER = 0.4 -- how see-through the black boxes are
local PANEL = 0.3 -- and the kit panel, which has more to read on it
local TINT = 0.3 -- how far the Character goes toward the agent's colour (BodyTintController's)
local SCENE = "CharacterSelect"
-- Where Workspace.CharacterSelect.Camera is, for when it hasn't streamed in yet.
local FALLBACK_VIEW = CFrame.new(-386, 4.77, 160) * CFrame.Angles(0, math.rad(-135), 0)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local AgentSelect = {}

local gui: ScreenGui
local timer: TextLabel, nameLabel: TextLabel, roleLabel: TextLabel, colorBar: Frame
local kitList: Frame, lockButton: TextButton, lockStroke: UIStroke, teamRow: Frame
local tiles: { [string]: { button: TextButton, taken: TextLabel, stroke: UIStroke } } = {}
local looking: string? = nil -- the agent we have clicked
local shownKit: string? = nil -- the agent whose kit is showing
local showing = false
local bodyColors: { [BasePart]: Color3 } = {} -- the scene's Character as it was made

local function takenBy(agent: string): Instance?
	for _, other in Bots.squad(MatchController:squad()) do
		if other ~= player and other:GetAttribute("Locked") and other:GetAttribute("Agent") == agent then
			return other
		end
	end
	return nil
end

local function scene(): Instance?
	return workspace:FindFirstChild(SCENE)
end

-- The scene's Character, a little the colour of `color` (nil: as it was made).
local function tintBody(color: Color3?)
	local folder = scene()
	local body = folder and folder:FindFirstChild("Character")
	if not body then
		return
	end
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local original = bodyColors[part]
			if not original then
				original = part.Color
				bodyColors[part] = original
			end
			local want = if color then original:Lerp(color, TINT) else original
			if part.Color ~= want then
				part.Color = want
			end
		end
	end
end

local function view(): CFrame
	local folder = scene()
	local mark = folder and folder:FindFirstChild("Camera")
	return if mark and mark:IsA("BasePart") then mark.CFrame else FALLBACK_VIEW
end

local function text(parent: Instance, value: string, size: number, spec: { [any]: any }?): TextLabel
	local made = spec or {}
	made.Text = value
	made.Parent = parent
	return Parts.shopText(size, made)
end

-- A box (black, unless `spec` says), see-through by `sheer`, with no corners.
local function box(parent: Instance, sheer: number, spec: { [any]: any }): Frame
	spec.BackgroundColor3 = spec.BackgroundColor3 or Parts.Black
	spec.BackgroundTransparency = sheer
	spec.Parent = parent
	return New "Frame" (spec)
end

-- A black text button like box.
local function boxButton(parent: Instance, value: string, size: number, spec: { [any]: any }): TextButton
	spec.Text = value
	spec.FontFace = Parts.Roboto
	spec.TextSize = size
	spec.TextColor3 = Parts.White
	spec.AutoButtonColor = false
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = spec.BackgroundTransparency or SHEER
	spec.Parent = parent
	return New "TextButton" (spec)
end

local function outline(parent: Instance, thickness: number, transparency: number): UIStroke
	return New "UIStroke" {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Parts.White,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Thickness = thickness,
		Transparency = transparency,
		Parent = parent,
	}
end

local function showKit(id: string)
	if id == shownKit then
		return
	end
	shownKit = id
	local agent = Agents.All[id]
	nameLabel.Text = string.upper(agent.Name)
	roleLabel.Text = string.upper(agent.Role)
	colorBar.BackgroundColor3 = agent.Color
	for _, child in kitList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	-- With `model` (a gun), a picture of it on the left; with `item` (a gadget or ability), its icon.
	local function row(order: number, left: string, middle: string, right: string, rightColor: Color3, model: Instance?, item: string?)
		local frame = box(kitList, 0.6, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, if model then 52 else 44) })
		local x = 10
		if model then
			UI.viewport(frame, model, 88 / 44, { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(88, 44) })
			x = 102
		elseif item then
			local icon = ItemIcon.new(UDim2.fromScale(0.5, 0.5), 1, 0, 0.8)
			icon.set(item, middle)
			New "Frame" {
				Name = "IconArea",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(6, 4),
				Size = UDim2.fromOffset(36, 36),
				Parent = frame,
				icon,
			}
			x = 50
		end
		local top = if model then 7 else 5
		text(frame, left, 10, { Position = UDim2.fromOffset(x, top), TextColor3 = Parts.Muted, Size = UDim2.new(1, -x, 0, 13) })
		text(frame, middle, if model then 14 else 15, {
			Position = UDim2.fromOffset(x, top + 15),
			Size = UDim2.new(1, -x - 72, 0, 20),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		text(frame, right, 14, {
			Position = UDim2.new(1, -72, 0, top + 15),
			Size = UDim2.new(0, 62, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = rightColor,
		})
	end
	for index, entry in agent.Guns do
		local price = if entry.Price then UI.credits(entry.Price) else "FREE"
		row(index, string.upper(entry.Kind), entry.Gun, price, if entry.Price then Parts.White else UI.Good, Shop.modelOf(entry.Gun))
	end
	for order, thing in { agent.Gadget, agent.Ability, agent.Expensive } do
		local kind = ({ "GADGET  ·  4", "ABILITY  ·  Q", "SIGNATURE  ·  E" })[order]
		row(10 + order, kind, thing.Name, UI.credits(thing.Price), Parts.White, nil, thing.Item)
	end
end

local function refresh()
	local state = MatchController.current
	if not state then
		return
	end
	timer.Text = UI.clock(state.selectEnds - workspace:GetServerTimeNow())
	local locked = player:GetAttribute("Locked") == true
	local mine = player:GetAttribute("Agent")
	if locked and mine then
		looking = mine
	end
	for id, tile in tiles do
		local by = takenBy(id)
		tile.taken.Visible = by ~= nil
		tile.button.BackgroundTransparency = if by then 0.75 else SHEER
		tile.stroke.Transparency = if id == looking then 0 else 0.8
		tile.stroke.Thickness = if id == looking then 3 else 1
	end
	if looking then
		showKit(looking)
	end
	tintBody(if looking then Agents.All[looking].Color else nil)
	local blocked = looking == nil or takenBy(looking) ~= nil
	lockButton.Text = if locked then "LOCKED IN" elseif blocked then "PICK AN AGENT" else "LOCK IN"
	local ready = not locked and not blocked
	lockButton.BackgroundColor3 = if ready then Parts.White else Parts.Black
	lockButton.BackgroundTransparency = if ready then 0 else SHEER
	lockButton.TextColor3 = if ready then Parts.Black elseif locked then Parts.White else Parts.Muted
	lockStroke.Transparency = if locked then 0 else 0.8

	for _, child in teamRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, other in Bots.squad(MatchController:squad()) do
		local agentId = other:GetAttribute("Agent")
		local agent = agentId and Agents.All[agentId]
		local isLocked = other:GetAttribute("Locked") == true
		local card = box(teamRow, SHEER, { LayoutOrder = index, Size = UDim2.fromOffset(176, 50) })
		if other == player then
			outline(card, 1, 0.6)
		end
		-- their agent's picture (faint while they are only looking at it), or a ? before they have one
		local face = box(card, 0.6, { Name = "Agent", Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(38, 38) })
		if agent and agent.Icon then
			New "ImageLabel" {
				Image = agent.Icon,
				ImageTransparency = if isLocked then 0 else 0.55,
				ScaleType = Enum.ScaleType.Fit,
				Size = UDim2.fromScale(1, 1),
				Parent = face,
			}
		else
			text(face, if agent then agent.Short else "?", 16, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Parts.Muted,
			})
		end
		text(card, Bots.nameOf(other), 13, { Position = UDim2.fromOffset(52, 8), Size = UDim2.new(1, -58, 0, 17), TextTruncate = Enum.TextTruncate.AtEnd })
		text(card, if isLocked then "LOCKED IN" else "PICKING...", 11, {
			Position = UDim2.fromOffset(52, 27),
			Size = UDim2.new(1, -58, 0, 15),
			TextColor3 = if isLocked then Parts.White else Parts.Muted,
		})
	end
end

local function setShowing(show: boolean)
	if show == showing then
		return
	end
	showing = show
	gui.Enabled = show
	MouseController:setFree(show) -- to click
	Hud.cover(show)
	if show then
		looking = nil
		shownKit = nil
		task.spawn(function() -- the scene may be far from where we are, so ask for it
			pcall(player.RequestStreamAroundAsync, player, view().Position, 5)
		end)
		RunService:BindToRenderStep("AgentSelectCamera", Enum.RenderPriority.Last.Value + 5, function()
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = view()
		end)
		task.spawn(function()
			while showing do
				refresh()
				task.wait(0.2)
			end
		end)
	else
		RunService:UnbindFromRenderStep("AgentSelectCamera")
		camera.CameraType = Enum.CameraType.Custom
		tintBody(nil)
	end
end

local function build()
	gui = UI.gui("AgentSelect", 29, player:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	-- dark at the sides, where the boxes are, and clear in the middle, where the Character stands
	New "Frame" {
		Name = "Page",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
		New "UIGradient" { Transparency = Parts.fade(0, 0.35, 0.3, 0.85, 0.5, 1, 0.7, 0.85, 1, 0.35) },
	}
	local content = New "Frame" {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	}

	-- the top: what this is, and how long is left
	timer = text(content, "", 40, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 26),
		Size = UDim2.fromOffset(220, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.7,
	})
	text(content, "CHOOSE YOUR AGENT", 14, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.fromOffset(300, 16),
		TextTransparency = 0.15,
		TextStrokeTransparency = 0.6,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- the agents, two to a row, under a header like the shop's
	local columns = 2
	local rows = math.ceil(#Agents.Order / columns)
	local roster = New "Frame" {
		Name = "Agents",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(40, 110),
		Size = UDim2.fromOffset(columns * TILE + (columns - 1) * GAP, 34 + GAP + rows * TILE + (rows - 1) * GAP),
		Parent = content,
	}
	local header = box(roster, PANEL, { Name = "Header", Size = UDim2.new(1, 0, 0, 34) })
	text(header, "AGENTS", 16, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0) })
	box(header, 0, { Name = "Underline", BackgroundColor3 = Parts.White, Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(0.3, 0, 0, 2) })
	for index, id in Agents.Order do
		local agent = Agents.All[id]
		local column, rowIndex = (index - 1) % columns, (index - 1) // columns
		local button = boxButton(roster, "", 1, {
			Name = id,
			Position = UDim2.fromOffset(column * (TILE + GAP), 34 + GAP + rowIndex * (TILE + GAP)),
			Size = UDim2.fromOffset(TILE, TILE),
		})
		local stroke = outline(button, 1, 0.8)
		if agent.Icon then -- just their picture: the name is on the kit
			New "ImageLabel" {
				Name = "AgentIcon",
				Image = agent.Icon,
				ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(TILE - 16, TILE - 16),
				Parent = button,
			}
		else
			text(button, agent.Short, 30, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
		end
		local taken = text(button, "TAKEN", 14, { -- over all of it
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0.25,
			BackgroundColor3 = Parts.Black,
			TextColor3 = Parts.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 2,
		})
		Button.animate(button)
		button.Activated:Connect(function()
			if player:GetAttribute("Locked") or takenBy(id) then
				return
			end
			looking = id
			MatchController:send("hover", id)
			refresh()
		end)
		tiles[id] = { button = button, taken = taken, stroke = stroke }
	end

	-- the one we are looking at, and its kit
	local kit = box(content, PANEL, {
		Name = "Kit",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -40, 0, 110),
		Size = UDim2.fromOffset(360, 430),
	})
	outline(kit, 1, 0.85)
	nameLabel = text(kit, "PICK AN AGENT", 30, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 36), TextTruncate = Enum.TextTruncate.AtEnd })
	roleLabel = text(kit, "", 12, { Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 15), TextColor3 = Parts.Muted })
	colorBar = box(kit, 0, { Name = "Color", BackgroundColor3 = Parts.Muted, Position = UDim2.fromOffset(16, 72), Size = UDim2.fromOffset(90, 3) })
	text(kit, "KIT", 11, { Position = UDim2.fromOffset(16, 86), Size = UDim2.new(1, -32, 0, 14), TextColor3 = Parts.Muted })
	kitList = New "Frame" {
		Name = "List",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 104),
		Size = UDim2.new(1, -32, 1, -116),
		Parent = kit,
		New "UIListLayout" { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
	}

	-- under the agents, to keep the Character clear
	lockButton = boxButton(content, "PICK AN AGENT", 18, {
		Name = "LockIn",
		Position = UDim2.fromOffset(40, 110 + roster.Size.Y.Offset + 10),
		Size = UDim2.fromOffset(roster.Size.X.Offset, 52),
	})
	lockStroke = outline(lockButton, 2, 0.8)
	Button.animate(lockButton)
	lockButton.Activated:Connect(function()
		if looking and not player:GetAttribute("Locked") and not takenBy(looking) then
			MatchController:send("lock")
		end
	end)

	teamRow = New "Frame" {
		Name = "Team",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -30),
		Size = UDim2.new(1, -80, 0, 50),
		Parent = content,
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}
end

function AgentSelect.start(_self)
	if not MatchController.networker then
		return -- no matches
	end
	build()
	MatchController:onChanged(function(state)
		setShowing(state.phase == "select" and state.me ~= nil)
	end)
end

return AgentSelect

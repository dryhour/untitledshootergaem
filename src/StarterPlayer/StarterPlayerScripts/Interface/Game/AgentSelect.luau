-- The agent select screen at the start of a match (MatchService's "select" phase): click an agent to see its
-- kit, then LOCK IN. Agents a teammate has locked in can't be picked. Your team's picks are along the bottom, with
-- its bots, who pick once every player has.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Bots = require(Shared:WaitForChild("Bots"))
local Shop = require(Shared:WaitForChild("Shop"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)

local TILE = 104

local player = Players.LocalPlayer

local AgentSelect = {}

local gui: ScreenGui
local timer: TextLabel, nameLabel: TextLabel, roleLabel: TextLabel, colorBar: Frame
local kitList: Frame, lockButton: TextButton, teamRow: Frame
local tiles: { [string]: { button: TextButton, taken: TextLabel, stroke: UIStroke } } = {}
local looking: string? = nil -- the agent we have clicked
local shownKit: string? = nil -- the agent whose kit is showing
local showing = false

local function takenBy(agent: string): Instance?
	for _, other in Bots.squad(MatchController:squad()) do
		if other ~= player and other:GetAttribute("Locked") and other:GetAttribute("Agent") == agent then
			return other
		end
	end
	return nil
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
	-- With `model`, a picture of it on the left.
	local function row(order: number, left: string, middle: string, right: string, rightColor: Color3, model: Instance?)
		local frame = Instance.new("Frame")
		frame.LayoutOrder = order
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, 0, 0, if model then 54 else 44)
		frame.Parent = kitList
		local x = 0
		if model then
			UI.viewport(frame, model, 96 / 46, { Position = UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(96, 46) })
			x = 106
		end
		local top = if model then 6 else 0
		UI.text(frame, left, 11, { Position = UDim2.fromOffset(x, top), TextColor3 = UI.Muted, Size = UDim2.new(1, -x, 0, 14) })
		UI.text(frame, middle, if model then 14 else 16, {
			Position = UDim2.fromOffset(x, top + 16),
			Size = UDim2.new(1, -x - 64, 0, 22),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		UI.text(frame, right, 15, {
			Position = UDim2.new(1, -64, 0, top + 16),
			Size = UDim2.new(0, 64, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = rightColor,
		})
	end
	for index, entry in agent.Guns do
		local price = if entry.Price then UI.credits(entry.Price) else "FREE"
		row(index, string.upper(entry.Kind), entry.Gun, price, if entry.Price then UI.Text else UI.Good, Shop.modelOf(entry.Gun))
	end
	for order, thing in { agent.Gadget, agent.Ability, agent.Expensive } do
		local kind = ({ "GADGET  4", "ABILITY  Q", "ABILITY  E" })[order]
		row(10 + order, kind, thing.Name, UI.credits(thing.Price), UI.Text)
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
		tile.button.BackgroundTransparency = if by then 0.6 else 0
		tile.stroke.Color = if id == looking then UI.Text else UI.Line
		tile.stroke.Thickness = if id == looking then 3 else 1
	end
	if looking then
		showKit(looking)
	end
	local blocked = looking == nil or takenBy(looking) ~= nil
	lockButton.Text = if locked then "LOCKED IN" elseif blocked then "PICK AN AGENT" else "LOCK IN"
	lockButton.BackgroundColor3 = if locked or blocked then UI.Soft else UI.Ours
	lockButton.TextColor3 = if locked or blocked then UI.Muted else UI.White

	for _, child in teamRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, other in Bots.squad(MatchController:squad()) do
		local agentId = other:GetAttribute("Agent")
		local agent = agentId and Agents.All[agentId]
		local card = UI.panel(teamRow, { LayoutOrder = index, Size = UDim2.fromOffset(170, 52) })
		local stripe = Instance.new("Frame")
		stripe.BorderSizePixel = 0
		stripe.Size = UDim2.new(0, 6, 1, 0)
		stripe.BackgroundColor3 = if agent then agent.Color else UI.Line
		stripe.Parent = card
		UI.corner(stripe, 3)
		UI.text(card, Bots.nameOf(other), 14, { Position = UDim2.fromOffset(16, 7), Size = UDim2.new(1, -20, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
		local status = if other:GetAttribute("Locked") and agent then string.upper(agent.Name)
			elseif agent then `{agent.Name}?`
			else "Picking..."
		UI.text(card, status, 12, {
			Position = UDim2.fromOffset(16, 28),
			Size = UDim2.new(1, -20, 0, 16),
			Font = Enum.Font.Gotham,
			TextColor3 = if other:GetAttribute("Locked") then UI.Good else UI.Muted,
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
	if show then
		looking = nil
		shownKit = nil
		task.spawn(function()
			while showing do
				refresh()
				task.wait(0.2)
			end
		end)
	end
end

local function build()
	gui = UI.gui("AgentSelect", 29, player:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local page = Instance.new("Frame")
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundColor3 = UI.Page
	page.BorderSizePixel = 0
	page.Parent = gui

	UI.text(page, "CHOOSE YOUR AGENT", 22, { Position = UDim2.fromOffset(40, 34) })
	timer = UI.text(page, "", 40, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(200, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	timer.Position = UDim2.new(0.5, 0, 0, 24)

	-- the agents, two to a row
	for index, id in Agents.Order do
		local agent = Agents.All[id]
		local column, rowIndex = (index - 1) % 2, (index - 1) // 2
		local button = UI.button(page, "", 30, {
			Name = id,
			Position = UDim2.fromOffset(40 + column * (TILE + 12), 96 + rowIndex * (TILE + 12)),
			Size = UDim2.fromOffset(TILE, TILE),
			BackgroundColor3 = agent.Color,
		})
		local stroke = UI.stroke(button)
		if agent.Icon then -- their picture, above their name
			local picture = Instance.new("ImageLabel")
			picture.Name = "AgentIcon"
			picture.BackgroundTransparency = 1
			picture.Image = agent.Icon
			picture.ScaleType = Enum.ScaleType.Fit
			picture.AnchorPoint = Vector2.new(0.5, 0)
			picture.Position = UDim2.new(0.5, 0, 0, 8)
			picture.Size = UDim2.fromOffset(TILE - 36, TILE - 36)
			picture.Parent = button
		else
			UI.text(button, agent.Short, 34, { Position = UDim2.fromOffset(0, 18), TextColor3 = UI.White, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center })
		end
		UI.text(button, string.upper(agent.Name), 12, { Position = UDim2.new(0, 0, 1, -24), TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center })
		local taken = UI.text(button, "TAKEN", 14, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(TILE - 10, 24),
			BackgroundTransparency = 0,
			BackgroundColor3 = UI.White,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 2,
		})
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

	-- the one we are looking at
	nameLabel = UI.text(page, "", 54, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(520, 60),
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	roleLabel = UI.text(page, "", 18, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 216),
		Size = UDim2.fromOffset(520, 24),
		TextColor3 = UI.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	colorBar = Instance.new("Frame")
	colorBar.AnchorPoint = Vector2.new(0.5, 0)
	colorBar.Position = UDim2.new(0.5, 0, 0, 248)
	colorBar.Size = UDim2.fromOffset(120, 6)
	colorBar.BorderSizePixel = 0
	colorBar.BackgroundColor3 = UI.Line
	colorBar.Parent = page
	UI.corner(colorBar, 3)

	-- its kit
	local kit = UI.panel(page, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 96), Size = UDim2.fromOffset(360, 340) })
	UI.text(kit, "KIT", 14, { Position = UDim2.fromOffset(16, 12), TextColor3 = UI.Muted })
	kitList = Instance.new("Frame")
	kitList.BackgroundTransparency = 1
	kitList.Position = UDim2.fromOffset(16, 38)
	kitList.Size = UDim2.new(1, -32, 1, -46)
	kitList.Parent = kit
	UI.list(kitList, false, 2)

	lockButton = UI.button(page, "PICK AN AGENT", 22, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(300, 56),
		BackgroundColor3 = UI.Soft,
	})
	lockButton.Activated:Connect(function()
		if looking and not player:GetAttribute("Locked") and not takenBy(looking) then
			MatchController:send("lock")
		end
	end)

	teamRow = Instance.new("Frame")
	teamRow.BackgroundTransparency = 1
	teamRow.AnchorPoint = Vector2.new(0.5, 1)
	teamRow.Position = UDim2.new(0.5, 0, 1, -30)
	teamRow.Size = UDim2.new(1, -80, 0, 52)
	teamRow.Parent = page
	UI.list(teamRow, true, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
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

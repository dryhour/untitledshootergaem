-- A player's career, over whatever is behind: their level, and a tab for each game mode (Shared/GameModes) with their totals
-- in it and the matches they have played, newest first. The server only sends the matches to their friends. CareerPanel.show(parent, who { id, display, add (sends a friend request, if they can be sent one) },
-- view (asks the server; yields), closed). Pressing Close or outside the box takes it away. Returns how to do that.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameModes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameModes")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local PlayerRow = require(script.Parent.PlayerRow)
local Style = require(script.Parent.Parent.Crates.Style)

local CareerPanel = {}

local ROW = 46
local RESULTS = {
	win = { text = "VICTORY", color = Style.Good },
	loss = { text = "DEFEAT", color = Style.Bad },
	left = { text = "LEFT EARLY", color = Style.Soft },
}

local function ago(at: number): string
	local minutes = math.max(os.time() - at, 0) // 60
	if minutes < 1 then
		return "JUST NOW"
	elseif minutes < 60 then
		return `{minutes} MIN AGO`
	elseif minutes < 60 * 24 then
		return `{minutes // 60} H AGO`
	end
	local days = minutes // (60 * 24)
	return if days == 1 then "YESTERDAY" else `{days} DAYS AGO`
end

local function ratio(kills: number, deaths: number): string
	return string.format("%.2f", kills / math.max(deaths, 1))
end

local function matchRow(match: any, order: number): Frame
	local result = RESULTS[match.result] or RESULTS.left
	return New "Frame" {
		Name = "Match",
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, ROW),
		BackgroundColor3 = result.color,
		BackgroundTransparency = 0.9,
		New "Frame" { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = result.color },
		Style.text(13, { Text = result.text, TextColor3 = result.color, Position = UDim2.fromOffset(16, 7), Size = UDim2.new(0.34, -16, 0, 16) }),
		Style.text(11, {
			Text = `{string.upper(tostring(match.map))}  •  {ago(match.at)}`,
			TextColor3 = Style.Soft,
			Position = UDim2.fromOffset(16, 25),
			Size = UDim2.new(0.5, -16, 0, 14),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Style.text(18, {
			Text = `{match.mine} : {match.theirs}`,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.58, 0),
			Size = UDim2.new(0, 80, 1, 0),
		}),
		Style.text(13, {
			Text = `{match.kills} / {match.deaths}`,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.new(1, -132, 0, 7),
			Size = UDim2.fromOffset(120, 16),
		}),
		Style.text(11, {
			Text = string.upper(match.agent or ""),
			TextColor3 = Style.Soft,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.new(1, -132, 0, 25),
			Size = UDim2.fromOffset(120, 14),
		}),
	}
end

local function showTotals(tiles: Frame, totals: any)
	tiles:ClearAllChildren()
	local matches, wins, kills, deaths = totals.matches or 0, totals.wins or 0, totals.kills or 0, totals.deaths or 0
	for index, tile in {
		{ "MATCHES", tostring(matches) },
		{ "WINS", if matches > 0 then `{math.round(wins / matches * 100)}%` else "-" },
		{ "KILLS", tostring(kills) },
		{ "K/D", if kills + deaths > 0 then ratio(kills, deaths) else "-" },
	} do
		New "Frame" {
			Name = tile[1],
			Position = UDim2.new((index - 1) / 4, 2, 0, 0),
			Size = UDim2.new(1 / 4, -4, 1, 0),
			BackgroundTransparency = 0.92,
			Parent = tiles,
			Style.text(18, { Text = tile[2], TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 22) }),
			Style.text(10, { Text = tile[1], TextColor3 = Style.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 33), Size = UDim2.new(1, 0, 0, 13) }),
		}
	end
end

function CareerPanel.show(parent: GuiObject, who: any, view: () -> (any, string?), closed: () -> ()): () -> ()
	local picture = PlayerRow.picture(who.id, 52)
	picture.Position = UDim2.fromOffset(18, 18)
	local levelText = Style.text(12, { Text = "", TextColor3 = Style.Soft, Position = UDim2.fromOffset(82, 45), Size = UDim2.new(1, -100, 0, 16) })
	local tabs = New "Frame" {
		Name = "Modes",
		Position = UDim2.fromOffset(18, 82),
		Size = UDim2.new(1, -36, 0, 28),
		BackgroundTransparency = 1,
	}
	local tiles = New "Frame" {
		Name = "Totals",
		Position = UDim2.fromOffset(18, 120),
		Size = UDim2.new(1, -36, 0, 54),
		BackgroundTransparency = 1,
	}
	local title = Style.text(12, { Text = "MATCH HISTORY", TextColor3 = Style.Soft, Position = UDim2.fromOffset(18, 184), Size = UDim2.new(1, -36, 0, 18), Visible = false })
	local list = New "ScrollingFrame" {
		Name = "Matches",
		Position = UDim2.fromOffset(18, 206),
		Size = UDim2.new(1, -36, 1, -268),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		New "UIListLayout" { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
	}
	-- in place of the list: loading, nothing there, or not allowed
	local message = Style.text(14, {
		Name = "Message",
		Text = "LOADING...",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 60),
		Size = UDim2.new(1, -60, 0, 60),
	})
	local box = Style.panel {
		Name = "Box",
		Active = true, -- or pressing it would press what is behind
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -20, 1, -20),
		BackgroundTransparency = 0.08,
		New "UISizeConstraint" { MaxSize = Vector2.new(520, 560) },
		picture,
		Style.text(19, { Text = who.display, Position = UDim2.fromOffset(82, 20), Size = UDim2.new(1, -100, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd }),
		levelText,
		tabs,
		tiles,
		title,
		list,
		message,
	}
	local scale = New "UIScale" { Scale = 0.92, Parent = box }
	local cover = New "TextButton" {
		Name = "Career",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = parent,
		box,
	}
	local function close()
		if cover.Parent then
			cover:Destroy()
			closed()
		end
	end
	cover.Activated:Connect(close)
	Style.button("CLOSE", true, {
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -34),
		Size = UDim2.fromOffset(140, 36),
		Parent = box,
	}).Activated:Connect(close)
	TweenService:Create(cover, TweenInfo.new(0.15), { BackgroundTransparency = 0.45 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	task.spawn(function()
		local career, why = view()
		if not cover.Parent then
			return
		elseif not career then
			message.Text = why or "COULDN'T LOAD THIS CAREER"
			return
		end
		levelText.Text = `LEVEL {career.level}`
		title.Visible = true

		local add: TextButton? = nil
		if not career.friend and who.add then
			add = Style.button("ADD FRIEND", false, {
				Name = "AddFriend",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 108),
				Size = UDim2.fromOffset(140, 34),
				Parent = box,
			});
			(add :: TextButton).Activated:Connect(who.add)
		end

		local buttons: { [string]: TextButton } = {}
		local function show(mode: string)
			for id, button in buttons do
				local on = id == mode
				button.BackgroundColor3 = if on then Parts.White else Parts.Black
				button.BackgroundTransparency = if on then 0.05 else 0.5
				button.TextColor3 = if on then Parts.Black else Parts.White
			end
			local own = career.modes[mode] or {}
			showTotals(tiles, own.totals or {})
			for _, row in list:GetChildren() do
				if row:IsA("GuiObject") then
					row:Destroy()
				end
			end
			list.CanvasPosition = Vector2.zero
			local matches = own.matches or {}
			for index, match in if career.friend then matches else {} do
				matchRow(match, index).Parent = list
			end
			message.Visible = not career.friend or #matches == 0
			message.Text = if career.friend then "NO MATCHES PLAYED YET" else "ONLY FRIENDS CAN SEE THEIR MATCH HISTORY"
		end

		-- a tab for each mode, starting on the one played last
		local first, latest = GameModes[1].Id, 0
		for index, mode in GameModes do
			local button = Style.button(mode.Name, false, {
				Name = mode.Id,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new((index - 0.5) / #GameModes, 0, 0.5, 0),
				Size = UDim2.new(1 / #GameModes, -6, 1, 0),
				TextSize = 12,
				Parent = tabs,
			})
			button.Activated:Connect(function()
				show(mode.Id)
			end)
			buttons[mode.Id] = button
			local own = career.modes[mode.Id]
			local newest = own and own.matches and own.matches[1]
			if newest and newest.at > latest then
				first, latest = mode.Id, newest.at
			end
		end
		show(first)
	end)
	return close
end

return CareerPanel

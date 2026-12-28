-- Someone's career (CareerView) in a window over whatever is behind. CareerPanel.show(parent, who { id, display, add (sends a
-- friend request, if they can be sent one) }, view (asks the server; yields), closed, room, small). `parent` is all of the
-- screen, and `room` how big that is in the menu's pixels (Stage). Pressing the X or outside the window takes it away.
-- Returns how to do that.
local TweenService = game:GetService("TweenService")

local CareerView = require(script.Parent.CareerView)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local Layers = require(script.Parent.Parent.Menu:WaitForChild("Layers"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Pop = require(script.Parent.Parent.Pop)

local offset = UDim2.fromOffset

local CareerPanel = {}

local BIG = Vector2.new(1080, 820) -- at most
local ROOM = 4 -- for the lines round it, which stick out

function CareerPanel.show(parent: GuiObject, who: any, view: () -> (any, string?), closed: () -> (), room: Vector2, small: boolean): () -> ()
	local shown = CareerView.new()
	shown.who(who.id, who.display)
	local header = Kit.header()
	header.title.Text, header.note.Text = who.display, ""
	local corner, cross = Kit.close(if small then 24 else 36)
	corner.Parent, shown.tabs.frame.Parent = header.frame, header.frame
	local body = Kit.panel({ Name = "Window", BackgroundTransparency = 0.08, shown.frame })
	header.frame.BackgroundTransparency = 0.04
	body.BackgroundColor3 = Color3.fromRGB(26, 28, 33) -- or what is in it, which is black, couldn't be seen
	local inner = Kit.holder("Inner", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), header.frame, body })
	local box = Kit.holder("Box", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), inner }) -- (Active, or pressing it would press what is behind)
	local cover = New "TextButton" {
		Name = "Career",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 1,
		ZIndex = 20,
		box,
		Parent = parent,
	}

	local function fit(): UDim2
		local size = Vector2.new(math.min(BIG.X, room.X - 24), math.min(BIG.Y, room.Y - (if small then 16 else 80)))
		local tall, gap, pad = if small then 36 else 60, if small then 6 else 10, if small then 10 else 24
		inner.Size = offset(size.X, size.Y)
		header.frame.Size = offset(size.X, tall)
		header.fit(tall, small, false)
		local cross = if small then 24 else 36
		corner.Position = offset(size.X - cross - (if small then 8 else 14), (tall - cross) / 2)
		local high = if small then 26 else 42
		local wide = shown.tabs.fit(high, if small then 11 else 16)
		shown.tabs.frame.Position = offset(size.X - cross - wide - (if small then 16 else 30), (tall - high) / 2)
		header.title.Size = UDim2.new(0, size.X - cross - wide - (if small then 50 else 90), 1, 0)
		header.title.TextTruncate = Enum.TextTruncate.AtEnd
		body.Position, body.Size = offset(0, tall + gap), offset(size.X, size.Y - tall - gap)
		shown.frame.Position = offset(pad, pad)
		shown.fit(size.X - pad * 2, size.Y - tall - gap - pad * 2, small)
		return offset(size.X + ROOM * 2, size.Y + ROOM * 2)
	end

	local function close()
		if cover.Parent then
			cover:Destroy()
			closed()
		end
	end
	cover.Activated:Connect(close)
	cross.Activated:Connect(close)
	Layers.add(cover, close, "CLOSE").tabs = shown.tabs
	TweenService:Create(cover, TweenInfo.new(0.15), { BackgroundTransparency = 0.4 }):Play()
	Pop.open(box, fit())

	task.spawn(function()
		local career, why = view()
		if not cover.Parent then
			return
		end
		shown.set(career, why or "COULDN'T LOAD THIS CAREER")
		if career and not career.friend and who.add then
			shown.action("ADD FRIEND", who.add)
		end
	end)
	return close
end

return CareerPanel

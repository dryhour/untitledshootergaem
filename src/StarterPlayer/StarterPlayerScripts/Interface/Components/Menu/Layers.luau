-- What can be over the menu's pages: the pop-ups, the friends panel, the lists to pick from. On a controller the one on top
-- keeps the selection to itself, and B does what it says (Lobby/PadMenu).
--   Layers.add(frame, back, words) -> layer. `frame` counts for as long as it can be seen, and is forgotten once it is
--     destroyed. back() is what B does, and `words` what the hint calls that. More can be set on it: first() gives what is
--     selected first; tabs (Tabs), which X goes through; stick: it uses the right stick and the bumpers itself; ready:
--     nothing is selected before then (os.clock()); open(): whether it is, for one that can still be seen as it closes.
--   Layers.top() -> the one on top, or nil. Layers.showing(object): whether it can be seen.
--   Layers.first(parent) -> what to select first in there: the lowest SelectionOrder, then the highest on the screen.
local ROW = 8 -- pixels: things this close in height are in the same row

local Layers = {}

export type Layer = {
	frame: GuiObject,
	back: () -> (),
	words: string?,
	first: (() -> GuiObject?)?,
	tabs: any,
	stick: boolean?,
	ready: number?,
	open: (() -> boolean)?,
	friends: boolean?, -- it is the friends panel
}

local layers: { Layer } = {}

function Layers.add(frame: GuiObject, back: () -> (), words: string?): Layer
	local layer: Layer = { frame = frame, back = back, words = words }
	table.insert(layers, layer)
	frame.SelectionGroup = true
	for _, way in { "Up", "Down", "Left", "Right" } do
		(frame :: any)["SelectionBehavior" .. way] = Enum.SelectionBehavior.Stop
	end
	frame.Destroying:Once(function()
		table.remove(layers, table.find(layers, layer))
	end)
	return layer
end

function Layers.showing(object: Instance): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled and at.Parent ~= nil
		end
		at = at.Parent
	end
	return false
end

function Layers.top(): Layer?
	local best: Layer?, highest = nil, -math.huge
	for _, layer in layers do -- the later ones are over the earlier ones in the same gui
		if Layers.showing(layer.frame) and (not layer.open or layer.open()) then
			local order = (layer.frame:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui).DisplayOrder
			if order >= highest then
				best, highest = layer, order
			end
		end
	end
	return best
end

-- Whether a controller can be on it. (Not on a box to type in: only if they go there themselves.)
function Layers.selectable(object: Instance): boolean
	return object:IsA("GuiObject") and object.Selectable and object.Interactable and Layers.showing(object)
end

function Layers.first(parent: GuiObject): GuiObject?
	if Layers.selectable(parent) then
		return parent
	end
	local best: GuiObject? = nil
	for _, object in parent:GetDescendants() do
		if object:IsA("GuiButton") and Layers.selectable(object) then
			if not best then
				best = object
				continue
			end
			local order, at, to = object.SelectionOrder - best.SelectionOrder, object.AbsolutePosition, best.AbsolutePosition
			if order < 0 or order == 0 and (at.Y < to.Y - ROW or math.abs(at.Y - to.Y) <= ROW and at.X < to.X) then
				best = object
			end
		end
	end
	return best
end

return Layers

-- Which tool each player and bot has in hand. Tools stay in the Backpack the whole time and never go into a body
-- (bodies are on their way to living only on the server). The server knows what everyone holds; a client knows what
-- it holds itself (InventoryController keeps it, and tells the server).
--
-- What a body shows in its hand is a copy of the tool, a Model named LOOK (dress): the tool's parts welded to the right
-- hand the way Roblox holds a tool, its attributes kept up to date, and its tags as the "Tags" attribute (isA). It
-- has no tags of its own, so nothing that sets up guns by tag mistakes it for one.
local CollectionService = game:GetService("CollectionService")

local BodyGrips = require(script.Parent:WaitForChild("BodyGrips"))

local Held = {}

Held.LOOK = "HeldLook"
Held.REFITS = "Refits" -- on a gun, counting the times its parts were made again (GunBuilder.refit)

type Listener = (who: any, tool: Tool?, was: Tool?) -> ()

local held: { [any]: Tool } = {}
local bodies: { [any]: Instance } = {} -- the body each took theirs out in: a new life starts with empty hands
local watches: { [any]: RBXScriptConnection } = {}
local listeners: { Listener } = {}

local function bagOf(who: any): Instance?
	return who:FindFirstChildOfClass("Backpack")
end

-- The tool `who` has in hand, if any.
function Held.get(who: any): Tool?
	local tool = held[who]
	if tool and bodies[who] ~= who.Character then
		return nil
	end
	return tool
end

-- Puts `tool` (one of theirs, in their Backpack) in `who`'s hand, or nothing. Tells everyone listening.
-- It tells nobody else: Held.equip does that too.
function Held.set(who: any, tool: Tool?)
	local was = Held.get(who)
	if was == tool and held[who] == tool then
		return
	end
	if watches[who] then
		watches[who]:Disconnect()
		watches[who] = nil
	end
	held[who] = tool :: any
	bodies[who] = who.Character
	if tool then
		local watched = tool
		-- taken out of the Backpack (dropped, sold, thrown, destroyed): no longer in hand
		watches[who] = watched.AncestryChanged:Connect(function()
			if held[who] == watched and watched.Parent ~= bagOf(who) then
				Held.set(who, nil)
			end
		end)
	end
	for _, listener in listeners do
		task.spawn(listener, who, tool, was)
	end
end

-- Passes a change on: set by InventoryService (server: tells the owner) and InventoryController (client: asks the
-- server). Called with whoever's hand changed and what is in it now.
Held.send = nil :: ((who: any, tool: Tool?) -> ())?

-- What everything else calls in place of Humanoid:EquipTool and UnequipTools: puts it in hand here and passes it on.
function Held.equip(who: any, tool: Tool?)
	if Held.get(who) == tool then
		return
	end
	Held.set(who, tool)
	if Held.send then
		Held.send(who, tool)
	end
end

-- Forgets `who` (they left).
function Held.forget(who: any)
	Held.set(who, nil)
	held[who] = nil
	bodies[who] = nil
end

-- Calls `listener(who, tool, was)` whenever what someone holds changes.
function Held.onChanged(listener: Listener): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- The copy a body holds, if it holds one.
function Held.look(character: Instance?): Model?
	return character and character:FindFirstChild(Held.LOOK) :: Model?
end

-- Whether a held copy (or a real tool) has a tag.
function Held.isA(item: Instance?, tag: string): boolean
	if not item then
		return false
	end
	if item:HasTag(tag) then
		return true
	end
	local tags = item:GetAttribute("Tags")
	return typeof(tags) == "string" and table.find(string.split(tags, ","), tag) ~= nil
end

local mirrors: { [Model]: RBXScriptConnection } = {}

-- Gives `character` a copy of `tool` in its right hand, in place of what it held before; nil empties the hand.
function Held.dress(character: Model, tool: Tool?)
	local old = Held.look(character)
	if old then
		if mirrors[old] then
			mirrors[old]:Disconnect()
			mirrors[old] = nil
		end
		old:Destroy()
	end
	local hand = character:FindFirstChild("RightHand") :: BasePart?
	if not tool or not hand then
		return
	end
	local look = Instance.new("Model")
	look.Name = Held.LOOK
	-- the whole tool at once, so the welds between its parts point at the copies
	local wasArchivable = tool.Archivable
	tool.Archivable = true
	local copy = tool:Clone()
	tool.Archivable = wasArchivable
	for _, child in copy:GetChildren() do
		if child:IsA("LuaSourceContainer") or child:IsA("Sound") then
			child:Destroy()
		else
			child.Parent = look
		end
	end
	copy:Destroy()
	for _, item in look:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
		end
	end
	for name, value in tool:GetAttributes() do
		look:SetAttribute(name, value)
	end
	look:SetAttribute("Tags", table.concat(CollectionService:GetTags(tool), ","))
	look:SetAttribute("Tool", tool.Name)
	mirrors[look] = tool.AttributeChanged:Connect(function(name)
		if name == Held.REFITS then
			-- its parts were made again (a sight put on, say): so is the copy
			task.defer(function()
				if Held.look(character) == look then
					Held.dress(character, tool)
				end
			end)
			return
		end
		look:SetAttribute(name, tool:GetAttribute(name))
	end)
	look.Destroying:Connect(function()
		if mirrors[look] then
			mirrors[look]:Disconnect()
			mirrors[look] = nil
		end
	end)

	local handle = look:FindFirstChild("Handle") :: BasePart?
	if handle then
		local attachment = hand:FindFirstChild("RightGripAttachment") :: Attachment?
		local weld = Instance.new("Weld")
		weld.Name = "RightGrip" -- as Roblox names the one it holds a tool with
		weld.Part0 = hand
		weld.Part1 = handle
		weld.C0 = if attachment then attachment.CFrame else CFrame.new(0, -1, 0)
		weld.C1 = BodyGrips.weld(tool, weld.C0.Rotation)
		weld.Parent = hand
		look.Destroying:Connect(function()
			weld:Destroy()
		end)
		-- all of it to the hand at once: its weld constraints keep whatever spacing they find when it goes in the world
		local move = hand.CFrame * weld.C0 * weld.C1:Inverse() * handle.CFrame:Inverse()
		for _, item in look:GetDescendants() do
			if item:IsA("BasePart") then
				item.CFrame = move * item.CFrame
			end
		end
	end
	look.Parent = character
end

return Held

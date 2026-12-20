-- Puts attachments on guns and takes them off, at any time, also while one is in somebody's hand. Only
-- server scripts can: there is nothing here for clients to call. What there is to put on is in
-- Shared/Attachments.
--
--	AttachmentService:attach(tool, "ACR Suppressor")
--	AttachmentService:attach(tool, "Dot Holo") -- instead of the sight that was on it
--	AttachmentService:detach(tool, "Sight") -- back to the gun's own iron sights or scope
--
-- They only set the tool's attributes, so setting those on the server does the same:
--	tool:SetAttribute("MuzzleAttachment", "ACR Suppressor")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attachments = require(ReplicatedStorage:WaitForChild("Shared").Attachments)
local GunBuilder = require(script.Parent.Parent.Modules.GunBuilder)
local GunService = require(script.Parent.GunService)
local byInstance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("byInstance"))

local AttachmentService = {}

-- Returns whether there is such an attachment.
function AttachmentService.attach(_self, tool: Tool, name: string): boolean
	local attachment = Attachments.All[name]
	if not attachment then
		warn(`There is no attachment called "{name}"`)
		return false
	end
	tool:SetAttribute(Attachments.attribute(attachment.Slot), name)
	return true
end

function AttachmentService.detach(_self, tool: Tool, slot: string)
	tool:SetAttribute(Attachments.attribute(slot), nil)
end

-- Makes the gun match its attributes.
local function update(tool: Tool)
	local body = tool:FindFirstChild("gun")
	if not body or not tool:IsDescendantOf(game) then
		return
	end
	local wanted, fitted = Attachments.on(tool), Attachments.on(body)
	local changed = false
	for _, slot in Attachments.Slots do
		local name = wanted[slot]
		local attachment = name and Attachments.All[name]
		if name and (not attachment or attachment.Slot ~= slot) then
			warn(`"{name}" doesn't go in the {slot} slot of a gun`)
			wanted[slot] = fitted[slot]
			tool:SetAttribute(Attachments.attribute(slot), fitted[slot])
		end
		changed = changed or wanted[slot] ~= fitted[slot]
	end
	if changed then
		GunService:cancelReload(tool) -- the magazine in it is about to be a new part
		GunBuilder:refit(tool, wanted)
	end
end

local function watch(tool: Instance)
	if not tool:IsA("Tool") then
		return
	end
	local waiting = false
	local function soon()
		if not waiting then
			waiting = true
			task.defer(function() -- once for several changes together
				waiting = false
				update(tool)
			end)
		end
	end
	for _, slot in Attachments.Slots do
		tool:GetAttributeChangedSignal(Attachments.attribute(slot)):Connect(soon)
	end
	soon()
end

function AttachmentService.init(_self)
	local watched: { [Instance]: boolean } = byInstance()
	local function once(tool: Instance)
		if not watched[tool] then -- it is added again each time it changes hands
			watched[tool] = true
			watch(tool)
		end
	end
	CollectionService:GetInstanceAddedSignal("Gun"):Connect(once)
	for _, tool in CollectionService:GetTagged("Gun") do
		once(tool)
	end
end

return AttachmentService

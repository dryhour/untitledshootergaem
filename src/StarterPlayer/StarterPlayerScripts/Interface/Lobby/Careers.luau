-- Players' careers, asked of the server (CareerService) one after another and kept for a while: the home page, PLAY and the
-- party's cards all want them, and the server only answers one player so often.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GAP = 0.5 -- seconds between two questions; the server wants 0.4
local KEEP = 120 -- seconds an answer is used again for
local TRIES = 3

local Careers = {}

type Career = { level: number, friend: boolean, modes: any, most: any }
type Done = (Career?, string?) -> ()
local networker: any = nil
local known: { [number]: { at: number, career: Career } } = {}
local waiting: { { id: number, done: { Done }, tries: number } } = {}
local asking = false

local function work()
	if asking or not networker then
		return
	end
	asking = true
	while #waiting > 0 do
		local item = waiting[1]
		local ok, career, why = pcall(networker.fetch, networker, "view", item.id)
		table.remove(waiting, 1)
		if ok and career then
			known[item.id] = { at = os.clock(), career = career }
			for _, done in item.done do
				task.spawn(done, career)
			end
		elseif item.tries < TRIES then
			item.tries += 1
			table.insert(waiting, item)
		else
			for _, done in item.done do
				task.spawn(done, nil, if ok then why else nil)
			end
		end
		task.wait(GAP)
	end
	asking = false
end

-- Calls `done` with their career, soon, or with nothing and why if the server won't say.
function Careers.get(id: number, done: Done)
	local have = known[id]
	if have and os.clock() - have.at < KEEP then
		done(have.career)
		return
	end
	for _, item in waiting do
		if item.id == id then
			table.insert(item.done, done)
			return
		end
	end
	table.insert(waiting, { id = id, done = { done }, tries = 1 })
	task.spawn(work)
end

-- The same, but waits for it.
function Careers.view(id: number): (Career?, string?)
	local thread = coroutine.running()
	local career, why, answered = nil, nil, false
	Careers.get(id, function(new, reason)
		career, why, answered = new, reason, true
		if coroutine.status(thread) == "suspended" then
			task.spawn(thread)
		end
	end)
	if not answered then
		coroutine.yield()
	end
	return career, why
end

-- What is known about them now, without asking.
function Careers.known(id: number): Career?
	return known[id] and known[id].career
end

function Careers.start(_self)
	if not Players.LocalPlayer:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	networker = require(ReplicatedStorage.Packages.Networker).client.new("CareerService", {})
	work()
end

return Careers

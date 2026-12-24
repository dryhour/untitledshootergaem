-- A table keyed by instances that remembers each one for as long as it is in the game, and lets go of it after.
-- Use this, not a table with weak keys ({ __mode = "k" }), for anything that has to be remembered: what Lua holds of an
-- instance is only a stand-in for it, and with nothing else in our code holding that, a weak table forgets the
-- instance at the next garbage collection, though it is still standing there.
local GRACE = 10 -- seconds out of the game (moving between places, say) before it is let go of

-- Each instance is watched once, however many of these tables it is in.
type Watch = { stores: { any }, moved: RBXScriptConnection?, gone: RBXScriptConnection? }
local watches: { [Instance]: Watch } = {}

local function forget(instance: Instance)
	local watch = watches[instance]
	if not watch then
		return
	end
	watches[instance] = nil
	for _, store in watch.stores do
		rawset(store, instance, nil)
	end
	if watch.moved then
		watch.moved:Disconnect()
	end
	if watch.gone then
		watch.gone:Disconnect()
	end
end

local function byInstance(): any
	local store = {}
	return setmetatable(store, {
		-- only runs for an instance the table doesn't have yet
		__newindex = function(_, instance: Instance, value: any)
			rawset(store, instance, value)
			if value == nil then
				return
			end
			local known = watches[instance]
			if known then
				if not table.find(known.stores, store) then
					table.insert(known.stores, store)
				end
				return
			end
			local watch: Watch = { stores = { store } }
			watches[instance] = watch
			watch.gone = instance.Destroying:Connect(function()
				forget(instance)
			end)
			watch.moved = instance.AncestryChanged:Connect(function()
				if not instance:IsDescendantOf(game) then
					task.delay(GRACE, function()
						if watches[instance] == watch and not instance:IsDescendantOf(game) then
							forget(instance)
						end
					end)
				end
			end)
		end,
	})
end

return byInstance

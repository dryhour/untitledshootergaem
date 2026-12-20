-- A table keyed by instances that remembers each one for as long as it is in the game, and lets go of it after.
-- Use this, not a table with weak keys ({ __mode = "k" }), for anything that has to be remembered: what Lua holds of an
-- instance is only a stand-in for it, and with nothing else in our code holding that, a weak table forgets the
-- instance at the next garbage collection, though it is still standing there.
local GRACE = 10 -- seconds out of the game (moving between places, say) before it is let go of

local function byInstance(): any
	local watching: { [Instance]: boolean } = {}
	local store = {}
	return setmetatable(store, {
		-- only runs for an instance the table doesn't have yet
		__newindex = function(_, instance: Instance, value: any)
			rawset(store, instance, value)
			if value == nil or watching[instance] then
				return
			end
			watching[instance] = true
			local moved: RBXScriptConnection, gone: RBXScriptConnection
			local function forget()
				watching[instance] = nil
				rawset(store, instance, nil)
				moved:Disconnect()
				gone:Disconnect()
			end
			gone = instance.Destroying:Connect(forget)
			moved = instance.AncestryChanged:Connect(function()
				if not instance:IsDescendantOf(game) then
					task.delay(GRACE, function()
						if watching[instance] and not instance:IsDescendantOf(game) then
							forget()
						end
					end)
				end
			end)
		end,
	})
end

return byInstance

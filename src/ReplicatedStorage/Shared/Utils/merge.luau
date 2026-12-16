-- A copy of `base` with `changes` on top. Tables they both have are merged field by field.
local function merge(base: any, changes: any): any
	local result = table.clone(base)
	for key, value in changes do
		local isFields = typeof(value) == "table" and typeof(base[key]) == "table"
		result[key] = if isFields then merge(base[key], value) else value
	end
	return result
end

return merge

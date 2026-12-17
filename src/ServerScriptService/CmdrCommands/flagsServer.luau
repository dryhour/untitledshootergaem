local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)

return function(_context): string
	local lines = {}
	for name in FLAGS.DEFAULTS do
		table.insert(lines, `{name} = {tostring(FLAGS[name])}`)
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

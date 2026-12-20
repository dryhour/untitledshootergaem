-- Makes an instance from a table: named entries are its properties, the others its children.
--   New "Frame" { Name = "Box", Size = UDim2.fromScale(1, 1), New "UICorner" {} }
-- A child may also be a component (a table with its instance as `frame`). Gui objects start with no border, and
-- labels and pictures with no background.
local function start(instance: any)
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
		instance.BackgroundColor3 = Color3.new(1, 1, 1)
		if not instance:IsA("Frame") and not instance:IsA("GuiButton") then
			instance.BackgroundTransparency = 1
		end
	end
	if instance:IsA("TextLabel") then
		instance.TextColor3 = Color3.new(1, 1, 1)
	end
end

return function(class: string): ({ [any]: any }) -> any
	return function(spec: { [any]: any }): any
		local instance = Instance.new(class :: any) :: any
		start(instance)
		for key, value in spec do
			if type(key) == "string" then
				instance[key] = value
			end
		end
		for _, child in ipairs(spec) do
			local made = if typeof(child) == "Instance" then child else child.frame
			made.Parent = instance
		end
		return instance
	end
end

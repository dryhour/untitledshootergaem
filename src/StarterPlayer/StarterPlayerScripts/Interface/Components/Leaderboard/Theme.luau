local Theme = {
	Ally = Color3.fromRGB(72, 219, 203),
	Enemy = Color3.fromRGB(255, 104, 94),
	Low = Color3.fromRGB(94, 214, 130),
	Medium = Color3.fromRGB(255, 200, 87),
	High = Color3.fromRGB(255, 96, 96),
	Soft = Color3.fromRGB(178, 183, 192),

	Width = 860,
	Margin = 16,
	RowHeight = 42,
	RowGap = 3,

	Columns = {
		Status = { x = 12, width = 32 },
		Name = { title = "PLAYER", x = 58, width = 370, align = Enum.TextXAlignment.Left },
		Kills = { title = "K", x = 444, width = 52 },
		Deaths = { title = "D", x = 504, width = 52 },
		Assists = { title = "A", x = 564, width = 52 },
		Credits = { title = "CREDITS", x = 640, width = 90 },
		Ping = { title = "PING", x = 742, width = 74 },
	} :: { [string]: any },
}

return Theme

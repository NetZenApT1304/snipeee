--[[
	Theme
	Colours, fonts and sizing shared by every screen.
	The UI is authored on a 1600x900 canvas and scaled to fit any screen.
]]

local Theme = {}

local C = Color3.fromRGB

Theme.CanvasSize = Vector2.new(1600, 900)

Theme.Colors = {
	Bg = C(10, 12, 20),
	Bg2 = C(18, 21, 34),
	Panel = C(24, 28, 44),
	Panel2 = C(32, 37, 58),
	Panel3 = C(44, 51, 78),
	Stroke = C(62, 72, 104),
	StrokeLight = C(96, 108, 150),
	Text = C(242, 244, 250),
	TextDim = C(160, 168, 192),
	TextMuted = C(105, 114, 140),
	Gold = C(255, 202, 74),
	GoldLight = C(255, 233, 160),
	GoldDark = C(186, 124, 18),
	Green = C(58, 200, 118),
	GreenDark = C(28, 120, 70),
	Red = C(236, 72, 82),
	RedDark = C(150, 30, 40),
	Blue = C(72, 142, 255),
	BlueDark = C(36, 80, 180),
	Purple = C(160, 92, 255),
	PurpleDark = C(86, 40, 170),
	Cyan = C(60, 220, 230),
	Orange = C(255, 150, 50),
	Robux = C(0, 178, 99),
	White = C(255, 255, 255),
	Black = C(0, 0, 0),
}

Theme.Fonts = {
	Black = Enum.Font.GothamBlack,
	Bold = Enum.Font.GothamBold,
	Medium = Enum.Font.GothamMedium,
	Regular = Enum.Font.Gotham,
	Mono = Enum.Font.Code,
	Card = Enum.Font.SourceSansBold,
}

Theme.Corner = 12

-- Suit colours. FourColor gives each suit its own colour for readability.
Theme.SuitColors = {
	Two = { C(25, 25, 32), C(214, 32, 48), C(214, 32, 48), C(25, 25, 32) },
	Four = { C(25, 25, 32), C(214, 32, 48), C(30, 100, 220), C(20, 140, 60) },
}

Theme.Tips = {
	"Position matters: acting last gives you more information.",
	"Pot odds: if calling 100 to win 400, you need to win 20% of the time.",
	"Pocket pairs flop a set roughly 1 in 8 times.",
	"Don't chase draws without the right price.",
	"In ranked, survival matters: every place up earns more RP.",
	"Blinds rise in ranked - short stacks should look for a good spot to shove.",
	"A flush draw on the flop hits by the river about 35% of the time.",
	"Featured shop items rotate every day at midnight UTC - with 30% off!",
	"Log in every day to build your daily reward streak.",
	"Press F to fold, C to check/call and R to raise at the table.",
	"Tight is right early. Aggression wins late.",
	"Robux exclusive card backs and felts never rotate out of the shop.",
}

return Theme

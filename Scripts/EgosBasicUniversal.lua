-- Visuals Hub v2 - full UI, color wheel, rainbow, R6 + R15 skeletons
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local Settings = {
	Skeleton = true,
	Tracers = true,
	Rainbow = false,
	Hue = 0.42,
	Sat = 1,
	Val = 1,
	Brightness = 1,
	WalkSpeed = 16,
	JumpPower = 50,
	InfiniteJump = false,
}

local DEFAULTS = {WalkSpeed = 16, JumpPower = 50}

local BG = Color3.fromRGB(17, 17, 23)
local BG2 = Color3.fromRGB(26, 26, 34)
local BG3 = Color3.fromRGB(38, 38, 50)
local TEXT = Color3.fromRGB(235, 235, 245)
local SUBTEXT = Color3.fromRGB(130, 130, 150)

local function currentColor()
	if Settings.Rainbow then
		return Color3.fromHSV((tick() % 6) / 6, 1, 1)
	end
	return Color3.fromHSV(Settings.Hue, Settings.Sat, Settings.Val * Settings.Brightness)
end

local function make(class, props, parent)
	local obj = Instance.new(class)
	for k, v in props do
		(obj :: any)[k] = v
	end
	obj.Parent = parent
	return obj
end

local function tween(obj, time, props)
	TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props):Play()
end

-- Elements that follow the accent color (so rainbow mode recolors the whole UI)
local accentElements = {}
local function registerAccent(obj, prop, condition)
	table.insert(accentElements, {obj = obj, prop = prop, condition = condition})
end

-- ============ GUI SHELL ============
local screenGui = make("ScreenGui", {
	Name = "VisualHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LocalPlayer:WaitForChild("PlayerGui"))

local main = make("Frame", {
	Size = UDim2.new(0, 0, 0, 0),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
	Active = true,
}, screenGui)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, main)
local stroke = make("UIStroke", {Color = currentColor(), Thickness = 1.5, Transparency = 0.35}, main)
registerAccent(stroke, "Color")

local shadow = make("ImageLabel", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 60, 1, 60),
	Position = UDim2.new(0, -30, 0, -30),
	ZIndex = 0,
	Image = "rbxassetid://6014261993",
	ImageColor3 = Color3.new(0, 0, 0),
	ImageTransparency = 0.5,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Rect.new(49, 49, 450, 450),
}, main)

local header = make("Frame", {
	Size = UDim2.new(1, 0, 0, 46),
	BackgroundColor3 = BG2,
	BorderSizePixel = 0,
}, main)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, header)

make("TextLabel", {
	BackgroundTransparency = 1,
	Size = UDim2.new(0, 220, 1, 0),
	Position = UDim2.new(0, 16, 0, 0),
	Font = Enum.Font.GothamBold,
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = TEXT,
	Text = "ego's basic universal",
}, header)

local body = make("Frame", {
	Size = UDim2.new(1, 0, 1, -46),
	Position = UDim2.new(0, 0, 0, 46),
	BackgroundTransparency = 1,
}, main)

local function headerButton(x, symbol, color)
	local btn = make("TextButton", {
		Size = UDim2.new(0, 30, 0, 30),
		Position = UDim2.new(1, x, 0, 8),
		BackgroundColor3 = BG3,
		BackgroundTransparency = 0,
		Text = symbol,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = color,
		BorderSizePixel = 0,
	}, header)
	make("UICorner", {CornerRadius = UDim.new(0, 8)}, btn)
	btn.MouseEnter:Connect(function() tween(btn, 0.12, {BackgroundColor3 = color}) end)
	btn.MouseLeave:Connect(function() tween(btn, 0.12, {BackgroundColor3 = BG3}) end)
	return btn
end

local minimized = false
local minBtn = headerButton(-78, "-", TEXT)
local closeBtn = headerButton(-40, "X", Color3.fromRGB(255, 95, 115))

-- Dragging (grab the header)
do
	local dragging, dragStart, startPos = false, nil, nil
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, input.Position, main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

-- ============ SIDEBAR + PAGES ============
local sidebar = make("Frame", {
	Size = UDim2.new(0, 150, 1, 0),
	BackgroundColor3 = BG2,
	BorderSizePixel = 0,
}, body)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, sidebar)

local content = make("Frame", {
	Size = UDim2.new(1, -164, 1, -12),
	Position = UDim2.new(0, 154, 0, 6),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
}, body)

local pages, tabButtons = {}, {}
local activeTab = nil

local function switchTab(name)
	for n, page in pages do
		page.Visible = (n == name)
		if n == name then
			page.Position = UDim2.new(0, 24, 0, 0)
			tween(page, 0.22, {Position = UDim2.new(0, 0, 0, 0)})
		end
	end
	for n, btn in tabButtons do
		local active = (n == name)
		tween(btn, 0.18, {BackgroundColor3 = active and currentColor() or BG3})
		tween(btn, 0.18, {TextColor3 = active and Color3.fromRGB(12, 12, 16) or TEXT})
	end
	activeTab = name
end

local function makeTab(name, order)
	local btn = make("TextButton", {
		Size = UDim2.new(1, -20, 0, 38),
		Position = UDim2.new(0, 10, 0, 12 + (order - 1) * 46),
		BackgroundColor3 = BG3,
		Text = name,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = TEXT,
		BorderSizePixel = 0,
		AutoButtonColor = false,
	}, sidebar)
	make("UICorner", {CornerRadius = UDim.new(0, 8)}, btn)
	tabButtons[name] = btn
	btn.MouseButton1Click:Connect(function() switchTab(name) end)
	btn.MouseEnter:Connect(function()
		if activeTab ~= name then tween(btn, 0.12, {BackgroundColor3 = Color3.fromRGB(48, 48, 62)}) end
	end)
	btn.MouseLeave:Connect(function()
		if activeTab ~= name then tween(btn, 0.12, {BackgroundColor3 = BG3}) end
	end)
end

local function makePage(name)
	local page = make("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Visible = false,
	}, content)
	make("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, page)
	pages[name] = page
	return page
end

local function makeSection(parent, order, text)
	make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = SUBTEXT,
		Text = string.upper(text),
	}, parent)
end

-- ============ WIDGETS ============
local function makeToggle(parent, order, text, default, callback)
	local state = default
	local row = make("TextButton", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = BG2,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = order,
	}, parent)
	make("UICorner", {CornerRadius = UDim.new(0, 8)}, row)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -70, 1, 0),
		Position = UDim2.new(0, 10, 0, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TEXT,
		Text = text,
	}, row)
	local sw = make("Frame", {
		Size = UDim2.new(0, 44, 0, 22),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		BackgroundColor3 = state and currentColor() or BG3,
		BorderSizePixel = 0,
	}, row)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
	registerAccent(sw, "BackgroundColor3", function() return state end)
	local knob = make("Frame", {
		Size = UDim2.new(0, 16, 0, 16),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
	}, sw)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
	row.MouseButton1Click:Connect(function()
		state = not state
		tween(sw, 0.18, {BackgroundColor3 = state and currentColor() or BG3})
		tween(knob, 0.18, {Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)})
		callback(state)
	end)
	row.MouseEnter:Connect(function() tween(row, 0.12, {BackgroundColor3 = BG3}) end)
	row.MouseLeave:Connect(function() tween(row, 0.12, {BackgroundColor3 = BG2}) end)
end

local function makeSlider(parent, order, text, min, max, default, decimals, callback)
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundTransparency = 1,
		LayoutOrder = order,
	}, parent)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -110, 0, 18),
		Position = UDim2.new(0, 10, 0, 4),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TEXT,
		Text = text,
	}, row)
	local valueLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 90, 0, 18),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 4),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = TEXT,
		Text = tostring(default),
	}, row)
	registerAccent(valueLabel, "TextColor3")

	-- draggable hit area (bigger than the visible track so it is easy to grab)
	local hit = make("Frame", {
		Size = UDim2.new(1, -20, 0, 18),
		Position = UDim2.new(0, 10, 0, 26),
		BackgroundTransparency = 1,
	}, row)
	local track = make("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		Position = UDim2.new(0, 0, 0.5, -3),
		BackgroundColor3 = BG3,
		BorderSizePixel = 0,
	}, hit)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, track)

	local startFrac = (default - min) / (max - min)
	local fill = make("Frame", {
		Size = UDim2.new(startFrac, 0, 1, 0),
		BackgroundColor3 = currentColor(),
		BorderSizePixel = 0,
	}, track)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
	registerAccent(fill, "BackgroundColor3")

	local knob = make("Frame", {
		Size = UDim2.new(0, 14, 0, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(startFrac, 0, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, hit)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)

	local dragging = false
	local function setFromX(x)
		local f = math.clamp((x - hit.AbsolutePosition.X) / hit.AbsoluteSize.X, 0, 1)
		local value = min + (max - min) * f
		local mult = 10 ^ decimals
		value = math.floor(value * mult + 0.5) / mult
		fill.Size = UDim2.new(f, 0, 1, 0)
		knob.Position = UDim2.new(f, 0, 0.5, 0)
		valueLabel.Text = tostring(value)
		callback(value)
	end

	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

-- ============ COLOR REFRESH ============
-- Extra refresh jobs for things that are not simple accent properties
local extraRefresh = {}
local function refreshColors(col)
	col = col or currentColor()
	for _, e in accentElements do
		if not e.condition or e.condition() then
			(e.obj :: any)[e.prop] = col
		end
	end
	for _, fn in extraRefresh do
		fn(col)
	end
	for n, btn in tabButtons do
		if n == activeTab then
			btn.BackgroundColor3 = col
		end
	end
end

-- ============ TABS + PAGES ============
makeTab("Visuals", 1)
makeTab("Movement", 2)

local visualsPage = makePage("Visuals")
local movementPage = makePage("Movement")

-- ---- Visuals page ----
makeToggle(visualsPage, 1, "Skeleton", Settings.Skeleton, function(v) Settings.Skeleton = v end)
makeToggle(visualsPage, 2, "Tracers", Settings.Tracers, function(v) Settings.Tracers = v end)
makeToggle(visualsPage, 3, "Rainbow Mode", Settings.Rainbow, function(v) Settings.Rainbow = v end)
makeSection(visualsPage, 4, "Color")

-- Color wheel: ring of hue dots + saturation/brightness square
local wheelRow = make("Frame", {
	Size = UDim2.new(1, 0, 0, 150),
	BackgroundTransparency = 1,
	LayoutOrder = 5,
}, visualsPage)

local wheel = make("Frame", {
	Size = UDim2.new(0, 120, 0, 120),
	Position = UDim2.new(0, 12, 0, 12),
	BackgroundTransparency = 1,
}, wheelRow)

local SEGS = 36
for i = 0, SEGS - 1 do
	local hue = i / SEGS
	local angle = math.rad(hue * 360 - 90)
	local seg = make("TextButton", {
		Size = UDim2.new(0, 16, 0, 16),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, math.cos(angle) * 50, 0.5, math.sin(angle) * 50),
		BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
		Text = "",
		BorderSizePixel = 0,
		AutoButtonColor = false,
	}, wheel)
	make("UICorner", {CornerRadius = UDim.new(1, 0)}, seg)
	seg.MouseButton1Click:Connect(function()
		Settings.Hue = hue
		refreshColors()
	end)
end

local hueDot = make("Frame", {
	Size = UDim2.new(0, 8, 0, 8),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	ZIndex = 3,
}, wheel)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, hueDot)

local function updateHueDot()
	local angle = math.rad(Settings.Hue * 360 - 90)
	hueDot.Position = UDim2.new(0.5, math.cos(angle) * 50, 0.5, math.sin(angle) * 50)
end
updateHueDot()
table.insert(extraRefresh, function() updateHueDot() end)

-- Saturation / brightness square
local svBox = make("TextButton", {
	Size = UDim2.new(0, 100, 0, 100),
	Position = UDim2.new(0, 148, 0, 22),
	BackgroundColor3 = Color3.fromHSV(Settings.Hue, 1, 1),
	Text = "",
	BorderSizePixel = 0,
	AutoButtonColor = false,
}, wheelRow)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, svBox)

local whiteOverlay = make("Frame", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
}, svBox)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, whiteOverlay)
make("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, whiteOverlay)

local blackOverlay = make("Frame", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BorderSizePixel = 0,
	ZIndex = 2,
}, svBox)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, blackOverlay)
make("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	}),
}, blackOverlay)

table.insert(extraRefresh, function()
	svBox.BackgroundColor3 = Color3.fromHSV(Settings.Hue, 1, 1)
end)

local svDragging = false
local function setSV(pos)
	local fX = math.clamp((pos.X - svBox.AbsolutePosition.X) / svBox.AbsoluteSize.X, 0, 1)
	local fY = math.clamp((pos.Y - svBox.AbsolutePosition.Y) / svBox.AbsoluteSize.Y, 0, 1)
	Settings.Sat = fX
	Settings.Val = 1 - fY
	refreshColors()
end
svBox.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		svDragging = true
		setSV(input.Position)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if svDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		setSV(input.Position)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		svDragging = false
	end
end)

-- Live preview swatch
local preview = make("Frame", {
	Size = UDim2.new(0, 100, 0, 20),
	Position = UDim2.new(0, 148, 0, 126),
	BackgroundColor3 = currentColor(),
	BorderSizePixel = 0,
}, wheelRow)
make("UICorner", {CornerRadius = UDim.new(0, 6)}, preview)
registerAccent(preview, "BackgroundColor3")

-- ---- Movement page ----
makeSection(movementPage, 1, "Character")

local function applyMovement()
	local char = LocalPlayer.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = Settings.WalkSpeed
		hum.UseJumpPower = true
		hum.JumpPower = Settings.JumpPower
	end
end

makeSlider(movementPage, 2, "Walk Speed", 0, 100, Settings.WalkSpeed, 0, function(v)
	Settings.WalkSpeed = v
	applyMovement()
end)
makeSlider(movementPage, 3, "Jump Power", 0, 200, Settings.JumpPower, 0, function(v)
	Settings.JumpPower = v
	applyMovement()
end)
makeToggle(movementPage, 4, "Infinite Jump", Settings.InfiniteJump, function(v)
	Settings.InfiniteJump = v
end)

local resetBtn = make("TextButton", {
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundColor3 = BG3,
	Text = "Reset Movement",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = TEXT,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	LayoutOrder = 5,
}, movementPage)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, resetBtn)
resetBtn.MouseButton1Click:Connect(function()
	Settings.WalkSpeed = DEFAULTS.WalkSpeed
	Settings.JumpPower = DEFAULTS.JumpPower
	applyMovement()
	for _, child in movementPage:GetChildren() do
		if child:IsA("Frame") and child:FindFirstChildWhichIsA("TextLabel") then
			local lbl = child:FindFirstChildWhichIsA("TextLabel")
			if lbl.Text == "Walk Speed" or lbl.Text == "Jump Power" then
				child:Destroy()
			end
		end
	end
	makeSlider(movementPage, 2, "Walk Speed", 0, 100, DEFAULTS.WalkSpeed, 0, function(v)
		Settings.WalkSpeed = v
		applyMovement()
	end)
	makeSlider(movementPage, 3, "Jump Power", 0, 200, DEFAULTS.JumpPower, 0, function(v)
		Settings.JumpPower = v
		applyMovement()
	end)
end)
resetBtn.MouseEnter:Connect(function() tween(resetBtn, 0.12, {BackgroundColor3 = Color3.fromRGB(48, 48, 62)}) end)
resetBtn.MouseLeave:Connect(function() tween(resetBtn, 0.12, {BackgroundColor3 = BG3}) end)

-- ============ HEADER BUTTON ACTIONS ============
closeBtn.MouseButton1Click:Connect(function()
	tween(main, 0.25, {Size = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1})
	tween(shadow, 0.25, {ImageTransparency = 1})
	task.delay(0.3, function() screenGui:Destroy() end)
end)

minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		content.Visible = false
		sidebar.Visible = false
		tween(main, 0.25, {Size = UDim2.new(0, 300, 0, 46)})
	else
		tween(main, 0.25, {Size = UDim2.new(0, 540, 0, 380)})
		task.delay(0.15, function()
			content.Visible = true
			sidebar.Visible = true
		end)
	end
end)

-- Toggle keybind: Right Shift shows/hides the whole UI
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		main.Visible = not main.Visible
	end
end)

-- ============ RAINBOW + ACCENT LOOP ============
RunService.RenderStepped:Connect(function()
	if Settings.Rainbow then
		refreshColors()
	end
end)

-- ============ VISUALS: SKELETON + TRACERS ============
local R15_BONES = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
	{"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
	{"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
	{"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
	{"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
}
local R6_BONES = {
	{"Head", "Torso"},
	{"Torso", "Left Arm"}, {"Torso", "Right Arm"},
	{"Torso", "Left Leg"}, {"Torso", "Right Leg"},
}

local function getRigType(character)
	if character:FindFirstChild("UpperTorso") then
		return "R15"
	elseif character:FindFirstChild("Torso") then
		return "R6"
	end
	return nil
end

local tracerFolder = make("Folder", {Name = "TracerFolder"}, screenGui)

local function createVisuals(character)
	local player = Players:GetPlayerFromCharacter(character)
	if not player or player == LocalPlayer then return end

	local folder = make("Folder", {Name = "SkeletonVisuals"}, character)

	local bones = {}
	for _, pair in R15_BONES do
		local line = make("LineHandleAdornment", {
			AlwaysOnTop = true, ZIndex = 5, Thickness = 3, Visible = false,
		}, folder)
		table.insert(bones, {line = line, partA = pair[1], partB = pair[2]})
	end
	for _, pair in R6_BONES do
		local line = make("LineHandleAdornment", {
			AlwaysOnTop = true, ZIndex = 5, Thickness = 3, Visible = false,
		}, folder)
		table.insert(bones, {line = line, partA = pair[1], partB = pair[2]})
	end

	local tracer = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = currentColor(),
		BorderSizePixel = 0,
		Visible = false,
		Size = UDim2.fromOffset(100, 2),
	}, tracerFolder)

	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not character.Parent then
			tracer:Destroy()
			conn:Disconnect()
			return
		end

		local col = currentColor()

		for _, bone in bones do
			local pA = character:FindFirstChild(bone.partA)
			local pB = character:FindFirstChild(bone.partB)
			if Settings.Skeleton and pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart") then
				bone.line.Adornee = pA
				bone.line.Color3 = col
				bone.line.Length = (pA.Position - pB.Position).Magnitude
				bone.line.CFrame = CFrame.lookAt(Vector3.zero, pA.CFrame:PointToObjectSpace(pB.Position))
				bone.line.Visible = true
			else
				bone.line.Visible = false
			end
		end

		local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
		if Settings.Tracers and root and root:IsA("BasePart") then
			local screenPos, onScreen = Camera:WorldToViewportPoint(root.Position)
			if onScreen then
				local viewport = Camera.ViewportSize
				local startPos = Vector2.new(viewport.X / 2, viewport.Y)
				local endPos = Vector2.new(screenPos.X, screenPos.Y)
				local diff = endPos - startPos
				tracer.BackgroundColor3 = col
				tracer.Position = UDim2.fromOffset((startPos.X + endPos.X) / 2, (startPos.Y + endPos.Y) / 2)
				tracer.Size = UDim2.fromOffset(diff.Magnitude, 2)
				tracer.Rotation = math.deg(math.atan2(diff.Y, diff.X))
				tracer.Visible = true
			else
				tracer.Visible = false
			end
		else
			tracer.Visible = false
		end
	end)
end

local function onPlayerAdded(player)
	if player == LocalPlayer then return end
	player.CharacterAdded:Connect(createVisuals)
	if player.Character then
		createVisuals(player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)

-- ============ MOVEMENT: INFINITE JUMP + APPLY ON SPAWN ============
UserInputService.JumpRequest:Connect(function()
	if Settings.InfiniteJump then
		local char = LocalPlayer.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
	end
end)

LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.5)
	applyMovement()
end)
applyMovement()

-- ============ START ============
switchTab("Visuals")
tween(main, 0.35, {Size = UDim2.new(0, 540, 0, 380)})

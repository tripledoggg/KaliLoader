-- ego's scripts - single-tab launcher using the same UI layout
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

-- Edit, add, or remove entries here: { Name = "...", Url = "..." }
local Scripts = {
	{ Name = "Animeware cracked (Murder Mystery Duels)", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/AnimeWareCracked.lua" },
	{ Name = "Egos Basic Universal", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/EgosBasicUniversal.lua" },
    { Name = "HomoHub Universal", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/HomoHub.lua" },
    { Name = "Hood Customs AimLock", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/HoodCustomsLock.lua" },
    { Name = "Scary Spelling", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/ScarySpelling.lua" },
    { Name = "Visuals Hub Universal", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/VisualsHub.lua" },
    { Name = "Flee The Facility", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/fleethefacility.lua" },
    { Name = "Snipe for Animals", Url = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/snipeforanimals.lua" },
}

local BG = Color3.fromRGB(17, 17, 23)
local BG2 = Color3.fromRGB(26, 26, 34)
local BG3 = Color3.fromRGB(38, 38, 50)
local TEXT = Color3.fromRGB(235, 235, 245)
local SUBTEXT = Color3.fromRGB(130, 130, 150)
local ACCENT = Color3.fromRGB(48, 214, 156)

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

local function launchScript(entry)
	local ok, err = pcall(function()
		local source = game:HttpGet(entry.Url)
		local fn = loadstring(source)
		if not fn then
			error("loadstring returned nil")
		end
		fn()
	end)
	if not ok then
		warn("[ego's scripts] Failed to launch " .. tostring(entry.Name) .. ": " .. tostring(err))
	end
end

-- ============ GUI SHELL ============
local screenGui = make("ScreenGui", {
	Name = "EgosScripts",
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
make("UIStroke", {Color = ACCENT, Thickness = 1.5, Transparency = 0.35}, main)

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
	Text = "ego's scripts",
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

-- ============ SIDEBAR + HOME PAGE ============
local sidebar = make("Frame", {
	Size = UDim2.new(0, 150, 1, 0),
	BackgroundColor3 = BG2,
	BorderSizePixel = 0,
}, body)
make("UICorner", {CornerRadius = UDim.new(0, 12)}, sidebar)

local homeTab = make("TextButton", {
	Size = UDim2.new(1, -20, 0, 38),
	Position = UDim2.new(0, 10, 0, 12),
	BackgroundColor3 = ACCENT,
	Text = "Home",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(12, 12, 16),
	BorderSizePixel = 0,
	AutoButtonColor = false,
}, sidebar)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, homeTab)

local content = make("ScrollingFrame", {
	Size = UDim2.new(1, -164, 1, -12),
	Position = UDim2.new(0, 154, 0, 6),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)

local listLayout = make("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, content)

make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	LayoutOrder = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = SUBTEXT,
	Text = "SCRIPTS",
}, content)

for i, entry in Scripts do
	local row = make("TextButton", {
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = BG2,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = i,
	}, content)
	make("UICorner", {CornerRadius = UDim.new(0, 8)}, row)

	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -84, 1, 0),
		Position = UDim2.new(0, 12, 0, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TEXT,
		Text = entry.Name,
	}, row)

	local badge = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 64, 1, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = ACCENT,
		Text = "RUN",
	}, row)

	row.MouseEnter:Connect(function()
		tween(row, 0.12, {BackgroundColor3 = BG3})
		badge.TextColor3 = TEXT
	end)
	row.MouseLeave:Connect(function()
		tween(row, 0.12, {BackgroundColor3 = BG2})
		badge.TextColor3 = ACCENT
	end)
	row.MouseButton1Click:Connect(function()
		badge.Text = "LOADING"
		task.spawn(function()
			launchScript(entry)
			if badge.Parent then
				badge.Text = "RUN"
			end
		end)
	end)
end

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

-- ============ START ============
tween(main, 0.35, {Size = UDim2.new(0, 540, 0, 380)})

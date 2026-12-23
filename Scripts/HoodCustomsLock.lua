local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local mouse = player:GetMouse()

local locked = false
local target = nil
local uiVisible = true
local activeTab = "COMBAT"
local tracerFilterText = ""
local espFilterText = ""

local LOCK_KEY = Enum.KeyCode.C
local HIDE_KEY = Enum.KeyCode.RightShift
local TARGET_PART = "Head"
local MAX_DISTANCE = 500

local COLOR_PRESETS = {
	{ name = "Orange", color = Color3.fromRGB(255, 110, 60) },
	{ name = "Cyan", color = Color3.fromRGB(0, 210, 255) },
	{ name = "Green", color = Color3.fromRGB(67, 181, 129) },
	{ name = "Red", color = Color3.fromRGB(255, 72, 92) },
	{ name = "Purple", color = Color3.fromRGB(178, 112, 255) },
}

local SETTINGS = {
	smoothingEnabled = true,
	smoothing = 0.22, -- 0.05 (snappy) to 0.90 (slow)
	chanceEnabled = true,
	hitChance = 50, -- 0 to 100 (%)
	missOffset = 0.65, -- studs offset when a shot rolls a miss
	espEnabled = true,
	tracerColor = COLOR_PRESETS[1].color,
	espColor = COLOR_PRESETS[2].color,
	tracerWidth = 2,
	tracerFromCenter = false,
	showTracerName = true,
}

local THEME = {
	CardBg = Color3.fromRGB(22, 24, 30),
	InputBg = Color3.fromRGB(34, 37, 46),
	Border = Color3.fromRGB(255, 110, 60),
	Accent = Color3.fromRGB(255, 110, 60),
	Text = Color3.fromRGB(240, 242, 248),
	Muted = Color3.fromRGB(195, 200, 214),
	Success = Color3.fromRGB(67, 181, 129),
}

local rng = Random.new()
local shotRollCache = {} -- [player] = { tick = number, hit = boolean, offset = Vector3 }

local function trim(s: string): string
	return s:match("^%s*(.-)%s*$") or ""
end

local function getGuiParent()
	local candidates = {}

	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then
			table.insert(candidates, hui)
		end
	end

	table.insert(candidates, CoreGui)

	if player then
		local ok, pg = pcall(function()
			return player:WaitForChild("PlayerGui", 3)
		end)
		if ok and pg then
			table.insert(candidates, pg)
		end
	end

	for _, candidate in ipairs(candidates) do
		local testGui = Instance.new("ScreenGui")
		testGui.Name = "__AimlockParentTest"
		testGui.Enabled = false
		local ok = pcall(function()
			testGui.Parent = candidate
		end)
		testGui:Destroy()
		if ok then
			return candidate
		end
	end

	return nil
end

local function getGuiInsetOffset(): Vector2
	local ok, topLeft = pcall(function()
		return GuiService:GetGuiInset()
	end)
	if ok and typeof(topLeft) == "Vector2" then
		return topLeft
	end
	return Vector2.zero
end

local function makeDraggable(dragHandle: GuiObject, targetFrame: GuiObject)
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = UDim2.new()

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = targetFrame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

local function createTracerLine()
	if type(Drawing) == "function" or (type(Drawing) == "table" and type(Drawing.new) == "function") then
		local ok, line = pcall(function()
			local l = Drawing.new("Line")
			l.Visible = false
			l.Thickness = SETTINGS.tracerWidth
			l.Transparency = 1
			l.Color = SETTINGS.tracerColor
			return l
		end)
		if ok and line then
			return {
				kind = "drawing",
				line = line,
			}
		end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AimlockTracerGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2147483646

	local parent = getGuiParent()
	if parent then
		pcall(function()
			gui.Parent = parent
		end)
	end

	local frame = Instance.new("Frame")
	frame.Name = "TracerLine"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = SETTINGS.tracerColor
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui

	return {
		kind = "gui",
		gui = gui,
		frame = frame,
	}
end

local tracer = createTracerLine()

local function setTracer(fromPos: Vector2?, toPos: Vector2?, color: Color3?, thickness: number?)
	if not fromPos or not toPos then
		if tracer.kind == "drawing" then
			tracer.line.Visible = false
		else
			tracer.frame.Visible = false
		end
		return
	end

	local c = color or SETTINGS.tracerColor
	local w = math.max(1, thickness or SETTINGS.tracerWidth)

	if tracer.kind == "drawing" then
		tracer.line.From = fromPos
		tracer.line.To = toPos
		tracer.line.Color = c
		tracer.line.Thickness = w
		tracer.line.Visible = true
	else
		local inset = getGuiInsetOffset()
		local a = fromPos + inset
		local b = toPos + inset
		local delta = b - a
		local dist = delta.Magnitude
		local mid = (a + b) * 0.5
		local angle = math.deg(math.atan2(delta.Y, delta.X))

		tracer.frame.BackgroundColor3 = c
		tracer.frame.Size = UDim2.fromOffset(math.max(dist, 1), w)
		tracer.frame.Position = UDim2.fromOffset(mid.X, mid.Y)
		tracer.frame.Rotation = angle
		tracer.frame.Visible = true
	end
end

local function destroyTracer()
	if tracer.kind == "drawing" then
		pcall(function()
			tracer.line:Remove()
		end)
	elseif tracer.gui then
		tracer.gui:Destroy()
	end
end

-- Specific-player ESP manager
local espObjects = {} -- [player] = { highlight: Highlight, billboard: BillboardGui, label: TextLabel }

local function clearEspForPlayer(p: Player)
	local entry = espObjects[p]
	if not entry then return end
	if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
	if entry.billboard then pcall(function() entry.billboard:Destroy() end) end
	espObjects[p] = nil
end

local function clearAllEsp()
	for p in pairs(espObjects) do
		clearEspForPlayer(p)
	end
end

local function updateEsp(matchedPlayer: Player?)
	if not SETTINGS.espEnabled or not matchedPlayer or not matchedPlayer.Character then
		clearAllEsp()
		return
	end

	for p in pairs(espObjects) do
		if p ~= matchedPlayer then
			clearEspForPlayer(p)
		end
	end

	local char = matchedPlayer.Character
	local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid or humanoid.Health <= 0 then
		clearEspForPlayer(matchedPlayer)
		return
	end

	local entry = espObjects[matchedPlayer]
	if not entry or entry.highlight.Adornee ~= char then
		clearEspForPlayer(matchedPlayer)

		local highlight = Instance.new("Highlight")
		highlight.Name = "AimlockEspHighlight"
		highlight.Adornee = char
		highlight.FillTransparency = 0.65
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = CoreGui

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "AimlockEspTag"
		billboard.Adornee = head
		billboard.Size = UDim2.fromOffset(160, 26)
		billboard.StudsOffset = Vector3.new(0, 2.2, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = CoreGui

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 0.35
		label.BackgroundColor3 = THEME.CardBg
		label.Font = Enum.Font.Code
		label.TextSize = 12
		label.TextStrokeTransparency = 0.4
		label.Parent = billboard

		entry = {
			highlight = highlight,
			billboard = billboard,
			label = label,
		}
		espObjects[matchedPlayer] = entry
	end

	entry.highlight.FillColor = SETTINGS.espColor
	entry.highlight.OutlineColor = SETTINGS.espColor
	entry.label.TextColor3 = SETTINGS.espColor

	local distStuds = 0
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if myRoot then
		distStuds = math.floor((head.Position - myRoot.Position).Magnitude)
	end
	entry.label.Text = string.format("%s [%dHP | %dm]", matchedPlayer.Name, math.floor(humanoid.Health), distStuds)
end

local function findPlayerByPartialName(query: string): Player?
	local q = string.lower(trim(query))
	if q == "" then
		return nil
	end

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and string.lower(p.Name) == q then
			return p
		end
	end

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and string.find(string.lower(p.Name), q, 1, true) then
			return p
		end
	end

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and string.find(string.lower(p.DisplayName), q, 1, true) then
			return p
		end
	end

	return nil
end

local function GetTarget()
	local closest = nil
	local shortestDist = math.huge

	for _, v in ipairs(Players:GetPlayers()) do
		if v ~= player and v.Character then
			local char = v.Character
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			local part = char:FindFirstChild(TARGET_PART)

			if humanoid and humanoid.Health > 0 and part then
				local pos, onScreen = camera:WorldToScreenPoint(part.Position)
				if onScreen then
					local dist = (Vector2.new(mouse.X, mouse.Y) - Vector2.new(pos.X, pos.Y)).Magnitude
					if dist < shortestDist and dist < MAX_DISTANCE then
						shortestDist = dist
						closest = part
					end
				end
			end
		end
	end
	return closest
end

local function rollShotOutcome(owner: Player?)
	local key = owner or target
	if not SETTINGS.chanceEnabled then
		return true, Vector3.zero
	end

	local now = os.clock()
	local cached = shotRollCache[key]
	if cached and (now - cached.tick) < 0.25 then
		return cached.hit, cached.offset
	end

	local roll = rng:NextNumber(0, 100)
	local hit = roll <= SETTINGS.hitChance
	local offset = Vector3.zero

	if not hit then
		local right = camera.CFrame.RightVector
		local up = camera.CFrame.UpVector
		local angle = rng:NextNumber(0, math.pi * 2)
		local mag = SETTINGS.missOffset
		offset = (right * math.cos(angle) + up * math.sin(angle)) * mag
	end

	shotRollCache[key] = {
		tick = now,
		hit = hit,
		offset = offset,
	}
	return hit, offset
end

local function createStatusUi()
	local parent = getGuiParent()
	if not parent then
		warn("[aimlock] No valid GUI parent found.")
		return nil, function() end, function() end, function() end, function() end
	end

	local existing = parent:FindFirstChild("AimlockStatusUI")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AimlockStatusUI"
	gui.Enabled = true
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2147483647
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local ok = pcall(function()
		gui.Parent = parent
	end)
	if not ok then
		warn("[aimlock] Failed to parent AimlockStatusUI.")
		gui:Destroy()
		return nil, function() end, function() end, function() end, function() end
	end

	local showBtn = Instance.new("TextButton")
	showBtn.Name = "ShowUiButton"
	showBtn.Size = UDim2.fromOffset(96, 28)
	showBtn.Position = UDim2.new(1, -110, 0.5, -14)
	showBtn.BackgroundColor3 = THEME.CardBg
	showBtn.BorderColor3 = THEME.Border
	showBtn.BorderSizePixel = 1
	showBtn.Font = Enum.Font.Code
	showBtn.TextSize = 11
	showBtn.TextColor3 = THEME.Accent
	showBtn.Text = "SHOW UI"
	showBtn.Visible = false
	showBtn.Parent = gui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(264, 290)
	card.Position = UDim2.new(1, -278, 0.5, -145)
	card.BackgroundColor3 = THEME.CardBg
	card.BorderColor3 = THEME.Border
	card.BorderSizePixel = 1
	card.Parent = gui

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 26)
	header.BackgroundColor3 = THEME.InputBg
	header.BorderSizePixel = 0
	header.Parent = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -60, 1, 0)
	title.Position = UDim2.fromOffset(8, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Code
	title.TextSize = 12
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = THEME.Accent
	title.Text = "AIMLOCK"
	title.Parent = header

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.fromOffset(46, 18)
	hideBtn.Position = UDim2.new(1, -50, 0.5, -9)
	hideBtn.BackgroundColor3 = THEME.CardBg
	hideBtn.BorderColor3 = THEME.Border
	hideBtn.BorderSizePixel = 1
	hideBtn.Font = Enum.Font.Code
	hideBtn.TextSize = 10
	hideBtn.TextColor3 = THEME.Text
	hideBtn.Text = "HIDE"
	hideBtn.Parent = header

	-- Tab bar
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -16, 0, 24)
	tabBar.Position = UDim2.fromOffset(8, 32)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = card

	local tabNames = { "COMBAT", "VISUALS", "ESP" }
	local tabButtons = {}
	local tabFrames = {}

	local function makeTabFrame(name: string)
		local f = Instance.new("Frame")
		f.Name = name .. "Tab"
		f.Size = UDim2.new(1, -16, 1, -64)
		f.Position = UDim2.fromOffset(8, 60)
		f.BackgroundTransparency = 1
		f.Visible = (name == activeTab)
		f.Parent = card
		tabFrames[name] = f
		return f
	end

	local combatTab = makeTabFrame("COMBAT")
	local visualsTab = makeTabFrame("VISUALS")
	local espTab = makeTabFrame("ESP")

	local function setActiveTab(name: string)
		activeTab = name
		for _, n in ipairs(tabNames) do
			tabFrames[n].Visible = (n == name)
			local btn = tabButtons[n]
			if btn then
				btn.BackgroundColor3 = (n == name) and THEME.Accent or THEME.InputBg
				btn.TextColor3 = (n == name) and THEME.CardBg or THEME.Text
			end
		end
	end

	for i, n in ipairs(tabNames) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1 / 3, -4, 1, 0)
		btn.Position = UDim2.new((i - 1) / 3, (i == 1) and 0 or 2, 0, 0)
		btn.BorderColor3 = THEME.Border
		btn.BorderSizePixel = 1
		btn.Font = Enum.Font.Code
		btn.TextSize = 10
		btn.Text = n
		btn.Parent = tabBar
		tabButtons[n] = btn

		btn.MouseButton1Click:Connect(function()
			setActiveTab(n)
		end)
	end

	local function makeToggle(parentFrame: GuiObject, y: number, labelText: string, initial: boolean, onToggle: (boolean) -> ())
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 24)
		btn.Position = UDim2.fromOffset(0, y)
		btn.BackgroundColor3 = THEME.InputBg
		btn.BorderColor3 = THEME.Border
		btn.BorderSizePixel = 1
		btn.Font = Enum.Font.Code
		btn.TextSize = 11
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Parent = parentFrame

		local state = initial
		local function refresh()
			btn.Text = string.format("  %s: %s", labelText, state and "ON" or "OFF")
			btn.TextColor3 = state and THEME.Success or THEME.Muted
		end
		refresh()

		btn.MouseButton1Click:Connect(function()
			state = not state
			refresh()
			onToggle(state)
		end)
		return btn
	end

	local function makeStepper(parentFrame: GuiObject, y: number, labelText: string, minVal: number, maxVal: number, step: number, initial: number, fmt: string, onChange: (number) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 24)
		row.Position = UDim2.fromOffset(0, y)
		row.BackgroundColor3 = THEME.InputBg
		row.BorderColor3 = THEME.Border
		row.BorderSizePixel = 1
		row.Parent = parentFrame

		local minus = Instance.new("TextButton")
		minus.Size = UDim2.fromOffset(26, 24)
		minus.BackgroundColor3 = THEME.CardBg
		minus.BorderSizePixel = 0
		minus.Font = Enum.Font.Code
		minus.TextSize = 13
		minus.TextColor3 = THEME.Text
		minus.Text = "-"
		minus.Parent = row

		local plus = Instance.new("TextButton")
		plus.Size = UDim2.fromOffset(26, 24)
		plus.Position = UDim2.new(1, -26, 0, 0)
		plus.BackgroundColor3 = THEME.CardBg
		plus.BorderSizePixel = 0
		plus.Font = Enum.Font.Code
		plus.TextSize = 13
		plus.TextColor3 = THEME.Text
		plus.Text = "+"
		plus.Parent = row

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -56, 1, 0)
		lbl.Position = UDim2.fromOffset(28, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Code
		lbl.TextSize = 10
		lbl.TextColor3 = THEME.Text
		lbl.Parent = row

		local val = initial
		local function refresh()
			lbl.Text = string.format("%s: " .. fmt, labelText, val)
		end
		refresh()

		local function adjust(delta: number)
			val = math.clamp(math.floor(((val + delta) / step) + 0.5) * step, minVal, maxVal)
			refresh()
			onChange(val)
		end

		minus.MouseButton1Click:Connect(function() adjust(-step) end)
		plus.MouseButton1Click:Connect(function() adjust(step) end)
	end

	-- COMBAT TAB
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Code
	statusLabel.TextSize = 11
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextColor3 = THEME.Muted
	statusLabel.Text = "Status: OFF"
	statusLabel.Parent = combatTab

	local chanceStateLabel = Instance.new("TextLabel")
	chanceStateLabel.Size = UDim2.new(1, 0, 0, 16)
	chanceStateLabel.Position = UDim2.fromOffset(0, 18)
	chanceStateLabel.BackgroundTransparency = 1
	chanceStateLabel.Font = Enum.Font.Code
	chanceStateLabel.TextSize = 10
	chanceStateLabel.TextXAlignment = Enum.TextXAlignment.Left
	chanceStateLabel.TextColor3 = THEME.Muted
	chanceStateLabel.Text = "Shot Roll: IDLE"
	chanceStateLabel.Parent = combatTab

	makeToggle(combatTab, 38, "Smoothing", SETTINGS.smoothingEnabled, function(v)
		SETTINGS.smoothingEnabled = v
	end)

	makeStepper(combatTab, 66, "Smooth", 0.05, 0.90, 0.05, SETTINGS.smoothing, "%.2f", function(v)
		SETTINGS.smoothing = v
	end)

	makeToggle(combatTab, 94, "Hit Chance", SETTINGS.chanceEnabled, function(v)
		SETTINGS.chanceEnabled = v
		table.clear(shotRollCache)
	end)

	makeStepper(combatTab, 122, "Chance %", 0, 100, 5, SETTINGS.hitChance, "%d%%", function(v)
		SETTINGS.hitChance = v
		table.clear(shotRollCache)
	end)

	makeStepper(combatTab, 150, "Miss Offset", 0.15, 2.50, 0.10, SETTINGS.missOffset, "%.2f", function(v)
		SETTINGS.missOffset = v
	end)

	local bindLabel = Instance.new("TextLabel")
	bindLabel.Size = UDim2.new(1, 0, 0, 18)
	bindLabel.Position = UDim2.fromOffset(0, 180)
	bindLabel.BackgroundTransparency = 1
	bindLabel.Font = Enum.Font.Code
	bindLabel.TextSize = 10
	bindLabel.TextXAlignment = Enum.TextXAlignment.Left
	bindLabel.TextColor3 = THEME.Text
	bindLabel.Text = string.format("[%s] Lock | [%s] Hide", LOCK_KEY.Name, HIDE_KEY.Name)
	bindLabel.Parent = combatTab

	-- VISUALS TAB (Tracer target + color + width + origin + name)
	local tracerBox = Instance.new("TextBox")
	tracerBox.Size = UDim2.new(1, -54, 0, 24)
	tracerBox.BackgroundColor3 = THEME.InputBg
	tracerBox.BorderColor3 = THEME.Border
	tracerBox.BorderSizePixel = 1
	tracerBox.ClearTextOnFocus = false
	tracerBox.Font = Enum.Font.Code
	tracerBox.TextSize = 11
	tracerBox.TextXAlignment = Enum.TextXAlignment.Left
	tracerBox.TextColor3 = THEME.Text
	tracerBox.PlaceholderText = "Tracer username..."
	tracerBox.PlaceholderColor3 = THEME.Muted
	tracerBox.Parent = visualsTab

	local tracerClear = Instance.new("TextButton")
	tracerClear.Size = UDim2.fromOffset(48, 24)
	tracerClear.Position = UDim2.new(1, -48, 0, 0)
	tracerClear.BackgroundColor3 = THEME.InputBg
	tracerClear.BorderColor3 = THEME.Border
	tracerClear.BorderSizePixel = 1
	tracerClear.Font = Enum.Font.Code
	tracerClear.TextSize = 10
	tracerClear.TextColor3 = THEME.Text
	tracerClear.Text = "CLEAR"
	tracerClear.Parent = visualsTab

	tracerBox:GetPropertyChangedSignal("Text"):Connect(function()
		tracerFilterText = tracerBox.Text
	end)
	tracerClear.MouseButton1Click:Connect(function()
		tracerBox.Text = ""
		tracerFilterText = ""
	end)

	local tracerStatus = Instance.new("TextLabel")
	tracerStatus.Size = UDim2.new(1, 0, 0, 16)
	tracerStatus.Position = UDim2.fromOffset(0, 28)
	tracerStatus.BackgroundTransparency = 1
	tracerStatus.Font = Enum.Font.Code
	tracerStatus.TextSize = 10
	tracerStatus.TextXAlignment = Enum.TextXAlignment.Left
	tracerStatus.TextColor3 = THEME.Muted
	tracerStatus.Text = "Tracer: NONE"
	tracerStatus.Parent = visualsTab

	makeStepper(visualsTab, 48, "Width", 1, 8, 1, SETTINGS.tracerWidth, "%dpx", function(v)
		SETTINGS.tracerWidth = v
	end)

	makeToggle(visualsTab, 76, "Origin Center", SETTINGS.tracerFromCenter, function(v)
		SETTINGS.tracerFromCenter = v
	end)

	makeToggle(visualsTab, 104, "Tracer Label", SETTINGS.showTracerName, function(v)
		SETTINGS.showTracerName = v
	end)

	local colorRow = Instance.new("Frame")
	colorRow.Size = UDim2.new(1, 0, 0, 24)
	colorRow.Position = UDim2.fromOffset(0, 136)
	colorRow.BackgroundTransparency = 1
	colorRow.Parent = visualsTab

	for i, preset in ipairs(COLOR_PRESETS) do
		local sw = Instance.new("TextButton")
		sw.Size = UDim2.new(1 / #COLOR_PRESETS, -4, 1, 0)
		sw.Position = UDim2.new((i - 1) / #COLOR_PRESETS, (i == 1) and 0 or 2, 0, 0)
		sw.BackgroundColor3 = preset.color
		sw.BorderColor3 = THEME.Text
		sw.BorderSizePixel = (i == 1) and 2 or 1
		sw.Font = Enum.Font.Code
		sw.TextSize = 9
		sw.TextColor3 = Color3.new(0, 0, 0)
		sw.Text = string.sub(preset.name, 1, 3)
		sw.Parent = colorRow

		sw.MouseButton1Click:Connect(function()
			SETTINGS.tracerColor = preset.color
			THEME.Accent = preset.color
			THEME.Border = preset.color
			title.TextColor3 = preset.color
			card.BorderColor3 = locked and THEME.Success or preset.color
		end)
	end

	-- ESP TAB (Specific person ESP + color)
	makeToggle(espTab, 0, "ESP Enabled", SETTINGS.espEnabled, function(v)
		SETTINGS.espEnabled = v
		if not v then clearAllEsp() end
	end)

	local espBox = Instance.new("TextBox")
	espBox.Size = UDim2.new(1, -54, 0, 24)
	espBox.Position = UDim2.fromOffset(0, 30)
	espBox.BackgroundColor3 = THEME.InputBg
	espBox.BorderColor3 = THEME.Border
	espBox.BorderSizePixel = 1
	espBox.ClearTextOnFocus = false
	espBox.Font = Enum.Font.Code
	espBox.TextSize = 11
	espBox.TextXAlignment = Enum.TextXAlignment.Left
	espBox.TextColor3 = THEME.Text
	espBox.PlaceholderText = "ESP username (partial)..."
	espBox.PlaceholderColor3 = THEME.Muted
	espBox.Parent = espTab

	local espClear = Instance.new("TextButton")
	espClear.Size = UDim2.fromOffset(48, 24)
	espClear.Position = UDim2.new(1, -48, 0, 30)
	espClear.BackgroundColor3 = THEME.InputBg
	espClear.BorderColor3 = THEME.Border
	espClear.BorderSizePixel = 1
	espClear.Font = Enum.Font.Code
	espClear.TextSize = 10
	espClear.TextColor3 = THEME.Text
	espClear.Text = "CLEAR"
	espClear.Parent = espTab

	espBox:GetPropertyChangedSignal("Text"):Connect(function()
		espFilterText = espBox.Text
	end)
	espClear.MouseButton1Click:Connect(function()
		espBox.Text = ""
		espFilterText = ""
		clearAllEsp()
	end)

	local espStatus = Instance.new("TextLabel")
	espStatus.Size = UDim2.new(1, 0, 0, 18)
	espStatus.Position = UDim2.fromOffset(0, 60)
	espStatus.BackgroundTransparency = 1
	espStatus.Font = Enum.Font.Code
	espStatus.TextSize = 10
	espStatus.TextXAlignment = Enum.TextXAlignment.Left
	espStatus.TextColor3 = THEME.Muted
	espStatus.Text = "ESP: NONE"
	espStatus.Parent = espTab

	local espColorRow = Instance.new("Frame")
	espColorRow.Size = UDim2.new(1, 0, 0, 24)
	espColorRow.Position = UDim2.fromOffset(0, 86)
	espColorRow.BackgroundTransparency = 1
	espColorRow.Parent = espTab

	for i, preset in ipairs(COLOR_PRESETS) do
		local sw = Instance.new("TextButton")
		sw.Size = UDim2.new(1 / #COLOR_PRESETS, -4, 1, 0)
		sw.Position = UDim2.new((i - 1) / #COLOR_PRESETS, (i == 1) and 0 or 2, 0, 0)
		sw.BackgroundColor3 = preset.color
		sw.BorderColor3 = THEME.Text
		sw.BorderSizePixel = 1
		sw.Font = Enum.Font.Code
		sw.TextSize = 9
		sw.TextColor3 = Color3.new(0, 0, 0)
		sw.Text = string.sub(preset.name, 1, 3)
		sw.Parent = espColorRow

		sw.MouseButton1Click:Connect(function()
			SETTINGS.espColor = preset.color
		end)
	end

	setActiveTab(activeTab)

	local function setUiVisible(visible: boolean)
		uiVisible = visible
		card.Visible = visible
		showBtn.Visible = not visible
	end

	hideBtn.MouseButton1Click:Connect(function() setUiVisible(false) end)
	showBtn.MouseButton1Click:Connect(function() setUiVisible(true) end)

	makeDraggable(header, card)
	makeDraggable(showBtn, showBtn)

	local function setStatus(state: string, targetName: string?)
		if state == "LOCKED" then
			statusLabel.Text = targetName and ("Status: ON (" .. targetName .. ")") or "Status: ON"
			statusLabel.TextColor3 = THEME.Success
			card.BorderColor3 = THEME.Success
		elseif state == "NO_TARGET" then
			statusLabel.Text = "Status: NO TARGET"
			statusLabel.TextColor3 = THEME.Accent
			card.BorderColor3 = THEME.Accent
		else
			statusLabel.Text = "Status: OFF"
			statusLabel.TextColor3 = THEME.Muted
			card.BorderColor3 = THEME.Border
		end
	end

	local function setTracerStatus(text: string, active: boolean)
		tracerStatus.Text = text
		tracerStatus.TextColor3 = active and THEME.Success or THEME.Muted
	end

	local function setEspStatus(text: string, active: boolean)
		espStatus.Text = text
		espStatus.TextColor3 = active and THEME.Success or THEME.Muted
	end

	local function setShotRollStatus(text: string, isHit: boolean?)
		chanceStateLabel.Text = text
		if isHit == true then
			chanceStateLabel.TextColor3 = THEME.Success
		elseif isHit == false then
			chanceStateLabel.TextColor3 = THEME.Accent
		else
			chanceStateLabel.TextColor3 = THEME.Muted
		end
	end

	return gui, setStatus, setTracerStatus, setEspStatus, setShotRollStatus, setUiVisible
end

local statusGui, setStatus, setTracerStatus, setEspStatus, setShotRollStatus, setUiVisible = createStatusUi()

local function clearLock(state: string?)
	locked = false
	target = nil
	table.clear(shotRollCache)
	setStatus(state or "OFF", nil)
	setShotRollStatus("Shot Roll: IDLE", nil)
end

local mouseShooting = false
UIS.InputBegan:Connect(function(input, gpe)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseShooting = true
		if locked and target and target.Parent then
			local owner = Players:GetPlayerFromCharacter(target.Parent)
			shotRollCache[owner or target] = nil
			local hit = rollShotOutcome(owner)
			setShotRollStatus(hit and "Shot Roll: HIT" or "Shot Roll: MISS (OFFSET)", hit)
		end
	end

	if input.KeyCode == HIDE_KEY and not gpe then
		setUiVisible(not uiVisible)
		return
	end

	if gpe then return end

	if input.KeyCode == LOCK_KEY then
		if not locked then
			target = GetTarget()
			if target then
				locked = true
				local owner = Players:GetPlayerFromCharacter(target.Parent)
				setStatus("LOCKED", owner and owner.DisplayName or target.Parent.Name)
			else
				setStatus("NO_TARGET", nil)
				task.delay(1.2, function()
					if not locked then
						setStatus("OFF", nil)
					end
				end)
			end
		else
			clearLock("OFF")
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseShooting = false
	end
end)

Players.PlayerRemoving:Connect(function(p)
	clearEspForPlayer(p)
	shotRollCache[p] = nil
end)

RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera or camera

	-- Combat aimlock + smoothing + hit chance offset while shooting
	if locked and target and target.Parent then
		local humanoid = target.Parent:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			local aimPos = target.Position
			if mouseShooting and SETTINGS.chanceEnabled then
				local owner = Players:GetPlayerFromCharacter(target.Parent)
				local hit, missOffsetVec = rollShotOutcome(owner)
				if not hit then
					aimPos = aimPos + missOffsetVec
				end
				setShotRollStatus(hit and "Shot Roll: HIT" or "Shot Roll: MISS (OFFSET)", hit)
			elseif not mouseShooting then
				setShotRollStatus(string.format("Shot Roll: %d%% READY", SETTINGS.hitChance), nil)
			end

			local desired = CFrame.new(camera.CFrame.Position, aimPos)
			if SETTINGS.smoothingEnabled then
				local alpha = math.clamp(1 - math.pow(SETTINGS.smoothing, dt * 60), 0.02, 1)
				camera.CFrame = camera.CFrame:Lerp(desired, alpha)
			else
				camera.CFrame = desired
			end
		else
			clearLock("OFF")
		end
	elseif locked then
		clearLock("OFF")
	end

	-- Tracer update
	local tQuery = trim(tracerFilterText)
	if tQuery == "" then
		setTracer(nil, nil)
		setTracerStatus("Tracer: NONE", false)
	else
		local matched = findPlayerByPartialName(tQuery)
		local char = matched and matched.Character
		local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		if not matched or not head or not hum or hum.Health <= 0 then
			setTracer(nil, nil)
			setTracerStatus(matched and ("Tracer: " .. matched.Name .. " (DEAD)") or "Tracer: NOT FOUND", false)
		else
			local screenPos, onScreen = camera:WorldToScreenPoint(head.Position)
			if not onScreen or screenPos.Z <= 0 then
				setTracer(nil, nil)
				setTracerStatus("Tracer: " .. matched.Name .. " (OFFSCREEN)", false)
			else
				local vp = camera.ViewportSize
				local origin = SETTINGS.tracerFromCenter and Vector2.new(vp.X * 0.5, vp.Y * 0.5) or Vector2.new(vp.X * 0.5, vp.Y)
				local dest = Vector2.new(screenPos.X, screenPos.Y)
				setTracer(origin, dest, SETTINGS.tracerColor, SETTINGS.tracerWidth)
				if SETTINGS.showTracerName then
					setTracerStatus("Tracer: -> " .. matched.Name, true)
				else
					setTracerStatus("Tracer: ACTIVE", true)
				end
			end
		end
	end

	-- Specific-player ESP update
	local eQuery = trim(espFilterText)
	if not SETTINGS.espEnabled or eQuery == "" then
		clearAllEsp()
		setEspStatus(SETTINGS.espEnabled and "ESP: NONE" or "ESP: OFF", false)
	else
		local matchedEsp = findPlayerByPartialName(eQuery)
		if matchedEsp then
			updateEsp(matchedEsp)
			setEspStatus("ESP: " .. matchedEsp.Name, true)
		else
			clearAllEsp()
			setEspStatus("ESP: NOT FOUND", false)
		end
	end
end)

if statusGui then
	statusGui.Destroying:Connect(function()
		locked = false
		target = nil
		clearAllEsp()
		destroyTracer()
	end)
end

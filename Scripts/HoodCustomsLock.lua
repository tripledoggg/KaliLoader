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
local menuVisible = true
local activeTab = "COMBAT"
local tracerFilterText = ""
local espFilterText = ""

local LOCK_KEY = Enum.KeyCode.C
local HIDE_KEY = Enum.KeyCode.RightShift
local TARGET_PART = "Head"
local TRACER_PART = "HumanoidRootPart"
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
	smoothing = 0.22,
	chanceEnabled = true,
	hitChance = 50,
	missOffset = 0.65,
	espEnabled = true,
	espBox = true,
	espBones = true,
	espGear = true,
	tracerColor = COLOR_PRESETS[1].color,
	espColor = COLOR_PRESETS[2].color,
	tracerWidth = 2,
	tracerFromCenter = false,
	showTracerName = true,
	tracerSubtractInset = false,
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
local shotRollCache = {}

local hasDrawing = (type(Drawing) == "function") or (type(Drawing) == "table" and type(Drawing.new) == "function")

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

-- Tracer renderer
local function createTracerLine()
	if hasDrawing then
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
	frame.AnchorPoint = Vector2.new(0, 0.5)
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
	local inset = SETTINGS.tracerSubtractInset and getGuiInsetOffset() or Vector2.zero

	local a = fromPos - inset
	local b = toPos - inset

	if tracer.kind == "drawing" then
		tracer.line.From = a
		tracer.line.To = b
		tracer.line.Color = c
		tracer.line.Thickness = w
		tracer.line.Visible = true
	else
		local delta = b - a
		local dist = delta.Magnitude
		local angle = math.deg(math.atan2(delta.Y, delta.X))

		tracer.frame.BackgroundColor3 = c
		tracer.frame.Size = UDim2.fromOffset(math.max(dist, 1), w)
		tracer.frame.Position = UDim2.fromOffset(a.X, a.Y)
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

-- Bone/Box/Gear ESP renderer
local R15_BONES = {
	{ "Head", "UpperTorso" },
	{ "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" },
	{ "LeftUpperArm", "LeftLowerArm" },
	{ "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" },
	{ "RightUpperArm", "RightLowerArm" },
	{ "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" },
	{ "LeftUpperLeg", "LeftLowerLeg" },
	{ "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" },
	{ "RightUpperLeg", "RightLowerLeg" },
	{ "RightLowerLeg", "RightFoot" },
}

local R6_BONES = {
	{ "Head", "Torso" },
	{ "Torso", "Left Arm" },
	{ "Torso", "Right Arm" },
	{ "Torso", "Left Leg" },
	{ "Torso", "Right Leg" },
}

local espDrawings = nil

local function initEspDrawings()
	if not hasDrawing then
		return nil
	end
	local ok, bundle = pcall(function()
		local box = Drawing.new("Square")
		box.Visible = false
		box.Thickness = 1.5
		box.Filled = false
		box.Transparency = 1
		box.Color = SETTINGS.espColor

		local tag = Drawing.new("Text")
		tag.Visible = false
		tag.Size = 14
		tag.Center = true
		tag.Outline = true
		tag.Color = SETTINGS.espColor
		tag.Font = 2

		local gearTag = Drawing.new("Text")
		gearTag.Visible = false
		gearTag.Size = 13
		gearTag.Center = true
		gearTag.Outline = true
		gearTag.Color = THEME.Text
		gearTag.Font = 2

		local boneLines = {}
		for i = 1, 14 do
			local l = Drawing.new("Line")
			l.Visible = false
			l.Thickness = 1.5
			l.Transparency = 1
			l.Color = SETTINGS.espColor
			boneLines[i] = l
		end

		return {
			box = box,
			tag = tag,
			gearTag = gearTag,
			bones = boneLines,
		}
	end)
	if ok then
		return bundle
	end
	return nil
end

espDrawings = initEspDrawings()

local fallbackEspObjects = {} -- used only when Drawing API is unavailable

local function hideEspDrawings()
	if not espDrawings then return end
	espDrawings.box.Visible = false
	espDrawings.tag.Visible = false
	espDrawings.gearTag.Visible = false
	for _, l in ipairs(espDrawings.bones) do
		l.Visible = false
	end
end

local function clearFallbackEsp()
	for p, entry in pairs(fallbackEspObjects) do
		if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
		if entry.billboard then pcall(function() entry.billboard:Destroy() end) end
		fallbackEspObjects[p] = nil
	end
end

local function clearAllEsp()
	hideEspDrawings()
	clearFallbackEsp()
end

local function destroyEsp()
	clearAllEsp()
	if espDrawings then
		pcall(function() espDrawings.box:Remove() end)
		pcall(function() espDrawings.tag:Remove() end)
		pcall(function() espDrawings.gearTag:Remove() end)
		for _, l in ipairs(espDrawings.bones) do
			pcall(function() l:Remove() end)
		end
		espDrawings = nil
	end
end

local function getEquippedGear(char: Model): string
	local tool = char:FindFirstChildOfClass("Tool")
	if tool then
		return tool.Name
	end
	return "Unarmed"
end

local function worldToScreenAdjusted(worldPos: Vector3): (Vector2?, boolean)
	local pos, onScreen = camera:WorldToScreenPoint(worldPos)
	if not onScreen or pos.Z <= 0 then
		return nil, false
	end
	local inset = SETTINGS.tracerSubtractInset and getGuiInsetOffset() or Vector2.zero
	return Vector2.new(pos.X, pos.Y) - inset, true
end

local function updateEsp(matchedPlayer: Player?)
	if not SETTINGS.espEnabled or not matchedPlayer or not matchedPlayer.Character then
		clearAllEsp()
		return
	end

	local char = matchedPlayer.Character
	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	local head = char:FindFirstChild("Head")
	local humanoid = char:FindFirstChildOfClass("Humanoid")

	if not root or not humanoid or humanoid.Health <= 0 then
		clearAllEsp()
		return
	end

	local gearName = getEquippedGear(char)
	local distStuds = 0
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if myRoot then
		distStuds = math.floor((root.Position - myRoot.Position).Magnitude)
	end

	if espDrawings then
		clearFallbackEsp()

		-- 2D bounding box from character parts
		local minX, minY = math.huge, math.huge
		local maxX, maxY = -math.huge, -math.huge
		local anyVisible = false

		for _, part in ipairs(char:GetChildren()) do
			if part:IsA("BasePart") then
				local p, ok = worldToScreenAdjusted(part.Position)
				if ok and p then
					anyVisible = true
					local half = part.Size * 0.5
					local c1, ok1 = worldToScreenAdjusted(part.Position + Vector3.new(0, half.Y, 0))
					local c2, ok2 = worldToScreenAdjusted(part.Position - Vector3.new(0, half.Y, 0))
					minX = math.min(minX, p.X, ok1 and c1.X or p.X, ok2 and c2.X or p.X)
					maxX = math.max(maxX, p.X, ok1 and c1.X or p.X, ok2 and c2.X or p.X)
					minY = math.min(minY, p.Y, ok1 and c1.Y or p.Y, ok2 and c2.Y or p.Y)
					maxY = math.max(maxY, p.Y, ok1 and c1.Y or p.Y, ok2 and c2.Y or p.Y)
				end
			end
		end

		if not anyVisible then
			hideEspDrawings()
			return
		end

		local pad = 4
		local boxW = math.max(12, (maxX - minX) + pad * 2)
		local boxH = math.max(18, (maxY - minY) + pad * 2)
		local boxX = minX - pad
		local boxY = minY - pad

		if SETTINGS.espBox then
			espDrawings.box.Position = Vector2.new(boxX, boxY)
			espDrawings.box.Size = Vector2.new(boxW, boxH)
			espDrawings.box.Color = SETTINGS.espColor
			espDrawings.box.Visible = true
		else
			espDrawings.box.Visible = false
		end

		espDrawings.tag.Position = Vector2.new(boxX + boxW * 0.5, boxY - 16)
		espDrawings.tag.Text = string.format("%s [%dHP | %dm]", matchedPlayer.Name, math.floor(humanoid.Health), distStuds)
		espDrawings.tag.Color = SETTINGS.espColor
		espDrawings.tag.Visible = true

		if SETTINGS.espGear then
			espDrawings.gearTag.Position = Vector2.new(boxX + boxW * 0.5, boxY + boxH + 2)
			espDrawings.gearTag.Text = "[" .. gearName .. "]"
			espDrawings.gearTag.Color = THEME.Text
			espDrawings.gearTag.Visible = true
		else
			espDrawings.gearTag.Visible = false
		end

		-- Skeleton / Bones
		local bones = char:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
		for i, line in ipairs(espDrawings.bones) do
			local pair = bones[i]
			if SETTINGS.espBones and pair then
				local pA = char:FindFirstChild(pair[1])
				local pB = char:FindFirstChild(pair[2])
				if pA and pB then
					local sA, okA = worldToScreenAdjusted(pA.Position)
					local sB, okB = worldToScreenAdjusted(pB.Position)
					if okA and okB and sA and sB then
						line.From = sA
						line.To = sB
						line.Color = SETTINGS.espColor
						line.Visible = true
					else
						line.Visible = false
					end
				else
					line.Visible = false
				end
			else
				line.Visible = false
			end
		end
	else
		-- Fallback Highlight + Billboard if Drawing API is unavailable
		hideEspDrawings()
		for p in pairs(fallbackEspObjects) do
			if p ~= matchedPlayer then
				clearFallbackEsp()
				break
			end
		end

		local entry = fallbackEspObjects[matchedPlayer]
		if not entry or entry.highlight.Adornee ~= char then
			clearFallbackEsp()

			local highlight = Instance.new("Highlight")
			highlight.Name = "AimlockEspHighlight"
			highlight.Adornee = char
			highlight.FillTransparency = 0.72
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = CoreGui

			local billboard = Instance.new("BillboardGui")
			billboard.Name = "AimlockEspTag"
			billboard.Adornee = head or root
			billboard.Size = UDim2.fromOffset(180, 38)
			billboard.StudsOffset = Vector3.new(0, 2.8, 0)
			billboard.AlwaysOnTop = true
			billboard.Parent = CoreGui

			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 0.35
			label.BackgroundColor3 = THEME.CardBg
			label.Font = Enum.Font.Code
			label.TextSize = 11
			label.TextStrokeTransparency = 0.4
			label.Parent = billboard

			entry = { highlight = highlight, billboard = billboard, label = label }
			fallbackEspObjects[matchedPlayer] = entry
		end

		entry.highlight.FillColor = SETTINGS.espColor
		entry.highlight.OutlineColor = SETTINGS.espColor
		entry.label.TextColor3 = SETTINGS.espColor
		local gearLine = SETTINGS.espGear and ("\n[" .. gearName .. "]") or ""
		entry.label.Text = string.format("%s [%dHP | %dm]%s", matchedPlayer.Name, math.floor(humanoid.Health), distStuds, gearLine)
	end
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
			local part = char:FindFirstChild(TARGET_PART) or char:FindFirstChild(TRACER_PART)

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
		return nil, function() end, function() end, function() end, function() end, function() end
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
		return nil, function() end, function() end, function() end, function() end, function() end
	end

	-- ALWAYS-VISIBLE MINI STATUS BOX (right side)
	local miniBox = Instance.new("Frame")
	miniBox.Name = "MiniStatusBox"
	miniBox.Size = UDim2.fromOffset(210, 122)
	miniBox.Position = UDim2.new(1, -224, 0.5, -61)
	miniBox.BackgroundColor3 = THEME.CardBg
	miniBox.BorderColor3 = THEME.Border
	miniBox.BorderSizePixel = 1
	miniBox.Parent = gui

	local miniPad = Instance.new("UIPadding")
	miniPad.PaddingTop = UDim.new(0, 7)
	miniPad.PaddingBottom = UDim.new(0, 7)
	miniPad.PaddingLeft = UDim.new(0, 9)
	miniPad.PaddingRight = UDim.new(0, 9)
	miniPad.Parent = miniBox

	local miniTitle = Instance.new("TextLabel")
	miniTitle.Size = UDim2.new(1, -62, 0, 16)
	miniTitle.BackgroundTransparency = 1
	miniTitle.Font = Enum.Font.Code
	miniTitle.TextSize = 11
	miniTitle.TextXAlignment = Enum.TextXAlignment.Left
	miniTitle.TextColor3 = THEME.Accent
	miniTitle.Text = "AIMLOCK"
	miniTitle.Parent = miniBox

	local miniToggleBtn = Instance.new("TextButton")
	miniToggleBtn.Size = UDim2.fromOffset(58, 16)
	miniToggleBtn.Position = UDim2.new(1, -58, 0, 0)
	miniToggleBtn.BackgroundColor3 = THEME.InputBg
	miniToggleBtn.BorderColor3 = THEME.Border
	miniToggleBtn.BorderSizePixel = 1
	miniToggleBtn.Font = Enum.Font.Code
	miniToggleBtn.TextSize = 9
	miniToggleBtn.TextColor3 = THEME.Text
	miniToggleBtn.Text = "SETTINGS"
	miniToggleBtn.Parent = miniBox

	local miniTargetLabel = Instance.new("TextLabel")
	miniTargetLabel.Size = UDim2.new(1, 0, 0, 16)
	miniTargetLabel.Position = UDim2.fromOffset(0, 22)
	miniTargetLabel.BackgroundTransparency = 1
	miniTargetLabel.Font = Enum.Font.Code
	miniTargetLabel.TextSize = 11
	miniTargetLabel.TextXAlignment = Enum.TextXAlignment.Left
	miniTargetLabel.TextColor3 = THEME.Muted
	miniTargetLabel.Text = "Lock: OFF"
	miniTargetLabel.Parent = miniBox

	local miniTracerLabel = Instance.new("TextLabel")
	miniTracerLabel.Size = UDim2.new(1, 0, 0, 15)
	miniTracerLabel.Position = UDim2.fromOffset(0, 40)
	miniTracerLabel.BackgroundTransparency = 1
	miniTracerLabel.Font = Enum.Font.Code
	miniTracerLabel.TextSize = 10
	miniTracerLabel.TextXAlignment = Enum.TextXAlignment.Left
	miniTracerLabel.TextColor3 = THEME.Muted
	miniTracerLabel.Text = "Tracer: NONE"
	miniTracerLabel.Parent = miniBox

	local miniEspLabel = Instance.new("TextLabel")
	miniEspLabel.Size = UDim2.new(1, 0, 0, 15)
	miniEspLabel.Position = UDim2.fromOffset(0, 56)
	miniEspLabel.BackgroundTransparency = 1
	miniEspLabel.Font = Enum.Font.Code
	miniEspLabel.TextSize = 10
	miniEspLabel.TextXAlignment = Enum.TextXAlignment.Left
	miniEspLabel.TextColor3 = THEME.Muted
	miniEspLabel.Text = "ESP: NONE"
	miniEspLabel.Parent = miniBox

	local miniBindLabel = Instance.new("TextLabel")
	miniBindLabel.Size = UDim2.new(1, 0, 0, 28)
	miniBindLabel.Position = UDim2.fromOffset(0, 76)
	miniBindLabel.BackgroundTransparency = 1
	miniBindLabel.Font = Enum.Font.Code
	miniBindLabel.TextSize = 10
	miniBindLabel.TextXAlignment = Enum.TextXAlignment.Left
	miniBindLabel.TextYAlignment = Enum.TextYAlignment.Top
	miniBindLabel.TextColor3 = THEME.Text
	miniBindLabel.Text = string.format("[%s] Lock\n[%s] Settings Menu", LOCK_KEY.Name, HIDE_KEY.Name)
	miniBindLabel.Parent = miniBox

	-- HIDEABLE & DRAGGABLE SETTINGS MENU
	local card = Instance.new("Frame")
	card.Name = "SettingsMenu"
	card.Size = UDim2.fromOffset(264, 304)
	card.Position = UDim2.new(1, -500, 0.5, -152)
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
	title.Text = "SETTINGS"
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

	-- VISUALS TAB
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

	makeToggle(visualsTab, 104, "Subtract Inset", SETTINGS.tracerSubtractInset, function(v)
		SETTINGS.tracerSubtractInset = v
	end)

	makeToggle(visualsTab, 132, "Tracer Label", SETTINGS.showTracerName, function(v)
		SETTINGS.showTracerName = v
	end)

	local colorRow = Instance.new("Frame")
	colorRow.Size = UDim2.new(1, 0, 0, 24)
	colorRow.Position = UDim2.fromOffset(0, 164)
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
			miniTitle.TextColor3 = preset.color
			card.BorderColor3 = locked and THEME.Success or preset.color
			miniBox.BorderColor3 = locked and THEME.Success or preset.color
		end)
	end

	-- ESP TAB
	makeToggle(espTab, 0, "ESP Enabled", SETTINGS.espEnabled, function(v)
		SETTINGS.espEnabled = v
		if not v then clearAllEsp() end
	end)

	local espBoxInput = Instance.new("TextBox")
	espBoxInput.Size = UDim2.new(1, -54, 0, 24)
	espBoxInput.Position = UDim2.fromOffset(0, 30)
	espBoxInput.BackgroundColor3 = THEME.InputBg
	espBoxInput.BorderColor3 = THEME.Border
	espBoxInput.BorderSizePixel = 1
	espBoxInput.ClearTextOnFocus = false
	espBoxInput.Font = Enum.Font.Code
	espBoxInput.TextSize = 11
	espBoxInput.TextXAlignment = Enum.TextXAlignment.Left
	espBoxInput.TextColor3 = THEME.Text
	espBoxInput.PlaceholderText = "ESP username (partial)..."
	espBoxInput.PlaceholderColor3 = THEME.Muted
	espBoxInput.Parent = espTab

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

	espBoxInput:GetPropertyChangedSignal("Text"):Connect(function()
		espFilterText = espBoxInput.Text
	end)
	espClear.MouseButton1Click:Connect(function()
		espBoxInput.Text = ""
		espFilterText = ""
		clearAllEsp()
	end)

	local espStatus = Instance.new("TextLabel")
	espStatus.Size = UDim2.new(1, 0, 0, 16)
	espStatus.Position = UDim2.fromOffset(0, 58)
	espStatus.BackgroundTransparency = 1
	espStatus.Font = Enum.Font.Code
	espStatus.TextSize = 10
	espStatus.TextXAlignment = Enum.TextXAlignment.Left
	espStatus.TextColor3 = THEME.Muted
	espStatus.Text = "ESP: NONE"
	espStatus.Parent = espTab

	makeToggle(espTab, 78, "Box", SETTINGS.espBox, function(v)
		SETTINGS.espBox = v
	end)

	makeToggle(espTab, 106, "Bones / Skeleton", SETTINGS.espBones, function(v)
		SETTINGS.espBones = v
	end)

	makeToggle(espTab, 134, "Show Gear", SETTINGS.espGear, function(v)
		SETTINGS.espGear = v
	end)

	local espColorRow = Instance.new("Frame")
	espColorRow.Size = UDim2.new(1, 0, 0, 24)
	espColorRow.Position = UDim2.fromOffset(0, 166)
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

	local function setMenuVisible(visible: boolean)
		menuVisible = visible
		card.Visible = visible
		miniToggleBtn.Text = visible and "HIDE" or "SETTINGS"
	end

	hideBtn.MouseButton1Click:Connect(function() setMenuVisible(false) end)
	miniToggleBtn.MouseButton1Click:Connect(function() setMenuVisible(not menuVisible) end)

	makeDraggable(header, card)
	makeDraggable(miniBox, miniBox)

	local function setStatus(state: string, targetName: string?)
		if state == "LOCKED" then
			local text = targetName and ("ON (" .. targetName .. ")") or "ON"
			statusLabel.Text = "Status: " .. text
			statusLabel.TextColor3 = THEME.Success
			miniTargetLabel.Text = "Lock: " .. text
			miniTargetLabel.TextColor3 = THEME.Success
			card.BorderColor3 = THEME.Success
			miniBox.BorderColor3 = THEME.Success
		elseif state == "NO_TARGET" then
			statusLabel.Text = "Status: NO TARGET"
			statusLabel.TextColor3 = THEME.Accent
			miniTargetLabel.Text = "Lock: NO TARGET"
			miniTargetLabel.TextColor3 = THEME.Accent
			card.BorderColor3 = THEME.Accent
			miniBox.BorderColor3 = THEME.Accent
		else
			statusLabel.Text = "Status: OFF"
			statusLabel.TextColor3 = THEME.Muted
			miniTargetLabel.Text = "Lock: OFF"
			miniTargetLabel.TextColor3 = THEME.Muted
			card.BorderColor3 = THEME.Border
			miniBox.BorderColor3 = THEME.Border
		end
	end

	local function setTracerStatus(text: string, active: boolean)
		tracerStatus.Text = text
		tracerStatus.TextColor3 = active and THEME.Success or THEME.Muted
		miniTracerLabel.Text = text
		miniTracerLabel.TextColor3 = active and THEME.Success or THEME.Muted
	end

	local function setEspStatus(text: string, active: boolean)
		espStatus.Text = text
		espStatus.TextColor3 = active and THEME.Success or THEME.Muted
		miniEspLabel.Text = text
		miniEspLabel.TextColor3 = active and THEME.Success or THEME.Muted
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

	return gui, setStatus, setTracerStatus, setEspStatus, setShotRollStatus, setMenuVisible
end

local statusGui, setStatus, setTracerStatus, setEspStatus, setShotRollStatus, setMenuVisible = createStatusUi()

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
		setMenuVisible(not menuVisible)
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
	shotRollCache[p] = nil
end)

RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera or camera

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
		local root = char and (char:FindFirstChild(TRACER_PART) or char:FindFirstChild("Head"))
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		if not matched or not root or not hum or hum.Health <= 0 then
			setTracer(nil, nil)
			setTracerStatus(matched and ("Tracer: " .. matched.Name .. " (DEAD)") or "Tracer: NOT FOUND", false)
		else
			local screenPos, onScreen = camera:WorldToScreenPoint(root.Position)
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

	-- ESP update (Box + Bones + Equipped Gear)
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
		destroyEsp()
		destroyTracer()
	end)
end

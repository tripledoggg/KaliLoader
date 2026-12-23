local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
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
	tracerEnabled = true,
	tracerColor = COLOR_PRESETS[1].color,
	espColor = COLOR_PRESETS[2].color,
	tracerWidth = 0.08,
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
local shotRollCache = {}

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

-- World-anchored 3D tracer (Beam between Attachments; zero 2D screen math)
local tracerFolder = Instance.new("Folder")
tracerFolder.Name = "AimlockWorldTracers"
tracerFolder.Parent = workspace

local originPart = Instance.new("Part")
originPart.Name = "TracerOriginPart"
originPart.Size = Vector3.new(0.1, 0.1, 0.1)
originPart.Transparency = 1
originPart.Anchored = true
originPart.CanCollide = false
originPart.CanQuery = false
originPart.CanTouch = false
originPart.Parent = tracerFolder

local originAttachment = Instance.new("Attachment")
originAttachment.Name = "OriginAtt"
originAttachment.Parent = originPart

local tracerBeam = Instance.new("Beam")
tracerBeam.Name = "TracerBeam"
tracerBeam.Attachment0 = originAttachment
tracerBeam.FaceCamera = true
tracerBeam.LightEmission = 1
tracerBeam.LightInfluence = 0
tracerBeam.Transparency = NumberSequence.new(0)
tracerBeam.Width0 = SETTINGS.tracerWidth
tracerBeam.Width1 = SETTINGS.tracerWidth
tracerBeam.Color = ColorSequence.new(SETTINGS.tracerColor)
tracerBeam.Enabled = false
tracerBeam.Parent = tracerFolder

local currentTracerAttachment: Attachment? = nil

local function clearTracerBeam()
	tracerBeam.Enabled = false
	tracerBeam.Attachment1 = nil
	currentTracerAttachment = nil
end

local function updateWorldTracer(char: Model?)
	if not SETTINGS.tracerEnabled or not char then
		clearTracerBeam()
		return
	end

	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		clearTracerBeam()
		return
	end

	local att = root:FindFirstChild("AimlockTracerAtt") :: Attachment?
	if not att then
		att = Instance.new("Attachment")
		att.Name = "AimlockTracerAtt"
		att.Parent = root
	end

	local vp = camera.ViewportSize
	local screenOrigin = SETTINGS.tracerFromCenter
		and Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		or Vector2.new(vp.X * 0.5, vp.Y - 8)
	local ray = camera:ViewportPointToRay(screenOrigin.X, screenOrigin.Y)
	originPart.CFrame = CFrame.new(ray.Origin + ray.Direction * 1.5)

	tracerBeam.Attachment0 = originAttachment
	tracerBeam.Attachment1 = att
	tracerBeam.Color = ColorSequence.new(SETTINGS.tracerColor)
	tracerBeam.Width0 = SETTINGS.tracerWidth
	tracerBeam.Width1 = SETTINGS.tracerWidth
	tracerBeam.Enabled = true
	currentTracerAttachment = att
end

-- World-anchored ESP layered directly onto the character/humanoid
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

local activeEspState = {
	character = nil :: Model?,
	highlight = nil :: Highlight?,
	box = nil :: SelectionBox?,
	billboard = nil :: BillboardGui?,
	label = nil :: TextLabel?,
	gearLabel = nil :: TextLabel?,
	boneFolder = nil :: Folder?,
}

local function clearEspRig()
	if activeEspState.highlight then pcall(function() activeEspState.highlight:Destroy() end) end
	if activeEspState.box then pcall(function() activeEspState.box:Destroy() end) end
	if activeEspState.billboard then pcall(function() activeEspState.billboard:Destroy() end) end
	if activeEspState.boneFolder then pcall(function() activeEspState.boneFolder:Destroy() end) end

	if activeEspState.character then
		for _, desc in ipairs(activeEspState.character:GetDescendants()) do
			if desc:IsA("Attachment") and desc.Name == "AimlockBoneAtt" then
				pcall(function() desc:Destroy() end)
			end
		end
	end

	activeEspState.character = nil
	activeEspState.highlight = nil
	activeEspState.box = nil
	activeEspState.billboard = nil
	activeEspState.label = nil
	activeEspState.gearLabel = nil
	activeEspState.boneFolder = nil
end

local function buildBoneFolder(char: Model, color: Color3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "AimlockBones"
	folder.Parent = char

	local bones = char:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
	for _, pair in ipairs(bones) do
		local pA = char:FindFirstChild(pair[1])
		local pB = char:FindFirstChild(pair[2])
		if pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart") then
			local attA = Instance.new("Attachment")
			attA.Name = "AimlockBoneAtt"
			attA.Parent = pA

			local attB = Instance.new("Attachment")
			attB.Name = "AimlockBoneAtt"
			attB.Parent = pB

			local beam = Instance.new("Beam")
			beam.Name = "BoneBeam"
			beam.Attachment0 = attA
			beam.Attachment1 = attB
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Width0 = 0.09
			beam.Width1 = 0.09
			beam.Color = ColorSequence.new(color)
			beam.Transparency = NumberSequence.new(0)
			beam.Parent = folder
		end
	end

	return folder
end

local function getEquippedGear(char: Model): string
	local tool = char:FindFirstChildOfClass("Tool")
	if tool then
		return tool.Name
	end
	return "Unarmed"
end

local function updateHumanoidEsp(matchedPlayer: Player?)
	if not SETTINGS.espEnabled or not matchedPlayer or not matchedPlayer.Character then
		clearEspRig()
		return
	end

	local char = matchedPlayer.Character
	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	local head = char:FindFirstChild("Head")
	local humanoid = char:FindFirstChildOfClass("Humanoid")

	if not root or not humanoid or humanoid.Health <= 0 then
		clearEspRig()
		return
	end

	if activeEspState.character ~= char then
		clearEspRig()
		activeEspState.character = char

		local hl = Instance.new("Highlight")
		hl.Name = "AimlockHighlight"
		hl.Adornee = char
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.78
		hl.OutlineTransparency = 0
		hl.Parent = char
		activeEspState.highlight = hl

		local box = Instance.new("SelectionBox")
		box.Name = "AimlockBox"
		box.Adornee = root
		box.LineThickness = 0.05
		box.SurfaceTransparency = 1
		box.Parent = char
		activeEspState.box = box

		local bb = Instance.new("BillboardGui")
		bb.Name = "AimlockTag"
		bb.Adornee = head or root
		bb.Size = UDim2.fromOffset(190, 42)
		bb.StudsOffset = Vector3.new(0, 2.8, 0)
		bb.AlwaysOnTop = true
		bb.Parent = char

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0.55, 0)
		lbl.BackgroundTransparency = 0.35
		lbl.BackgroundColor3 = THEME.CardBg
		lbl.Font = Enum.Font.Code
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 0.4
		lbl.Parent = bb

		local gearLbl = Instance.new("TextLabel")
		gearLbl.Size = UDim2.new(1, 0, 0.45, 0)
		gearLbl.Position = UDim2.fromScale(0, 0.55)
		gearLbl.BackgroundTransparency = 0.45
		gearLbl.BackgroundColor3 = THEME.InputBg
		gearLbl.Font = Enum.Font.Code
		gearLbl.TextSize = 11
		gearLbl.TextColor3 = THEME.Text
		gearLbl.Parent = bb

		activeEspState.billboard = bb
		activeEspState.label = lbl
		activeEspState.gearLabel = gearLbl

		activeEspState.boneFolder = buildBoneFolder(char, SETTINGS.espColor)
	end

	if activeEspState.highlight then
		activeEspState.highlight.FillColor = SETTINGS.espColor
		activeEspState.highlight.OutlineColor = SETTINGS.espColor
		activeEspState.highlight.Enabled = SETTINGS.espBox
	end

	if activeEspState.box then
		activeEspState.box.Color3 = SETTINGS.espColor
		activeEspState.box.Visible = SETTINGS.espBox
	end

	if activeEspState.boneFolder then
		for _, child in ipairs(activeEspState.boneFolder:GetChildren()) do
			if child:IsA("Beam") then
				child.Enabled = SETTINGS.espBones
				child.Color = ColorSequence.new(SETTINGS.espColor)
			end
		end
	end

	local distStuds = 0
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if myRoot then
		distStuds = math.floor((root.Position - myRoot.Position).Magnitude)
	end

	if activeEspState.label then
		activeEspState.label.TextColor3 = SETTINGS.espColor
		activeEspState.label.Text = string.format("%s [%dHP | %dm]", matchedPlayer.Name, math.floor(humanoid.Health), distStuds)
	end

	if activeEspState.gearLabel then
		activeEspState.gearLabel.Visible = SETTINGS.espGear
		activeEspState.gearLabel.Text = "[" .. getEquippedGear(char) .. "]"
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
			local part = char:FindFirstChild(TARGET_PART) or char:FindFirstChild("HumanoidRootPart")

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

	-- Persistent mini status box on the right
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
	miniToggleBtn.Text = "HIDE"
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

	-- Hideable & draggable settings menu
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
	makeToggle(visualsTab, 0, "Tracer Beam", SETTINGS.tracerEnabled, function(v)
		SETTINGS.tracerEnabled = v
		if not v then clearTracerBeam() end
	end)

	local tracerBox = Instance.new("TextBox")
	tracerBox.Size = UDim2.new(1, -54, 0, 24)
	tracerBox.Position = UDim2.fromOffset(0, 28)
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
	tracerClear.Position = UDim2.new(1, -48, 0, 28)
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
		clearTracerBeam()
	end)

	local tracerStatus = Instance.new("TextLabel")
	tracerStatus.Size = UDim2.new(1, 0, 0, 16)
	tracerStatus.Position = UDim2.fromOffset(0, 56)
	tracerStatus.BackgroundTransparency = 1
	tracerStatus.Font = Enum.Font.Code
	tracerStatus.TextSize = 10
	tracerStatus.TextXAlignment = Enum.TextXAlignment.Left
	tracerStatus.TextColor3 = THEME.Muted
	tracerStatus.Text = "Tracer: NONE"
	tracerStatus.Parent = visualsTab

	makeStepper(visualsTab, 76, "Beam Width", 0.02, 0.40, 0.02, SETTINGS.tracerWidth, "%.2f", function(v)
		SETTINGS.tracerWidth = v
	end)

	makeToggle(visualsTab, 104, "Origin Center", SETTINGS.tracerFromCenter, function(v)
		SETTINGS.tracerFromCenter = v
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
		if not v then clearEspRig() end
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
		clearEspRig()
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

	makeToggle(espTab, 78, "Box + Highlight", SETTINGS.espBox, function(v)
		SETTINGS.espBox = v
	end)

	makeToggle(espTab, 106, "Bones / Beams", SETTINGS.espBones, function(v)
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

	-- Tracer: Beam directly onto target's HumanoidRootPart attachment
	local tQuery = trim(tracerFilterText)
	if not SETTINGS.tracerEnabled then
		clearTracerBeam()
		setTracerStatus("Tracer: OFF", false)
	elseif tQuery == "" then
		clearTracerBeam()
		setTracerStatus("Tracer: NONE", false)
	else
		local matched = findPlayerByPartialName(tQuery)
		local char = matched and matched.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not matched or not char or not hum or hum.Health <= 0 then
			clearTracerBeam()
			setTracerStatus(matched and ("Tracer: " .. matched.Name .. " (DEAD)") or "Tracer: NOT FOUND", false)
		else
			updateWorldTracer(char)
			setTracerStatus(SETTINGS.showTracerName and ("Tracer: -> " .. matched.Name) or "Tracer: ACTIVE", true)
		end
	end

	-- ESP: Highlight + SelectionBox + BillboardGui + Bone Beams parented to the character
	local eQuery = trim(espFilterText)
	if not SETTINGS.espEnabled or eQuery == "" then
		clearEspRig()
		setEspStatus(SETTINGS.espEnabled and "ESP: NONE" or "ESP: OFF", false)
	else
		local matchedEsp = findPlayerByPartialName(eQuery)
		if matchedEsp then
			updateHumanoidEsp(matchedEsp)
			setEspStatus("ESP: " .. matchedEsp.Name, true)
		else
			clearEspRig()
			setEspStatus("ESP: NOT FOUND", false)
		end
	end
end)

if statusGui then
	statusGui.Destroying:Connect(function()
		locked = false
		target = nil
		clearEspRig()
		clearTracerBeam()
		tracerFolder:Destroy()
	end)
end

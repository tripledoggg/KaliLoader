local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local locked = false
local lockTarget: BasePart? = nil
local lastLockedPlayer: Player? = nil
local targetedPlayers: { Player } = {}
local menuVisible = true
local minimized = false
local activeTab = "COMBAT"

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
	performanceMode = true,
	smoothingEnabled = false,
	smoothing = 0.22,
	chanceEnabled = false,
	hitChance = 50,
	missOffset = 0.65,
	wallCheck = false,
	teamCheck = false,
	whitelistEnabled = false,
	whitelistEntries = {} :: { string },
	multiTargetCount = 3,
	chamEnabled = false,
	chamFilter = "",
	chamColor = COLOR_PRESETS[2].color,
	tracerEnabled = false,
	tracerFilter = "",
	tracerColor = COLOR_PRESETS[1].color,
	tracerWidth = 0.08,
	tracerFromCenter = false,
	tracerSmoothing = 0.22,
}

local THEME = {
	WindowBg = Color3.fromRGB(15, 16, 22),
	SidebarBg = Color3.fromRGB(22, 24, 33),
	RowBg = Color3.fromRGB(10, 11, 15),
	ValueBg = Color3.fromRGB(245, 247, 252),
	Border = Color3.fromRGB(36, 39, 52),
	Accent = Color3.fromRGB(255, 110, 60),
	Text = Color3.fromRGB(238, 241, 248),
	Muted = Color3.fromRGB(145, 152, 172),
	Success = Color3.fromRGB(67, 181, 129),
}

local rng = Random.new()
local shotRollCache = {}

local sharedRayParams = RaycastParams.new()
sharedRayParams.FilterType = Enum.RaycastFilterType.Exclude
sharedRayParams.IgnoreWater = true
local rayFilterList: { Instance } = {}

local function trim(s: string): string
	return s:match("^%s*(.-)%s*$") or ""
end

local function parseWhitelist(raw: string): { string }
	local out = {}
	local seen = {}
	for token in string.gmatch(string.lower(raw), "[^,%s;]+") do
		if not seen[token] then
			seen[token] = true
			table.insert(out, token)
		end
	end
	return out
end

local function isWhitelisted(p: Player): boolean
	if not SETTINGS.whitelistEnabled or #SETTINGS.whitelistEntries == 0 then
		return true
	end
	local nameLower = string.lower(p.Name)
	local dispLower = string.lower(p.DisplayName)
	for _, entry in ipairs(SETTINGS.whitelistEntries) do
		if string.find(nameLower, entry, 1, true) or string.find(dispLower, entry, 1, true) then
			return true
		end
	end
	return false
end

local function matchPlayersByFilter(rawFilter: string): { Player }
	local q = string.lower(trim(rawFilter))
	if q == "" then
		return {}
	end
	local matches = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p == player then continue end
		local nameLower = string.lower(p.Name)
		local dispLower = string.lower(p.DisplayName)
		if nameLower == q or string.find(nameLower, q, 1, true) or string.find(dispLower, q, 1, true) then
			table.insert(matches, p)
		end
	end
	return matches
end

local function hasWeaponEquipped(): boolean
	local char = player.Character
	return char ~= nil and char:FindFirstChildOfClass("Tool") ~= nil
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
			return player:WaitForChild("PlayerGui", 2)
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
	local moveConn: RBXScriptConnection? = nil
	local endConn: RBXScriptConnection? = nil

	dragHandle.Active = true

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		dragging = true
		dragStart = input.Position
		startPos = targetFrame.Position

		if moveConn then moveConn:Disconnect() end
		if endConn then endConn:Disconnect() end

		moveConn = UIS.InputChanged:Connect(function(moveInput)
			if not dragging then return end
			if moveInput.UserInputType ~= Enum.UserInputType.MouseMovement and moveInput.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local delta = moveInput.Position - dragStart
			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			local maxW = math.max(4, vp.X - math.min(targetFrame.AbsoluteSize.X, vp.X - 40))
			local nextX = math.clamp(startPos.X.Offset + delta.X, 4, maxW)
			local nextY = math.clamp(startPos.Y.Offset + delta.Y, 4, math.max(4, vp.Y - 42))
			targetFrame.Position = UDim2.fromOffset(nextX, nextY)
		end)

		endConn = UIS.InputEnded:Connect(function(endInput)
			if endInput == input or endInput.UserInputType == Enum.UserInputType.MouseButton1 or endInput.UserInputType == Enum.UserInputType.Touch then
				dragging = false
				if moveConn then moveConn:Disconnect() moveConn = nil end
				if endConn then endConn:Disconnect() endConn = nil end
			end
		end)
	end)
end

-- World tracer
local existingFolder = workspace:FindFirstChild("AimlockWorldTracers")
if existingFolder then existingFolder:Destroy() end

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
originPart.CastShadow = false
originPart.Parent = tracerFolder

local originAttachment = Instance.new("Attachment")
originAttachment.Name = "OriginAtt"
originAttachment.Parent = originPart

local tracerLines: {
	[Player]: {
		beam: Beam,
		endPart: Part,
		endAtt: Attachment,
		char: Model?,
		color: Color3?,
		width: number?,
		smoothPos: Vector3?,
	},
} = {}

local function removeTracerLine(p: Player)
	local entry = tracerLines[p]
	if not entry then return end
	if entry.beam then entry.beam:Destroy() end
	if entry.endPart then entry.endPart:Destroy() end
	tracerLines[p] = nil
end

local function clearTracerBeams()
	for p in pairs(tracerLines) do
		removeTracerLine(p)
	end
end

local function stepWorldTracers(targets: { Player }, dt: number, isPerfTick: boolean)
	if not SETTINGS.tracerEnabled or #targets == 0 then
		if next(tracerLines) ~= nil then
			clearTracerBeams()
		end
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	local wanted: { [Player]: boolean } = {}
	for _, p in ipairs(targets) do
		wanted[p] = true
	end

	for p, entry in pairs(tracerLines) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not wanted[p] or not char or entry.char ~= char or not hum or hum.Health <= 0 then
			removeTracerLine(p)
		end
	end

	local vp = cam.ViewportSize
	local screenOrigin = SETTINGS.tracerFromCenter
		and Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		or Vector2.new(vp.X * 0.5, vp.Y - 8)
	local ray = cam:ViewportPointToRay(screenOrigin.X, screenOrigin.Y)
	originPart.CFrame = CFrame.new(ray.Origin + ray.Direction * 1.5)

	local alpha = math.clamp(SETTINGS.tracerSmoothing * dt * 60, 0.08, 1)

	for _, p in ipairs(targets) do
		local char = p.Character
		local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")) :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not root or not hum or hum.Health <= 0 then continue end

		local entry = tracerLines[p]
		if not entry then
			local endPart = Instance.new("Part")
			endPart.Name = "TracerEndPart"
			endPart.Size = Vector3.new(0.1, 0.1, 0.1)
			endPart.Transparency = 1
			endPart.Anchored = true
			endPart.CanCollide = false
			endPart.CanQuery = false
			endPart.CanTouch = false
			endPart.CastShadow = false
			endPart.CFrame = root.CFrame
			endPart.Parent = tracerFolder

			local endAtt = Instance.new("Attachment")
			endAtt.Name = "EndAtt"
			endAtt.Parent = endPart

			local beam = Instance.new("Beam")
			beam.Name = "TracerBeam"
			beam.Attachment0 = originAttachment
			beam.Attachment1 = endAtt
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Transparency = NumberSequence.new(0)
			beam.Width0 = SETTINGS.tracerWidth
			beam.Width1 = SETTINGS.tracerWidth
			beam.Color = ColorSequence.new(SETTINGS.tracerColor)
			beam.Parent = tracerFolder

			entry = {
				beam = beam,
				endPart = endPart,
				endAtt = endAtt,
				char = char,
				color = SETTINGS.tracerColor,
				width = SETTINGS.tracerWidth,
				smoothPos = root.Position,
			}
			tracerLines[p] = entry
		else
			-- In Performance Mode, only advance tracer positions on throttled ticks,
			-- but lerp smoothPos so it glides instead of snapping around.
			if not SETTINGS.performanceMode or isPerfTick then
				local prev = entry.smoothPos or entry.endPart.Position
				local nextPos = prev:Lerp(root.Position, alpha)
				entry.smoothPos = nextPos
				entry.endPart.CFrame = CFrame.new(nextPos)
			end

			if entry.color ~= SETTINGS.tracerColor then
				entry.color = SETTINGS.tracerColor
				entry.beam.Color = ColorSequence.new(SETTINGS.tracerColor)
			end
			if entry.width ~= SETTINGS.tracerWidth then
				entry.width = SETTINGS.tracerWidth
				entry.beam.Width0 = SETTINGS.tracerWidth
				entry.beam.Width1 = SETTINGS.tracerWidth
			end
		end
	end
end

-- Player Chams
local chamRigs: { [Player]: { char: Model, highlight: Highlight, billboard: BillboardGui?, nameLbl: TextLabel?, lastColor: Color3? } } = {}

local function removeCham(p: Player)
	local rig = chamRigs[p]
	if not rig then return end
	if rig.highlight then rig.highlight:Destroy() end
	if rig.billboard then rig.billboard:Destroy() end
	chamRigs[p] = nil
end

local function clearAllChams()
	for p in pairs(chamRigs) do
		removeCham(p)
	end
end

local function syncChams(targets: { Player }, weaponActive: boolean)
	if not SETTINGS.chamEnabled or #targets == 0 then
		clearAllChams()
		return
	end

	local wanted: { [Player]: boolean } = {}
	for _, p in ipairs(targets) do
		wanted[p] = true
	end

	for p, rig in pairs(chamRigs) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not wanted[p] or not char or rig.char ~= char or not hum or hum.Health <= 0 then
			removeCham(p)
		end
	end

	for _, p in ipairs(targets) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local head = (char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))) :: BasePart?
		if not char or not hum or hum.Health <= 0 or not head then continue end

		local rig = chamRigs[p]
		if not rig then
			local hl = Instance.new("Highlight")
			hl.Name = "ChamHighlight"
			hl.Adornee = char
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.FillTransparency = 0.45
			hl.OutlineTransparency = 0
			hl.FillColor = SETTINGS.chamColor
			hl.OutlineColor = SETTINGS.chamColor
			hl.Parent = char

			rig = {
				char = char,
				highlight = hl,
				billboard = nil,
				nameLbl = nil,
				lastColor = SETTINGS.chamColor,
			}
			chamRigs[p] = rig
		end

		if rig.lastColor ~= SETTINGS.chamColor then
			rig.lastColor = SETTINGS.chamColor
			rig.highlight.FillColor = SETTINGS.chamColor
			rig.highlight.OutlineColor = SETTINGS.chamColor
		end

		if weaponActive then
			if not rig.billboard then
				local bb = Instance.new("BillboardGui")
				bb.Name = "ChamNameBoard"
				bb.Adornee = head
				bb.Size = UDim2.fromOffset(124, 22)
				bb.StudsOffset = Vector3.new(0, 2.2, 0)
				bb.AlwaysOnTop = true
				bb.Parent = char

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundColor3 = THEME.RowBg
				lbl.BackgroundTransparency = 0.25
				lbl.BorderColor3 = SETTINGS.chamColor
				lbl.BorderSizePixel = 1
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 11
				lbl.TextColor3 = THEME.Text
				lbl.Text = p.Name
				lbl.Parent = bb

				rig.billboard = bb
				rig.nameLbl = lbl
			elseif rig.nameLbl then
				rig.nameLbl.Text = p.Name
				rig.nameLbl.BorderColor3 = SETTINGS.chamColor
			end
		elseif rig.billboard then
			rig.billboard:Destroy()
			rig.billboard = nil
			rig.nameLbl = nil
		end
	end
end

local function isVisible(cam: Camera, myChar: Model?, targetPart: BasePart): boolean
	if not SETTINGS.wallCheck then
		return true
	end
	table.clear(rayFilterList)
	if myChar then table.insert(rayFilterList, myChar) end
	if targetPart.Parent then table.insert(rayFilterList, targetPart.Parent) end
	sharedRayParams.FilterDescendantsInstances = rayFilterList
	local dir = targetPart.Position - cam.CFrame.Position
	return workspace:Raycast(cam.CFrame.Position, dir, sharedRayParams) == nil
end

local function getLockCandidates(maxCount: number, enforceWhitelist: boolean): { { player: Player, part: BasePart, dist: number } }
	local cam = workspace.CurrentCamera
	if not cam then return {} end

	local candidates = {}
	local mouseVec = Vector2.new(mouse.X, mouse.Y)
	local myChar = player.Character

	for _, v in ipairs(Players:GetPlayers()) do
		if v == player then continue end
		if SETTINGS.teamCheck and player.Team and v.Team == player.Team then continue end
		if enforceWhitelist and not isWhitelisted(v) then continue end

		local char = v.Character
		if not char then continue end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local part = (char:FindFirstChild(TARGET_PART) or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if not humanoid or humanoid.Health <= 0 or not part then continue end

		local pos, onScreen = cam:WorldToScreenPoint(part.Position)
		if not onScreen then continue end

		local screenDist = (mouseVec - Vector2.new(pos.X, pos.Y)).Magnitude
		if screenDist < MAX_DISTANCE and isVisible(cam, myChar, part) then
			table.insert(candidates, { player = v, part = part, dist = screenDist })
		end
	end

	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)

	local out = {}
	for i = 1, math.min(maxCount, #candidates) do
		table.insert(out, candidates[i])
	end
	return out
end

local function getTargetingPlayers(maxCount: number): { Player }
	local myChar = player.Character
	local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChild("Head")) :: BasePart?
	local cam = workspace.CurrentCamera
	local originPos = myRoot and myRoot.Position or (cam and cam.CFrame.Position)
	if not originPos then return {} end

	local candidates = {}
	for _, v in ipairs(Players:GetPlayers()) do
		if v == player then continue end
		if SETTINGS.teamCheck and player.Team and v.Team == player.Team then continue end

		local char = v.Character
		if not char then continue end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local part = (char:FindFirstChild(TARGET_PART) or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if not hum or hum.Health <= 0 or not part then continue end

		local worldDist = (part.Position - originPos).Magnitude
		if worldDist <= MAX_DISTANCE and isVisible(cam :: Camera, myChar, part) then
			table.insert(candidates, { player = v, dist = worldDist })
		end
	end

	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)

	local out = {}
	for i = 1, math.min(maxCount, #candidates) do
		table.insert(out, candidates[i].player)
	end
	return out
end

local function rollShotOutcome(owner: Instance?)
	local key = owner or (lockTarget and lockTarget.Parent) or player
	if not SETTINGS.chanceEnabled then
		return true, Vector3.zero
	end

	local now = os.clock()
	local cached = shotRollCache[key]
	if cached and (now - cached.tick) < 0.25 then
		return cached.hit, cached.offset
	end

	local cam = workspace.CurrentCamera
	local roll = rng:NextNumber(0, 100)
	local hit = roll <= SETTINGS.hitChance
	local offset = Vector3.zero

	if not hit and cam then
		local angle = rng:NextNumber(0, math.pi * 2)
		offset = (cam.CFrame.RightVector * math.cos(angle) + cam.CFrame.UpVector * math.sin(angle)) * SETTINGS.missOffset
	end

	shotRollCache[key] = { tick = now, hit = hit, offset = offset }
	return hit, offset
end

local function createPanelUi()
	local parent = getGuiParent()
	if not parent then return nil end

	local existing = parent:FindFirstChild("AimlockPanelUI")
	if existing then existing:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AimlockPanelUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2147483647
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	local miniBox = Instance.new("Frame")
	miniBox.Size = UDim2.fromOffset(236, 70)
	miniBox.Position = UDim2.fromOffset(18, 18)
	miniBox.BackgroundColor3 = THEME.WindowBg
	miniBox.BorderColor3 = THEME.Border
	miniBox.BorderSizePixel = 1
	miniBox.Parent = gui
	Instance.new("UICorner", miniBox).CornerRadius = UDim.new(0, 6)

	local miniTitle = Instance.new("TextLabel")
	miniTitle.Size = UDim2.new(1, -68, 0, 22)
	miniTitle.Position = UDim2.fromOffset(10, 4)
	miniTitle.BackgroundTransparency = 1
	miniTitle.Font = Enum.Font.GothamBold
	miniTitle.TextSize = 11
	miniTitle.TextXAlignment = Enum.TextXAlignment.Left
	miniTitle.TextColor3 = THEME.Accent
	miniTitle.Text = "LOCK HUD"
	miniTitle.Parent = miniBox

	local miniToggle = Instance.new("TextButton")
	miniToggle.Size = UDim2.fromOffset(54, 20)
	miniToggle.Position = UDim2.new(1, -62, 0, 5)
	miniToggle.BackgroundColor3 = THEME.SidebarBg
	miniToggle.BorderColor3 = THEME.Border
	miniToggle.BorderSizePixel = 1
	miniToggle.Font = Enum.Font.GothamBold
	miniToggle.TextSize = 9
	miniToggle.TextColor3 = THEME.Text
	miniToggle.Text = "HIDE"
	miniToggle.Parent = miniBox

	local miniStatus = Instance.new("TextLabel")
	miniStatus.Size = UDim2.new(1, -20, 0, 18)
	miniStatus.Position = UDim2.fromOffset(10, 28)
	miniStatus.BackgroundTransparency = 1
	miniStatus.Font = Enum.Font.GothamMedium
	miniStatus.TextSize = 11
	miniStatus.TextXAlignment = Enum.TextXAlignment.Left
	miniStatus.TextColor3 = THEME.Muted
	miniStatus.Text = "Lock: OFF"
	miniStatus.Parent = miniBox

	local miniBind = Instance.new("TextLabel")
	miniBind.Size = UDim2.new(1, -20, 0, 16)
	miniBind.Position = UDim2.fromOffset(10, 46)
	miniBind.BackgroundTransparency = 1
	miniBind.Font = Enum.Font.Gotham
	miniBind.TextSize = 10
	miniBind.TextXAlignment = Enum.TextXAlignment.Left
	miniBind.TextColor3 = THEME.Text
	miniBind.Text = string.format("[%s] Lock   [%s] Toggle", LOCK_KEY.Name, HIDE_KEY.Name)
	miniBind.Parent = miniBox

	local FULL_SIZE = UDim2.fromOffset(660, 410)
	local HEADER_HEIGHT = 38

	local window = Instance.new("Frame")
	window.Name = "AdminPanel"
	window.Size = FULL_SIZE
	window.Position = UDim2.fromOffset(268, 18)
	window.BackgroundColor3 = THEME.WindowBg
	window.BorderColor3 = THEME.Border
	window.BorderSizePixel = 1
	window.ClipsDescendants = true
	window.Parent = gui
	Instance.new("UICorner", window).CornerRadius = UDim.new(0, 6)

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	topBar.BackgroundColor3 = Color3.fromRGB(10, 11, 16)
	topBar.BorderSizePixel = 0
	topBar.Parent = window

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -110, 1, 0)
	titleLbl.Position = UDim2.fromOffset(14, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = THEME.Text
	titleLbl.Text = "Lock Panel"
	titleLbl.Parent = topBar

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.fromOffset(32, 24)
	minBtn.Position = UDim2.new(1, -76, 0.5, -12)
	minBtn.BackgroundColor3 = THEME.SidebarBg
	minBtn.BorderColor3 = THEME.Border
	minBtn.BorderSizePixel = 1
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 14
	minBtn.TextColor3 = THEME.Text
	minBtn.Text = "-"
	minBtn.Parent = topBar

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 24)
	closeBtn.Position = UDim2.new(1, -40, 0.5, -12)
	closeBtn.BackgroundColor3 = THEME.SidebarBg
	closeBtn.BorderColor3 = THEME.Border
	closeBtn.BorderSizePixel = 1
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 12
	closeBtn.TextColor3 = THEME.Text
	closeBtn.Text = "X"
	closeBtn.Parent = topBar

	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT)
	body.Position = UDim2.fromOffset(0, HEADER_HEIGHT)
	body.BackgroundTransparency = 1
	body.Parent = window

	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 154, 1, 0)
	sidebar.BackgroundColor3 = THEME.SidebarBg
	sidebar.BorderSizePixel = 0
	sidebar.Parent = body

	local sideLayout = Instance.new("UIListLayout")
	sideLayout.Padding = UDim.new(0, 4)
	sideLayout.Parent = sidebar

	local sidePad = Instance.new("UIPadding")
	sidePad.PaddingTop = UDim.new(0, 10)
	sidePad.PaddingLeft = UDim.new(0, 8)
	sidePad.PaddingRight = UDim.new(0, 8)
	sidePad.Parent = sidebar

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -166, 1, -12)
	content.Position = UDim2.fromOffset(160, 6)
	content.BackgroundTransparency = 1
	content.Parent = body

	local tabs = { "COMBAT", "TARGETTING", "VISUALS", "CHAMS", "THEMES", "CREDIT" }
	local tabFrames = {}
	local tabButtons = {}

	for _, name in ipairs(tabs) do
		local frame = Instance.new("ScrollingFrame")
		frame.Name = name .. "Tab"
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ScrollBarThickness = 4
		frame.CanvasSize = UDim2.fromOffset(0, 0)
		frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		frame.Visible = (name == activeTab)
		frame.Parent = content
		tabFrames[name] = frame

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = frame

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 32)
		btn.BackgroundColor3 = (name == activeTab) and THEME.RowBg or THEME.SidebarBg
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamMedium
		btn.TextSize = 12
		btn.TextColor3 = (name == activeTab) and THEME.Text or THEME.Muted
		btn.Text = name
		btn.Parent = sidebar

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 3, 0.7, 0)
		bar.Position = UDim2.new(0, 0, 0.15, 0)
		bar.BackgroundColor3 = THEME.Accent
		bar.BorderSizePixel = 0
		bar.Visible = (name == activeTab)
		bar.Parent = btn

		tabButtons[name] = { btn = btn, bar = bar }

		btn.MouseButton1Click:Connect(function()
			activeTab = name
			for k, tf in pairs(tabFrames) do
				tf.Visible = (k == name)
				local tb = tabButtons[k]
				tb.bar.Visible = (k == name)
				tb.btn.TextColor3 = (k == name) and THEME.Text or THEME.Muted
				tb.btn.BackgroundColor3 = (k == name) and THEME.RowBg or THEME.SidebarBg
			end
		end)
	end

	local function addCheckRow(parentFrame: GuiObject, labelText: string, initial: boolean, onChange: (boolean) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 34)
		row.BackgroundColor3 = THEME.RowBg
		row.BorderColor3 = THEME.Border
		row.BorderSizePixel = 1
		row.Parent = parentFrame

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -66, 1, 0)
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = THEME.Text
		lbl.Text = labelText
		lbl.Parent = row

		local box = Instance.new("TextButton")
		box.Size = UDim2.fromOffset(34, 24)
		box.Position = UDim2.new(1, -44, 0.5, -12)
		box.BackgroundColor3 = initial and THEME.Success or THEME.SidebarBg
		box.BorderColor3 = THEME.Border
		box.BorderSizePixel = 1
		box.Font = Enum.Font.GothamBold
		box.TextSize = 13
		box.TextColor3 = Color3.new(1, 1, 1)
		box.Text = initial and "✓" or ""
		box.Parent = row

		local state = initial
		box.MouseButton1Click:Connect(function()
			state = not state
			box.Text = state and "✓" or ""
			box.BackgroundColor3 = state and THEME.Success or THEME.SidebarBg
			onChange(state)
		end)
	end

	local function addStepperRow(parentFrame: GuiObject, labelText: string, minVal: number, maxVal: number, step: number, initial: number, fmt: string, onChange: (number) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 34)
		row.BackgroundColor3 = THEME.RowBg
		row.BorderColor3 = THEME.Border
		row.BorderSizePixel = 1
		row.Parent = parentFrame

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.55, 0, 1, 0)
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = THEME.Text
		lbl.Text = labelText
		lbl.Parent = row

		local minus = Instance.new("TextButton")
		minus.Size = UDim2.fromOffset(32, 24)
		minus.Position = UDim2.new(1, -158, 0.5, -12)
		minus.BackgroundColor3 = THEME.SidebarBg
		minus.BorderColor3 = THEME.Border
		minus.BorderSizePixel = 1
		minus.Font = Enum.Font.GothamBold
		minus.TextSize = 13
		minus.TextColor3 = THEME.Text
		minus.Text = "-"
		minus.Parent = row

		local valBox = Instance.new("TextLabel")
		valBox.Size = UDim2.fromOffset(84, 24)
		valBox.Position = UDim2.new(1, -122, 0.5, -12)
		valBox.BackgroundColor3 = THEME.ValueBg
		valBox.BorderSizePixel = 0
		valBox.Font = Enum.Font.GothamBold
		valBox.TextSize = 11
		valBox.TextColor3 = Color3.fromRGB(15, 16, 22)
		valBox.Parent = row

		local plus = Instance.new("TextButton")
		plus.Size = UDim2.fromOffset(32, 24)
		plus.Position = UDim2.new(1, -34, 0.5, -12)
		plus.BackgroundColor3 = THEME.SidebarBg
		plus.BorderColor3 = THEME.Border
		plus.BorderSizePixel = 1
		plus.Font = Enum.Font.GothamBold
		plus.TextSize = 13
		plus.TextColor3 = THEME.Text
		plus.Text = "+"
		plus.Parent = row

		local val = initial
		local function refresh()
			valBox.Text = string.format(fmt, val)
		end
		refresh()

		local function adjust(d: number)
			val = math.clamp(math.floor(((val + d) / step) + 0.5) * step, minVal, maxVal)
			refresh()
			onChange(val)
		end

		minus.MouseButton1Click:Connect(function() adjust(-step) end)
		plus.MouseButton1Click:Connect(function() adjust(step) end)
	end

	local function addFilterRow(parentFrame: GuiObject, placeholder: string, onChanged: (string) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 38)
		row.BackgroundColor3 = THEME.RowBg
		row.BorderColor3 = THEME.Border
		row.BorderSizePixel = 1
		row.Parent = parentFrame

		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, -68, 1, -8)
		box.Position = UDim2.fromOffset(8, 4)
		box.BackgroundColor3 = THEME.SidebarBg
		box.BorderSizePixel = 0
		box.ClearTextOnFocus = false
		box.Font = Enum.Font.Gotham
		box.TextSize = 11
		box.TextColor3 = THEME.Text
		box.PlaceholderText = placeholder
		box.PlaceholderColor3 = THEME.Muted
		box.Text = ""
		box.Active = true
		box.Parent = row

		local clearBtn = Instance.new("TextButton")
		clearBtn.Size = UDim2.fromOffset(52, 30)
		clearBtn.Position = UDim2.new(1, -56, 0.5, -15)
		clearBtn.BackgroundColor3 = THEME.SidebarBg
		clearBtn.BorderColor3 = THEME.Border
		clearBtn.BorderSizePixel = 1
		clearBtn.Font = Enum.Font.GothamBold
		clearBtn.TextSize = 10
		clearBtn.TextColor3 = THEME.Muted
		clearBtn.Text = "CLEAR"
		clearBtn.Parent = row

		box:GetPropertyChangedSignal("Text"):Connect(function()
			onChanged(box.Text)
		end)
		clearBtn.MouseButton1Click:Connect(function()
			box.Text = ""
			onChanged("")
		end)
	end

	-- COMBAT TAB
	local combatTab = tabFrames.COMBAT
	addCheckRow(combatTab, "Performance Mode (Throttled + Smooth)", SETTINGS.performanceMode, function(v) SETTINGS.performanceMode = v end)
	addCheckRow(combatTab, "Smoothing", SETTINGS.smoothingEnabled, function(v) SETTINGS.smoothingEnabled = v end)
	addStepperRow(combatTab, "Smooth Factor", 0.05, 0.90, 0.05, SETTINGS.smoothing, "%.2f", function(v) SETTINGS.smoothing = v end)
	addCheckRow(combatTab, "Hit Chance", SETTINGS.chanceEnabled, function(v) SETTINGS.chanceEnabled = v; table.clear(shotRollCache) end)
	addStepperRow(combatTab, "Hit Chance %", 0, 100, 5, SETTINGS.hitChance, "%d%%", function(v) SETTINGS.hitChance = v; table.clear(shotRollCache) end)
	addStepperRow(combatTab, "Miss Offset", 0.15, 2.50, 0.10, SETTINGS.missOffset, "%.2f", function(v) SETTINGS.missOffset = v end)

	-- TARGETTING TAB
	local targetTab = tabFrames.TARGETTING
	addStepperRow(targetTab, "Target Count", 1, 8, 1, SETTINGS.multiTargetCount, "%d", function(v) SETTINGS.multiTargetCount = v end)
	addCheckRow(targetTab, "Whitelist Only (Lock)", SETTINGS.whitelistEnabled, function(v) SETTINGS.whitelistEnabled = v end)
	addCheckRow(targetTab, "Wall-Check", SETTINGS.wallCheck, function(v) SETTINGS.wallCheck = v end)
	addCheckRow(targetTab, "Team-Check", SETTINGS.teamCheck, function(v) SETTINGS.teamCheck = v end)

	local wlRow = Instance.new("Frame")
	wlRow.Size = UDim2.new(1, -8, 0, 38)
	wlRow.BackgroundColor3 = THEME.RowBg
	wlRow.BorderColor3 = THEME.Border
	wlRow.BorderSizePixel = 1
	wlRow.Parent = targetTab

	local wlInput = Instance.new("TextBox")
	wlInput.Size = UDim2.new(1, -16, 1, -8)
	wlInput.Position = UDim2.fromOffset(8, 4)
	wlInput.BackgroundColor3 = THEME.SidebarBg
	wlInput.BorderSizePixel = 0
	wlInput.ClearTextOnFocus = false
	wlInput.Font = Enum.Font.Gotham
	wlInput.TextSize = 11
	wlInput.TextColor3 = THEME.Text
	wlInput.PlaceholderText = "Whitelist usernames (comma/space separated)..."
	wlInput.PlaceholderColor3 = THEME.Muted
	wlInput.Text = ""
	wlInput.Active = true
	wlInput.Parent = wlRow

	local refreshServerBrowser: () -> ()

	local function syncWhitelistText()
		SETTINGS.whitelistEntries = parseWhitelist(wlInput.Text)
		if refreshServerBrowser then refreshServerBrowser() end
	end
	wlInput:GetPropertyChangedSignal("Text"):Connect(syncWhitelistText)

	local function toggleWhitelistName(name: string)
		local current = parseWhitelist(wlInput.Text)
		local lower = string.lower(name)
		local idx = table.find(current, lower)
		if idx then
			table.remove(current, idx)
		else
			table.insert(current, lower)
		end
		wlInput.Text = table.concat(current, ", ")
		syncWhitelistText()
	end

	local quickRow = Instance.new("Frame")
	quickRow.Size = UDim2.new(1, -8, 0, 34)
	quickRow.BackgroundTransparency = 1
	quickRow.Parent = targetTab

	local addLastBtn = Instance.new("TextButton")
	addLastBtn.Size = UDim2.new(0.62, -4, 1, 0)
	addLastBtn.BackgroundColor3 = THEME.SidebarBg
	addLastBtn.BorderColor3 = THEME.Border
	addLastBtn.BorderSizePixel = 1
	addLastBtn.Font = Enum.Font.GothamBold
	addLastBtn.TextSize = 11
	addLastBtn.TextColor3 = THEME.Text
	addLastBtn.Text = "Toggle Last Locked: None"
	addLastBtn.Parent = quickRow

	local clearWlBtn = Instance.new("TextButton")
	clearWlBtn.Size = UDim2.new(0.38, -4, 1, 0)
	clearWlBtn.Position = UDim2.new(0.62, 4, 0, 0)
	clearWlBtn.BackgroundColor3 = THEME.RowBg
	clearWlBtn.BorderColor3 = THEME.Border
	clearWlBtn.BorderSizePixel = 1
	clearWlBtn.Font = Enum.Font.GothamBold
	clearWlBtn.TextSize = 11
	clearWlBtn.TextColor3 = THEME.Muted
	clearWlBtn.Text = "Clear List"
	clearWlBtn.Parent = quickRow

	addLastBtn.MouseButton1Click:Connect(function()
		if lastLockedPlayer then
			toggleWhitelistName(lastLockedPlayer.Name)
		end
	end)
	clearWlBtn.MouseButton1Click:Connect(function()
		wlInput.Text = ""
		table.clear(SETTINGS.whitelistEntries)
		if refreshServerBrowser then refreshServerBrowser() end
	end)

	local browserFrame = Instance.new("ScrollingFrame")
	browserFrame.Size = UDim2.new(1, -8, 0, 150)
	browserFrame.BackgroundColor3 = THEME.RowBg
	browserFrame.BorderColor3 = THEME.Border
	browserFrame.BorderSizePixel = 1
	browserFrame.ScrollBarThickness = 4
	browserFrame.CanvasSize = UDim2.fromOffset(0, 0)
	browserFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	browserFrame.Parent = targetTab

	local browserLayout = Instance.new("UIListLayout")
	browserLayout.Padding = UDim.new(0, 4)
	browserLayout.Parent = browserFrame

	local browserPad = Instance.new("UIPadding")
	browserPad.PaddingTop = UDim.new(0, 6)
	browserPad.PaddingLeft = UDim.new(0, 6)
	browserPad.PaddingRight = UDim.new(0, 6)
	browserPad.Parent = browserFrame

	refreshServerBrowser = function()
		for _, child in ipairs(browserFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		for _, p in ipairs(Players:GetPlayers()) do
			if p == player then continue end
			local lowerName = string.lower(p.Name)
			local isListed = table.find(SETTINGS.whitelistEntries, lowerName) ~= nil
			local rowBtn = Instance.new("TextButton")
			rowBtn.Size = UDim2.new(1, 0, 0, 26)
			rowBtn.BackgroundColor3 = isListed and Color3.fromRGB(24, 52, 40) or THEME.SidebarBg
			rowBtn.BorderColor3 = isListed and THEME.Success or THEME.Border
			rowBtn.BorderSizePixel = 1
			rowBtn.Font = Enum.Font.GothamMedium
			rowBtn.TextSize = 11
			rowBtn.TextColor3 = isListed and THEME.Success or THEME.Text
			rowBtn.Text = string.format("  %s %s (@%s)", isListed and "✓" or "+", p.DisplayName, p.Name)
			rowBtn.TextXAlignment = Enum.TextXAlignment.Left
			rowBtn.Parent = browserFrame
			rowBtn.MouseButton1Click:Connect(function()
				toggleWhitelistName(p.Name)
			end)
		end
	end

	refreshServerBrowser()
	Players.PlayerAdded:Connect(refreshServerBrowser)
	Players.PlayerRemoving:Connect(refreshServerBrowser)

	-- VISUALS TAB
	local visTab = tabFrames.VISUALS
	addCheckRow(visTab, "Tracer Beam", SETTINGS.tracerEnabled, function(v) SETTINGS.tracerEnabled = v; if not v then clearTracerBeams() end end)
	addFilterRow(visTab, "Tracer username (required when set)...", function(t) SETTINGS.tracerFilter = t end)
	addStepperRow(visTab, "Tracer Smooth", 0.05, 1.00, 0.05, SETTINGS.tracerSmoothing, "%.2f", function(v) SETTINGS.tracerSmoothing = v end)
	addStepperRow(visTab, "Beam Width", 0.02, 0.40, 0.02, SETTINGS.tracerWidth, "%.2f", function(v) SETTINGS.tracerWidth = v end)
	addCheckRow(visTab, "Origin Center", SETTINGS.tracerFromCenter, function(v) SETTINGS.tracerFromCenter = v end)

	-- CHAMS TAB
	local chamTab = tabFrames.CHAMS
	addCheckRow(chamTab, "Player Chams", SETTINGS.chamEnabled, function(v) SETTINGS.chamEnabled = v; if not v then clearAllChams() end end)
	addFilterRow(chamTab, "Cham username (required when set)...", function(t) SETTINGS.chamFilter = t end)

	-- THEMES TAB
	local themeTab = tabFrames.THEMES
	local swatchRow = Instance.new("Frame")
	swatchRow.Size = UDim2.new(1, -8, 0, 42)
	swatchRow.BackgroundColor3 = THEME.RowBg
	swatchRow.BorderColor3 = THEME.Border
	swatchRow.BorderSizePixel = 1
	swatchRow.Parent = themeTab

	for i, preset in ipairs(COLOR_PRESETS) do
		local sw = Instance.new("TextButton")
		sw.Size = UDim2.new(1 / #COLOR_PRESETS, -8, 0, 28)
		sw.Position = UDim2.new((i - 1) / #COLOR_PRESETS, 4, 0.5, -14)
		sw.BackgroundColor3 = preset.color
		sw.BorderSizePixel = 0
		sw.Font = Enum.Font.GothamBold
		sw.TextSize = 10
		sw.TextColor3 = Color3.new(0, 0, 0)
		sw.Text = preset.name
		sw.Parent = swatchRow

		sw.MouseButton1Click:Connect(function()
			THEME.Accent = preset.color
			SETTINGS.tracerColor = preset.color
			SETTINGS.chamColor = preset.color
			miniTitle.TextColor3 = preset.color
			for _, tb in pairs(tabButtons) do
				tb.bar.BackgroundColor3 = preset.color
			end
		end)
	end

	-- CREDIT TAB
	local creditTab = tabFrames.CREDIT
	local function addCreditCard(text: string, accent: boolean?)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 44)
		card.BackgroundColor3 = THEME.RowBg
		card.BorderColor3 = THEME.Border
		card.BorderSizePixel = 1
		card.Parent = creditTab

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -20, 1, 0)
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = accent and THEME.Accent or THEME.Text
		lbl.Text = text
		lbl.Parent = card
	end
	addCreditCard("created by ego", true)
	addCreditCard("discord.gg/3rxn8MKdHw", false)

	local function setMinimized(m: boolean)
		minimized = m
		body.Visible = not m
		minBtn.Text = m and "+" or "-"
		window.Size = m and UDim2.fromOffset(FULL_SIZE.X.Offset, HEADER_HEIGHT) or FULL_SIZE
		local cam = workspace.CurrentCamera
		local vpY = cam and cam.ViewportSize.Y or 720
		local currentY = window.Position.Y.Offset
		if not m and currentY + FULL_SIZE.Y.Offset > vpY - 8 then
			window.Position = UDim2.fromOffset(window.Position.X.Offset, math.max(8, vpY - FULL_SIZE.Y.Offset - 8))
		end
	end

	local function setVisible(v: boolean)
		menuVisible = v
		window.Visible = v
		miniToggle.Text = v and "HIDE" or "MENU"
	end

	minBtn.MouseButton1Click:Connect(function() setMinimized(not minimized) end)
	closeBtn.MouseButton1Click:Connect(function() setVisible(false) end)
	miniToggle.MouseButton1Click:Connect(function() setVisible(not menuVisible) end)

	makeDraggable(topBar, window)
	makeDraggable(miniBox, miniBox)

	return {
		setVisible = setVisible,
		updateHud = function(isLocked: boolean, name: string?, targetCount: number, lastName: string?)
			addLastBtn.Text = lastName and ("Toggle Last Locked: " .. lastName) or "Toggle Last Locked: None"
			if isLocked and name then
				miniStatus.Text = string.format("Lock: ON (%s) | Targets: %d", name, targetCount)
				miniStatus.TextColor3 = THEME.Success
				miniBox.BorderColor3 = THEME.Success
			else
				miniStatus.Text = string.format("Lock: OFF | Targets: %d", targetCount)
				miniStatus.TextColor3 = THEME.Muted
				miniBox.BorderColor3 = THEME.Border
			end
		end,
	}
end

local ui = createPanelUi()

Players.PlayerRemoving:Connect(function(p)
	removeCham(p)
	removeTracerLine(p)
	shotRollCache[p] = nil
	if p == lastLockedPlayer then lastLockedPlayer = nil end
	if lockTarget and p.Character and lockTarget:IsDescendantOf(p.Character) then
		lockTarget = nil
	end
end)

UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == LOCK_KEY then
		locked = not locked
		if locked then
			local ranked = getLockCandidates(1, true)
			lockTarget = ranked[1] and ranked[1].part or nil
			if ranked[1] then
				lastLockedPlayer = ranked[1].player
			end
		else
			lockTarget = nil
		end
	elseif input.KeyCode == HIDE_KEY and ui then
		ui.setVisible(not menuVisible)
	end
end)

local lastScanTick = 0
local lastUiTick = 0
local lastCachePrune = 0
local activeTracerTargets: { Player } = {}

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()

	if now - lastCachePrune > 2 then
		lastCachePrune = now
		for k, entry in pairs(shotRollCache) do
			if (now - entry.tick) > 1 then
				shotRollCache[k] = nil
			end
		end
	end

	local scanInterval = SETTINGS.performanceMode and 0.066 or 0.016
	local isPerfTick = false
	if (now - lastScanTick) >= scanInterval then
		lastScanTick = now
		isPerfTick = true
		targetedPlayers = getTargetingPlayers(math.max(1, SETTINGS.multiTargetCount))

		local weaponActive = hasWeaponEquipped()
		if trim(SETTINGS.chamFilter) ~= "" then
			syncChams(matchPlayersByFilter(SETTINGS.chamFilter), weaponActive)
		else
			syncChams(targetedPlayers, weaponActive)
		end

		if trim(SETTINGS.tracerFilter) ~= "" then
			activeTracerTargets = matchPlayersByFilter(SETTINGS.tracerFilter)
		else
			activeTracerTargets = targetedPlayers
		end
	end

	stepWorldTracers(activeTracerTargets, dt, isPerfTick)

	if locked then
		local lockCandidates = getLockCandidates(1, true)
		local char = lockTarget and lockTarget.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local owner = char and Players:GetPlayerFromCharacter(char)
		if not char or not hum or hum.Health <= 0 or (owner and not isWhitelisted(owner)) then
			lockTarget = lockCandidates[1] and lockCandidates[1].part or nil
			char = lockTarget and lockTarget.Parent
			owner = char and Players:GetPlayerFromCharacter(char)
		end
		if owner then
			lastLockedPlayer = owner
		end

		local cam = workspace.CurrentCamera
		if lockTarget and cam then
			local _, missOffset = rollShotOutcome(owner)
			local aimPos = lockTarget.Position + missOffset
			local targetCF = CFrame.lookAt(cam.CFrame.Position, aimPos)
			if SETTINGS.smoothingEnabled then
				cam.CFrame = cam.CFrame:Lerp(targetCF, math.clamp(SETTINGS.smoothing * dt * 60, 0, 1))
			else
				cam.CFrame = targetCF
			end
		end
	end

	if ui and (now - lastUiTick) >= 0.1 then
		lastUiTick = now
		local lockName = (lockTarget and lockTarget.Parent) and lockTarget.Parent.Name or nil
		local lastName = lastLockedPlayer and lastLockedPlayer.Name or nil
		ui.updateHud(locked, lockName, #targetedPlayers, lastName)
	end
end)

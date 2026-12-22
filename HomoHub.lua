local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local Config = {
	SabotageMode = true,
	BoxESP = false,
	SkeletonESP = false,
	Tracers = false,
	RainbowESP = false,
	ESPColor = Color3.fromRGB(0, 255, 140),
	ShowFOV = false,
	FOVRadius = 120,
	AimbotEnabled = false,
	AimbotSmoothness = 0.5,
	JankySpeed = false,
	TargetSpeed = 28,
	FlyEnabled = false,
	FlySpeed = 48,
	PhaseEnabled = false,
	TrollTargetName = nil,
	TrollActive = false,
	SpectateEnabled = false,
	MenuSabotage = true,
	DropdownOpen = false,
	ClickSelectMode = false,
	MenuVisible = false,
	Minimized = false,
	ActiveTab = 1,
	ColorIdx = 1,
}

local ColorPresets = {
	{ "lime", Color3.fromRGB(0, 255, 140) },
	{ "cyan", Color3.fromRGB(0, 210, 255) },
	{ "red", Color3.fromRGB(255, 65, 95) },
	{ "amber", Color3.fromRGB(255, 195, 40) },
}

local FOVCircle = Drawing.new("Circle")
FOVCircle.Thickness = 1.5
FOVCircle.NumSides = 48
FOVCircle.Filled = false
FOVCircle.Color = Color3.fromRGB(255, 255, 255)
FOVCircle.Visible = false

local ESPObjects = {}
local ESPDelayQueue = {}
local ESP_DELAY_SEC = 0.025

local BONE_PAIRS = {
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

local function getPlayerList()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			table.insert(list, plr.Name)
		end
	end
	table.sort(list)
	return list
end

local function ensureTrollTarget()
	local list = getPlayerList()
	if #list == 0 then
		Config.TrollTargetName = nil
		return list
	end
	local found = false
	for _, name in ipairs(list) do
		if name == Config.TrollTargetName then
			found = true
			break
		end
	end
	if not found then
		Config.TrollTargetName = list[1]
	end
	return list
end

local function createPlayerESP(player)
	if player == LocalPlayer then
		return
	end

	local box = Drawing.new("Square")
	box.Thickness = 1.5
	box.Filled = false
	box.Visible = false

	local tracer = Drawing.new("Line")
	tracer.Thickness = 1
	tracer.Visible = false

	local bones = {}
	for i = 1, #BONE_PAIRS do
		local line = Drawing.new("Line")
		line.Thickness = 1.2
		line.Visible = false
		bones[i] = line
	end

	ESPObjects[player] = { Box = box, Tracer = tracer, Bones = bones }
end

local function removePlayerESP(player)
	local entry = ESPObjects[player]
	if not entry then
		return
	end
	entry.Box:Remove()
	entry.Tracer:Remove()
	for _, line in ipairs(entry.Bones) do
		line:Remove()
	end
	ESPObjects[player] = nil
end

for _, plr in ipairs(Players:GetPlayers()) do
	createPlayerESP(plr)
end

local function hideESP(entry)
	entry.Box.Visible = false
	entry.Tracer.Visible = false
	for _, line in ipairs(entry.Bones) do
		line.Visible = false
	end
end

local lockedWrongPlayer = nil
local wrongLockTimer = 0

local function findNearestTarget(center)
	local candidates = {}
	local bestPos = nil
	local bestDist = Config.FOVRadius

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer then
			continue
		end
		local char = plr.Character
		local head = char and char:FindFirstChild("Head")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not head or not hum or hum.Health <= 0 then
			continue
		end

		local screenPt, onScreen = Camera:WorldToViewportPoint(head.Position)
		if not onScreen or screenPt.Z <= 0 then
			continue
		end

		local dist = (Vector2.new(screenPt.X, screenPt.Y) - center).Magnitude
		table.insert(candidates, { plr = plr, pos = head.Position, dist = dist })
		if dist <= bestDist then
			bestDist = dist
			bestPos = head.Position
		end
	end

	if Config.SabotageMode and #candidates > 1 then
		if wrongLockTimer <= 0 and math.random() < 0.35 then
			local pick = candidates[math.random(1, #candidates)]
			lockedWrongPlayer = pick.plr
			wrongLockTimer = 0.45 + math.random() * 0.65
		end
		if wrongLockTimer > 0 and lockedWrongPlayer and lockedWrongPlayer.Parent then
			local char = lockedWrongPlayer.Character
			local head = char and char:FindFirstChild("Head")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if head and hum and hum.Health > 0 then
				return head.Position
			end
		end
	end

	return bestPos
end

local shotFlickTimer = 0
local lastFireHeld = false

local function aimbotTick(dt, center)
	if wrongLockTimer > 0 then
		wrongLockTimer = math.max(0, wrongLockTimer - dt)
		if wrongLockTimer == 0 then
			lockedWrongPlayer = nil
		end
	end

	if not Config.AimbotEnabled then
		shotFlickTimer = 0
		lastFireHeld = false
		return
	end
	if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		shotFlickTimer = 0
		lastFireHeld = false
		return
	end

	local targetHeadPos = findNearestTarget(center)
	if not targetHeadPos then
		return
	end

	local aimPos = targetHeadPos
	if Config.SabotageMode then
		local fireHeld = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		if fireHeld and not lastFireHeld then
			shotFlickTimer = 0.08
		end
		lastFireHeld = fireHeld

		if shotFlickTimer > 0 then
			shotFlickTimer = math.max(0, shotFlickTimer - dt)
			local rightOffset = Camera.CFrame.RightVector * 8.5
			local upOffset = Vector3.new(0, 5.2, 0)
			aimPos = targetHeadPos + rightOffset + upOffset
		end
	end

	local targetCFrame = CFrame.lookAt(Camera.CFrame.Position, aimPos)
	local alpha = math.clamp(1 - Config.AimbotSmoothness * 0.92, 0.08, 1) * math.clamp(dt * 60, 0.1, 1)
	Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, alpha)
end

local flyBodyVel = nil
local flyBodyGyro = nil
local flyWasEnabled = false

local function clearFlyObjects()
	if flyBodyVel then
		flyBodyVel:Destroy()
		flyBodyVel = nil
	end
	if flyBodyGyro then
		flyBodyGyro:Destroy()
		flyBodyGyro = nil
	end
end

local function flyTick(dt)
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if not Config.FlyEnabled then
		if flyWasEnabled then
			clearFlyObjects()
			if hum then
				hum.PlatformStand = false
			end
			flyWasEnabled = false
		end
		return
	end

	if not root or not hum then
		return
	end

	flyWasEnabled = true
	hum.PlatformStand = true

	if not flyBodyVel or flyBodyVel.Parent ~= root then
		clearFlyObjects()
		flyBodyVel = Instance.new("BodyVelocity")
		flyBodyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		flyBodyVel.P = 1250
		flyBodyVel.Velocity = Vector3.zero
		flyBodyVel.Parent = root

		flyBodyGyro = Instance.new("BodyGyro")
		flyBodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
		flyBodyGyro.P = 3000
		flyBodyGyro.CFrame = Camera.CFrame
		flyBodyGyro.Parent = root
	end

	local moveDir = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		moveDir += Camera.CFrame.LookVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		moveDir -= Camera.CFrame.LookVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		moveDir += Camera.CFrame.RightVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		moveDir -= Camera.CFrame.RightVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		moveDir += Vector3.new(0, 1, 0)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		moveDir -= Vector3.new(0, 1, 0)
	end

	if moveDir.Magnitude > 0 then
		moveDir = moveDir.Unit
	end

	local targetVel = moveDir * Config.FlySpeed
	flyBodyVel.Velocity = flyBodyVel.Velocity:Lerp(targetVel, math.clamp(dt * 12, 0, 1))
	flyBodyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + Camera.CFrame.LookVector)
end

local savedCollisionState = {}
local phaseInsideWall = false
local phaseEntryCFrame = nil
local phaseRubberBandCooldown = 0

local function restorePhaseCollisions(char)
	for part, canCollide in pairs(savedCollisionState) do
		if part and part.Parent then
			part.CanCollide = canCollide
		end
	end
	table.clear(savedCollisionState)
end

local function phaseTick(dt)
	if phaseRubberBandCooldown > 0 then
		phaseRubberBandCooldown = math.max(0, phaseRubberBandCooldown - dt)
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root then
		phaseInsideWall = false
		phaseEntryCFrame = nil
		return
	end

	if not Config.PhaseEnabled then
		if phaseInsideWall or next(savedCollisionState) then
			restorePhaseCollisions(char)
			phaseInsideWall = false
			phaseEntryCFrame = nil
		end
		return
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char }

	local moveVel = root.AssemblyLinearVelocity
	local checkDirs = {
		root.CFrame.LookVector * 3.2,
		-root.CFrame.LookVector * 3.2,
		root.CFrame.RightVector * 2.8,
		-root.CFrame.RightVector * 2.8,
	}
	if moveVel.Magnitude > 2 then
		table.insert(checkDirs, moveVel.Unit * 3.6)
	end

	local touchingWall = false
	for _, offset in ipairs(checkDirs) do
		local hit = workspace:Raycast(root.Position, offset, rayParams)
		if hit and hit.Instance and hit.Instance.CanCollide then
			touchingWall = true
			break
		end
	end

	if touchingWall and not phaseInsideWall and phaseRubberBandCooldown <= 0 then
		phaseInsideWall = true
		phaseEntryCFrame = root.CFrame
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				savedCollisionState[part] = true
				part.CanCollide = false
			end
		end
	elseif Config.SabotageMode and phaseInsideWall and not touchingWall then
		restorePhaseCollisions(char)
		phaseInsideWall = false
		phaseRubberBandCooldown = 0.65
		if phaseEntryCFrame then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = phaseEntryCFrame
			phaseEntryCFrame = nil
		end
	elseif not Config.SabotageMode and phaseInsideWall and not touchingWall then
		restorePhaseCollisions(char)
		phaseInsideWall = false
		phaseEntryCFrame = nil
	end
end

local activeTrollTween = nil
local trollTweenConn = nil

local function stopTrollTween()
	Config.TrollActive = false
	if trollTweenConn then
		trollTweenConn:Disconnect()
		trollTweenConn = nil
	end
	if activeTrollTween then
		activeTrollTween:Cancel()
		activeTrollTween:Destroy()
		activeTrollTween = nil
	end
end

local function startTrollMove()
	stopTrollTween()
	ensureTrollTarget()
	if not Config.TrollTargetName then
		return
	end

	local targetPlayer = Players:FindFirstChild(Config.TrollTargetName)
	local targetRoot = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	if not targetRoot or not myRoot then
		return
	end

	local goalCFrame = CFrame.lookAt(targetRoot.Position - targetRoot.CFrame.LookVector * 3.5, targetRoot.Position)
	if not Config.SabotageMode then
		myRoot.AssemblyLinearVelocity = Vector3.zero
		myRoot.CFrame = goalCFrame
		return
	end

	Config.TrollActive = true
	if myHum then
		myHum.PlatformStand = true
	end
	myRoot.AssemblyLinearVelocity = Vector3.zero

	local tweenInfo = TweenInfo.new(1.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local tween = TweenService:Create(myRoot, tweenInfo, { CFrame = goalCFrame })
	activeTrollTween = tween

	trollTweenConn = tween.Completed:Connect(function()
		if myHum then
			myHum.PlatformStand = false
		end
		stopTrollTween()
	end)

	tween:Play()
end

local spectateWasEnabled = false

local function spectateTick()
	if Config.SpectateEnabled and Config.TrollTargetName then
		local targetPlayer = Players:FindFirstChild(Config.TrollTargetName)
		local targetHum = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
		if targetHum then
			Camera.CameraType = Enum.CameraType.Custom
			Camera.CameraSubject = targetHum
			spectateWasEnabled = true
			return
		end
	end

	if spectateWasEnabled then
		local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		Camera.CameraType = Enum.CameraType.Custom
		if myHum then
			Camera.CameraSubject = myHum
		end
		spectateWasEnabled = false
	end
end

local function getCharacterBounds(character)
	local head = character:FindFirstChild("Head")
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not head or not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end

	local topWorld = head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.35, 0)
	local bottomWorld = root.Position - Vector3.new(0, 3.0, 0)

	local topScreen, topVis = Camera:WorldToViewportPoint(topWorld)
	local botScreen, botVis = Camera:WorldToViewportPoint(bottomWorld)
	if not topVis and not botVis then
		return nil
	end
	if topScreen.Z <= 0 or botScreen.Z <= 0 then
		return nil
	end

	local height = math.max(12, math.abs(botScreen.Y - topScreen.Y))
	local width = math.clamp(height * 0.56, 8, 220)
	local centerX = (topScreen.X + botScreen.X) * 0.5
	local topY = math.min(topScreen.Y, botScreen.Y)

	return {
		x = centerX - width * 0.5,
		y = topY,
		w = width,
		h = height,
		footX = botScreen.X,
		footY = botScreen.Y,
		bones = (function()
			local pts = {}
			for i, pair in ipairs(BONE_PAIRS) do
				local p0 = character:FindFirstChild(pair[1])
				local p1 = character:FindFirstChild(pair[2])
				if p0 and p1 then
					local v0, vis0 = Camera:WorldToViewportPoint(p0.Position)
					local v1, vis1 = Camera:WorldToViewportPoint(p1.Position)
					if vis0 and vis1 and v0.Z > 0 and v1.Z > 0 then
						pts[i] = { Vector2.new(v0.X, v0.Y), Vector2.new(v1.X, v1.Y) }
					end
				end
			end
			return pts
		end)(),
	}
end

local pickerGui = Instance.new("ScreenGui")
pickerGui.Name = "HomoHubTargetPicker"
pickerGui.ResetOnSpawn = false
pickerGui.DisplayOrder = 999
pcall(function()
	pickerGui.Parent = game:GetService("CoreGui")
end)
if not pickerGui.Parent then
	pickerGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local pickerFrame = Instance.new("Frame")
pickerFrame.Size = UDim2.fromOffset(230, 210)
pickerFrame.Position = UDim2.fromOffset(510, 95)
pickerFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
pickerFrame.BorderColor3 = Color3.fromRGB(255, 110, 60)
pickerFrame.BorderSizePixel = 1
pickerFrame.Visible = false
pickerFrame.Parent = pickerGui

local pickerTitle = Instance.new("TextLabel")
pickerTitle.Size = UDim2.new(1, -12, 0, 26)
pickerTitle.Position = UDim2.fromOffset(6, 4)
pickerTitle.BackgroundTransparency = 1
pickerTitle.Text = "select target"
pickerTitle.TextColor3 = Color3.fromRGB(238, 240, 245)
pickerTitle.TextXAlignment = Enum.TextXAlignment.Left
pickerTitle.Font = Enum.Font.Code
pickerTitle.TextSize = 13
pickerTitle.Parent = pickerFrame

local pickerList = Instance.new("ScrollingFrame")
pickerList.Size = UDim2.new(1, -12, 1, -36)
pickerList.Position = UDim2.fromOffset(6, 32)
pickerList.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
pickerList.BorderSizePixel = 0
pickerList.ScrollBarThickness = 4
pickerList.CanvasSize = UDim2.fromOffset(0, 0)
pickerList.Parent = pickerFrame

local pickerLayout = Instance.new("UIListLayout")
pickerLayout.Padding = UDim.new(0, 4)
pickerLayout.Parent = pickerList

local promptFrame = Instance.new("Frame")
promptFrame.Size = UDim2.fromOffset(310, 128)
promptFrame.Position = UDim2.new(0.5, -155, 0.5, -64)
promptFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
promptFrame.BorderColor3 = Color3.fromRGB(255, 110, 60)
promptFrame.BorderSizePixel = 1
promptFrame.Visible = true
promptFrame.Parent = pickerGui

local promptTitle = Instance.new("TextLabel")
promptTitle.Size = UDim2.new(1, -20, 0, 24)
promptTitle.Position = UDim2.fromOffset(10, 10)
promptTitle.BackgroundTransparency = 1
promptTitle.Text = "homo hub"
promptTitle.TextColor3 = Color3.fromRGB(240, 242, 248)
promptTitle.TextXAlignment = Enum.TextXAlignment.Left
promptTitle.Font = Enum.Font.Code
promptTitle.TextSize = 14
promptTitle.Parent = promptFrame

local promptBody = Instance.new("TextLabel")
promptBody.Size = UDim2.new(1, -20, 0, 36)
promptBody.Position = UDim2.fromOffset(10, 36)
promptBody.BackgroundTransparency = 1
promptBody.Text = "Would you like to launch in sabotage mode?"
promptBody.TextColor3 = Color3.fromRGB(195, 200, 214)
promptBody.TextWrapped = true
promptBody.TextXAlignment = Enum.TextXAlignment.Left
promptBody.Font = Enum.Font.Code
promptBody.TextSize = 12
promptBody.Parent = promptFrame

local yesBtn = Instance.new("TextButton")
yesBtn.Size = UDim2.fromOffset(136, 30)
yesBtn.Position = UDim2.fromOffset(12, 84)
yesBtn.BackgroundColor3 = Color3.fromRGB(255, 110, 60)
yesBtn.BorderSizePixel = 0
yesBtn.Text = "Yes"
yesBtn.TextColor3 = Color3.fromRGB(20, 21, 25)
yesBtn.Font = Enum.Font.Code
yesBtn.TextSize = 13
yesBtn.Parent = promptFrame

local noBtn = Instance.new("TextButton")
noBtn.Size = UDim2.fromOffset(136, 30)
noBtn.Position = UDim2.fromOffset(162, 84)
noBtn.BackgroundColor3 = Color3.fromRGB(42, 46, 56)
noBtn.BorderSizePixel = 0
noBtn.Text = "No"
noBtn.TextColor3 = Color3.fromRGB(235, 238, 245)
noBtn.Font = Enum.Font.Code
noBtn.TextSize = 13
noBtn.Parent = promptFrame

local uiOrigin = Vector2.new(110, 95)
local uiSize = Vector2.new(388, 306)
local dockSize = Vector2.new(172, 28)
local dragging = false
local dragOffset = Vector2.new()
local draggingSlider = nil

local outerBg = Drawing.new("Square")
outerBg.Filled = true
outerBg.Color = Color3.fromRGB(20, 21, 25)
outerBg.Visible = false

local outerRim = Drawing.new("Square")
outerRim.Filled = false
outerRim.Thickness = 1
outerRim.Color = Color3.fromRGB(72, 76, 92)
outerRim.Visible = false

local topBar = Drawing.new("Square")
topBar.Filled = true
topBar.Color = Color3.fromRGB(32, 34, 42)
topBar.Visible = false

local topLine = Drawing.new("Square")
topLine.Filled = true
topLine.Color = Color3.fromRGB(255, 110, 60)
topLine.Visible = false

local titleLbl = Drawing.new("Text")
titleLbl.Text = "homo hub"
titleLbl.Size = 14
titleLbl.Color = Color3.fromRGB(238, 240, 245)
titleLbl.Visible = false

local verLbl = Drawing.new("Text")
verLbl.Text = "v2.4"
verLbl.Size = 11
verLbl.Color = Color3.fromRGB(140, 145, 160)
verLbl.Visible = false

local hideBtn = Drawing.new("Square")
hideBtn.Filled = true
hideBtn.Color = Color3.fromRGB(48, 50, 60)
hideBtn.Visible = false

local hideTxt = Drawing.new("Text")
hideTxt.Text = "_"
hideTxt.Size = 12
hideTxt.Color = Color3.fromRGB(220, 220, 220)
hideTxt.Visible = false

local tabs = { "esp", "combat", "movement", "troll", "misc" }
local tabBoxes = {}
local tabTexts = {}
for i, name in ipairs(tabs) do
	local b = Drawing.new("Square")
	b.Filled = true
	b.Visible = false
	tabBoxes[i] = b

	local t = Drawing.new("Text")
	t.Text = name
	t.Size = 12
	t.Visible = false
	tabTexts[i] = t
end

local panelBg = Drawing.new("Square")
panelBg.Filled = true
panelBg.Color = Color3.fromRGB(26, 28, 34)
panelBg.Visible = false

local rows = {}
for i = 1, 7 do
	local rowBg = Drawing.new("Square")
	rowBg.Filled = true
	rowBg.Color = Color3.fromRGB(33, 35, 43)
	rowBg.Visible = false

	local chkBox = Drawing.new("Square")
	chkBox.Filled = true
	chkBox.Visible = false

	local lbl = Drawing.new("Text")
	lbl.Size = 12
	lbl.Color = Color3.fromRGB(225, 228, 235)
	lbl.Visible = false

	local track = Drawing.new("Square")
	track.Filled = true
	track.Color = Color3.fromRGB(55, 58, 70)
	track.Visible = false

	local fill = Drawing.new("Square")
	fill.Filled = true
	fill.Color = Color3.fromRGB(255, 110, 60)
	fill.Visible = false

	local btn = Drawing.new("Square")
	btn.Filled = true
	btn.Color = Color3.fromRGB(62, 42, 46)
	btn.Visible = false

	local btnTxt = Drawing.new("Text")
	btnTxt.Size = 12
	btnTxt.Color = Color3.fromRGB(255, 190, 190)
	btnTxt.Visible = false

	rows[i] = {
		rowBg = rowBg,
		chkBox = chkBox,
		lbl = lbl,
		track = track,
		fill = fill,
		btn = btn,
		btnTxt = btnTxt,
		kind = nil,
		key = nil,
		minVal = 0,
		maxVal = 1,
	}
end

local renderConn
local inputConn
local inputEndConn
local playerAddedConn
local playerRemovingConn
local unloaded = false
local refreshMenu

local function rebuildTargetPicker()
	for _, child in ipairs(pickerList:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local names = getPlayerList()
	for _, name in ipairs(names) do
		local plr = Players:FindFirstChild(name)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -6, 0, 34)
		btn.BackgroundColor3 = Config.TrollTargetName == name and Color3.fromRGB(56, 46, 42) or Color3.fromRGB(32, 35, 44)
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = pickerList

		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.fromOffset(28, 28)
		avatar.Position = UDim2.fromOffset(3, 3)
		avatar.BackgroundColor3 = Color3.fromRGB(16, 17, 22)
		avatar.BorderSizePixel = 0
		avatar.Parent = btn

		if plr then
			task.spawn(function()
				local ok, content = pcall(function()
					return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
				end)
				if ok and content and avatar.Parent then
					avatar.Image = content
				end
			end)
		end

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -38, 1, 0)
		lbl.Position = UDim2.fromOffset(36, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = name
		lbl.TextColor3 = Color3.fromRGB(235, 238, 245)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Code
		lbl.TextSize = 12
		lbl.Parent = btn

		btn.MouseButton1Click:Connect(function()
			Config.TrollTargetName = name
			Config.DropdownOpen = false
			Config.ClickSelectMode = false
			pickerFrame.Visible = false
			if refreshMenu then
				refreshMenu()
			end
		end)
	end

	pickerList.CanvasSize = UDim2.fromOffset(0, #names * 38)
end

local function safeRemove(obj)
	if obj then
		pcall(function()
			obj:Remove()
		end)
	end
end

local function unloadScript()
	if unloaded then
		return
	end
	unloaded = true
	dragging = false
	draggingSlider = nil
	Config.DropdownOpen = false
	Config.ClickSelectMode = false
	Config.SpectateEnabled = false
	Config.FlyEnabled = false
	Config.PhaseEnabled = false
	spectateTick()
	stopTrollTween()
	clearFlyObjects()

	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if inputConn then
		inputConn:Disconnect()
		inputConn = nil
	end
	if inputEndConn then
		inputEndConn:Disconnect()
		inputEndConn = nil
	end
	if playerAddedConn then
		playerAddedConn:Disconnect()
		playerAddedConn = nil
	end
	if playerRemovingConn then
		playerRemovingConn:Disconnect()
		playerRemovingConn = nil
	end

	if pickerGui then
		pickerGui:Destroy()
	end

	local char = LocalPlayer.Character
	if char then
		restorePhaseCollisions(char)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
			hum.WalkSpeed = 16
		end
	end

	for player in pairs(ESPObjects) do
		removePlayerESP(player)
	end

	safeRemove(FOVCircle)
	safeRemove(outerBg)
	safeRemove(outerRim)
	safeRemove(topBar)
	safeRemove(topLine)
	safeRemove(titleLbl)
	safeRemove(verLbl)
	safeRemove(hideBtn)
	safeRemove(hideTxt)
	for i = 1, #tabs do
		safeRemove(tabBoxes[i])
		safeRemove(tabTexts[i])
	end
	safeRemove(panelBg)
	for i = 1, #rows do
		local r = rows[i]
		safeRemove(r.rowBg)
		safeRemove(r.chkBox)
		safeRemove(r.lbl)
		safeRemove(r.track)
		safeRemove(r.fill)
		safeRemove(r.btn)
		safeRemove(r.btnTxt)
	end
end

local function inRect(p, pos, size)
	return p.X >= pos.X and p.X <= pos.X + size.X and p.Y >= pos.Y and p.Y <= pos.Y + size.Y
end

local function setSliderFromMouse(row, mpX)
	local ratio = math.clamp((mpX - row.track.Position.X) / row.track.Size.X, 0, 1)
	if row.key == "FOVRadius" then
		Config.FOVRadius = math.floor(row.minVal + ratio * (row.maxVal - row.minVal) + 0.5)
	elseif row.key == "AimbotSmoothness" then
		Config.AimbotSmoothness = ratio
	elseif row.key == "TargetSpeed" then
		Config.TargetSpeed = math.floor(row.minVal + ratio * (row.maxVal - row.minVal) + 0.5)
	elseif row.key == "FlySpeed" then
		Config.FlySpeed = math.floor(row.minVal + ratio * (row.maxVal - row.minVal) + 0.5)
	end
end

local function maybeSabotageUI()
	if not Config.SabotageMode or not Config.MenuSabotage then
		return false
	end

	local roll = math.random()
	if roll < 0.08 then
		uiOrigin = uiOrigin + Vector2.new(math.random(-7, 7), math.random(-5, 5))
		refreshMenu()
		return true
	elseif roll < 0.14 then
		Config.ActiveTab = math.random(1, #tabs)
		Config.DropdownOpen = false
		refreshMenu()
		return true
	elseif roll < 0.19 and Config.ActiveTab == 4 then
		Config.DropdownOpen = not Config.DropdownOpen
		if Config.DropdownOpen then
			rebuildTargetPicker()
		end
		refreshMenu()
		return true
	elseif roll < 0.24 then
		return true
	end

	return false
end

refreshMenu = function()
	local visible = Config.MenuVisible and not unloaded
	local expanded = visible and not Config.Minimized

	pickerFrame.Position = UDim2.fromOffset(uiOrigin.X + uiSize.X + 10, uiOrigin.Y)
	pickerFrame.Visible = expanded and Config.DropdownOpen and Config.ActiveTab == 4

	local activeSize = expanded and uiSize or dockSize

	outerBg.Position = uiOrigin
	outerBg.Size = activeSize
	outerBg.Visible = visible

	outerRim.Position = uiOrigin
	outerRim.Size = activeSize
	outerRim.Visible = visible

	topBar.Position = uiOrigin + Vector2.new(1, 1)
	topBar.Size = Vector2.new(activeSize.X - 2, 26)
	topBar.Visible = visible

	topLine.Position = uiOrigin + Vector2.new(1, 27)
	topLine.Size = Vector2.new(activeSize.X - 2, 2)
	topLine.Visible = visible

	titleLbl.Position = uiOrigin + Vector2.new(10, 6)
	titleLbl.Visible = visible

	verLbl.Position = uiOrigin + Vector2.new(76, 9)
	verLbl.Visible = visible

	hideBtn.Position = uiOrigin + Vector2.new(activeSize.X - 26, 5)
	hideBtn.Size = Vector2.new(18, 18)
	hideBtn.Visible = visible

	hideTxt.Text = Config.Minimized and "+" or "_"
	hideTxt.Position = uiOrigin + Vector2.new(activeSize.X - 20, 5)
	hideTxt.Visible = visible

	local tabW = math.floor((uiSize.X - 16) / #tabs)
	for i = 1, #tabs do
		local active = Config.ActiveTab == i
		local tx = uiOrigin.X + 8 + (i - 1) * tabW
		local ty = uiOrigin.Y + 37
		tabBoxes[i].Position = Vector2.new(tx, ty)
		tabBoxes[i].Size = Vector2.new(tabW - 4, 22)
		tabBoxes[i].Color = active and Color3.fromRGB(48, 50, 62) or Color3.fromRGB(25, 27, 33)
		tabBoxes[i].Visible = expanded

		tabTexts[i].Position = Vector2.new(tx + 8, ty + 4)
		tabTexts[i].Color = active and Color3.fromRGB(255, 130, 80) or Color3.fromRGB(145, 150, 165)
		tabTexts[i].Visible = expanded
	end

	panelBg.Position = uiOrigin + Vector2.new(8, 63)
	panelBg.Size = Vector2.new(uiSize.X - 16, uiSize.Y - 71)
	panelBg.Visible = expanded

	for i = 1, #rows do
		local r = rows[i]
		r.kind = nil
		r.key = nil
		r.rowBg.Visible = false
		r.chkBox.Visible = false
		r.lbl.Visible = false
		r.track.Visible = false
		r.fill.Visible = false
		r.btn.Visible = false
		r.btnTxt.Visible = false
	end

	if not expanded then
		return
	end

	local rx = uiOrigin.X + 14
	local rw = uiSize.X - 28
	local y = uiOrigin.Y + 70
	local defs = {}

	if Config.ActiveTab == 1 then
		defs = {
			{ kind = "toggle", key = "BoxESP", text = "box esp" },
			{ kind = "toggle", key = "SkeletonESP", text = "skeleton esp" },
			{ kind = "toggle", key = "Tracers", text = "tracers" },
			{ kind = "toggle", key = "RainbowESP", text = "rainbow esp" },
			{ kind = "cycle_color", text = "esp color: " .. ColorPresets[Config.ColorIdx][1] },
			{ kind = "toggle", key = "ShowFOV", text = "fov circle" },
			{ kind = "slider", key = "FOVRadius", text = "fov radius", minVal = 30, maxVal = 400 },
		}
	elseif Config.ActiveTab == 2 then
		defs = {
			{ kind = "toggle", key = "AimbotEnabled", text = "aimbot" },
			{ kind = "slider", key = "AimbotSmoothness", text = "smoothness", minVal = 0, maxVal = 1 },
		}
	elseif Config.ActiveTab == 3 then
		defs = {
			{ kind = "toggle", key = "JankySpeed", text = "walkspeed" },
			{ kind = "slider", key = "TargetSpeed", text = "speed cap", minVal = 16, maxVal = 80 },
			{ kind = "toggle", key = "FlyEnabled", text = "fly" },
			{ kind = "slider", key = "FlySpeed", text = "fly speed", minVal = 16, maxVal = 140 },
			{ kind = "toggle", key = "PhaseEnabled", text = "phase / noclip" },
		}
	elseif Config.ActiveTab == 4 then
		ensureTrollTarget()
		local targetLabel = Config.TrollTargetName or "none"
		defs = {
			{ kind = "select_target", text = "select target: " .. targetLabel },
			{ kind = "click_user", text = Config.ClickSelectMode and "click a player..." or "click user" },
			{ kind = "toggle", key = "SpectateEnabled", text = "spectate" },
			{ kind = "troll_tp", text = Config.TrollActive and "moving..." or "teleport to them" },
		}
	else
		defs = {
			{ kind = "toggle", key = "MenuSabotage", text = "input smoothing" },
			{ kind = "button", text = "unload script" },
		}
	end

	local curY = y
	for i, d in ipairs(defs) do
		local r = rows[i]
		r.kind = d.kind
		r.key = d.key
		if d.kind == "toggle" then
			r.rowBg.Position = Vector2.new(rx, curY)
			r.rowBg.Size = Vector2.new(rw, 22)
			r.rowBg.Visible = true

			local on = Config[d.key]
			r.chkBox.Position = Vector2.new(rx + 6, curY + 5)
			r.chkBox.Size = Vector2.new(12, 12)
			r.chkBox.Color = on and Color3.fromRGB(255, 110, 60) or Color3.fromRGB(58, 60, 72)
			r.chkBox.Visible = true

			r.lbl.Text = d.text
			r.lbl.Position = Vector2.new(rx + 25, curY + 4)
			r.lbl.Visible = true
			curY = curY + 25
		elseif d.kind == "slider" then
			r.rowBg.Position = Vector2.new(rx, curY)
			r.rowBg.Size = Vector2.new(rw, 28)
			r.rowBg.Visible = true

			local val = Config[d.key]
			local displayVal = d.key == "AimbotSmoothness" and tostring(math.floor(val * 100)) or tostring(val)
			r.lbl.Text = d.text .. ": " .. displayVal
			r.lbl.Position = Vector2.new(rx + 6, curY + 2)
			r.lbl.Visible = true

			r.minVal = d.minVal
			r.maxVal = d.maxVal
			r.track.Position = Vector2.new(rx + 6, curY + 19)
			r.track.Size = Vector2.new(rw - 12, 5)
			r.track.Visible = true

			local ratio = math.clamp((val - d.minVal) / (d.maxVal - d.minVal), 0, 1)
			r.fill.Position = r.track.Position
			r.fill.Size = Vector2.new(math.max(2, r.track.Size.X * ratio), 5)
			r.fill.Visible = true
			curY = curY + 31
		elseif d.kind == "cycle_color" then
			r.btn.Position = Vector2.new(rx, curY)
			r.btn.Size = Vector2.new(rw, 22)
			r.btn.Color = Color3.fromRGB(40, 42, 52)
			r.btn.Visible = true
			r.btnTxt.Text = d.text
			r.btnTxt.Color = Config.ESPColor
			r.btnTxt.Position = Vector2.new(rx + 8, curY + 4)
			r.btnTxt.Visible = true
			curY = curY + 25
		elseif d.kind == "select_target" then
			r.btn.Position = Vector2.new(rx, curY)
			r.btn.Size = Vector2.new(rw, 24)
			r.btn.Color = Config.DropdownOpen and Color3.fromRGB(64, 54, 48) or Color3.fromRGB(40, 42, 52)
			r.btn.Visible = true
			r.btnTxt.Text = d.text
			r.btnTxt.Color = Color3.fromRGB(235, 238, 245)
			r.btnTxt.Position = Vector2.new(rx + 8, curY + 5)
			r.btnTxt.Visible = true
			curY = curY + 28
		elseif d.kind == "click_user" then
			r.btn.Position = Vector2.new(rx, curY)
			r.btn.Size = Vector2.new(rw, 24)
			r.btn.Color = Config.ClickSelectMode and Color3.fromRGB(82, 56, 36) or Color3.fromRGB(42, 48, 58)
			r.btn.Visible = true
			r.btnTxt.Text = d.text
			r.btnTxt.Color = Color3.fromRGB(220, 232, 245)
			r.btnTxt.Position = Vector2.new(rx + 8, curY + 5)
			r.btnTxt.Visible = true
			curY = curY + 28
		elseif d.kind == "troll_tp" then
			r.btn.Position = Vector2.new(rx, curY)
			r.btn.Size = Vector2.new(rw, 26)
			r.btn.Color = Config.TrollActive and Color3.fromRGB(82, 56, 36) or Color3.fromRGB(46, 58, 72)
			r.btn.Visible = true
			r.btnTxt.Text = d.text
			r.btnTxt.Color = Color3.fromRGB(255, 225, 195)
			r.btnTxt.Position = Vector2.new(rx + 12, curY + 6)
			r.btnTxt.Visible = true
			curY = curY + 30
		elseif d.kind == "button" then
			r.btn.Position = Vector2.new(rx, curY)
			r.btn.Size = Vector2.new(rw, 26)
			r.btn.Visible = true
			r.btnTxt.Text = d.text
			r.btnTxt.Position = Vector2.new(rx + 12, curY + 6)
			r.btnTxt.Visible = true
			curY = curY + 30
		end
	end
end

local function pickPlayerFromScreenPoint(screenPos)
	local bestPlayer = nil
	local bestDist = 75

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer then
			continue
		end
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			continue
		end
		local pt, onScreen = Camera:WorldToViewportPoint(root.Position)
		if not onScreen or pt.Z <= 0 then
			continue
		end
		local dist = (Vector2.new(pt.X, pt.Y) - screenPos).Magnitude
		if dist < bestDist then
			bestDist = dist
			bestPlayer = plr
		end
	end

	return bestPlayer
end

playerAddedConn = Players.PlayerAdded:Connect(function(plr)
	createPlayerESP(plr)
	rebuildTargetPicker()
	if Config.ActiveTab == 4 then
		refreshMenu()
	end
end)

playerRemovingConn = Players.PlayerRemoving:Connect(function(plr)
	removePlayerESP(plr)
	ESPDelayQueue[plr] = nil
	if Config.TrollTargetName == plr.Name then
		Config.TrollTargetName = nil
		stopTrollTween()
	end
	if lockedWrongPlayer == plr then
		lockedWrongPlayer = nil
		wrongLockTimer = 0
	end
	rebuildTargetPicker()
	if Config.ActiveTab == 4 then
		refreshMenu()
	end
end)

inputConn = UserInputService.InputBegan:Connect(function(input, gp)
	if gp or unloaded or not Config.MenuVisible then
		return
	end

	if input.KeyCode == Enum.KeyCode.Insert then
		Config.MenuVisible = not Config.MenuVisible
		refreshMenu()
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local mp = UserInputService:GetMouseLocation()

		if Config.ClickSelectMode then
			local picked = pickPlayerFromScreenPoint(mp)
			if picked then
				if Config.SabotageMode then
					local others = {}
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and plr ~= picked then
							table.insert(others, plr)
						end
					end
					if #others > 0 and math.random() < 0.45 then
						picked = others[math.random(1, #others)]
					end
				end
				Config.TrollTargetName = picked.Name
				Config.ClickSelectMode = false
				rebuildTargetPicker()
				refreshMenu()
				return
			end
		end

		local activeSize = Config.Minimized and dockSize or uiSize

		if inRect(mp, uiOrigin + Vector2.new(activeSize.X - 26, 5), Vector2.new(18, 18)) then
			Config.Minimized = not Config.Minimized
			if Config.Minimized then
				Config.DropdownOpen = false
			end
			refreshMenu()
			return
		end

		if inRect(mp, uiOrigin, Vector2.new(activeSize.X - 30, 28)) then
			dragging = true
			dragOffset = mp - uiOrigin
			return
		end

		if Config.Minimized then
			return
		end

		local tabW = math.floor((uiSize.X - 16) / #tabs)
		for i = 1, #tabs do
			local tPos = Vector2.new(uiOrigin.X + 8 + (i - 1) * tabW, uiOrigin.Y + 37)
			if inRect(mp, tPos, Vector2.new(tabW - 4, 22)) then
				if maybeSabotageUI() then
					return
				end
				Config.ActiveTab = i
				if i ~= 4 then
					Config.DropdownOpen = false
					Config.ClickSelectMode = false
				end
				refreshMenu()
				return
			end
		end

		for i = 1, #rows do
			local r = rows[i]
			if r.kind == "toggle" then
				if inRect(mp, r.rowBg.Position, r.rowBg.Size) then
					if maybeSabotageUI() then
						return
					end
					Config[r.key] = not Config[r.key]
					if r.key == "JankySpeed" and not Config.JankySpeed then
						local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
						if hum then
							hum.WalkSpeed = 16
						end
					elseif r.key == "FlyEnabled" and not Config.FlyEnabled then
						flyTick(0)
					elseif r.key == "PhaseEnabled" and not Config.PhaseEnabled then
						phaseTick(0)
					elseif r.key == "SpectateEnabled" then
						spectateTick()
					end
					refreshMenu()
					return
				end
			elseif r.kind == "slider" then
				if inRect(mp, r.track.Position - Vector2.new(0, 8), r.track.Size + Vector2.new(0, 16)) then
					draggingSlider = r
					setSliderFromMouse(r, mp.X)
					refreshMenu()
					return
				end
			elseif r.kind == "cycle_color" then
				if inRect(mp, r.btn.Position, r.btn.Size) then
					if maybeSabotageUI() then
						return
					end
					Config.ColorIdx = (Config.ColorIdx % #ColorPresets) + 1
					Config.ESPColor = ColorPresets[Config.ColorIdx][2]
					refreshMenu()
					return
				end
			elseif r.kind == "select_target" then
				if inRect(mp, r.btn.Position, r.btn.Size) then
					if maybeSabotageUI() then
						return
					end
					Config.DropdownOpen = not Config.DropdownOpen
					if Config.DropdownOpen then
						rebuildTargetPicker()
					end
					refreshMenu()
					return
				end
			elseif r.kind == "click_user" then
				if inRect(mp, r.btn.Position, r.btn.Size) then
					Config.ClickSelectMode = not Config.ClickSelectMode
					Config.DropdownOpen = false
					refreshMenu()
					return
				end
			elseif r.kind == "troll_tp" then
				if inRect(mp, r.btn.Position, r.btn.Size) then
					startTrollMove()
					refreshMenu()
					return
				end
			elseif r.kind == "button" then
				if inRect(mp, r.btn.Position, r.btn.Size) then
					task.defer(unloadScript)
					return
				end
			end
		end
	end
end)

inputEndConn = UserInputService.InputEnded:Connect(function(input)
	if unloaded then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
		draggingSlider = nil
	end
end)

local function finishLaunch(sabotage)
	Config.SabotageMode = sabotage
	Config.MenuSabotage = sabotage
	Config.MenuVisible = true
	Config.Minimized = false
	promptFrame.Visible = false
	rebuildTargetPicker()
	refreshMenu()
end

yesBtn.MouseButton1Click:Connect(function()
	finishLaunch(true)
end)

noBtn.MouseButton1Click:Connect(function()
	finishLaunch(false)
end)

local speedTimer = 0
local freezeTimer = 0
local currentJankySpeed = 16
local lastTrollActive = false

renderConn = RunService.RenderStepped:Connect(function(dt)
	if unloaded then
		return
	end

	Camera = workspace.CurrentCamera
	if not Camera then
		return
	end

	if Config.MenuVisible then
		if dragging then
			uiOrigin = UserInputService:GetMouseLocation() - dragOffset
			refreshMenu()
		elseif draggingSlider then
			setSliderFromMouse(draggingSlider, UserInputService:GetMouseLocation().X)
			refreshMenu()
		end
	end

	local now = os.clock()
	local activeColor = Config.RainbowESP and Color3.fromHSV((now * 0.25) % 1, 0.85, 1) or Config.ESPColor

	local viewportCenter = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
	FOVCircle.Position = viewportCenter
	FOVCircle.Radius = Config.FOVRadius
	FOVCircle.Color = activeColor
	FOVCircle.Visible = Config.ShowFOV

	if Config.JankySpeed and not Config.FlyEnabled then
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")

		if not Config.SabotageMode then
			if hum then
				hum.WalkSpeed = Config.TargetSpeed
			end
		else
			if freezeTimer > 0 then
				freezeTimer = math.max(0, freezeTimer - dt)
				currentJankySpeed = 0
				if hum then
					hum.WalkSpeed = 0
				end
				if root then
					root.AssemblyLinearVelocity = Vector3.zero
				end
			else
				speedTimer = speedTimer - dt
				if speedTimer <= 0 then
					local roll = math.random()
					if roll < 0.16 then
						freezeTimer = 0.35 + math.random() * 0.55
						currentJankySpeed = 0
						speedTimer = 0.1
					elseif roll < 0.34 then
						currentJankySpeed = 6
						speedTimer = 0.09 + math.random() * 0.14
					elseif roll < 0.54 then
						currentJankySpeed = 16
						speedTimer = 0.12 + math.random() * 0.18
					else
						currentJankySpeed = math.random(math.max(18, Config.TargetSpeed - 8), Config.TargetSpeed + 14)
						speedTimer = 0.08 + math.random() * 0.22
					end
				end
				if hum then
					hum.WalkSpeed = currentJankySpeed
				end
			end
		end
	end

	for player, entry in pairs(ESPObjects) do
		local character = player.Character
		local bounds = character and getCharacterBounds(character)
		if not bounds then
			hideESP(entry)
			ESPDelayQueue[player] = nil
			continue
		end

		local queue = ESPDelayQueue[player]
		if not queue then
			queue = {}
			ESPDelayQueue[player] = queue
		end
		table.insert(queue, { t = now, bounds = bounds })

		local delayedBounds = nil
		if Config.SabotageMode then
			while #queue > 0 and (now - queue[1].t) >= ESP_DELAY_SEC do
				delayedBounds = table.remove(queue, 1).bounds
			end
		else
			delayedBounds = queue[#queue].bounds
			table.clear(queue)
		end

		if not delayedBounds then
			continue
		end

		if Config.BoxESP then
			entry.Box.Position = Vector2.new(delayedBounds.x, delayedBounds.y)
			entry.Box.Size = Vector2.new(delayedBounds.w, delayedBounds.h)
			entry.Box.Color = activeColor
			entry.Box.Visible = true
		else
			entry.Box.Visible = false
		end

		if Config.Tracers then
			entry.Tracer.From = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y)
			entry.Tracer.To = Vector2.new(delayedBounds.footX, delayedBounds.footY)
			entry.Tracer.Color = activeColor
			entry.Tracer.Visible = true
		else
			entry.Tracer.Visible = false
		end

		if Config.SkeletonESP then
			for i = 1, #BONE_PAIRS do
				local seg = delayedBounds.bones[i]
				local line = entry.Bones[i]
				if seg then
					line.From = seg[1]
					line.To = seg[2]
					line.Color = activeColor
					line.Visible = true
				else
					line.Visible = false
				end
			end
		else
			for _, line in ipairs(entry.Bones) do
				line.Visible = false
			end
		end
	end

	phaseTick(dt)
	flyTick(dt)
	spectateTick()
	if lastTrollActive ~= Config.TrollActive then
		lastTrollActive = Config.TrollActive
		if Config.ActiveTab == 4 then
			refreshMenu()
		end
	end
	aimbotTick(dt, viewportCenter)
end)

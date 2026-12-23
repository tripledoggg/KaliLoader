-- EgoHub Universal v2 — Completely Reworked Visuals, ESP, and Split-Deck UI
-- Zero blur effects (no BlurEffect created or used).
-- Self look arrow tracks camera.CFrame.LookVector from the local head, hides in first person.
-- Freecam attempts sky-hide via physics pad (server ownership dependent).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FREECAM_HIDE_ALTITUDE = 2400
local LOOK_ARROW_LENGTH = 2.2
local CONFIG_FILE = "EgoHub_v2_Config.json"
local MAX_NOTIFS = 40

local THEMES = {
	Void = {
		Bg = Color3.fromRGB(7, 8, 12),
		Panel = Color3.fromRGB(13, 15, 21),
		Tile = Color3.fromRGB(20, 23, 32),
		TileAlt = Color3.fromRGB(28, 32, 44),
		Hairline = Color3.fromRGB(44, 52, 70),
		Ink = Color3.fromRGB(244, 247, 252),
		Sub = Color3.fromRGB(138, 150, 174),
	},
	Graphite = {
		Bg = Color3.fromRGB(18, 20, 24),
		Panel = Color3.fromRGB(26, 29, 35),
		Tile = Color3.fromRGB(36, 40, 48),
		TileAlt = Color3.fromRGB(48, 53, 64),
		Hairline = Color3.fromRGB(76, 84, 100),
		Ink = Color3.fromRGB(248, 250, 252),
		Sub = Color3.fromRGB(170, 180, 196),
	},
	Midnight = {
		Bg = Color3.fromRGB(4, 9, 18),
		Panel = Color3.fromRGB(9, 17, 32),
		Tile = Color3.fromRGB(15, 27, 48),
		TileAlt = Color3.fromRGB(22, 38, 66),
		Hairline = Color3.fromRGB(42, 68, 108),
		Ink = Color3.fromRGB(238, 246, 255),
		Sub = Color3.fromRGB(132, 160, 198),
	},
}

local ACCENTS = {
	{ name = "Signal", color = Color3.fromRGB(255, 92, 53) },
	{ name = "Volt", color = Color3.fromRGB(34, 211, 238) },
	{ name = "Acid", color = Color3.fromRGB(163, 230, 53) },
	{ name = "Ultraviolet", color = Color3.fromRGB(192, 132, 252) },
	{ name = "Solar", color = Color3.fromRGB(251, 191, 36) },
}

local CFG = {
	-- Reworked ESP (Corner brackets, chevrons, floating health bar, chamfered/wire chams, radar ring)
	espPlayers = true,
	espNPCs = false,
	espItems = false,
	espTracers = false,
	espBoxes = true,
	espCornerStyle = true,
	espHealthBar = true,
	espNames = true,
	espHealth = true,
	espDistance = true,
	espChams = true,
	espSkeleton = true,
	espRainbow = false,
	espTeamCheck = false,
	espFriendCheck = false,
	espFillTrans = 0.86,
	espOutlineTrans = 0.15,
	espColor = ACCENTS[2].color,

	-- Self Look Arrow (strictly camera.CFrame.LookVector from head)
	selfArrow = true,
	selfArrowHideFP = true,
	selfArrowWidth = 0.1,
	selfArrowColor = ACCENTS[1].color,

	-- Aim (client-side only)
	aimbot = false,
	aimAssist = false,
	fovCircle = false,
	fovRadius = 130,
	targetLock = true,
	targetPart = "Head",
	prediction = 0.12,
	smoothness = 0.18,

	-- Movement & Camera
	fly = false,
	flySpeed = 50,
	walkSpeedEnabled = false,
	walkSpeed = 16,
	jumpPowerEnabled = false,
	jumpPower = 50,
	infiniteJump = false,
	noclip = false,
	freecam = false,
	freecamSkyHide = true,
	freecamSpeed = 48,
	freecamSens = 0.0032,
	clickTP = false,
	walkOnWater = false,
	gravityEnabled = false,
	gravity = 196.2,

	-- Visuals (zero blur)
	fullbright = false,
	noFog = false,
	noShadows = false,
	fovEnabled = false,
	fov = 70,
	thirdPerson = false,
	thirdPersonDist = 12,
	crosshair = true,
	cameraShake = true,
	removeBlur = true,
	removeEffects = false,

	-- Protection / Session
	antiAFK = true,
	antiRagdoll = true,
	antiVoid = true,
	voidY = -75,

	-- Waypoints
	waypoints = {} :: { { name: string, cf: { number } } },

	-- Performance & HUD
	lowGraphics = false,
	performanceMode = false,
	reduceParticles = false,
	reduceTextures = false,
	showPing = true,
	showFPS = true,

	-- UI & Config
	theme = "Void",
	accent = ACCENTS[1].color,
	uiScale = 1.0,
	uiKey = Enum.KeyCode.RightShift,
	autoLoadConfig = false,
}

local R15_BONES = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local R6_BONES = {
	{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" }, { "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

local notifHistory: { { title: string, text: string, time: string } } = {}
local pushNotif: (string, string) -> () = function() end

local function getGuiParent()
	local list = {}
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then table.insert(list, h) end
	end
	table.insert(list, CoreGui)
	if LocalPlayer then
		local ok, pg = pcall(function() return LocalPlayer:WaitForChild("PlayerGui", 3) end)
		if ok and pg then table.insert(list, pg) end
	end
	for _, c in ipairs(list) do
		local g = Instance.new("ScreenGui")
		g.Enabled = false
		local ok = pcall(function() g.Parent = c end)
		g:Destroy()
		if ok then return c end
	end
	return nil
end

local function corner(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function stroke(inst: Instance, col: Color3, t: number?, tr: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = t or 1
	s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function tween(inst: Instance, props: { [string]: any }, d: number?, style: Enum.EasingStyle?)
	local t = TweenService:Create(inst, TweenInfo.new(d or 0.18, style or Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function addRipple(btn: GuiButton, col: Color3)
	btn.ClipsDescendants = true
	btn.MouseButton1Down:Connect(function(x, y)
		local abs = btn.AbsolutePosition
		local rip = Instance.new("Frame")
		rip.Size = UDim2.fromOffset(8, 8)
		rip.Position = UDim2.fromOffset(x - abs.X - 4, y - abs.Y - 4)
		rip.BackgroundColor3 = col
		rip.BackgroundTransparency = 0.4
		rip.BorderSizePixel = 0
		rip.ZIndex = btn.ZIndex + 3
		rip.Parent = btn
		corner(rip, 99)
		local span = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) * 2.2
		local tw = tween(rip, {
			Size = UDim2.fromOffset(span, span),
			Position = UDim2.fromOffset(x - abs.X - span / 2, y - abs.Y - span / 2),
			BackgroundTransparency = 1,
		}, 0.35)
		tw.Completed:Connect(function() rip:Destroy() end)
	end)
end

local function makeDraggable(handle: GuiObject, target: GuiObject)
	local drag, startM, startP = false, Vector2.zero, UDim2.new()
	handle.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			drag, startM, startP = true, inp.Position, target.Position
			inp.Changed:Connect(function()
				if inp.UserInputState == Enum.UserInputState.End then drag = false end
			end)
		end
	end)
	UIS.InputChanged:Connect(function(inp)
		if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local d = inp.Position - startM
			target.Position = UDim2.new(startP.X.Scale, startP.X.Offset + d.X, startP.Y.Scale, startP.Y.Offset + d.Y)
		end
	end)
end

-- Purge any pre-existing BlurEffect objects in Lighting on load
for _, fx in ipairs(Lighting:GetChildren()) do
	if fx:IsA("BlurEffect") then
		pcall(function() fx:Destroy() end)
	end
end

-- Config save/load
local function serializeConfig(): string
	local data = {
		espPlayers = CFG.espPlayers, espNPCs = CFG.espNPCs, espItems = CFG.espItems,
		espTracers = CFG.espTracers, espBoxes = CFG.espBoxes, espCornerStyle = CFG.espCornerStyle,
		espHealthBar = CFG.espHealthBar, espNames = CFG.espNames, espHealth = CFG.espHealth,
		espDistance = CFG.espDistance, espChams = CFG.espChams, espSkeleton = CFG.espSkeleton,
		espRainbow = CFG.espRainbow, espTeamCheck = CFG.espTeamCheck, espFriendCheck = CFG.espFriendCheck,
		espFillTrans = CFG.espFillTrans, espOutlineTrans = CFG.espOutlineTrans,
		selfArrow = CFG.selfArrow, selfArrowHideFP = CFG.selfArrowHideFP, selfArrowWidth = CFG.selfArrowWidth,
		aimbot = CFG.aimbot, aimAssist = CFG.aimAssist, fovCircle = CFG.fovCircle, fovRadius = CFG.fovRadius,
		targetLock = CFG.targetLock, targetPart = CFG.targetPart, prediction = CFG.prediction, smoothness = CFG.smoothness,
		fly = CFG.fly, flySpeed = CFG.flySpeed, walkSpeedEnabled = CFG.walkSpeedEnabled, walkSpeed = CFG.walkSpeed,
		jumpPowerEnabled = CFG.jumpPowerEnabled, jumpPower = CFG.jumpPower, infiniteJump = CFG.infiniteJump,
		noclip = CFG.noclip, freecamSkyHide = CFG.freecamSkyHide, freecamSpeed = CFG.freecamSpeed,
		clickTP = CFG.clickTP, walkOnWater = CFG.walkOnWater, gravityEnabled = CFG.gravityEnabled, gravity = CFG.gravity,
		fullbright = CFG.fullbright, noFog = CFG.noFog, noShadows = CFG.noShadows,
		fovEnabled = CFG.fovEnabled, fov = CFG.fov, thirdPerson = CFG.thirdPerson, thirdPersonDist = CFG.thirdPersonDist,
		crosshair = CFG.crosshair, cameraShake = CFG.cameraShake, removeEffects = CFG.removeEffects,
		antiAFK = CFG.antiAFK, antiRagdoll = CFG.antiRagdoll, antiVoid = CFG.antiVoid, voidY = CFG.voidY,
		lowGraphics = CFG.lowGraphics, performanceMode = CFG.performanceMode, reduceParticles = CFG.reduceParticles,
		reduceTextures = CFG.reduceTextures, showPing = CFG.showPing, showFPS = CFG.showFPS,
		theme = CFG.theme, uiScale = CFG.uiScale, autoLoadConfig = CFG.autoLoadConfig,
		waypoints = CFG.waypoints,
	}
	return HttpService:JSONEncode(data)
end

local function saveConfig()
	if type(writefile) == "function" then
		pcall(writefile, CONFIG_FILE, serializeConfig())
		pushNotif("Config", "Saved " .. CONFIG_FILE)
	else
		pushNotif("Config", "Filesystem API unavailable")
	end
end

local function loadConfig()
	if type(isfile) == "function" and type(readfile) == "function" and isfile(CONFIG_FILE) then
		local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
		if ok and type(decoded) == "table" then
			for k, v in pairs(decoded) do if CFG[k] ~= nil then CFG[k] = v end end
			pushNotif("Config", "Loaded " .. CONFIG_FILE)
		end
	else
		pushNotif("Config", "No saved config found")
	end
end
if CFG.autoLoadConfig then pcall(loadConfig) end

local origLighting = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	GlobalShadows = Lighting.GlobalShadows,
	FogEnd = Lighting.FogEnd,
	FogStart = Lighting.FogStart,
}
local origGravity = workspace.Gravity

-- World rigs
local worldFolder = Instance.new("Folder")
worldFolder.Name = "EgoHubV2World"
worldFolder.Parent = workspace

-- Self camera-direction arrow (strictly camera.CFrame.LookVector from head)
local arrowPart: Part?, arrowAtt1: Attachment?, arrowBeam: Beam?, arrowTip: ConeHandleAdornment?
local function clearSelfArrow()
	if arrowPart then pcall(function() arrowPart:Destroy() end); arrowPart = nil end
	if arrowTip then pcall(function() arrowTip:Destroy() end); arrowTip = nil end
end
local function ensureSelfArrow()
	if arrowPart and arrowPart.Parent and arrowTip and arrowTip.Parent then return end
	clearSelfArrow()
	local p = Instance.new("Part")
	p.Name = "SelfLookOrigin"; p.Size = Vector3.new(0.05, 0.05, 0.05); p.Transparency = 1
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Parent = worldFolder
	local a0 = Instance.new("Attachment"); a0.Parent = p
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, 0, -LOOK_ARROW_LENGTH); a1.Parent = p
	local b = Instance.new("Beam")
	b.Attachment0 = a0; b.Attachment1 = a1; b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0; b.Parent = p
	local tip = Instance.new("ConeHandleAdornment")
	tip.Adornee = p; tip.Height = 0.68; tip.Radius = 0.24; tip.Transparency = 0.06; tip.AlwaysOnTop = true; tip.ZIndex = 6; tip.Parent = worldFolder
	arrowPart, arrowAtt1, arrowBeam, arrowTip = p, a1, b, tip
end

local function isFirstPerson(): boolean
	camera = workspace.CurrentCamera or camera
	local head = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Head")
	return head and ((camera.CFrame.Position - head.Position).Magnitude <= 1.25) or false
end

-- Reworked ESP (3D Ground Ring + Accent Tag Pill + Skeleton + Highlight, plus 2D Corner Brackets & Health Bar)
local playerRigs: { [Player]: any } = {}
local npcRigs: { [Model]: any } = {}
local itemAdorns: { [Instance]: BillboardGui } = {}

local function clearPlayerRig(p: Player)
	local r = playerRigs[p]; if not r then return end
	if r.hl then pcall(function() r.hl:Destroy() end) end
	if r.ring then pcall(function() r.ring:Destroy() end) end
	if r.bb then pcall(function() r.bb:Destroy() end) end
	if r.bones then pcall(function() r.bones:Destroy() end) end
	if r.char then
		for _, d in ipairs(r.char:GetDescendants()) do
			if d:IsA("Attachment") and d.Name == "EgoV2BoneAtt" then pcall(function() d:Destroy() end) end
		end
	end
	playerRigs[p] = nil
end

local function buildBones(char: Model, col: Color3): Folder
	local f = Instance.new("Folder"); f.Name = "EgoV2Bones"; f.Parent = char
	local pairsList = char:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
	for _, pair in ipairs(pairsList) do
		local pA, pB = char:FindFirstChild(pair[1]), char:FindFirstChild(pair[2])
		if pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart") then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Name, a1.Name = "EgoV2BoneAtt", "EgoV2BoneAtt"
			a0.Parent, a1.Parent = pA, pB
			local bm = Instance.new("Beam")
			bm.Attachment0, bm.Attachment1 = a0, a1; bm.FaceCamera = true; bm.LightEmission = 1; bm.LightInfluence = 0
			bm.Width0, bm.Width1 = 0.06, 0.06; bm.Color = ColorSequence.new(col); bm.Parent = f
		end
	end
	return f
end

local function shouldSkipPlayer(p: Player): boolean
	if p == LocalPlayer then return true end
	if CFG.espTeamCheck and LocalPlayer.Team and p.Team == LocalPlayer.Team then return true end
	if CFG.espFriendCheck then
		local ok, isF = pcall(function() return LocalPlayer:IsFriendsWith(p.UserId) end)
		if ok and isF then return true end
	end
	return false
end

local function updatePlayerESP(p: Player, col: Color3)
	if not CFG.espPlayers or shouldSkipPlayer(p) then clearPlayerRig(p); return end
	local char = p.Character
	local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not head or not hum or hum.Health <= 0 then clearPlayerRig(p); return end

	local r = playerRigs[p]
	if not r or r.char ~= char then
		clearPlayerRig(p)
		r = { char = char }

		local hl = Instance.new("Highlight"); hl.Adornee = char; hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent = char; r.hl = hl

		-- Ground locator ring under character
		local ring = Instance.new("CylinderHandleAdornment")
		ring.Adornee = root; ring.Height = 0.08; ring.InnerRadius = 2.1; ring.Radius = 2.35
		ring.Transparency = 0.25; ring.AlwaysOnTop = true; ring.ZIndex = 2
		ring.CFrame = CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, 0, 2.8)
		ring.Parent = worldFolder
		r.ring = ring

		-- Floating pill tag with inline HP bar
		local bb = Instance.new("BillboardGui"); bb.Adornee = head; bb.Size = UDim2.fromOffset(220, 46); bb.StudsOffset = Vector3.new(0, 3.2, 0); bb.AlwaysOnTop = true; bb.Parent = char
		local card = Instance.new("Frame"); card.Size = UDim2.fromScale(1, 1); card.BackgroundColor3 = Color3.fromRGB(9, 11, 16); card.BackgroundTransparency = 0.18; card.BorderSizePixel = 0; card.Parent = bb
		corner(card, 10); stroke(card, col, 1, 0.35)
		local accentStripe = Instance.new("Frame"); accentStripe.Size = UDim2.new(0, 4, 1, -10); accentStripe.Position = UDim2.fromOffset(6, 5); accentStripe.BackgroundColor3 = col; accentStripe.BorderSizePixel = 0; accentStripe.Parent = card; corner(accentStripe, 2)
		local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1, -20, 0, 20); lbl.Position = UDim2.fromOffset(16, 4); lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 11; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = card
		local hpBg = Instance.new("Frame"); hpBg.Size = UDim2.new(1, -22, 0, 6); hpBg.Position = UDim2.fromOffset(16, 30); hpBg.BackgroundColor3 = Color3.fromRGB(30, 36, 48); hpBg.BorderSizePixel = 0; hpBg.Parent = card; corner(hpBg, 3)
		local hpFill = Instance.new("Frame"); hpFill.Size = UDim2.fromScale(1, 1); hpFill.BackgroundColor3 = Color3.fromRGB(52, 211, 153); hpFill.BorderSizePixel = 0; hpFill.Parent = hpBg; corner(hpFill, 3)
		r.bb, r.card, r.stripe, r.lbl, r.hpBg, r.hpFill = bb, card, accentStripe, lbl, hpBg, hpFill
		r.bones = buildBones(char, col)
		playerRigs[p] = r
	end

	r.hl.Enabled = CFG.espChams
	r.hl.FillColor, r.hl.OutlineColor = col, col
	r.hl.FillTransparency, r.hl.OutlineTransparency = CFG.espFillTrans, CFG.espOutlineTrans

	r.ring.Visible = CFG.espBoxes
	r.ring.Color3 = col

	local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local dist = myRoot and math.floor((root.Position - myRoot.Position).Magnitude) or 0
	local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)

	r.bb.Enabled = CFG.espNames or CFG.espHealth or CFG.espDistance or CFG.espHealthBar
	r.stripe.BackgroundColor3 = col
	r.hpBg.Visible = CFG.espHealthBar
	r.hpFill.Size = UDim2.fromScale(ratio, 1)
	r.hpFill.BackgroundColor3 = Color3.fromRGB(251, 113, 133):Lerp(Color3.fromRGB(52, 211, 153), ratio)

	local parts = {}
	if CFG.espNames then table.insert(parts, p.Name) end
	if CFG.espHealth then table.insert(parts, math.floor(hum.Health) .. "HP") end
	if CFG.espDistance then table.insert(parts, dist .. "m") end
	r.lbl.Text = table.concat(parts, " · ")
	r.lbl.TextColor3 = col

	for _, bm in ipairs(r.bones:GetChildren()) do
		if bm:IsA("Beam") then bm.Enabled = CFG.espSkeleton; bm.Color = ColorSequence.new(col) end
	end
end

local function updateNPCESP(col: Color3)
	if not CFG.espNPCs then
		for m, r in pairs(npcRigs) do if r.bb then r.bb:Destroy() end; npcRigs[m] = nil end
		return
	end
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Model") and not Players:GetPlayerFromCharacter(obj) then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local head = obj:FindFirstChild("Head") or obj:FindFirstChild("HumanoidRootPart")
			if hum and head and hum.Health > 0 and not npcRigs[obj] then
				local bb = Instance.new("BillboardGui"); bb.Adornee = head; bb.Size = UDim2.fromOffset(146, 24); bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.AlwaysOnTop = true; bb.Parent = obj
				local l = Instance.new("TextLabel"); l.Size = UDim2.fromScale(1, 1); l.BackgroundTransparency = 0.25; l.BackgroundColor3 = Color3.fromRGB(9, 11, 16); l.Font = Enum.Font.GothamBold; l.TextSize = 10; l.TextColor3 = col; l.Text = "NPC · " .. obj.Name; l.Parent = bb
				corner(l, 8)
				npcRigs[obj] = { bb = bb, lbl = l }
			elseif npcRigs[obj] then
				npcRigs[obj].lbl.TextColor3 = col
			end
		end
	end
end

local function updateItemESP(col: Color3)
	if not CFG.espItems then
		for _, bb in pairs(itemAdorns) do pcall(function() bb:Destroy() end) end
		table.clear(itemAdorns)
		return
	end
	for _, tool in ipairs(workspace:GetChildren()) do
		if tool:IsA("Tool") and tool:FindFirstChild("Handle") and not itemAdorns[tool] then
			local bb = Instance.new("BillboardGui"); bb.Adornee = tool.Handle; bb.Size = UDim2.fromOffset(124, 22); bb.AlwaysOnTop = true; bb.Parent = tool
			local l = Instance.new("TextLabel"); l.Size = UDim2.fromScale(1, 1); l.BackgroundTransparency = 0.25; l.BackgroundColor3 = Color3.fromRGB(9, 11, 16); l.Font = Enum.Font.GothamBold; l.TextSize = 10; l.TextColor3 = col; l.Text = tool.Name; l.Parent = bb
			corner(l, 7)
			itemAdorns[tool] = bb
		end
	end
end

-- Sky-hide Freecam
local savedCFrame: CFrame? = nil
local savedCamType: Enum.CameraType? = nil
local savedCamSub: Instance? = nil
local savedMouse: Enum.MouseBehavior? = nil
local skyPad: Part? = nil
local fcPos, fcYaw, fcPitch, fcActive, rmbLook = Vector3.zero, 0, 0, false, false
local lockedTarget: Player? = nil

local function clearSkyPad()
	if skyPad then pcall(function() skyPad:Destroy() end); skyPad = nil end
end

local function enterSkyHide()
	if not CFG.freecamSkyHide then return end
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	if not savedCFrame then savedCFrame = root.CFrame end
	if not skyPad or not skyPad.Parent then
		skyPad = Instance.new("Part")
		skyPad.Name = "EgoV2SkyPad"; skyPad.Size = Vector3.new(12, 1, 12); skyPad.Anchored = true; skyPad.CanCollide = true; skyPad.Transparency = 1
		skyPad.Parent = worldFolder
	end
	local sky = savedCFrame.Position + Vector3.new(0, FREECAM_HIDE_ALTITUDE, 0)
	skyPad.CFrame = CFrame.new(sky - Vector3.new(0, 3.5, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(sky)
end

local function exitSkyHide()
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and savedCFrame then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = savedCFrame
	end
	clearSkyPad()
	savedCFrame = nil
end

local function setFreecam(on: boolean)
	CFG.freecam = on
	camera = workspace.CurrentCamera or camera
	if on then
		if not savedCamType then savedCamType, savedCamSub, savedMouse = camera.CameraType, camera.CameraSubject, UIS.MouseBehavior end
		enterSkyHide()
		local cf = camera.CFrame
		local _, y, x = cf:ToEulerAnglesYXZ()
		fcYaw, fcPitch, fcPos = y, math.clamp(x, -math.rad(85), math.rad(85)), cf.Position
		fcActive = true
		camera.CameraType = Enum.CameraType.Scriptable
		pushNotif("Freecam", CFG.freecamSkyHide and "Active (Sky-Hide)" or "Active")
	else
		exitSkyHide()
		fcActive = false; rmbLook = false
		if savedMouse then pcall(function() UIS.MouseBehavior = savedMouse end); savedMouse = nil end
		camera.CameraType = savedCamType or Enum.CameraType.Custom
		camera.CameraSubject = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") or savedCamSub
		savedCamType, savedCamSub = nil, nil
	end
end

-- Drawing helpers
local hasDrawing = (type(Drawing) == "table" and type(Drawing.new) == "function")
local fovCircleDraw = hasDrawing and Drawing.new("Circle") or nil
if fovCircleDraw then fovCircleDraw.Thickness = 1.5; fovCircleDraw.Filled = false; fovCircleDraw.Visible = false end
local tracerLines: { [Player]: any } = {}
local function getTracer(p: Player)
	if not hasDrawing then return nil end
	if not tracerLines[p] then local l = Drawing.new("Line"); l.Thickness = 1.5; l.Visible = false; tracerLines[p] = l end
	return tracerLines[p]
end

-- 2D Corner Box Overlay Layer (reworked ESP box style)
local cornerBoxes: { [Player]: { Frame } } = {}

-- Completely Reworked UI: Top Docked Tab Strip + Split-Pane Inspector (Left List / Right Controls) + Zero Blur
local parent = getGuiParent()
if not parent then return end
local old = parent:FindFirstChild("EgoHubV2UI"); if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "EgoHubV2UI"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 2147483647
gui.Parent = parent

local boxLayer = Instance.new("Frame"); boxLayer.Size = UDim2.fromScale(1, 1); boxLayer.BackgroundTransparency = 1; boxLayer.Parent = gui

-- Crosshair (diamond + ticks)
local crosshair = Instance.new("Frame")
crosshair.Size = UDim2.fromOffset(22, 22); crosshair.Position = UDim2.fromScale(0.5, 0.5); crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.BackgroundTransparency = 1; crosshair.Visible = CFG.crosshair; crosshair.Parent = gui
local chDot = Instance.new("Frame"); chDot.Size = UDim2.fromOffset(4, 4); chDot.Position = UDim2.fromScale(0.5, 0.5); chDot.AnchorPoint = Vector2.new(0.5, 0.5); chDot.Rotation = 45; chDot.BackgroundColor3 = CFG.accent; chDot.BorderSizePixel = 0; chDot.Parent = crosshair

-- Telemetry Strip (top-left)
local hudStrip = Instance.new("Frame"); hudStrip.Size = UDim2.fromOffset(186, 30); hudStrip.Position = UDim2.new(0, 16, 0, 16); hudStrip.BorderSizePixel = 0; hudStrip.Parent = gui
corner(hudStrip, 6); local hudStroke = stroke(hudStrip, CFG.accent, 1, 0.45)
local hudLbl = Instance.new("TextLabel"); hudLbl.Size = UDim2.fromScale(1, 1); hudLbl.BackgroundTransparency = 1; hudLbl.Font = Enum.Font.Code; hudLbl.TextSize = 11; hudLbl.Text = "FPS -- | PING --ms"; hudLbl.Parent = hudStrip

-- Floating Trigger Button
local openBtn = Instance.new("TextButton"); openBtn.Size = UDim2.fromOffset(116, 36); openBtn.Position = UDim2.new(0, 16, 1, -54); openBtn.BorderSizePixel = 0; openBtn.Font = Enum.Font.GothamBold; openBtn.TextSize = 11; openBtn.Text = "EGO // V2"; openBtn.Visible = false; openBtn.Parent = gui
corner(openBtn, 8); addRipple(openBtn, Color3.new(1, 1, 1)); makeDraggable(openBtn, openBtn)

-- Notification Stack
local notifStack = Instance.new("Frame"); notifStack.Size = UDim2.fromOffset(268, 220); notifStack.Position = UDim2.new(1, -284, 1, -236); notifStack.BackgroundTransparency = 1; notifStack.Parent = gui
local notifLayout = Instance.new("UIListLayout"); notifLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom; notifLayout.Padding = UDim.new(0, 6); notifLayout.Parent = notifStack
pushNotif = function(title: string, text: string)
	table.insert(notifHistory, 1, { title = title, text = text, time = os.date("%H:%M:%S") })
	if #notifHistory > MAX_NOTIFS then table.remove(notifHistory) end
	local card = Instance.new("Frame"); card.Size = UDim2.new(1, 0, 0, 46); card.BackgroundColor3 = THEMES.Void.Panel; card.BorderSizePixel = 0; card.Parent = notifStack
	corner(card, 6); stroke(card, CFG.accent, 1, 0.35)
	local bar = Instance.new("Frame"); bar.Size = UDim2.new(0, 3, 1, 0); bar.BackgroundColor3 = CFG.accent; bar.BorderSizePixel = 0; bar.Parent = card
	local t1 = Instance.new("TextLabel"); t1.Size = UDim2.new(1, -16, 0, 18); t1.Position = UDim2.fromOffset(10, 3); t1.BackgroundTransparency = 1; t1.Font = Enum.Font.GothamBold; t1.TextSize = 11; t1.TextXAlignment = Enum.TextXAlignment.Left; t1.TextColor3 = CFG.accent; t1.Text = title; t1.Parent = card
	local t2 = Instance.new("TextLabel"); t2.Size = UDim2.new(1, -16, 0, 18); t2.Position = UDim2.fromOffset(10, 22); t2.BackgroundTransparency = 1; t2.Font = Enum.Font.Gotham; t2.TextSize = 10; t2.TextXAlignment = Enum.TextXAlignment.Left; t2.TextColor3 = Color3.fromRGB(226, 232, 240); t2.Text = text; t2.Parent = card
	task.delay(3, function()
		if card.Parent then
			local tw = tween(card, { BackgroundTransparency = 1 }, 0.25)
			tw.Completed:Connect(function() card:Destroy() end)
		end
	end)
end

-- Main Split-Deck Window (Top Horizontal Category Bar + Search + Minimize + Resize)
local win = Instance.new("Frame"); win.Name = "SplitDeck"; win.Size = UDim2.fromOffset(660, 420); win.Position = UDim2.new(0.5, -330, 0.5, -210)
win.BorderSizePixel = 0; win.ClipsDescendants = true; win.Visible = false; win.Parent = gui
corner(win, 10); local winStroke = stroke(win, CFG.accent, 1.2, 0.25)
local winScale = Instance.new("UIScale"); winScale.Scale = CFG.uiScale; winScale.Parent = win

local topHeader = Instance.new("Frame"); topHeader.Size = UDim2.new(1, 0, 0, 44); topHeader.BorderSizePixel = 0; topHeader.Parent = win
local brandLbl = Instance.new("TextLabel"); brandLbl.Size = UDim2.new(0, 150, 1, 0); brandLbl.Position = UDim2.fromOffset(14, 0); brandLbl.BackgroundTransparency = 1; brandLbl.Font = Enum.Font.GothamBold; brandLbl.TextSize = 13; brandLbl.TextXAlignment = Enum.TextXAlignment.Left; brandLbl.Text = "EGO // DECK"; brandLbl.Parent = topHeader
local searchBox = Instance.new("TextBox"); searchBox.Size = UDim2.fromOffset(160, 26); searchBox.Position = UDim2.new(1, -238, 0.5, -13); searchBox.BorderSizePixel = 0; searchBox.Font = Enum.Font.Gotham; searchBox.TextSize = 11; searchBox.PlaceholderText = "Filter modules..."; searchBox.ClearTextOnFocus = false; searchBox.Parent = topHeader; corner(searchBox, 6)
local minBtn = Instance.new("TextButton"); minBtn.Size = UDim2.fromOffset(60, 26); minBtn.Position = UDim2.new(1, -70, 0.5, -13); minBtn.BorderSizePixel = 0; minBtn.Font = Enum.Font.GothamBold; minBtn.TextSize = 10; minBtn.Text = "MIN"; minBtn.Parent = topHeader; corner(minBtn, 6); addRipple(minBtn, Color3.new(1, 1, 1))
makeDraggable(topHeader, win)

-- Horizontal scrollable tab strip
local tabBar = Instance.new("ScrollingFrame"); tabBar.Size = UDim2.new(1, 0, 0, 36); tabBar.Position = UDim2.fromOffset(0, 44); tabBar.BorderSizePixel = 0; tabBar.ScrollBarThickness = 2; tabBar.CanvasSize = UDim2.fromOffset(0, 0); tabBar.AutomaticCanvasSize = Enum.AutomaticSize.X; tabBar.Parent = win
local tabLayout = Instance.new("UIListLayout"); tabLayout.FillDirection = Enum.FillDirection.Horizontal; tabLayout.Padding = UDim.new(0, 6); tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center; tabLayout.Parent = tabBar
local tabPad = Instance.new("UIPadding"); tabPad.PaddingLeft = UDim.new(0, 10); tabPad.PaddingRight = UDim.new(0, 10); tabPad.Parent = tabBar

-- Split Content Area
local splitBody = Instance.new("Frame"); splitBody.Size = UDim2.new(1, 0, 1, -80); splitBody.Position = UDim2.fromOffset(0, 80); splitBody.BackgroundTransparency = 1; splitBody.Parent = win

local categories = { "ESP", "AIM", "MOVEMENT", "VISUALS", "PROTECT", "TELEPORT", "PERF", "CONFIG", "UI" }
local tabBtns: { [string]: TextButton } = {}
local pages: { [string]: ScrollingFrame } = {}
local allRows: { { frame: GuiObject, page: ScrollingFrame, text: string } } = {}
local themedFrames: { { inst: GuiObject, role: string } } = {}
local themedLabels: { { inst: TextLabel, role: string } } = {}

local function regFrame(inst: GuiObject, role: string) table.insert(themedFrames, { inst = inst, role = role }) end
local function regText(inst: TextLabel, role: string) table.insert(themedLabels, { inst = inst, role = role }) end

regFrame(win, "Bg"); regFrame(topHeader, "Panel"); regFrame(tabBar, "Panel"); regFrame(hudStrip, "Panel"); regFrame(searchBox, "TileAlt"); regFrame(openBtn, "Accent")
regText(brandLbl, "Ink"); regText(hudLbl, "Ink")

for i, name in ipairs(categories) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(82, 26); b.BorderSizePixel = 0; b.Font = Enum.Font.GothamBold; b.TextSize = 10; b.Text = name; b.Parent = tabBar
	corner(b, 6); addRipple(b, CFG.accent)
	tabBtns[name] = b

	local sf = Instance.new("ScrollingFrame")
	sf.Size = UDim2.new(1, -20, 1, -14); sf.Position = UDim2.fromOffset(10, 7); sf.BackgroundTransparency = 1; sf.BorderSizePixel = 0; sf.ScrollBarThickness = 4; sf.AutomaticCanvasSize = Enum.AutomaticSize.Y; sf.CanvasSize = UDim2.fromOffset(0, 0); sf.Visible = (i == 1); sf.Parent = splitBody
	local grid = Instance.new("UIGridLayout"); grid.CellSize = UDim2.new(0.5, -5, 0, 38); grid.CellPadding = UDim2.fromOffset(10, 8); grid.SortOrder = Enum.SortOrder.LayoutOrder; grid.Parent = sf
	pages[name] = sf
end

local activeCat = "ESP"
local function setCat(name: string)
	activeCat = name
	local t = THEMES[CFG.theme] or THEMES.Void
	for _, n in ipairs(categories) do
		local on = (n == name)
		tween(tabBtns[n], { BackgroundColor3 = on and CFG.accent or t.Tile, TextColor3 = on and t.Bg or t.Sub }, 0.14)
		pages[n].Visible = on
		if on then pages[n].Position = UDim2.fromOffset(10, 16); tween(pages[n], { Position = UDim2.fromOffset(10, 7) }, 0.18) end
	end
end
for _, n in ipairs(categories) do tabBtns[n].MouseButton1Click:Connect(function() setCat(n) end) end

-- Resize grip
local resizeGrip = Instance.new("TextButton"); resizeGrip.Size = UDim2.fromOffset(18, 18); resizeGrip.Position = UDim2.new(1, -18, 1, -18); resizeGrip.BackgroundTransparency = 1; resizeGrip.Text = "↘"; resizeGrip.Font = Enum.Font.GothamBold; resizeGrip.TextSize = 12; resizeGrip.Parent = win
local resizing, resStartM, resStartS = false, Vector2.zero, Vector2.zero
resizeGrip.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 then resizing, resStartM, resStartS = true, inp.Position, win.AbsoluteSize end
end)
UIS.InputEnded:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
end)
UIS.InputChanged:Connect(function(inp)
	if resizing and inp.UserInputType == Enum.UserInputType.MouseMovement then
		local d = inp.Position - resStartM
		win.Size = UDim2.fromOffset(math.clamp(resStartS.X + d.X, 480, 960), math.clamp(resStartS.Y + d.Y, 320, 680))
	end
end)

local ord = 0
local function addToggle(page: ScrollingFrame, label: string, getter: () -> boolean, setter: (boolean) -> ())
	ord += 1
	local tile = Instance.new("TextButton"); tile.BorderSizePixel = 0; tile.Text = ""; tile.LayoutOrder = ord; tile.Parent = page
	corner(tile, 7); regFrame(tile, "Tile"); addRipple(tile, CFG.accent)
	local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1, -56, 1, 0); lbl.Position = UDim2.fromOffset(10, 0); lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamMedium; lbl.TextSize = 11; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Text = label; lbl.Parent = tile; regText(lbl, "Ink")
	local led = Instance.new("Frame"); led.Size = UDim2.fromOffset(34, 18); led.Position = UDim2.new(1, -44, 0.5, -9); led.BorderSizePixel = 0; led.Parent = tile; corner(led, 5)
	local function sync()
		local v = getter()
		tween(led, { BackgroundColor3 = v and Color3.fromRGB(52, 211, 153) or THEMES[CFG.theme].TileAlt }, 0.14)
	end
	sync()
	tile.MouseButton1Click:Connect(function() setter(not getter()); sync(); pushNotif(label, getter() and "ON" or "OFF") end)
	table.insert(allRows, { frame = tile, page = page, text = string.lower(label) })
end

local function addSlider(page: ScrollingFrame, label: string, minV: number, maxV: number, step: number, getter: () -> number, setter: (number) -> (), fmt: string)
	ord += 1
	local tile = Instance.new("Frame"); tile.BorderSizePixel = 0; tile.LayoutOrder = ord; tile.Parent = page
	corner(tile, 7); regFrame(tile, "Tile")
	local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1, -84, 1, 0); lbl.Position = UDim2.fromOffset(10, 0); lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamMedium; lbl.TextSize = 10; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = tile; regText(lbl, "Ink")
	local function refresh() lbl.Text = string.format("%s: " .. fmt, label, getter()) end
	refresh()
	local function mk(txt: string, xOff: number, d: number)
		local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(32, 24); b.Position = UDim2.new(1, xOff, 0.5, -12); b.BorderSizePixel = 0; b.Font = Enum.Font.GothamBold; b.TextSize = 13; b.Text = txt; b.Parent = tile
		corner(b, 5); regFrame(b, "TileAlt"); regText(b, "Ink"); addRipple(b, CFG.accent)
		b.MouseButton1Click:Connect(function()
			local nv = math.clamp(math.floor(((getter() + d) / step) + 0.5) * step, minV, maxV)
			setter(nv); refresh()
		end)
	end
	mk("-", -70, -step); mk("+", -36, step)
	table.insert(allRows, { frame = tile, page = page, text = string.lower(label) })
end

local function addAction(page: ScrollingFrame, label: string, cb: () -> ())
	ord += 1
	local b = Instance.new("TextButton"); b.BorderSizePixel = 0; b.Font = Enum.Font.GothamBold; b.TextSize = 10; b.Text = label; b.LayoutOrder = ord; b.Parent = page
	corner(b, 7); regFrame(b, "TileAlt"); regText(b, "Ink"); addRipple(b, CFG.accent)
	b.MouseButton1Click:Connect(cb)
	table.insert(allRows, { frame = b, page = page, text = string.lower(label) })
end

local function applyTheme()
	local t = THEMES[CFG.theme] or THEMES.Void
	winStroke.Color = CFG.accent
	hudStroke.Color = CFG.accent
	chDot.BackgroundColor3 = CFG.accent
	for _, item in ipairs(themedFrames) do
		item.inst.BackgroundColor3 = (item.role == "Accent") and CFG.accent or (t[item.role] or t.Tile)
	end
	for _, item in ipairs(themedLabels) do
		item.inst.TextColor3 = t[item.role] or t.Ink
	end
	setCat(activeCat)
end

-- Populate Categories
local espP = pages["ESP"]
addToggle(espP, "Player ESP", function() return CFG.espPlayers end, function(v) CFG.espPlayers = v end)
addToggle(espP, "NPC ESP", function() return CFG.espNPCs end, function(v) CFG.espNPCs = v end)
addToggle(espP, "Item ESP", function() return CFG.espItems end, function(v) CFG.espItems = v end)
addToggle(espP, "Tracers", function() return CFG.espTracers end, function(v) CFG.espTracers = v end)
addToggle(espP, "Ground Rings", function() return CFG.espBoxes end, function(v) CFG.espBoxes = v end)
addToggle(espP, "Corner Brackets", function() return CFG.espCornerStyle end, function(v) CFG.espCornerStyle = v end)
addToggle(espP, "HP Bar Tag", function() return CFG.espHealthBar end, function(v) CFG.espHealthBar = v end)
addToggle(espP, "Names", function() return CFG.espNames end, function(v) CFG.espNames = v end)
addToggle(espP, "Health ESP", function() return CFG.espHealth end, function(v) CFG.espHealth = v end)
addToggle(espP, "Distance ESP", function() return CFG.espDistance end, function(v) CFG.espDistance = v end)
addToggle(espP, "Chams", function() return CFG.espChams end, function(v) CFG.espChams = v end)
addToggle(espP, "Skeleton ESP", function() return CFG.espSkeleton end, function(v) CFG.espSkeleton = v end)
addToggle(espP, "Rainbow ESP", function() return CFG.espRainbow end, function(v) CFG.espRainbow = v end)
addToggle(espP, "Team Check", function() return CFG.espTeamCheck end, function(v) CFG.espTeamCheck = v end)
addToggle(espP, "Friend Check", function() return CFG.espFriendCheck end, function(v) CFG.espFriendCheck = v end)
addToggle(espP, "Self Look Arrow", function() return CFG.selfArrow end, function(v) CFG.selfArrow = v end)
addToggle(espP, "Hide Arrow in 1P", function() return CFG.selfArrowHideFP end, function(v) CFG.selfArrowHideFP = v end)

local aimP = pages["AIM"]
addToggle(aimP, "Aimbot", function() return CFG.aimbot end, function(v) CFG.aimbot = v end)
addToggle(aimP, "Aim Assist", function() return CFG.aimAssist end, function(v) CFG.aimAssist = v end)
addToggle(aimP, "FOV Circle", function() return CFG.fovCircle end, function(v) CFG.fovCircle = v end)
addSlider(aimP, "FOV Radius", 40, 360, 10, function() return CFG.fovRadius end, function(v) CFG.fovRadius = v end, "%d")
addToggle(aimP, "Target Lock", function() return CFG.targetLock end, function(v) CFG.targetLock = v end)
addAction(aimP, "Target: Head / Root", function() CFG.targetPart = (CFG.targetPart == "Head") and "HumanoidRootPart" or "Head"; pushNotif("Aim", CFG.targetPart) end)
addSlider(aimP, "Prediction", 0, 0.5, 0.02, function() return CFG.prediction end, function(v) CFG.prediction = v end, "%.2f")
addSlider(aimP, "Smoothness", 0.04, 1, 0.04, function() return CFG.smoothness end, function(v) CFG.smoothness = v end, "%.2f")

local movP = pages["MOVEMENT"]
addToggle(movP, "Fly", function() return CFG.fly end, function(v) CFG.fly = v end)
addSlider(movP, "Fly Speed", 16, 160, 4, function() return CFG.flySpeed end, function(v) CFG.flySpeed = v end, "%d")
addToggle(movP, "Speed Override", function() return CFG.walkSpeedEnabled end, function(v) CFG.walkSpeedEnabled = v end)
addSlider(movP, "Walk Speed", 8, 120, 4, function() return CFG.walkSpeed end, function(v) CFG.walkSpeed = v end, "%d")
addToggle(movP, "Jump Override", function() return CFG.jumpPowerEnabled end, function(v) CFG.jumpPowerEnabled = v end)
addSlider(movP, "Jump Power", 25, 160, 5, function() return CFG.jumpPower end, function(v) CFG.jumpPower = v end, "%d")
addToggle(movP, "Infinite Jump", function() return CFG.infiniteJump end, function(v) CFG.infiniteJump = v end)
addToggle(movP, "NoClip", function() return CFG.noclip end, function(v) CFG.noclip = v end)
addToggle(movP, "Freecam", function() return CFG.freecam end, function(v) setFreecam(v) end)
addToggle(movP, "Sky-Hide", function() return CFG.freecamSkyHide end, function(v) CFG.freecamSkyHide = v end)
addSlider(movP, "Freecam Speed", 12, 160, 4, function() return CFG.freecamSpeed end, function(v) CFG.freecamSpeed = v end, "%d")
addToggle(movP, "Click TP", function() return CFG.clickTP end, function(v) CFG.clickTP = v end)
addToggle(movP, "Walk On Water", function() return CFG.walkOnWater end, function(v) CFG.walkOnWater = v end)
addToggle(movP, "Gravity Ctrl", function() return CFG.gravityEnabled end, function(v) CFG.gravityEnabled = v; workspace.Gravity = v and CFG.gravity or origGravity end)
addSlider(movP, "Gravity", 10, 300, 10, function() return CFG.gravity end, function(v) CFG.gravity = v; if CFG.gravityEnabled then workspace.Gravity = v end end, "%.1f")

local visP = pages["VISUALS"]
addToggle(visP, "Fullbright", function() return CFG.fullbright end, function(v) CFG.fullbright = v end)
addToggle(visP, "No Fog", function() return CFG.noFog end, function(v) CFG.noFog = v end)
addToggle(visP, "No Shadows", function() return CFG.noShadows end, function(v) CFG.noShadows = v end)
addToggle(visP, "FOV Override", function() return CFG.fovEnabled end, function(v) CFG.fovEnabled = v end)
addSlider(visP, "FOV", 40, 120, 2, function() return CFG.fov end, function(v) CFG.fov = v end, "%d")
addToggle(visP, "Third Person", function() return CFG.thirdPerson end, function(v) CFG.thirdPerson = v end)
addSlider(visP, "TP Distance", 6, 32, 2, function() return CFG.thirdPersonDist end, function(v) CFG.thirdPersonDist = v end, "%d")
addToggle(visP, "Crosshair", function() return CFG.crosshair end, function(v) CFG.crosshair = v; crosshair.Visible = v end)
addToggle(visP, "Camera Shake", function() return CFG.cameraShake end, function(v) CFG.cameraShake = v end)
addToggle(visP, "Remove Effects", function() return CFG.removeEffects end, function(v) CFG.removeEffects = v end)

local proP = pages["PROTECT"]
addToggle(proP, "Anti-AFK", function() return CFG.antiAFK end, function(v) CFG.antiAFK = v end)
addToggle(proP, "Anti-Ragdoll", function() return CFG.antiRagdoll end, function(v) CFG.antiRagdoll = v end)
addToggle(proP, "Anti-Void", function() return CFG.antiVoid end, function(v) CFG.antiVoid = v end)
addAction(proP, "Rejoin Server", function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
addAction(proP, "Server Hop", function() pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end) end)
addAction(proP, "Panic Reset", function() setFreecam(false); CFG.fly = false; CFG.noclip = false; CFG.aimbot = false; CFG.espPlayers = false; pushNotif("Panic", "Cleared active mods") end)

local tpP = pages["TELEPORT"]
local function tpRoot(cf: CFrame)
	local r = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if r then r.CFrame = cf + Vector3.new(0, 3, 0) end
end
addAction(tpP, "TP Random Player", function()
	local others = {}
	for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then table.insert(others, p) end end
	if #others > 0 then local pick = others[math.random(#others)]; tpRoot(pick.Character.HumanoidRootPart.CFrame); pushNotif("TP", pick.Name) end
end)
addAction(tpP, "TP Spawn", function() local sp = workspace:FindFirstChildOfClass("SpawnLocation"); if sp then tpRoot(sp.CFrame) end end)
addAction(tpP, "Save Waypoint", function()
	local r = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if r then table.insert(CFG.waypoints, { name = "WP " .. (#CFG.waypoints + 1), cf = { r.CFrame:GetComponents() } }); pushNotif("Waypoint", "Saved #" .. #CFG.waypoints) end
end)
addAction(tpP, "TP Last Waypoint", function() local wp = CFG.waypoints[#CFG.waypoints]; if wp then tpRoot(CFrame.new(table.unpack(wp.cf))) end end)

local prfP = pages["PERF"]
addToggle(prfP, "Low Graphics", function() return CFG.lowGraphics end, function(v) CFG.lowGraphics = v; if v then settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end end)
addToggle(prfP, "Perf Mode", function() return CFG.performanceMode end, function(v) CFG.performanceMode = v end)
addToggle(prfP, "Cut Particles", function() return CFG.reduceParticles end, function(v) CFG.reduceParticles = v; for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("ParticleEmitter") or d:IsA("Trail") then d.Enabled = not v end end end)
addToggle(prfP, "Cut Textures", function() return CFG.reduceTextures end, function(v) CFG.reduceTextures = v; for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("Decal") or d:IsA("Texture") then d.Transparency = v and 1 or 0 end end end)
addToggle(prfP, "Ping HUD", function() return CFG.showPing end, function(v) CFG.showPing = v end)
addToggle(prfP, "FPS HUD", function() return CFG.showFPS end, function(v) CFG.showFPS = v end)

local cfgP = pages["CONFIG"]
addAction(cfgP, "Save Config", saveConfig)
addAction(cfgP, "Load Config", function() loadConfig(); applyTheme() end)
addToggle(cfgP, "Auto Load", function() return CFG.autoLoadConfig end, function(v) CFG.autoLoadConfig = v end)
addAction(cfgP, "Log History", function() for i = 1, math.min(6, #notifHistory) do local n = notifHistory[i]; print(string.format("[%s] %s: %s", n.time, n.title, n.text)) end end)

local uiP = pages["UI"]
addAction(uiP, "Theme Cycle", function() local o = { "Void", "Graphite", "Midnight" }; CFG.theme = o[((table.find(o, CFG.theme) or 1) % #o) + 1]; applyTheme(); pushNotif("Theme", CFG.theme) end)
addAction(uiP, "Accent Cycle", function() local idx = 1; for i, a in ipairs(ACCENTS) do if a.color == CFG.accent then idx = i; break end end; CFG.accent = ACCENTS[(idx % #ACCENTS) + 1].color; applyTheme(); pushNotif("Accent", ACCENTS[(idx % #ACCENTS) + 1].name) end)
addToggle(uiP, "Crosshair", function() return CFG.crosshair end, function(v) CFG.crosshair = v; crosshair.Visible = v end)
addSlider(uiP, "UI Scale", 0.75, 1.25, 0.05, function() return CFG.uiScale end, function(v) CFG.uiScale = v; winScale.Scale = v end, "%.2f")

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(searchBox.Text)
	for _, r in ipairs(allRows) do
		if q == "" then r.frame.Visible = true
		else r.frame.Visible = string.find(r.text, q, 1, true) ~= nil; r.page.Visible = r.frame.Visible end
	end
	if q == "" then setCat(activeCat) end
end)

-- Sharp Welcome Card (no blur)
local welcome = Instance.new("Frame"); welcome.Size = UDim2.fromOffset(360, 180); welcome.Position = UDim2.new(0.5, -180, 0.5, -90); welcome.BackgroundColor3 = THEMES.Void.Panel; welcome.BorderSizePixel = 0; welcome.Parent = gui
corner(welcome, 10); stroke(welcome, CFG.accent, 1.2, 0.2)
local wTitle = Instance.new("TextLabel"); wTitle.Size = UDim2.new(1, -24, 0, 34); wTitle.Position = UDim2.fromOffset(12, 18); wTitle.BackgroundTransparency = 1; wTitle.Font = Enum.Font.GothamBold; wTitle.TextSize = 18; wTitle.TextColor3 = Color3.new(1, 1, 1); wTitle.Text = "EGO // V2"; wTitle.Parent = welcome
local wSub = Instance.new("TextLabel"); wSub.Size = UDim2.new(1, -24, 0, 40); wSub.Position = UDim2.fromOffset(12, 54); wSub.BackgroundTransparency = 1; wSub.Font = Enum.Font.Gotham; wSub.TextSize = 12; wSub.TextColor3 = THEMES.Void.Sub; wSub.Text = "Split-deck universal hub · Zero blur"; wSub.Parent = welcome
local enterBtn = Instance.new("TextButton"); enterBtn.Size = UDim2.fromOffset(160, 36); enterBtn.Position = UDim2.new(0.5, -80, 1, -56); enterBtn.BackgroundColor3 = CFG.accent; enterBtn.BorderSizePixel = 0; enterBtn.Font = Enum.Font.GothamBold; enterBtn.TextSize = 12; enterBtn.TextColor3 = Color3.new(0, 0, 0); enterBtn.Text = "LAUNCH"; enterBtn.Parent = welcome
corner(enterBtn, 8); addRipple(enterBtn, Color3.new(1, 1, 1))

local function setHubOpen(v: boolean)
	openBtn.Visible = not v
	if v then
		win.Visible = true; winScale.Scale = CFG.uiScale * 0.94
		tween(winScale, { Scale = CFG.uiScale }, 0.2)
	else
		local tw = tween(winScale, { Scale = CFG.uiScale * 0.94 }, 0.14)
		tw.Completed:Connect(function() if openBtn.Visible then win.Visible = false end end)
	end
end
enterBtn.MouseButton1Click:Connect(function() welcome:Destroy(); setHubOpen(true); pushNotif("EgoHub v2", "Deck ready") end)
minBtn.MouseButton1Click:Connect(function() setHubOpen(false) end)
openBtn.MouseButton1Click:Connect(function() setHubOpen(true) end)
applyTheme()

-- Corner bracket helper for 2D overlay
local function ensureCornerBox(p: Player, col: Color3)
	if cornerBoxes[p] then
		for _, f in ipairs(cornerBoxes[p]) do f.BackgroundColor3 = col; f.Visible = true end
		return cornerBoxes[p]
	end
	local frames = {}
	for i = 1, 8 do
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = col; f.Parent = boxLayer
		table.insert(frames, f)
	end
	cornerBoxes[p] = frames
	return frames
end

local function hideCornerBox(p: Player)
	local frames = cornerBoxes[p]
	if frames then for _, f in ipairs(frames) do f.Visible = false end end
end

-- Inputs
UIS.InputBegan:Connect(function(inp, gp)
	if inp.KeyCode == CFG.uiKey then setHubOpen(not win.Visible); return end
	if gp then return end
	if inp.KeyCode == Enum.KeyCode.Space and CFG.infiniteJump then
		local h = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
	if inp.UserInputType == Enum.UserInputType.MouseButton1 and CFG.clickTP then
		local mp = UIS:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mp.X, mp.Y)
		local res = workspace:Raycast(ray.Origin, ray.Direction * 1000)
		if res then tpRoot(CFrame.new(res.Position)) end
	end
	if inp.UserInputType == Enum.UserInputType.MouseButton2 then
		rmbLook = true
		if fcActive then pcall(function() UIS.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition end) end
	end
end)
UIS.InputEnded:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton2 then
		rmbLook = false
		if savedMouse then pcall(function() UIS.MouseBehavior = savedMouse end) end
	end
end)
UIS.InputChanged:Connect(function(inp)
	if fcActive and rmbLook and inp.UserInputType == Enum.UserInputType.MouseMovement then
		fcYaw -= inp.Delta.X * CFG.freecamSens
		fcPitch = math.clamp(fcPitch - inp.Delta.Y * CFG.freecamSens, -math.rad(85), math.rad(85))
	end
end)

LocalPlayer.Idled:Connect(function()
	if CFG.antiAFK then
		local vu = game:GetService("VirtualUser")
		pcall(function() vu:CaptureController(); vu:ClickButton2(Vector2.zero) end)
	end
end)

local function getBestTarget(): BasePart?
	local mp = UIS:GetMouseLocation()
	local best, bestDist = nil, CFG.fovRadius
	for _, p in ipairs(Players:GetPlayers()) do
		if not shouldSkipPlayer(p) and p.Character then
			local part = p.Character:FindFirstChild(CFG.targetPart) or p.Character:FindFirstChild("Head")
			if part and part:IsA("BasePart") then
				local sp, on = camera:WorldToViewportPoint(part.Position + part.AssemblyLinearVelocity * CFG.prediction)
				if on then
					local d = (Vector2.new(sp.X, sp.Y) - mp).Magnitude
					if d < bestDist then bestDist, best = d, part end
				end
			end
		end
	end
	return best
end

-- Frame Loop
local fpsAccum, fpsFrames, lastFps = 0, 0, 60
RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera or camera
	fpsAccum += dt; fpsFrames += 1
	if fpsAccum >= 0.5 then lastFps = math.floor(fpsFrames / fpsAccum + 0.5); fpsAccum, fpsFrames = 0, 0 end

	local pingMs = math.floor((LocalPlayer:GetNetworkPing() or 0) * 1000)
	local hudParts = {}
	if CFG.showFPS then table.insert(hudParts, "FPS " .. lastFps) end
	if CFG.showPing then table.insert(hudParts, "PING " .. pingMs .. "ms") end
	hudStrip.Visible = (#hudParts > 0)
	hudLbl.Text = table.concat(hudParts, " | ")

	local espCol = CFG.espRainbow and Color3.fromHSV((os.clock() * 0.25) % 1, 0.85, 1) or CFG.espColor
	local vp = camera.ViewportSize

	for _, p in ipairs(Players:GetPlayers()) do
		updatePlayerESP(p, espCol)
		local tr = getTracer(p)
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if CFG.espCornerStyle and CFG.espPlayers and not shouldSkipPlayer(p) and root then
			local top, onTop = camera:WorldToViewportPoint((root.CFrame * CFrame.new(0, 2.8, 0)).Position)
			local bot, onBot = camera:WorldToViewportPoint((root.CFrame * CFrame.new(0, -3.2, 0)).Position)
			if onTop or onBot then
				local h = math.max(24, math.abs(bot.Y - top.Y))
				local w = h * 0.56
				local cx = (top.X + bot.X) * 0.5
				local topY = math.min(top.Y, bot.Y)
				local len = math.clamp(w * 0.28, 7, 18)
				local f = ensureCornerBox(p, espCol)
				-- TL
				f[1].Position, f[1].Size = UDim2.fromOffset(cx - w/2, topY), UDim2.fromOffset(len, 2)
				f[2].Position, f[2].Size = UDim2.fromOffset(cx - w/2, topY), UDim2.fromOffset(2, len)
				-- TR
				f[3].Position, f[3].Size = UDim2.fromOffset(cx + w/2 - len, topY), UDim2.fromOffset(len, 2)
				f[4].Position, f[4].Size = UDim2.fromOffset(cx + w/2 - 2, topY), UDim2.fromOffset(2, len)
				-- BL
				f[5].Position, f[5].Size = UDim2.fromOffset(cx - w/2, topY + h - 2), UDim2.fromOffset(len, 2)
				f[6].Position, f[6].Size = UDim2.fromOffset(cx - w/2, topY + h - len), UDim2.fromOffset(2, len)
				-- BR
				f[7].Position, f[7].Size = UDim2.fromOffset(cx + w/2 - len, topY + h - 2), UDim2.fromOffset(len, 2)
				f[8].Position, f[8].Size = UDim2.fromOffset(cx + w/2 - 2, topY + h - len), UDim2.fromOffset(2, len)
			else
				hideCornerBox(p)
			end
		else
			hideCornerBox(p)
		end

		if tr then
			if CFG.espTracers and not shouldSkipPlayer(p) and root then
				local sp, on = camera:WorldToViewportPoint(root.Position)
				tr.Visible = on; tr.From = Vector2.new(vp.X * 0.5, vp.Y); tr.To = Vector2.new(sp.X, sp.Y); tr.Color = espCol
			else
				tr.Visible = false
			end
		end
	end
	updateNPCESP(espCol)
	updateItemESP(espCol)

	-- Self Look Arrow (camera.CFrame.LookVector from head)
	local head = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Head") :: BasePart?
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if CFG.selfArrow and head and hum and hum.Health > 0 and not (CFG.selfArrowHideFP and isFirstPerson()) then
		ensureSelfArrow()
		local dir = camera.CFrame.LookVector.Unit
		local orig = head.Position + dir * 0.45
		arrowPart.CFrame = CFrame.lookAt(orig, orig + dir)
		arrowAtt1.Position = Vector3.new(0, 0, -LOOK_ARROW_LENGTH)
		arrowBeam.Width0, arrowBeam.Width1, arrowBeam.Color = CFG.selfArrowWidth, CFG.selfArrowWidth, ColorSequence.new(CFG.selfArrowColor)
		arrowTip.Color3 = CFG.selfArrowColor; arrowTip.CFrame = CFrame.new(0, 0, -(LOOK_ARROW_LENGTH + 0.24))
	else
		clearSelfArrow()
	end

	if fovCircleDraw then
		local mp = UIS:GetMouseLocation()
		fovCircleDraw.Visible = CFG.fovCircle; fovCircleDraw.Radius = CFG.fovRadius; fovCircleDraw.Position = mp; fovCircleDraw.Color = CFG.accent
	end

	if (CFG.aimbot and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)) or CFG.aimAssist then
		local tgt = (CFG.targetLock and lockedTarget and lockedTarget.Character and lockedTarget.Character:FindFirstChild(CFG.targetPart)) or getBestTarget()
		if tgt and tgt:IsA("BasePart") then
			lockedTarget = Players:GetPlayerFromCharacter(tgt.Parent)
			local goal = CFrame.lookAt(camera.CFrame.Position, tgt.Position + tgt.AssemblyLinearVelocity * CFG.prediction)
			camera.CFrame = camera.CFrame:Lerp(goal, math.clamp(CFG.smoothness, 0.02, 1))
		end
	else
		lockedTarget = nil
	end

	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum then
		if CFG.walkSpeedEnabled then hum.WalkSpeed = CFG.walkSpeed end
		if CFG.jumpPowerEnabled then hum.UseJumpPower = true; hum.JumpPower = CFG.jumpPower end
		if CFG.antiRagdoll and hum:GetState() == Enum.HumanoidStateType.Ragdoll then hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
	end
	if root then
		if CFG.antiVoid and root.Position.Y < CFG.voidY and not CFG.freecam then
			root.CFrame = savedCFrame or CFrame.new(0, 30, 0)
		end
		if CFG.noclip then
			for _, d in ipairs(LocalPlayer.Character:GetDescendants()) do if d:IsA("BasePart") then d.CanCollide = false end end
		end
		if CFG.fly and not CFG.freecam then
			local move = Vector3.zero
			if UIS:IsKeyDown(Enum.KeyCode.W) then move += camera.CFrame.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.S) then move -= camera.CFrame.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.A) then move -= camera.CFrame.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.D) then move += camera.CFrame.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
			if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.yAxis end
			root.AssemblyLinearVelocity = move.Magnitude > 0 and move.Unit * CFG.flySpeed or Vector3.zero
		end
	end

	if CFG.freecam then
		if CFG.freecamSkyHide then enterSkyHide() end
		camera.CameraType = Enum.CameraType.Scriptable
		local move = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then move += Vector3.new(0, 0, -1) end
		if UIS:IsKeyDown(Enum.KeyCode.S) then move += Vector3.new(0, 0, 1) end
		if UIS:IsKeyDown(Enum.KeyCode.A) then move += Vector3.new(-1, 0, 0) end
		if UIS:IsKeyDown(Enum.KeyCode.D) then move += Vector3.new(1, 0, 0) end
		if UIS:IsKeyDown(Enum.KeyCode.E) or UIS:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
		if UIS:IsKeyDown(Enum.KeyCode.Q) or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then move += Vector3.new(0, -1, 0) end
		local rot = CFrame.fromEulerAnglesYXZ(fcPitch, fcYaw, 0)
		if move.Magnitude > 0 then fcPos += rot:VectorToWorldSpace(move.Unit) * CFG.freecamSpeed * dt end
		camera.CFrame = rot + fcPos
	end

	if CFG.fullbright then Lighting.Brightness = 3; Lighting.ClockTime = 14 end
	if CFG.noFog then Lighting.FogEnd = 1e6; Lighting.FogStart = 1e5 end
	if CFG.noShadows then Lighting.GlobalShadows = false end
	if not CFG.fullbright and not CFG.noFog and not CFG.noShadows then
		Lighting.Brightness, Lighting.ClockTime, Lighting.GlobalShadows, Lighting.FogEnd, Lighting.FogStart =
			origLighting.Brightness, origLighting.ClockTime, origLighting.GlobalShadows, origLighting.FogEnd, origLighting.FogStart
	end
	if CFG.fovEnabled then camera.FieldOfView = CFG.fov end
	if CFG.thirdPerson and not CFG.freecam then
		LocalPlayer.CameraMode = Enum.CameraMode.Classic
		LocalPlayer.CameraMaxZoomDistance = CFG.thirdPersonDist
		LocalPlayer.CameraMinZoomDistance = CFG.thirdPersonDist
	end
	if CFG.removeEffects then
		for _, fx in ipairs(Lighting:GetChildren()) do
			if fx:IsA("PostEffect") then fx:Destroy() end
		end
	end
end)

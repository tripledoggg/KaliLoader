local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local mouse = player:GetMouse()

local locked = false
local target = nil

local LOCK_KEY = Enum.KeyCode.C
local TARGET_PART = "Head"
local MAX_DISTANCE = 500

local THEME = {
	CardBg = Color3.fromRGB(22, 24, 30),
	Border = Color3.fromRGB(255, 110, 60),
	Accent = Color3.fromRGB(255, 110, 60),
	Text = Color3.fromRGB(240, 242, 248),
	Muted = Color3.fromRGB(195, 200, 214),
	Success = Color3.fromRGB(67, 181, 129),
}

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

local function createStatusUi()
	local parent = getGuiParent()
	if not parent then
		warn("[aimlock] No valid GUI parent found.")
		return nil, function() end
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
		return nil, function() end
	end

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(190, 78)
	card.Position = UDim2.new(1, -204, 0.5, -39)
	card.BackgroundColor3 = THEME.CardBg
	card.BorderColor3 = THEME.Border
	card.BorderSizePixel = 1
	card.Parent = gui

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 16)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Code
	title.TextSize = 12
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = THEME.Accent
	title.Text = "AIMLOCK"
	title.Parent = card

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.Position = UDim2.fromOffset(0, 20)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Code
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextColor3 = THEME.Muted
	statusLabel.Text = "Status: OFF"
	statusLabel.Parent = card

	local bindLabel = Instance.new("TextLabel")
	bindLabel.Size = UDim2.new(1, 0, 0, 16)
	bindLabel.Position = UDim2.fromOffset(0, 42)
	bindLabel.BackgroundTransparency = 1
	bindLabel.Font = Enum.Font.Code
	bindLabel.TextSize = 11
	bindLabel.TextXAlignment = Enum.TextXAlignment.Left
	bindLabel.TextColor3 = THEME.Text
	bindLabel.Text = string.format("[%s] Toggle lock", LOCK_KEY.Name)
	bindLabel.Parent = card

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

	return gui, setStatus
end

local statusGui, setStatus = createStatusUi()

local function clearLock(state: string?)
	locked = false
	target = nil
	setStatus(state or "OFF", nil)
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

UIS.InputBegan:Connect(function(input, gpe)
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

RunService.RenderStepped:Connect(function()
	if locked and target and target.Parent then
		local humanoid = target.Parent:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			camera.CFrame = CFrame.new(camera.CFrame.Position, target.Position)
		else
			clearLock("OFF")
		end
	elseif locked then
		clearLock("OFF")
	end
end)

if statusGui then
	statusGui.Destroying:Connect(function()
		locked = false
		target = nil
	end)
end

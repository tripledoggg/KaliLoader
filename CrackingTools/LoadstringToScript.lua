-- Loadstring Inspector (Fetches & displays source without executing)

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local GUI_NAME = "LoadstringInspectorGui"
local HEADER_COMMENT = "-- extracted by discord.gg/3rxn8MKdHw"

local function getParentGui()
	local ok, result = pcall(function()
		return gethui and gethui() or CoreGui
	end)
	if ok and result then
		return result
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local parentGui = getParentGui()

-- Prevent duplicate GUIs on re-execute
local existing = parentGui:FindFirstChild(GUI_NAME)
if existing then
	existing:Destroy()
end

-- Extracts the first http/https URL from a loadstring(...) snippet or raw URL string
local function extractUrl(input: string): string?
	if not input or input == "" then
		return nil
	end

	local trimmed = input:match("^%s*(.-)%s*$")
	local url = trimmed:match("https?://[%w%-._~:/?#%[%]@!$&'%(%)%*%+,;=%|]+")
	if url then
		url = url:gsub("[\"')]+$", "")
		return url
	end

	return nil
end

local function fetchSource(url: string): (boolean, string)
	if type(game.HttpGet) ~= "function" then
		return false, "HttpGet is not available in this environment."
	end

	local ok, response = pcall(function()
		return game:HttpGet(url)
	end)

	if not ok then
		return false, "Request failed: " .. tostring(response)
	end

	if type(response) ~= "string" then
		return false, "Unexpected response type: " .. type(response)
	end

	return true, response
end

-- Build UI
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = parentGui

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(600, 410)
Main.Position = UDim2.fromScale(0.5, 0.5)
Main.AnchorPoint = Vector2.new(0.5, 0.5)
Main.BackgroundColor3 = Color3.fromRGB(24, 26, 31)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 8)
MainCorner.Parent = Main

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -110, 0, 34)
Title.Position = UDim2.fromOffset(12, 8)
Title.BackgroundTransparency = 1
Title.Text = "Loadstring Inspector (No Execution)"
Title.TextColor3 = Color3.fromRGB(235, 240, 248)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Font = Enum.Font.GothamBold
Title.TextSize = 16
Title.Parent = Main

local UnloadButton = Instance.new("TextButton")
UnloadButton.Size = UDim2.fromOffset(84, 28)
UnloadButton.Position = UDim2.new(1, -96, 0, 11)
UnloadButton.BackgroundColor3 = Color3.fromRGB(185, 28, 28)
UnloadButton.TextColor3 = Color3.fromRGB(255, 255, 255)
UnloadButton.Text = "Unload"
UnloadButton.Font = Enum.Font.GothamBold
UnloadButton.TextSize = 12
UnloadButton.Parent = Main

local UnloadCorner = Instance.new("UICorner")
UnloadCorner.CornerRadius = UDim.new(0, 6)
UnloadCorner.Parent = UnloadButton

local InputBox = Instance.new("TextBox")
InputBox.Size = UDim2.new(1, -214, 0, 36)
InputBox.Position = UDim2.fromOffset(12, 50)
InputBox.BackgroundColor3 = Color3.fromRGB(36, 39, 46)
InputBox.Text = ""
InputBox.TextColor3 = Color3.fromRGB(240, 240, 240)
InputBox.PlaceholderText = 'Paste loadstring(game:HttpGet("https://..."))() or URL'
InputBox.PlaceholderColor3 = Color3.fromRGB(145, 152, 165)
InputBox.ClearTextOnFocus = false
InputBox.TextWrapped = false
InputBox.TextXAlignment = Enum.TextXAlignment.Left
InputBox.Font = Enum.Font.Code
InputBox.TextSize = 13
InputBox.Parent = Main

local InputCorner = Instance.new("UICorner")
InputCorner.CornerRadius = UDim.new(0, 6)
InputCorner.Parent = InputBox

local PasteButton = Instance.new("TextButton")
PasteButton.Size = UDim2.fromOffset(84, 36)
PasteButton.Position = UDim2.new(1, -194, 0, 50)
PasteButton.BackgroundColor3 = Color3.fromRGB(52, 58, 70)
PasteButton.TextColor3 = Color3.fromRGB(235, 240, 248)
PasteButton.Text = "Paste"
PasteButton.Font = Enum.Font.GothamBold
PasteButton.TextSize = 12
PasteButton.Parent = Main

local PasteCorner = Instance.new("UICorner")
PasteCorner.CornerRadius = UDim.new(0, 6)
PasteCorner.Parent = PasteButton

local GetButton = Instance.new("TextButton")
GetButton.Size = UDim2.fromOffset(92, 36)
GetButton.Position = UDim2.new(1, -104, 0, 50)
GetButton.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
GetButton.TextColor3 = Color3.fromRGB(255, 255, 255)
GetButton.Text = "Get Script"
GetButton.Font = Enum.Font.GothamBold
GetButton.TextSize = 13
GetButton.Parent = Main

local GetCorner = Instance.new("UICorner")
GetCorner.CornerRadius = UDim.new(0, 6)
GetCorner.Parent = GetButton

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -214, 0, 24)
StatusLabel.Position = UDim2.fromOffset(12, 92)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Paste a loadstring and click Get Script."
StatusLabel.TextColor3 = Color3.fromRGB(165, 175, 190)
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 12
StatusLabel.Parent = Main

local CopyButton = Instance.new("TextButton")
CopyButton.Size = UDim2.fromOffset(84, 24)
CopyButton.Position = UDim2.new(1, -194, 0, 92)
CopyButton.BackgroundColor3 = Color3.fromRGB(52, 58, 70)
CopyButton.TextColor3 = Color3.fromRGB(235, 240, 248)
CopyButton.Text = "Copy"
CopyButton.Font = Enum.Font.GothamMedium
CopyButton.TextSize = 12
CopyButton.Parent = Main

local CopyCorner = Instance.new("UICorner")
CopyCorner.CornerRadius = UDim.new(0, 6)
CopyCorner.Parent = CopyButton

local ClearButton = Instance.new("TextButton")
ClearButton.Size = UDim2.fromOffset(92, 24)
ClearButton.Position = UDim2.new(1, -104, 0, 92)
ClearButton.BackgroundColor3 = Color3.fromRGB(52, 58, 70)
ClearButton.TextColor3 = Color3.fromRGB(235, 240, 248)
ClearButton.Text = "Clear"
ClearButton.Font = Enum.Font.GothamMedium
ClearButton.TextSize = 12
ClearButton.Parent = Main

local ClearCorner = Instance.new("UICorner")
ClearCorner.CornerRadius = UDim.new(0, 6)
ClearCorner.Parent = ClearButton

local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -24, 1, -136)
Scroll.Position = UDim2.fromOffset(12, 124)
Scroll.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 6
Scroll.CanvasSize = UDim2.fromOffset(0, 0)
Scroll.Parent = Main

local ScrollCorner = Instance.new("UICorner")
ScrollCorner.CornerRadius = UDim.new(0, 6)
ScrollCorner.Parent = Scroll

local OutputBox = Instance.new("TextBox")
OutputBox.Size = UDim2.new(1, -16, 1, -16)
OutputBox.Position = UDim2.fromOffset(8, 8)
OutputBox.BackgroundTransparency = 1
OutputBox.TextColor3 = Color3.fromRGB(215, 225, 238)
OutputBox.Text = ""
OutputBox.PlaceholderText = "-- Fetched script will appear here"
OutputBox.PlaceholderColor3 = Color3.fromRGB(110, 120, 138)
OutputBox.ClearTextOnFocus = false
OutputBox.MultiLine = true
OutputBox.TextEditable = false
OutputBox.TextXAlignment = Enum.TextXAlignment.Left
OutputBox.TextYAlignment = Enum.TextYAlignment.Top
OutputBox.TextWrapped = false
OutputBox.Font = Enum.Font.Code
OutputBox.TextSize = 13
OutputBox.Parent = Scroll

local function resizeCanvas()
	local bounds = OutputBox.TextBounds
	local width = math.max(Scroll.AbsoluteSize.X, bounds.X + 24)
	local height = math.max(Scroll.AbsoluteSize.Y, bounds.Y + 24)
	OutputBox.Size = UDim2.fromOffset(width - 16, height - 16)
	Scroll.CanvasSize = UDim2.fromOffset(width, height)
end

OutputBox:GetPropertyChangedSignal("TextBounds"):Connect(resizeCanvas)
Scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeCanvas)

local isFetching = false

local function runFetch()
	if isFetching then
		return
	end

	local url = extractUrl(InputBox.Text)
	if not url then
		StatusLabel.Text = "No valid http/https URL found."
		StatusLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
		return
	end

	isFetching = true
	GetButton.Text = "Loading..."
	StatusLabel.Text = "Fetching: " .. url
	StatusLabel.TextColor3 = Color3.fromRGB(250, 204, 21)

	task.spawn(function()
		local ok, content = fetchSource(url)
		if not ScreenGui.Parent then
			return
		end

		if ok then
			local formatted = HEADER_COMMENT .. "\n" .. content
			OutputBox.Text = formatted
			resizeCanvas()
			StatusLabel.Text = string.format("Loaded %d chars (not executed).", #formatted)
			StatusLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
		else
			OutputBox.Text = HEADER_COMMENT .. "\n-- " .. content
			resizeCanvas()
			StatusLabel.Text = content
			StatusLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
		end

		GetButton.Text = "Get Script"
		isFetching = false
	end)
end

GetButton.MouseButton1Click:Connect(runFetch)
InputBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		runFetch()
	end
end)

PasteButton.MouseButton1Click:Connect(function()
	if type(getclipboard) == "function" then
		local ok, clip = pcall(getclipboard)
		if ok and type(clip) == "string" then
			InputBox.Text = clip
			StatusLabel.Text = "Pasted from clipboard."
			StatusLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
			return
		end
	end
	InputBox:CaptureFocus()
	StatusLabel.Text = "Clipboard read unavailable — press Ctrl+V / Cmd+V."
	StatusLabel.TextColor3 = Color3.fromRGB(250, 204, 21)
end)

CopyButton.MouseButton1Click:Connect(function()
	if type(setclipboard) == "function" then
		pcall(setclipboard, OutputBox.Text)
		StatusLabel.Text = "Copied output to clipboard."
		StatusLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
	else
		OutputBox.TextEditable = true
		OutputBox:CaptureFocus()
		StatusLabel.Text = "setclipboard unavailable — select and copy manually."
		StatusLabel.TextColor3 = Color3.fromRGB(250, 204, 21)
	end
end)

ClearButton.MouseButton1Click:Connect(function()
	InputBox.Text = ""
	OutputBox.Text = ""
	resizeCanvas()
	StatusLabel.Text = "Cleared."
	StatusLabel.TextColor3 = Color3.fromRGB(165, 175, 190)
end)

UnloadButton.MouseButton1Click:Connect(function()
	ScreenGui:Destroy()
end)

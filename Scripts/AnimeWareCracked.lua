print("Cracked by @ego")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")

local localPlayer = Players.LocalPlayer
local INVITE_CODE = "DmrXTtw9UK"
local DISCORD_URL = "https://discord.gg/" .. INVITE_CODE

local function getThreatColor(player: Player): Color3
	local hasKnife = false
	local hasGun = false

	local function scanContainer(container: Instance?)
		if not container then
			return
		end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") then
				if item.Name == "Knife" then
					hasKnife = true
				elseif item.Name == "Gun" then
					hasGun = true
				end
			end
		end
	end

	scanContainer(player.Backpack)
	scanContainer(player.Character)

	if hasKnife then
		return Color3.new(1, 0, 0)
	elseif hasGun then
		return Color3.new(0, 0, 1)
	else
		return Color3.new(1, 1, 1)
	end
end
local function updateEsp(player: Player)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not rootPart then
		return
	end

	local color = getThreatColor(player)

	local highlight = character:FindFirstChild("TeamHighlight") :: Highlight?
	if not highlight then
		highlight = Instance.new("Highlight")
		highlight.Name = "TeamHighlight"
		highlight.Adornee = character
		highlight.FillTransparency = 1
		highlight.OutlineTransparency = 0
		highlight.Parent = character
	end
	highlight.FillColor = color
	highlight.OutlineColor = color

	local billboard = rootPart:FindFirstChild("DistanceBillboard") :: BillboardGui?
	local label = billboard and billboard:FindFirstChild("DistanceLabel") :: TextLabel?
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "DistanceBillboard"
		billboard.Adornee = rootPart
		billboard.Size = UDim2.new(0, 130, 0, 20)
		billboard.StudsOffset = Vector3.new(0, -3, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = rootPart

		label = Instance.new("TextLabel")
		label.Name = "DistanceLabel"
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.SourceSansBold
		label.TextStrokeTransparency = 0.5
		label.Parent = billboard
	end

	local localRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if label and localRoot then
		local distance = (localRoot.Position - rootPart.Position).Magnitude
		billboard.Enabled = distance <= 140
		label.TextColor3 = color
		label.Text = string.format("%.1f studs", distance)
	end
end

RunService.RenderStepped:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= localPlayer then
			updateEsp(player)
		end
	end
end)

local requestFunc = (syn and syn.request) or (http and http.request) or request
if requestFunc then
	requestFunc({
		Url = "http://127.0.0.1:6463/?v=1",
		Method = "POST",
		Headers = {
			["Content-Type"] = "application/json",
			["Origin"] = "https://discord.com",
		},
		Body = HttpService:JSONEncode({
			cmd = "INVITE_BROWSER",
			args = { code = INVITE_CODE },
			nonce = HttpService:GenerateGUID(false),
		}),
	})
else
	StarterGui:SetCore("SendNotification", {
		Title = "Executed",
		Text = "Joined Manual: " .. DISCORD_URL,
		Duration = 5,
	})
end
StarterGui:SetCore("SendNotification", {
	Title = "cracked by ego",
	Text = "thanks for using it",
	Duration = 5,
})
return {
	WZ = 0x19,
}

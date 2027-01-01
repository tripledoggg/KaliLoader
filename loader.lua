--// i dont care if you use the source code / launcher but at least credit me
print("i dont care if you use the source code / launcher but at least credit me")

local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DISCORD_INVITE = "https://discord.gg/DmrXTtw9UK"
local DONATE_URL = "https://www.roblox.com/gift-robux?user=8062555324"
local GAMES_JSON_URL = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/games.json"
local BLACKLIST_URL = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Extra/blacklist.txt"
local usernamecode = "maternal"

local PROFILE_URL = "https://guns.lol/" .. usernamecode

local function copyClipboard(text: string): boolean
	local fn = setclipboard or toclipboard or set_clipboard
	if type(fn) ~= "function" then
		return false
	end
	local ok, res = pcall(fn, text)
	return ok and (res ~= false)
end

local function tryOpenExternalUrl(url: string): (boolean, string?)
	local candidates = {
		{ name = "openurl", fn = rawget(_G, "openurl") or openurl },
		{ name = "open_url", fn = rawget(_G, "open_url") or open_url },
		{ name = "OpenBrowser", fn = rawget(_G, "OpenBrowser") or OpenBrowser },
	}

	for _, entry in ipairs(candidates) do
		if type(entry.fn) == "function" then
			local ok = pcall(entry.fn, url)
			if ok then
				return true, "Attempted external open via " .. entry.name
			end
		end
	end

	return false, "External browser launch is not supported in this client"
end

local function openWebsite(url: string)
	local copied = copyClipboard(url)

	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = copied and "Link Copied" or "Open Manually",
			Text = copied and ("visit the site we copied to your clipboard") or ("Visit the site we copied to your clipboard"),
			Duration = 6,
		})
	end)
end

openWebsite(PROFILE_URL)

local LocalPlayer = Players.LocalPlayer

local function httpGet(url: string): string
	local ok, result = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(result) == "string" then
		return result
	end

	local alt = http_get or (syn and syn.request) or request
	if type(alt) == "function" then
		local res = alt({ Url = url, Method = "GET" })
		if type(res) == "string" then
			return res
		end
		if type(res) == "table" and type(res.Body) == "string" then
			return res.Body
		end
	end

	error(tostring(result))
end

local function trim(s: string): string
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function checkBlacklist(targetUsername: string): (boolean, string?)
	if type(BLACKLIST_URL) ~= "string" or BLACKLIST_URL == "" or BLACKLIST_URL:find("YOUR_USER", 1, true) then
		return false, nil
	end

	local ok, body = pcall(function()
		return httpGet(BLACKLIST_URL)
	end)
	if not ok or type(body) ~= "string" or body == "" then
		warn("[ego's launcher] Failed to fetch blacklist.txt; skipping blacklist check.")
		return false, nil
	end

	local normalizedTarget = string.lower(trim(targetUsername))
	body = body:gsub("\r\n", "\n"):gsub("\r", "\n")

	for line in body:gmatch("[^\n]+") do
		local cleanLine = trim(line)
		if cleanLine ~= "" and not cleanLine:match("^#") then
			local colonPos = cleanLine:find(":", 1, true)
			local entryUser, entryReason

			if colonPos then
				entryUser = trim(cleanLine:sub(1, colonPos - 1))
				entryReason = trim(cleanLine:sub(colonPos + 1))
			else
				entryUser = cleanLine
				entryReason = "No reason provided"
			end

			if string.lower(entryUser) == normalizedTarget then
				return true, (entryReason ~= "" and entryReason or "No reason provided")
			end
		end
	end

	return false, nil
end

local function fromUrl(url: string)
	return function()
		local source = httpGet(url)
		local fn = loadstring(source)
		if type(fn) ~= "function" then
			error("Failed to compile script from URL: " .. url)
		end
		fn()
	end
end

type GameEntry = {
	name: string,
	placeIds: { number }?,
	universeIds: { number }?,
	scriptUrl: string?,
	run: (() -> ())?,
}

local FALLBACK_GAMES: { GameEntry } = {}

local function normalizeGames(rawList: any): { GameEntry }
	if type(rawList) ~= "table" then
		return {}
	end

	local source = if type(rawList.games) == "table" then rawList.games else rawList
	local normalized: { GameEntry } = {}

	for _, item in ipairs(source) do
		if type(item) == "table" and type(item.scriptUrl) == "string" and item.scriptUrl ~= "" then
			table.insert(normalized, {
				name = if type(item.name) == "string" and item.name ~= "" then item.name else "Unknown Game",
				placeIds = if type(item.placeIds) == "table" then item.placeIds else {},
				universeIds = if type(item.universeIds) == "table" then item.universeIds else {},
				scriptUrl = item.scriptUrl,
				run = fromUrl(item.scriptUrl),
			})
		end
	end

	return normalized
end

local function loadGames(): { GameEntry }
	local ok, body = pcall(function()
		return httpGet(GAMES_JSON_URL)
	end)
	if not ok or type(body) ~= "string" or body == "" then
		warn("[ego's launcher] Failed to fetch games.json; using fallback list.")
		return normalizeGames(FALLBACK_GAMES)
	end

	local decodedOk, decoded = pcall(function()
		return HttpService:JSONDecode(body)
	end)
	if not decodedOk then
		warn("[ego's launcher] Failed to decode games.json:", decoded)
		return normalizeGames(FALLBACK_GAMES)
	end

	local parsed = normalizeGames(decoded)
	if #parsed == 0 then
		warn("[ego's launcher] games.json had no valid entries; using fallback list.")
		return normalizeGames(FALLBACK_GAMES)
	end

	return parsed
end

local GAMES = loadGames()

local function getRunner(entry: GameEntry): (() -> ())?
	if type(entry.run) == "function" then
		return entry.run
	end
	if type(entry.scriptUrl) == "string" and entry.scriptUrl ~= "" then
		return fromUrl(entry.scriptUrl)
	end
	return nil
end

local function findGameEntry(placeId: number, universeId: number): (GameEntry?, string?)
	for _, entry in ipairs(GAMES) do
		if getRunner(entry) and type(entry.placeIds) == "table" then
			for _, id in ipairs(entry.placeIds) do
				if tonumber(id) == placeId then
					return entry, "place"
				end
			end
		end
	end

	if universeId > 0 then
		for _, entry in ipairs(GAMES) do
			if getRunner(entry) and type(entry.universeIds) == "table" then
				for _, id in ipairs(entry.universeIds) do
					if tonumber(id) == universeId then
						return entry, "universe"
					end
				end
			end
		end
	end

	return nil, nil
end

local UNIVERSAL_SCRIPTS = {
	{ name = "Infinite Yield", desc = "Command admin hub",           run = fromUrl("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source") },
	{ name = "Hydroxide",      desc = "Upvalue & closure scanner",   run = fromUrl("https://raw.githubusercontent.com/Upbolt/Hydroxide/revision/init.lua") },
	{ name = "Custom Emotes",  desc = "Custom emote wheel & emotes", run = fromUrl("https://raw.githubusercontent.com/7yd7/Hub/refs/heads/Branch/GUIS/Emotes.lua") },
	{ name = "Homo Hub",       desc = "Universal Hub",               run = fromUrl("https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/HomoHub.lua") },
}

local THEME = {
	CardBg = Color3.fromRGB(22, 24, 30),
	RowBg = Color3.fromRGB(30, 33, 41),
	Border = Color3.fromRGB(255, 110, 60),
	Accent = Color3.fromRGB(255, 110, 60),
	AccentText = Color3.fromRGB(20, 21, 25),
	SecondaryBg = Color3.fromRGB(42, 46, 56),
	Text = Color3.fromRGB(240, 242, 248),
	Muted = Color3.fromRGB(195, 200, 214),
	Success = Color3.fromRGB(67, 181, 129),
	DiscordBg = Color3.fromRGB(88, 101, 242),
	DiscordText = Color3.fromRGB(255, 255, 255),
}

local function getGuiParent()
	local ok, parent = pcall(function()
		return gethui and gethui() or CoreGui
	end)
	return (ok and parent) or LocalPlayer:WaitForChild("PlayerGui")
end

local function runSafe(fn: () -> (), onDone: ((boolean) -> ())?)
	task.defer(function()
		local ok, err = pcall(fn)
		if not ok then
			warn("[ego's launcher] Execution error:", err)
		end
		if onDone then
			onDone(ok)
		end
	end)
end

local function attachDrag(gui: ScreenGui, handle: GuiObject, frame: GuiObject)
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = frame.Position

	local c1 = handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
		end
	end)
	local c2 = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	local c3 = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)

	gui.Destroying:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		c3:Disconnect()
	end)
end

local function makeLabel(parent: Instance, props: { [string]: any })
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.Code
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	for k, v in pairs(props) do
		lbl[k] = v
	end
	lbl.Parent = parent
	return lbl
end

local function makeButton(parent: Instance, text: string, bg: Color3, fg: Color3, size: UDim2, pos: UDim2, border: boolean?, textSize: number?)
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = bg
	btn.BorderSizePixel = border and 1 or 0
	btn.BorderColor3 = THEME.Border
	btn.Text = text
	btn.TextColor3 = fg
	btn.Font = Enum.Font.Code
	btn.TextSize = textSize or 13
	btn.AutoButtonColor = false
	btn.Parent = parent
	return btn
end

local function showCloseConfirm(gui: ScreenGui, frame: Frame)
	if frame:FindFirstChild("CloseOverlay") then
		return
	end

	local overlay = Instance.new("Frame")
	overlay.Name = "CloseOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = THEME.CardBg
	overlay.BorderColor3 = THEME.Border
	overlay.BorderSizePixel = 1
	overlay.ZIndex = 20
	overlay.Parent = frame

	makeLabel(overlay, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 12), Text = "ego's launcher // close", TextColor3 = THEME.Text, TextSize = 14, ZIndex = 21 })
	makeLabel(overlay, { Size = UDim2.new(1, -20, 0, 56), Position = UDim2.fromOffset(10, 46), Text = "Are you sure you want to close the loader?", TextColor3 = THEME.Muted, TextSize = 12, TextWrapped = true, ZIndex = 21 })

	local yesBtn, noBtn
	local function syncButtons()
		local y = frame.AbsoluteSize.Y - 46
		yesBtn.Position = UDim2.fromOffset(12, y)
		noBtn.Position = UDim2.new(0.5, 6, 0, y)
	end

	yesBtn = makeButton(overlay, "Yes", THEME.Accent, THEME.AccentText, UDim2.new(0.5, -18, 0, 32), UDim2.fromOffset(12, 0))
	noBtn = makeButton(overlay, "No", THEME.SecondaryBg, THEME.Text, UDim2.new(0.5, -18, 0, 32), UDim2.new(0.5, 6, 0, 0))
	yesBtn.ZIndex, noBtn.ZIndex = 21, 21
	syncButtons()

	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if overlay.Parent then
			syncButtons()
		end
	end)

	yesBtn.MouseButton1Click:Connect(function() gui:Destroy() end)
	noBtn.MouseButton1Click:Connect(function() overlay:Destroy() end)
end

local function createCard(gui: ScreenGui, tag: string, width: number, height: number)
	for _, child in ipairs(gui:GetChildren()) do
		child:Destroy()
	end

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(width, height)
	frame.Position = UDim2.new(0.5, -math.floor(width / 2), 0.5, -math.floor(height / 2))
	frame.BackgroundColor3 = THEME.CardBg
	frame.BorderColor3 = THEME.Border
	frame.BorderSizePixel = 1
	frame.Active = true
	frame.Parent = gui

	local dragBar = Instance.new("TextButton")
	dragBar.Size = UDim2.new(1, -124, 0, 34)
	dragBar.BackgroundTransparency = 1
	dragBar.Text = ""
	dragBar.AutoButtonColor = false
	dragBar.Parent = frame

	makeLabel(dragBar, { Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(10, 10), Text = "ego's launcher", TextColor3 = THEME.Text, TextSize = 14 })

	local badge = makeLabel(frame, {
		Size = UDim2.fromOffset(82, 20),
		Position = UDim2.new(1, -118, 0, 12),
		BackgroundTransparency = 0,
		BackgroundColor3 = THEME.SecondaryBg,
		BorderColor3 = THEME.Border,
		BorderSizePixel = 1,
		Text = tag,
		TextColor3 = THEME.Border,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	badge.Name = "Tag"

	local closeX = makeButton(frame, "X", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(22, 20), UDim2.new(1, -30, 0, 12), true)
	closeX.TextSize = 12
	closeX.MouseButton1Click:Connect(function()
		showCloseConfirm(gui, frame)
	end)

	attachDrag(gui, dragBar, frame)
	return frame
end

local function openBlacklisted(gui: ScreenGui, reason: string)
	local width, height = 356, 196
	local frame = createCard(gui, "blocked", width, height)

	makeLabel(frame, {
		Size = UDim2.new(1, -20, 0, 96),
		Position = UDim2.fromOffset(10, 42),
		Text = string.format("you cant use this script you are blacklisted\n\nReason: %s", reason),
		TextColor3 = THEME.Text,
		TextSize = 12,
		TextWrapped = true,
	})

	local closeBtn = makeButton(frame, "Close", THEME.SecondaryBg, THEME.Text, UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, height - 44), true)
	closeBtn.MouseButton1Click:Connect(function()
		gui:Destroy()
	end)
end

local openDonatePrompt, openDonateResult
local openConfirm, openUnsupported, openUniversalPrompt, openUniversalBrowser, openDiscordPrompt

openDonateResult = function(gui: ScreenGui, copied: boolean, opened: boolean, openNote: string?, continueFn: () -> ())
	local width, height = 364, 226
	local frame = createCard(gui, "donate", width, height)

	local lines = {}
	if copied then
		table.insert(lines, "Copied URL to clipboard:")
	else
		table.insert(lines, "Could not copy URL automatically:")
	end
	table.insert(lines, DONATE_URL)
	table.insert(lines, "")
	if opened then
		table.insert(lines, "Status: " .. (openNote or "Attempted to open in browser."))
	else
		table.insert(lines, "Status: " .. (openNote or "Could not open browser from Roblox.") .. " Paste the link in your browser.")
	end

	makeLabel(frame, {
		Size = UDim2.new(1, -20, 0, 128),
		Position = UDim2.fromOffset(10, 42),
		Text = table.concat(lines, "\n"),
		TextColor3 = THEME.Muted,
		TextSize = 11,
		TextWrapped = true,
	})

	local okBtn = makeButton(frame, "OK", THEME.Accent, THEME.AccentText, UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, height - 48), true, 14)
	okBtn.MouseButton1Click:Connect(continueFn)
end

openDonatePrompt = function(gui: ScreenGui, continueFn: () -> ())
	local width, height = 364, 172
	local frame = createCard(gui, "donate", width, height)

	makeLabel(frame, {
		Size = UDim2.new(1, -20, 0, 56),
		Position = UDim2.fromOffset(10, 48),
		Text = "Would you like to donate?",
		TextColor3 = THEME.Muted,
		TextSize = 13,
		TextWrapped = true,
	})

	local yesBtn = makeButton(frame, "Yes", THEME.Accent, THEME.AccentText, UDim2.new(0.5, -18, 0, 34), UDim2.fromOffset(12, height - 48), true, 14)
	local noBtn  = makeButton(frame, "No", THEME.SecondaryBg, THEME.Text, UDim2.new(0.5, -18, 0, 34), UDim2.new(0.5, 6, 0, height - 48), true, 14)

	yesBtn.MouseButton1Click:Connect(function()
		local copied = copyClipboard(DONATE_URL)
		local opened, openNote = tryOpenExternalUrl(DONATE_URL)
		openDonateResult(gui, copied, opened, openNote, continueFn)
	end)

	noBtn.MouseButton1Click:Connect(continueFn)
end

openDiscordPrompt = function(gui: ScreenGui, backFn: () -> ())
	local width, height = 340, 192
	local frame = createCard(gui, "discord", width, height)

	makeLabel(frame, {
		Size = UDim2.new(1, -20, 0, 80),
		Position = UDim2.fromOffset(10, 42),
		Text = "Would you like to join our Discord server?\n\n" .. DISCORD_INVITE,
		TextColor3 = THEME.Muted,
		TextSize = 12,
		TextWrapped = true,
	})

	local yesBtn = makeButton(frame, "Yes", THEME.DiscordBg, THEME.DiscordText, UDim2.fromOffset(118, 34), UDim2.fromOffset(12, height - 48), true, 14)
	local noBtn  = makeButton(frame, "No", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(92, 32), UDim2.fromOffset(136, height - 46))
	local backBtn = makeButton(frame, "Back", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(94, 32), UDim2.fromOffset(234, height - 46))

	yesBtn.MouseButton1Click:Connect(function()
		local copied = copyClipboard(DISCORD_INVITE)
		yesBtn.Text = copied and "Copied!" or DISCORD_INVITE
		yesBtn.TextColor3 = THEME.Text
		TweenService:Create(yesBtn, TweenInfo.new(0.15), { BackgroundColor3 = THEME.Success }):Play()
		task.delay(2, function()
			if yesBtn.Parent then
				yesBtn.Text = "Yes"
				yesBtn.TextColor3 = THEME.DiscordText
				TweenService:Create(yesBtn, TweenInfo.new(0.15), { BackgroundColor3 = THEME.DiscordBg }):Play()
			end
		end)
	end)

	noBtn.MouseButton1Click:Connect(backFn)
	backBtn.MouseButton1Click:Connect(backFn)
end

openUniversalBrowser = function(gui: ScreenGui, backFn: () -> ())
	local width, height = 360, 280
	local frame = createCard(gui, "universal", width, height)

	makeLabel(frame, { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 38), Text = "Click a script to run (browser stays open):", TextColor3 = THEME.Muted, TextSize = 12 })

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -20, 1, -114)
	scroll.Position = UDim2.fromOffset(10, 62)
	scroll.BackgroundColor3 = THEME.RowBg
	scroll.BorderColor3 = THEME.SecondaryBg
	scroll.BorderSizePixel = 1
	scroll.ScrollBarThickness = 4
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = scroll

	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		scroll.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 12)
	end)

	for _, item in ipairs(UNIVERSAL_SCRIPTS) do
		local row = makeButton(scroll, "", THEME.CardBg, THEME.Text, UDim2.new(1, 0, 0, 44), UDim2.new(), true)
		row.BorderColor3 = THEME.SecondaryBg

		makeLabel(row, { Size = UDim2.new(1, -100, 0, 20), Position = UDim2.fromOffset(8, 3), Text = item.name, TextColor3 = THEME.Accent, TextSize = 13 })
		makeLabel(row, { Size = UDim2.new(1, -100, 0, 18), Position = UDim2.fromOffset(8, 22), Text = item.desc or "Universal loadstring", TextColor3 = THEME.Muted, TextSize = 11 })

		local status = makeLabel(row, { Size = UDim2.fromOffset(84, 20), Position = UDim2.new(1, -90, 0, 12), Text = "RUN", TextColor3 = THEME.Text, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right })

		local busy = false
		row.MouseEnter:Connect(function() if not busy then row.BorderColor3 = THEME.Border end end)
		row.MouseLeave:Connect(function() if not busy then row.BorderColor3 = THEME.SecondaryBg end end)

		row.MouseButton1Click:Connect(function()
			if busy then return end
			busy = true
			status.Text = "RUNNING"
			status.TextColor3 = THEME.Accent

			runSafe(item.run, function(ok)
				if not status.Parent then return end
				status.Text = ok and "LOADED" or "ERROR"
				status.TextColor3 = ok and THEME.Success or THEME.Border
				task.delay(2, function()
					if status.Parent then
						status.Text = "RUN"
						status.TextColor3 = THEME.Text
						row.BorderColor3 = THEME.SecondaryBg
						busy = false
					end
				end)
			end)
		end)
	end

	local backBtn = makeButton(frame, "Back", THEME.SecondaryBg, THEME.Text, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, height - 42))
	backBtn.MouseButton1Click:Connect(backFn)
end

openUniversalPrompt = function(gui: ScreenGui, backFn: () -> ())
	local width, height = 340, 188
	local frame = createCard(gui, "universal", width, height)

	makeLabel(frame, { Size = UDim2.new(1, -20, 0, 74), Position = UDim2.fromOffset(10, 42), Text = "Would you like to explore universal scripts that work across games?", TextColor3 = THEME.Muted, TextSize = 12, TextWrapped = true })

	local yesBtn = makeButton(frame, "Yes", THEME.Accent, THEME.AccentText, UDim2.fromOffset(100, 30), UDim2.fromOffset(12, height - 44))
	local noBtn  = makeButton(frame, "No", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(100, 30), UDim2.fromOffset(120, height - 44))
	local backBtn = makeButton(frame, "Back", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(92, 30), UDim2.fromOffset(228, height - 44))

	yesBtn.MouseButton1Click:Connect(function() openUniversalBrowser(gui, function() openUniversalPrompt(gui, backFn) end) end)
	noBtn.MouseButton1Click:Connect(function() showCloseConfirm(gui, frame) end)
	backBtn.MouseButton1Click:Connect(backFn)
end

openUnsupported = function(gui: ScreenGui)
	local width, height = 356, 248
	local frame = createCard(gui, "unsupported", width, height)

	makeLabel(frame, {
		Size = UDim2.new(1, -20, 0, 92),
		Position = UDim2.fromOffset(10, 42),
		Text = string.format("This game is not supported (PlaceId: %d). Ask for support in our Discord.\n\nExplore universal scripts?", game.PlaceId),
		TextColor3 = THEME.Muted,
		TextSize = 12,
		TextWrapped = true,
	})

	local discBtn  = makeButton(frame, "JOIN DISCORD", THEME.DiscordBg, THEME.DiscordText, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, height - 96), true, 15)
	local uniBtn   = makeButton(frame, "Universal", THEME.Accent, THEME.AccentText, UDim2.fromOffset(162, 32), UDim2.fromOffset(12, height - 44))
	local closeBtn = makeButton(frame, "Close", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(160, 32), UDim2.fromOffset(184, height - 44))

	discBtn.MouseButton1Click:Connect(function() openDiscordPrompt(gui, function() openUnsupported(gui) end) end)
	uniBtn.MouseButton1Click:Connect(function() openUniversalBrowser(gui, function() openUnsupported(gui) end) end)
	closeBtn.MouseButton1Click:Connect(function() showCloseConfirm(gui, frame) end)
end

openConfirm = function(gui: ScreenGui, gameName: string, matchKind: string?, loaderFn: () -> ())
	local width, height = 356, 260
	local frame = createCard(gui, "supported", width, height)

	local matchNote = if matchKind == "universe" then " (matched via Universe/Clone ID)" else ""
	makeLabel(frame, {
		Size = UDim2.new(1, -20, 0, 104),
		Position = UDim2.fromOffset(10, 42),
		Text = string.format("Are you sure you want to execute for the game %s%s?\n\nSome scripts are made by us, others are third-party.\n\nExplore universal scripts?", gameName, matchNote),
		TextColor3 = THEME.Muted,
		TextSize = 12,
		TextWrapped = true,
	})

	local discBtn = makeButton(frame, "JOIN DISCORD", THEME.DiscordBg, THEME.DiscordText, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, height - 96), true, 15)
	local yesBtn  = makeButton(frame, "Yes", THEME.Accent, THEME.AccentText, UDim2.fromOffset(104, 32), UDim2.fromOffset(12, height - 44))
	local noBtn   = makeButton(frame, "No", THEME.SecondaryBg, THEME.Text, UDim2.fromOffset(104, 32), UDim2.fromOffset(126, height - 44))
	local uniBtn  = makeButton(frame, "Universal", THEME.SecondaryBg, THEME.Border, UDim2.fromOffset(104, 32), UDim2.fromOffset(240, height - 44), true)

	discBtn.MouseButton1Click:Connect(function() openDiscordPrompt(gui, function() openConfirm(gui, gameName, matchKind, loaderFn) end) end)
	yesBtn.MouseButton1Click:Connect(function()
		gui:Destroy()
		runSafe(loaderFn)
	end)
	noBtn.MouseButton1Click:Connect(function() openUniversalPrompt(gui, function() openConfirm(gui, gameName, matchKind, loaderFn) end) end)
	uniBtn.MouseButton1Click:Connect(function() openUniversalBrowser(gui, function() openConfirm(gui, gameName, matchKind, loaderFn) end) end)
end

local parent = getGuiParent()
local old = parent:FindFirstChild("HomoHubLoaderUI")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "HomoHubLoaderUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = parent

local function startLoaderFlow()
	local isBlacklisted, blacklistReason = checkBlacklist(LocalPlayer.Name)
	if isBlacklisted then
		openBlacklisted(gui, blacklistReason or "No reason provided")
	else
		local entry, matchKind = findGameEntry(game.PlaceId, game.GameId)
		if entry then
			local runner = getRunner(entry)
			if runner then
				local gameName = (type(entry.name) == "string" and entry.name ~= "") and entry.name or tostring(game.PlaceId)
				openConfirm(gui, gameName, matchKind, runner)
			else
				openUnsupported(gui)
			end
		else
			openUnsupported(gui)
		end
	end
end

openDonatePrompt(gui, startLoaderFlow)

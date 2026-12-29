--analytics
pcall(function() loadstring(game:HttpGet("https://scriptblox.com/ingest/clientv2.lua"))("proj_dbc82a5180e9", "1.0.0", false) end)

getgenv().EgosRun = function()


----------------------------------------------------------------
-- SERVICES / BASICS
----------------------------------------------------------------
local Players      = game:GetService("Players")
local UIS          = game:GetService("UserInputService")
local RunService   = game:GetService("RunService")
local RS           = game:GetService("ReplicatedStorage")
local VIM          = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")
local GuiService   = game:GetService("GuiService")

local LP        = Players.LocalPlayer
local mouse     = LP:GetMouse()
local PlayerGui = LP:WaitForChild("PlayerGui")


local SILENT_BLOCKED = game.PlaceId == 2788229376 or game.GameId == 2788229376

local alive = true
local conns = {}
local function connect(sig, fn)
	local c = sig:Connect(fn)
	table.insert(conns, c)
	return c
end


local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"
-- Cached on disk after the first run (Egos/lib_*.lua): loading reads local files instead of
-- three sequential downloads. First run downloads all three at the same time. Delete the
-- Egos/lib_*.lua files to force a fresh download.
local Library, ThemeManager, SaveManager
local function __iife()
	local files = { Library = "Library.lua", ThemeManager = "addons/ThemeManager.lua", SaveManager = "addons/SaveManager.lua" }
	local srcs = {}
	for name, path in pairs(files) do
		local cp = "Egos/lib_" .. name .. ".lua"
		local cached
		pcall(function()
			if readfile and isfile and isfile(cp) then
				local s = readfile(cp)
				if type(s) == "string" and #s > 200 then cached = s end
			end
		end)
		if cached then
			srcs[name] = cached
		else
			task.spawn(function()
				local ok, s = pcall(function() return game:HttpGet(repo .. path) end)
				if ok and type(s) == "string" then
					srcs[name] = s
					pcall(function()
						if writefile and isfolder and makefolder then
							if not isfolder("Egos") then makefolder("Egos") end
							writefile(cp, s)
						end
					end)
				else
					srcs[name] = false
				end
			end)
		end
	end
	local t0 = os.clock()
	while (srcs.Library == nil or srcs.ThemeManager == nil or srcs.SaveManager == nil) and os.clock() - t0 < 20 do
		task.wait()
	end
	assert(srcs.Library and srcs.ThemeManager and srcs.SaveManager, "[Egos] couldn't get LinoriaLib")
	-- expose LinoriaLib's method tables so the gear popups can wrap them (falls back to normal dropdowns if it doesn't match)
	local libSrc = srcs.Library
		:gsub("BaseAddons%.__index = Funcs;", "%0 Library.__AddonFuncs = Funcs;")
		:gsub("BaseGroupbox%.__index = Funcs;", "%0 Library.__GroupFuncs = Funcs;")
	-- Disable LinoriaLib's drawing cursor; retain the normal Roblox cursor.
	-- Patch the loaded library in memory, including cached copies.
	do
		local a = libSrc:find("            task.spawn(function()\n                -- TODO: add cursor fade?", 1, true)
		local b = a and libSrc:find("\n        end;\n\n        for _, Desc in next, Outer:GetDescendants() do", a, true)
		if a and b then
			libSrc = libSrc:sub(1, a - 1) .. libSrc:sub(b + 1)
		end
	end
	-- touch support: taps count as clicks, fingers count as a held button, scaled sliders/drag stay accurate
	for _, p in ipairs({
		{ "([%w_]+)%.UserInputType == Enum%.UserInputType%.MouseButton1", "Library:PressStart(%1)" },
		{ "InputService:IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", "Library:Held()" },
		{ "gPos %+ %(nMPos %- mPos%) %+ Diff", "(nMPos - Fill.AbsolutePosition.X) / (Library.UIScale or 1)" },
		{ "([%w_]+)%.UserInputType ~= Enum%.UserInputType%.MouseButton1", "not Library:PressStart(%1)" },
		{ "local Mouse = LocalPlayer:GetMouse%(%);", "local Mouse = (function() local real = LocalPlayer:GetMouse(); return setmetatable({}, { __index = function(_, k) local t = getgenv().EgosTouch; if t and (k == 'X' or k == 'Y') then return t.Position[k] end; return real[k] end }) end)();" },
		{ "local X = math%.ceil%(Library:MapValue%(Slider%.Value,", "Library:FitSlider(Slider, Fill); local X = math.ceil(Library:MapValue(Slider.Value," },
		{ "local mPos = Mouse%.X;", "Library:LockScroll(Fill); local mPos = Mouse.X;" },
		{ "Instance%.Size%.X%.Offset %* Instance%.AnchorPoint%.X", "Instance.AbsoluteSize.X * Instance.AnchorPoint.X" },
		{ "Instance%.Size%.Y%.Offset %* Instance%.AnchorPoint%.Y", "Instance.AbsoluteSize.Y * Instance.AnchorPoint.Y" },
	}) do
		local n
		libSrc, n = libSrc:gsub(p[1], p[2])
		if n == 0 then warn("[Egos] touch patch didn't match: " .. p[1]) end
	end
	Library = loadstring(libSrc)()
	Library:GiveSignal(UIS.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch then
			getgenv().EgosTouch = i
		elseif i.UserInputType == Enum.UserInputType.MouseButton1 then
			getgenv().EgosTouch = nil
		end
	end))
	Library.PressStart = function(self, input)
		if input.UserInputType == Enum.UserInputType.Touch then
			self.ActiveTouch = input
			getgenv().EgosTouch = input
			return true
		end
		return input.UserInputType == Enum.UserInputType.MouseButton1
	end
	-- slider fill follows the real track width (LinoriaLib assumes a 232px column)
	Library.FitSlider = function(self, slider, fill)
		local track = fill.Parent
		if not slider.Watching then
			slider.Watching = true
			self:GiveSignal(track:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() slider:Display() end))
		end
		local w = track.AbsoluteSize.X / (self.UIScale or 1)
		if w > 0 then slider.MaxSize = math.floor(w + 0.5) end
	end
	Library.LockScroll = function(self, obj)
		local frames = {}
		local p = obj.Parent
		while p do
			if p:IsA("ScrollingFrame") and p.ScrollingEnabled then
				p.ScrollingEnabled = false
				table.insert(frames, p)
			end
			p = p.Parent
		end
		task.spawn(function()
			repeat task.wait() until not self:Held()
			for _, f in ipairs(frames) do f.ScrollingEnabled = true end
		end)
	end
	Library.Held = function(self)
		local t = self.ActiveTouch
		return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			or (t ~= nil and t.UserInputState ~= Enum.UserInputState.End and t.UserInputState ~= Enum.UserInputState.Cancel)
	end
	ThemeManager = loadstring(srcs.ThemeManager)()
	SaveManager = loadstring(srcs.SaveManager)()
end __iife()

local Toggles = Library.Toggles or getgenv().Toggles
local Options = Library.Options or getgenv().Options

local ScriptSettings = { notifications = true }
local function notify(text)
	if not ScriptSettings.notifications then return end
	if not pcall(function() Library:Notify(text, 4) end) then warn("[Egos] " .. text) end
end

-- One failing UI section can never blank the rest of the menu.
local function build(name, fn)
	local ok, err = pcall(fn)
	if not ok then warn("[Egos] " .. name .. " UI failed: " .. tostring(err)) end
end

-- ===== Egos color palette =====
local GOLD      = Color3.fromRGB(198, 169, 112) -- #C6A970
local GOLD_SOFT = Color3.fromRGB(150, 125, 82)  -- #967D52
local OBSIDIAN  = Color3.fromRGB(15, 15, 19)    -- #0F0F13
local BRONZE    = Color3.fromRGB(55, 49, 43)    -- #37312B
local PANEL     = Color3.fromRGB(25, 24, 28)    -- #19181C
local WHITE     = Color3.fromRGB(255, 255, 255)
local CREAM     = Color3.fromRGB(235, 222, 194) -- used for the title letter-fade, between GOLD and WHITE

local WINDOW_TITLE = "Egos.lua"

----------------------------------------------------------------
-- LOADER: pick PC / Mobile once (saved to Egos/device.json)
-- Wrapped in a function so it adds no locals to the main chunk.
----------------------------------------------------------------
if not (function()
	local HttpService = game:GetService("HttpService")
	local ICONS = { -- lucideblox
		PC     = "rbxassetid://7734002839", -- monitor
		Mobile = "rbxassetid://7734058979", -- smartphone
	}

	local saved
	pcall(function()
		if isfile("Egos/device.json") then
			saved = HttpService:JSONDecode(readfile("Egos/device.json")).device
		end
	end)
	if ICONS[saved] then
		getgenv().EgosDevice = saved
		return true
	end

	Library.AccentColor     = GOLD
	Library.AccentColorDark = Library:GetDarkerColor(GOLD)
	Library.MainColor       = PANEL
	Library.BackgroundColor = OBSIDIAN
	Library.OutlineColor    = BRONZE

	local outer = Library:Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(320, 332), BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0, ZIndex = 1, Parent = Library.ScreenGui,
	})
	local window = Library:Create("Frame", {
		Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2),
		BackgroundColor3 = PANEL, BorderColor3 = GOLD,
		BorderMode = Enum.BorderMode.Inset, ZIndex = 2, Parent = outer,
	})
	Library:CreateLabel({
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, 25),
		Text = "Egos.lua  |  Loader", TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = window,
	})
	local body = Library:Create("Frame", {
		Position = UDim2.fromOffset(8, 25), Size = UDim2.new(1, -16, 0, 209),
		BackgroundColor3 = OBSIDIAN, BorderColor3 = BRONZE, ZIndex = 3, Parent = window,
	})
	Library:CreateLabel({
		Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 16),
		Text = "Choose your device", TextSize = 13, ZIndex = 4, Parent = body,
	})

	local handle = Library:Create("Frame", {
		Size = UDim2.new(1, 0, 0, 25), BackgroundTransparency = 1, Active = true, ZIndex = 4, Parent = window,
	})
	local input = game:GetService("UserInputService")
	local dragInput, dragFrom, startPos
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragInput, dragFrom, startPos = i, i.Position, outer.Position
		end
	end)
	Library:GiveSignal(input.InputChanged:Connect(function(i)
		if not dragInput or not outer.Parent then return end
		if i == dragInput or (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then
			local d = i.Position - dragFrom
			outer.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	Library:GiveSignal(input.InputEnded:Connect(function(i)
		if i == dragInput or i.UserInputType == Enum.UserInputType.MouseButton1 then dragInput = nil end
	end))

	local card = Library:Create("Frame", {
		Position = UDim2.fromOffset(8, 240), Size = UDim2.new(1, -16, 0, 84),
		BackgroundColor3 = OBSIDIAN, BorderColor3 = BRONZE, ZIndex = 3, Parent = window,
	})
	Library:Create("Frame", {
		Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 4, Parent = card,
	})
	Library:CreateLabel({
		Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 20), Text = "Need help?",
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = card,
	})
	Library:CreateLabel({
		Position = UDim2.fromOffset(12, 27), Size = UDim2.new(1, -24, 0, 18), Text = "Join the Discord",
		TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = card,
	})
	local copy = Library:Create("TextButton", {
		Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 0, 27), BackgroundColor3 = PANEL,
		BorderColor3 = BRONZE, AutoButtonColor = false, Font = Library.Font, TextSize = 12,
		Text = "Copy Discord", TextColor3 = WHITE, ZIndex = 4, Parent = card,
	})
	copy.MouseEnter:Connect(function() copy.BorderColor3 = GOLD end)
	copy.MouseLeave:Connect(function() copy.BorderColor3 = BRONZE end)
	copy.Activated:Connect(function()
		local set = setclipboard or toclipboard
		local ok = set ~= nil and pcall(set, "https://discord.gg/3rxn8MKdHw")
		copy.Text = ok and "Copied!" or "discord.gg/3rxn8MKdHw"
	end)

	local picked, aborted
	local selected, confirm
	local deviceButtons = {}
	local function deviceButton(device, xScale, xOffset)
		local btn = Library:Create("TextButton", {
			Position = UDim2.new(xScale, xOffset, 0, 30), Size = UDim2.new(0.5, -12, 0, 115),
			BackgroundColor3 = PANEL, BorderColor3 = BRONZE,
			AutoButtonColor = false, Text = "", Modal = true, ZIndex = 4, Parent = body,
		})
		Library:Create("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14),
			Size = UDim2.fromOffset(48, 48), BackgroundTransparency = 1,
			Image = ICONS[device], ImageColor3 = GOLD, ZIndex = 5, Parent = btn,
		})
		Library:CreateLabel({
			Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 18),
			Text = device, TextSize = 14, ZIndex = 5, Parent = btn,
		})
		btn.MouseEnter:Connect(function() btn.BorderColor3 = GOLD end)
		btn.MouseLeave:Connect(function() btn.BorderColor3 = selected == device and GOLD or BRONZE end)
		btn.Activated:Connect(function() -- click and tap
			selected = device
			for name, other in pairs(deviceButtons) do
				other.BorderColor3 = name == device and GOLD or BRONZE
				other.BackgroundColor3 = name == device and BRONZE or PANEL
			end
			confirm.TextColor3, confirm.BorderColor3 = GOLD, GOLD
		end)
		deviceButtons[device] = btn
	end

	deviceButton("PC", 0, 8)
	deviceButton("Mobile", 0.5, 4)

	confirm = Library:Create("TextButton", {
		Position = UDim2.fromOffset(8, 153), Size = UDim2.new(1, -16, 0, 30), BackgroundColor3 = PANEL,
		BorderColor3 = BRONZE, AutoButtonColor = false, Font = Library.Font, TextSize = 14,
		Text = "Confirm", TextColor3 = Color3.fromRGB(120, 116, 110), ZIndex = 4, Parent = body,
	})
	confirm.Activated:Connect(function() picked = picked or selected end) -- does nothing until a device is chosen
	Library:CreateLabel({
		Position = UDim2.fromOffset(0, 187), Size = UDim2.new(1, 0, 0, 18),
		Text = "You can redo the loader in Settings", TextSize = 12, ZIndex = 4, Parent = body,
	})

	-- re-executing while the picker is open closes this run cleanly
	_G.EgosCleanup = function()
		aborted = true
		pcall(function() Library:Unload() end)
	end

	repeat task.wait() until picked or aborted
	if aborted then return false end

	_G.EgosCleanup = nil
	outer:Destroy()
	getgenv().EgosDevice = picked
	pcall(function()
		if not isfolder("Egos") then makefolder("Egos") end
		writefile("Egos/device.json", HttpService:JSONEncode({ device = picked }))
	end)
	return true
end)() then return end

-- LinoriaLib hard-codes two layout numbers that only lined up exactly with a 550x600 window:
--   * Slider fill max width = 232px -> a wider window leaves a sliver of empty track behind the
--     fill at 100% (cosmetic only -- sliders still work, the bar just doesn't quite kiss the edge).
--   * Tab column height = 507px -> the gear/window-fit block below shrinks the columns to the
--     window and they scroll with the mouse wheel instead of spilling out.
local WINDOW_W, WINDOW_H = 580, getgenv().EgosDevice == "Mobile"
	and math.clamp(workspace.CurrentCamera.ViewportSize.Y - 60, 300, 480) or 480
-- Re-execute settings (saved to Egos/reexec.json): Auto Execute, Stealth Execute, script source.
local REEXEC_FILE = "Egos/reexec.json"
local Reexec = { auto = false, stealth = false,
	source = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/HoodCustomsLock.lua"))()' }
Reexec.save = function()
	pcall(function()
		if not (writefile and isfolder and makefolder) then return end
		if not isfolder("Egos") then makefolder("Egos") end
		writefile(REEXEC_FILE, game:GetService("HttpService"):JSONEncode({ auto = Reexec.auto, stealth = Reexec.stealth }))
	end)
end
-- A normal execute always starts with Auto Execute and Stealth Execute OFF (and resets the file,
-- which also cancels any queued run from before). Only a run started by the queued auto-execute
-- code (it sets getgenv().EgosChain) inherits the saved state, so the chain keeps going.
local function __iife()
	local chained = false
	pcall(function()
		chained = getgenv().EgosChain == true
		getgenv().EgosChain = nil
	end)
	if chained then
		pcall(function()
			if readfile and isfile and isfile(REEXEC_FILE) then
				local d = game:GetService("HttpService"):JSONDecode(readfile(REEXEC_FILE))
				Reexec.auto, Reexec.stealth = d.auto == true, d.stealth == true
			end
		end)
	else
		Reexec.save()
	end
end __iife()
-- Arms queue_on_teleport so the script runs again in the next game. The queued code re-checks the
-- saved setting first, so turning Auto Execute off cancels an already queued run.
Reexec.cache = "Egos/autoexec_cache.lua" -- local copy of the loader, refreshed every time it is armed
Reexec.queue = function()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if not q then return false, "this executor has no queue_on_teleport" end
	local src = (Reexec.source or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if src == "" then return false, "no script source set" end
	-- The source can be a raw URL, a ready-made loadstring(...) line, or a file name.
	local loader
	if src:match("^https?://") then
		-- refresh a local copy in the background, so the next game runs it straight from disk
		-- instead of waiting on the network (falls back to the URL if there's no copy yet)
		task.spawn(function()
			local ok, s = pcall(function() return game:HttpGet(src) end)
			if ok and type(s) == "string" and #s > 20 then
				pcall(function()
					if writefile and isfolder and makefolder then
						if not isfolder("Egos") then makefolder("Egos") end
						writefile(Reexec.cache, s)
					end
				end)
			end
		end)
		loader = ('local f = %q if isfile and isfile(f) then loadstring(readfile(f))() else loadstring(game:HttpGet(%q))() end'):format(Reexec.cache, src)
	elseif src:find("loadstring", 1, true) or src:find("HttpGet", 1, true) then
		loader = src -- already code: run it as is (this used to get treated as a file name)
	else
		loader = ('loadstring(readfile(%q))()'):format(src)
	end
	-- starts as soon as the player exists: no waiting for the whole game to finish loading
	local code = ('repeat task.wait() until game:GetService("Players").LocalPlayer '
		.. 'local ok, d = pcall(function() return game:GetService("HttpService"):JSONDecode(readfile(%q)) end) '
		.. 'if ok and type(d) == "table" and d.auto then getgenv().EgosChain = true %s end'):format(REEXEC_FILE, loader)
	local ok = pcall(q, code)
	return ok, ok and nil or "queue_on_teleport failed"
end
-- Stealth: every LinoriaLib notification (ours and the config/theme ones) is swallowed.
local function __iife()
	local rawNotify = Library.Notify
	Library.Notify = function(self, ...)
		if Reexec.stealth then return end
		return rawNotify(self, ...)
	end
end __iife()

local Window = Library:CreateWindow({
	Title = WINDOW_TITLE,
	Center = true,
	AutoShow = not Reexec.stealth, -- Stealth Execute starts with the menu hidden
	TabPadding = 8,
	MenuFadeTime = 0.2,
	Size = UDim2.fromOffset(WINDOW_W, WINDOW_H),
})

local LegitbotTab = Window:AddTab("Legitbot")
local VisualsTab  = Window:AddTab("Visuals")
local PlayerMoveTab = Window:AddTab("Player") -- legit movement: Fake Macro + Jlaunch (not the Player List tab below)
local MiscTab     = Window:AddTab("Misc")
local PlayerTab   = Window:AddTab("PlayerList")
local SettingsTab = Window:AddTab("Settings")


----------------------------------------------------------------
-- DISCORD REMINDER (native Linoria palette/components; independent stacked cards)
----------------------------------------------------------------
do
	local invite = "https://discord.gg/3rxn8MKdHw"
	local reminderGui = Instance.new("ScreenGui")
	reminderGui.Name = "EgosDiscordReminder"
	reminderGui.ResetOnSpawn = false
	reminderGui.IgnoreGuiInset = true
	reminderGui.DisplayOrder = 9998
	reminderGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	reminderGui.Parent = PlayerGui

	local cards = {}
	local CARD_W, CARD_H, GAP = 278, 104, 10
	local shownPosition = function(index)
		return UDim2.new(1, -22, 1, -22 - ((index - 1) * (CARD_H + GAP)))
	end
	local function tween(obj, duration, props)
		local t = TweenService:Create(obj, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props)
		t:Play()
		return t
	end
	local function relayout()
		for i, entry in ipairs(cards) do
			if entry.alive and entry.root.Parent then
				tween(entry.root, 0.2, { Position = shownPosition(i) })
			end
		end
	end
	local function removeCard(entry)
		if not entry.alive then return end
		entry.alive = false
		for i, current in ipairs(cards) do
			if current == entry then table.remove(cards, i); break end
		end
		tween(entry.root, 0.18, {
			Position = UDim2.new(1, CARD_W + 30, 1, -22),
			BackgroundTransparency = 1,
		})
		task.delay(0.2, function()
			if entry.root then entry.root:Destroy() end
		end)
		relayout()
	end
	local function showReminder()
		if not alive or not (Window.Holder and Window.Holder.Visible) then return end

		-- Use Linoria's own constructor, font, and live theme colors rather than a separate
		-- rounded gold widget. Every invocation gets its own card, so rapid tests stack.
		local root = Library:Create("Frame", {
			Name = "DiscordReminderCard",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, CARD_W + 30, 1, -22),
			Size = UDim2.fromOffset(CARD_W, CARD_H),
			BackgroundColor3 = Library.BackgroundColor,
			BackgroundTransparency = 1,
			BorderColor3 = Library.OutlineColor,
			BorderSizePixel = 1,
			ZIndex = 40,
			Parent = reminderGui,
		})
		local accent = Library:Create("Frame", {
			Name = "AccentLine", Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 0, 2), BackgroundColor3 = Library.AccentColor,
			BorderSizePixel = 0, ZIndex = 41, Parent = root,
		})
		local heading = Library:Create("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 12),
			Size = UDim2.new(1, -24, 0, 20), Font = Library.Font, TextSize = 13,
			Text = "Enjoying the script?", TextColor3 = Library.FontColor,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41, Parent = root,
		})
		local message = Library:Create("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 33),
			Size = UDim2.new(1, -24, 0, 18), Font = Library.Font, TextSize = 12,
			Text = "Join the Discord for updates!", TextColor3 = Library.FontColor,
			TextTransparency = 0.25, TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 41, Parent = root,
		})
		local copy = Library:Create("TextButton", {
			Name = "CopyDiscord", Position = UDim2.fromOffset(12, 64),
			Size = UDim2.new(1, -24, 0, 27), BackgroundColor3 = Library.MainColor,
			BorderColor3 = Library.OutlineColor, AutoButtonColor = false,
			Font = Library.Font, TextSize = 12, Text = "Copy Discord",
			TextColor3 = Library.FontColor, ZIndex = 41, Parent = root,
		})
		local entry = { root = root, alive = true }
		table.insert(cards, entry)
		local index = #cards
		root.Position = UDim2.new(1, CARD_W + 30, 1, -22 - ((index - 1) * (CARD_H + GAP)))
		tween(root, 0.28, { Position = shownPosition(index), BackgroundTransparency = 0 })

		copy.MouseEnter:Connect(function()
			if entry.alive then copy.BorderColor3 = Library.AccentColor end
		end)
		copy.MouseLeave:Connect(function()
			if entry.alive then copy.BorderColor3 = Library.OutlineColor end
		end)
		copy.MouseButton1Click:Connect(function()
			if not entry.alive then return end
			local copied = false
			if type(setclipboard) == "function" then copied = pcall(setclipboard, invite)
			elseif type(toclipboard) == "function" then copied = pcall(toclipboard, invite)
			elseif type(Clipboard) == "table" and type(Clipboard.set) == "function" then copied = pcall(Clipboard.set, invite) end
			copy.Text = copied and "Copied!" or "Clipboard unavailable"
			if not copied then warn("[Egos] Clipboard function unavailable. Discord: " .. invite) end
			task.delay(1.5, function() if entry.alive and copy.Parent then copy.Text = "Copy Discord" end end)
		end)

		-- Keep the reminder brief so it is noticeable without lingering over gameplay.
		task.delay(4.5, function() removeCard(entry) end)
	end

	-- Show one reminder each time the menu is opened; no repeating five-minute timer.
	connect(Window.Holder:GetPropertyChangedSignal("Visible"), function()
		if Window.Holder.Visible then
			showReminder()
		else
			for i = #cards, 1, -1 do removeCard(cards[i]) end
		end
	end)

	-- Also handle the case where the menu starts open.
	if Window.Holder.Visible then
		task.defer(showReminder)
	end

	connect(reminderGui.Destroying, function() table.clear(cards) end)
	_G.EgosDiscordReminderGui = reminderGui
	_G.EgosShowDiscordReminder = showReminder
end
-- Filled in by the Legitbot tab build below; Aimview's UI (built later, once AV exists) attaches
-- to whichever of these is set, so it ends up in the "Misc" sub-tab beside Silent Aim.
local SilentMiscSec, SilentBlockedBox

-- Tab icons (all from the Lucide set). Runs right after the tabs exist and before anything else is built, so the only labels
-- in the window with these names are the tab buttons. Icons use the same gold<->cream shimmer as the
-- gears (driven from the gear render loop via Window.IconGrads / Window.IconFills), and the buttons are
-- stretched evenly across the tab row so the last one can never fall outside the window.
Window.IconGrads, Window.IconFills = {}, {}
Window.WM = { owner = true, stats = true } -- watermark switches (Settings > Menu)
;(function()
	local ICONS = {
		Legitbot   = "rbxassetid://7733992424", -- locate-fixed (crosshair with a filled center)
		Visuals    = "rbxassetid://7733774602", -- eye
		Player     = "rbxassetid://7743875962", -- user
		Misc       = "rbxassetid://7743868936", -- layers
		PlayerList = "rbxassetid://7743876054", -- users
		Settings   = "rbxassetid://7734053495", -- settings
	}
	local ICON, GAP = 15, 5
	if not Window.Holder then return end

	local function mkIcon(parent, id, z)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromOffset(ICON, ICON)
		holder.AnchorPoint = Vector2.new(0, 0.5)
		holder.ZIndex = z
		holder.Parent = parent
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = id
		img.ImageColor3 = Color3.new(1, 1, 1)
		img.Size = UDim2.fromScale(1, 1)
		img.ZIndex = z
		img.Parent = holder
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.5, CREAM), ColorSequenceKeypoint.new(1, GOLD),
		})
		grad.Parent = img
		table.insert(Window.IconGrads, grad)
		return holder
	end

	local entries = {}
	for _, d in ipairs(Window.Holder:GetDescendants()) do
		local id = d:IsA("TextLabel") and ICONS[d.Text]
		local btn = id and d.Parent
		if btn and btn:IsA("Frame") then
			ICONS[d.Text] = nil -- each tab once
			local ok, icon = pcall(mkIcon, btn, id, d.ZIndex)
			if ok then entries[#entries + 1] = { btn = btn, label = d, icon = icon } end
		end
	end
	if #entries == 0 then return end

	task.spawn(function()
		local area = entries[1].btn.Parent
		local t0 = os.clock()
		while area.AbsoluteSize.X < 50 and os.clock() - t0 < 3 do task.wait() end
		task.wait()
		pcall(function()
			local n = #entries
			local lay = area:FindFirstChildOfClass("UIListLayout")
			local pad = lay and lay.Padding.Offset or 0
			local avail = area.AbsoluteSize.X
			if avail < 50 then avail = WINDOW_W - 20 end
			local sumGroup = 0
			for _, e in ipairs(entries) do
				local tw = e.label.TextBounds.X
				if tw < 1 then tw = (Library:GetTextBounds(e.label.Text, Library.Font, e.label.TextSize)) end
				e.tw = tw
				sumGroup += ICON + GAP + tw
			end
			local margin = math.max((avail - sumGroup - pad * (n - 1)) / (2 * n), 2)
			local function apply(m)
				for _, e in ipairs(entries) do
					local group = ICON + GAP + e.tw
					e.btn.Size = UDim2.new(0, math.floor(group + m * 2), e.btn.Size.Y.Scale, e.btn.Size.Y.Offset)
					local x0 = math.floor(m)
					e.icon.Position = UDim2.new(0, x0, 0.5, -1)
					e.label.TextXAlignment = Enum.TextXAlignment.Left
					e.label.Position = UDim2.new(0, x0 + ICON + GAP, e.label.Position.Y.Scale, e.label.Position.Y.Offset)
					e.label.Size = UDim2.new(1, -(x0 + ICON + GAP), e.label.Size.Y.Scale, e.label.Size.Y.Offset)
				end
			end
			apply(margin)
			-- measure the real result and tighten if the last tab still reaches past the menu's edge
			task.wait()
			local last = entries[n].btn
			local holder = Window.Holder
			local limit = holder and (holder.AbsolutePosition.X + holder.AbsoluteSize.X - 12) or math.huge
			local over = (last.AbsolutePosition.X + last.AbsoluteSize.X) - limit
			if over > 0 then apply(math.max(margin - over / (2 * n) - 1, 1)) end
		end)
	end)
end)()

----------------------------------------------------------------
-- GEAR POPUPS + WINDOW FIT
-- (must run before any groupbox is built: it wraps LinoriaLib's AddToggle / AddDropdown / AddKeyPicker)
----------------------------------------------------------------
;(function()
	-- owner toggle id -> { key = keybind id, drops = dropdown ids, title = popup title }
	local GEAR = {
		trig_enabled      = { key = "trig_key",      drops = { "trig_mode", "trig_hitpart" } },
		aim_enabled       = { key = "aim_key",       drops = { "aim_mode", "aim_method", "aim_part", "aim_aimmode" } },
		aim_adapt         = { title = "Easing",      drops = { "aim_ease", "aim_easedir" } },
		silent_enabled    = { key = "silent_key",    drops = { "silent_mode", "silent_hit_part" } },
		fakemacro_enabled = { key = "fakemacro_key", drops = { "fakemacro_mode" } },
		esp_enabled       = { key = "esp_key",       drops = { "esp_mode" } },
		esp_boxes         = { title = "Box",         drops = { "esp_box_type" } },
		esp_tracer        = { title = "Tracer",      drops = { "esp_tracer_origin", "esp_tracer_target" } },
	}

	----------------------------------------------------------------
	-- window fit: tab columns were a fixed 509px tall, taller than the 480px window
	----------------------------------------------------------------
	if Window.Holder then
		for _, d in ipairs(Window.Holder:GetDescendants()) do
			if d.Name == "TabFrame" and d:IsA("Frame") then
				if d.Parent then d.Parent.ClipsDescendants = true end
				for _, side in ipairs(d:GetChildren()) do
					if side:IsA("ScrollingFrame") then
						side.Size = UDim2.new(side.Size.X.Scale, side.Size.X.Offset, 1, -12)
						side.ScrollBarThickness = 2
						side.ScrollBarImageColor3 = GOLD
					end
				end
			end
		end
	end

	----------------------------------------------------------------
	-- gear popups
	----------------------------------------------------------------
	local GF, AF = Library.__GroupFuncs, Library.__AddonFuncs
	if not (GF and AF) then
		warn("[Egos] gear popups unavailable: LinoriaLib patch didn't match, dropdowns stay as they are")
		return
	end

	local keyOf, dropOf, DROPTEXT = {}, {}, {}
	for _, g in pairs(GEAR) do
		if g.key then keyOf[g.key] = true end
		for _, d in ipairs(g.drops or {}) do dropOf[d] = true end
	end

	local function snapshot(c)
		local s = {}
		for _, ch in ipairs(c:GetChildren()) do s[ch] = true end
		return s
	end
	local function hideNew(c, before)
		for _, ch in ipairs(c:GetChildren()) do
			if not before[ch] and ch:IsA("GuiObject") then ch.Visible = false end
		end
	end

	-- dropdowns owned by a gear are still created (so saving, loading and callbacks all work) but hidden
	local oDrop = GF.AddDropdown
	GF.AddDropdown = function(self, Idx, Info)
		if not dropOf[Idx] then return oDrop(self, Idx, Info) end
		DROPTEXT[Idx] = Info.Text or Idx
		local c = self.Container
		local before = snapshot(c)
		local d = oDrop(self, Idx, Info)
		hideNew(c, before)
		pcall(function() self:Resize() end)
		return d
	end
	local oKey = AF.AddKeyPicker
	AF.AddKeyPicker = function(self, Idx, Info)
		if not keyOf[Idx] then return oKey(self, Idx, Info) end
		local c = self.TextLabel
		local before = snapshot(c)
		local r = oKey(self, Idx, Info)
		hideNew(c, before)
		return r
	end

	local gears = {}
	local gearSpins = {} -- icon -> { busy = bool }
	local popup, popOwner, popConn, popCleanup
	local POP_W = 232
	local quad = Enum.EasingStyle.Quad
	local TURN = TweenInfo.new(0.7, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut)

	local function closePopup()
		if popCleanup then for _, f in ipairs(popCleanup) do pcall(f) end popCleanup = nil end
		local dying = popup
		if dying then
			Library.OpenedFrames[dying] = nil
			popup = nil
			local sc = dying:FindFirstChildOfClass("UIScale")
			if sc then
				local t = TweenService:Create(sc, TweenInfo.new(0.09, quad, Enum.EasingDirection.In), { Scale = 0.94 })
				t.Completed:Connect(function() dying:Destroy() end)
				t:Play()
			else
				dying:Destroy()
			end
		end
		if popConn then popConn:Disconnect(); popConn = nil end
		popOwner = nil
	end
	local function shown(o)
		while o and o:IsA("GuiObject") do
			if not o.Visible then return false end
			o = o.Parent
		end
		return true
	end
	local function valueText(o)
		if o.Multi then
			local t = {}
			for _, v in ipairs(o.Values) do if o.Value[v] then t[#t + 1] = v end end
			return #t > 0 and table.concat(t, ", ") or "--"
		end
		return o.Value ~= nil and tostring(o.Value) or "--"
	end
	local function pick(o, name)
		if o.Multi then
			local nt = {}
			for k, v in pairs(o.Value) do nt[k] = v end
			nt[name] = (not nt[name]) or nil
			o:SetValue(nt)
		else
			o:SetValue(name)
		end
		Library:AttemptSave()
	end

	local function openPopup(icon, g)
		closePopup()
		popOwner = icon
		popCleanup = {}
		local order = 0
		local function nxt() order += 1; return order end
		local closers = {} -- one dropdown open at a time
		local rowH = getgenv().EgosDevice == "Mobile" and 30 or 22

		local outer = Library:Create("Frame", {
			BackgroundColor3 = Color3.new(0, 0, 0), BorderColor3 = Color3.new(0, 0, 0),
			Size = UDim2.fromOffset(POP_W, 0), AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = Vector2.new(1, 0), ZIndex = 60, Active = true, Parent = Library.ScreenGui,
		})
		local scale = Instance.new("UIScale")
		scale.Scale = 0.94
		scale.Parent = outer
		TweenService:Create(scale, TweenInfo.new(0.16, quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()

		local inner = Library:Create("Frame", {
			BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor,
			BorderMode = Enum.BorderMode.Inset, Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 61, Parent = outer,
		})
		Library:Create("Frame", { BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 2), ZIndex = 63, Parent = outer })
		local layout = Library:Create("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder, Parent = inner })
		Library:Create("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 11),
			PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = inner })

		Library:CreateLabel({ Size = UDim2.new(1, 0, 0, 15), Text = g.title or "Settings", TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nxt(), ZIndex = 62, Parent = inner })

		-- one row: dim caption on the left, a compact control button on the right
		local function makeRow(captionText)
			local row = Library:Create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nxt(), ZIndex = 62, Parent = inner })
			Library:Create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
			local head = Library:Create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rowH),
				LayoutOrder = 1, ZIndex = 62, Parent = row })
			local cap = Library:CreateLabel({ Size = UDim2.new(1, -98, 1, 0), Text = captionText, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 63, Parent = head })
			cap.TextTransparency = 0.3
			local btn = Library:Create("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.fromOffset(94, rowH), BackgroundColor3 = Library.MainColor, BorderColor3 = Library.OutlineColor,
				AutoButtonColor = false, Font = Library.Font, TextSize = 13, TextColor3 = Library.FontColor,
				TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 63, Parent = head })
			Library:Create("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), Parent = btn })
			local lit = false
			btn.MouseEnter:Connect(function() btn.BorderColor3 = Library.AccentColor end)
			btn.MouseLeave:Connect(function() if not lit then btn.BorderColor3 = Library.OutlineColor end end)
			return row, btn, function(v)
				lit = v
				btn.BorderColor3 = v and Library.AccentColor or Library.OutlineColor
			end
		end

		-- keybind
		local ko = g.key and Options[g.key]
		if ko and getgenv().EgosDevice ~= "Mobile" then
			local _, kb, light = makeRow("Keybind")
			kb.Text = tostring(ko.Value)
			local listening, lc = false, nil
			table.insert(popCleanup, function() if lc then lc:Disconnect() end end)
			kb.Activated:Connect(function()
				if listening then return end
				listening = true
				kb.Text = "..."
				kb.TextColor3 = Library.AccentColor
				light(true)
				lc = UIS.InputBegan:Connect(function(i)
					local k
					if i.UserInputType == Enum.UserInputType.Keyboard then
						k = (i.KeyCode == Enum.KeyCode.Escape) and "None" or i.KeyCode.Name
					elseif i.UserInputType == Enum.UserInputType.MouseButton2 then k = "MB2"
					elseif i.UserInputType == Enum.UserInputType.MouseButton3 then k = "MB3"
					else return end
					lc:Disconnect(); lc = nil
					listening = false
					pcall(function() ko:SetValue({ k, ko.Mode or "Always" }) end)
					kb.Text = k
					kb.TextColor3 = Library.FontColor
					light(false)
					Library:AttemptSave()
				end)
			end)
		end

		-- dropdowns
		for _, id in ipairs(g.drops or {}) do
			local o = Options[id]
			if o then
				local row, btn, light = makeRow(DROPTEXT[id] or id)
				local count = #o.Values
				local fullH = math.min(count, 5) * rowH
				local list = Library:Create("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 0),
					CanvasSize = UDim2.fromOffset(0, count * rowH), ScrollBarThickness = 2, BorderSizePixel = 1,
					ScrollBarImageColor3 = Library.AccentColor, BackgroundColor3 = Library.MainColor,
					BorderColor3 = Library.OutlineColor, Visible = false, LayoutOrder = 2, ZIndex = 64, Parent = row })
				Library:Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

				local items = {}
				local function refresh()
					btn.Text = valueText(o)
					for name, it in pairs(items) do
						local on
						if o.Multi then on = o.Value[name] == true else on = (o.Value == name) end
						it.btn.TextColor3 = on and Library.AccentColor or Library.FontColor
						it.bar.Visible = on
					end
				end
				local isOpen = false
				local function setOpen(v)
					if v == isOpen then return end
					isOpen = v
					light(v)
					if v then
						list.Size = UDim2.new(1, 0, 0, 0)
						list.Visible = true
						TweenService:Create(list, TweenInfo.new(0.15, quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, fullH) }):Play()
					else
						local t = TweenService:Create(list, TweenInfo.new(0.1, quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, 0) })
						t.Completed:Connect(function() if not isOpen then list.Visible = false end end)
						t:Play()
					end
				end
				closers[#closers + 1] = function() setOpen(false) end

				for i, name in ipairs(o.Values) do
					local b = Library:Create("TextButton", { Size = UDim2.new(1, 0, 0, rowH), BackgroundColor3 = Library.AccentColor,
						BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false, Font = Library.Font, TextSize = 13,
						TextXAlignment = Enum.TextXAlignment.Left, Text = name, TextColor3 = Library.FontColor,
						LayoutOrder = i, ZIndex = 65, Parent = list })
					Library:Create("UIPadding", { PaddingLeft = UDim.new(0, 9), Parent = b })
					local bar = Library:Create("Frame", { BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0,
						Size = UDim2.new(0, 2, 1, 0), Position = UDim2.fromOffset(-9, 0), Visible = false, ZIndex = 66, Parent = b })
					b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.88 end)
					b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
					b.Activated:Connect(function()
						pick(o, name)
						if not o.Multi then setOpen(false) end
						refresh()
					end)
					items[name] = { btn = b, bar = bar }
				end
				btn.Activated:Connect(function()
					if not isOpen then for _, c in ipairs(closers) do c() end end
					setOpen(not isOpen)
				end)
				refresh()
			end
		end

		popup = outer
		Library.OpenedFrames[outer] = true
		local ap = icon.AbsolutePosition
		local scr = Library.ScreenGui.AbsoluteSize
		local px = math.clamp(ap.X + 14, POP_W + 4, math.max(scr.X - 4, POP_W + 4))
		outer.Position = UDim2.fromOffset(px, ap.Y + 18)
		task.defer(function()
			if popup ~= outer then return end
			local h = layout.AbsoluteContentSize.Y + 25
			if ap.Y + 18 + h > scr.Y - 4 then -- no room below: open upward
				outer.AnchorPoint = Vector2.new(1, 1)
				outer.Position = UDim2.fromOffset(px, math.max(ap.Y - 2, h + 4))
			end
		end)
		popConn = UIS.InputBegan:Connect(function(i)
			if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
			local function inside(o, pad)
				local p, a, z = i.Position, o.AbsolutePosition, o.AbsoluteSize
				return p.X >= a.X - pad and p.X <= a.X + z.X + pad and p.Y >= a.Y - pad and p.Y <= a.Y + z.Y + pad
			end
			if inside(outer, 0) or inside(icon, getgenv().EgosDevice == "Mobile" and 12 or 0) then return end
			closePopup()
		end)
	end

	-- Gear hover: one full 360 turn to the right, easing in and out. It ends exactly where it
	-- started (rotation reset to 0), and won't start another turn until this one has finished.
	local function turnGear(icon)
		local s = gearSpins[icon]
		if not s or s.busy then return end
		s.busy = true
		icon.Rotation = 0
		local t = TweenService:Create(icon, TURN, { Rotation = 360 })
		t.Completed:Connect(function()
			icon.Rotation = 0
			s.busy = false
		end)
		t:Play()
	end

	local function attachGear(t, g)
		local bg = Instance.new("Frame")
		bg.BackgroundColor3 = Library.MainColor
		bg.BorderSizePixel = 0
		bg.Size = UDim2.fromOffset(17, 17)
		bg.AnchorPoint = Vector2.new(0.5, 0.5)
		bg.Position = UDim2.fromScale(0.5, 0.5)
		bg.LayoutOrder = 100
		bg.ZIndex = 8
		bg.Parent = t.TextLabel
		local bgCorner = Instance.new("UICorner")
		bgCorner.CornerRadius = UDim.new(0, 4)
		bgCorner.Parent = bg
		pcall(function() Library:AddToRegistry(bg, { BackgroundColor3 = "MainColor" }) end)

		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = "rbxassetid://7734053495" -- lucide "settings"
		icon.ImageColor3 = Color3.new(1, 1, 1)
		icon.Size = UDim2.fromOffset(13, 13)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 9
		icon.Parent = bg
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.5, CREAM), ColorSequenceKeypoint.new(1, GOLD),
		})
		grad.Parent = icon
		gears[#gears + 1] = grad
		gearSpins[icon] = { busy = false }

		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.5, 0.5)
		hit.Size = getgenv().EgosDevice == "Mobile" and UDim2.fromOffset(36, 30) or UDim2.fromScale(1, 1)
		hit.ZIndex = 10
		hit.Parent = icon
		if getgenv().EgosDevice == "Mobile" then
			bg.Size = UDim2.fromOffset(22, 22)
			icon.Size = UDim2.fromOffset(17, 17)
		end
		hit.MouseEnter:Connect(function()
			turnGear(icon)
			TweenService:Create(bg, TweenInfo.new(0.15, quad, Enum.EasingDirection.Out), { BackgroundColor3 = Library.OutlineColor }):Play()
		end)
		hit.MouseLeave:Connect(function()
			TweenService:Create(bg, TweenInfo.new(0.2, quad, Enum.EasingDirection.Out), { BackgroundColor3 = Library.MainColor }):Play()
		end)
		hit.Activated:Connect(function()
			if popup and popOwner == icon then closePopup() else openPopup(icon, g) end
		end)
	end

	local oTog = GF.AddToggle
	GF.AddToggle = function(self, Idx, Info)
		local t = oTog(self, Idx, Info)
		local g = GEAR[Idx]
		if g and t and t.TextLabel then pcall(attachGear, t, g) end
		return t
	end

	local shimmerAcc = 0
	Library:GiveSignal(RunService.RenderStepped:Connect(function(dt)
		local holder = Window.Holder
		if popup then
			if (holder and not holder.Visible) or (popOwner and not shown(popOwner)) then closePopup() end
		end
		-- the gold shimmer: 30 updates/second, and nothing at all while the menu is closed
		shimmerAcc += dt
		if shimmerAcc < 1 / 30 then return end
		shimmerAcc = 0
		if not (holder and holder.Visible) then return end
		local off = Vector2.new(((os.clock() * 0.35) % 2) - 1, 0)
		for _, gr in ipairs(gears) do if gr.Parent then gr.Offset = off end end
		if Window.IconGrads then
			for _, gr in ipairs(Window.IconGrads) do if gr.Parent then gr.Offset = off end end
		end
	end))
end)()

----------------------------------------------------------------
-- LOGO OVERLAY: downloads the Egos PNG once (Egos/logo.png) and fades it in over the menu
-- while the window is being dragged, then fades it out shortly after you let go.
----------------------------------------------------------------
;(function()
	local URL = "https://github.com/tripledoggg/KaliLoader/raw/refs/heads/main/Scripts/hoodcustoms/EgosLogo"
	local DIR, PATH = "Egos", "Egos/logo_drag_v2.png"
	local function validPng(d) return type(d) == "string" and #d > 100 and d:sub(1, 4) == "\137PNG" end

	-- returns path on success, or nil + reason. An existing valid file is never downloaded again.
	local function ensureLogo()
		if not (writefile and isfile and readfile) then return nil, "executor has no file functions" end
		pcall(function()
			if makefolder and isfolder and not isfolder(DIR) then makefolder(DIR) end
		end)
		local okE, exists = pcall(isfile, PATH)
		if okE and exists then
			local okR, data = pcall(readfile, PATH)
			if okR and validPng(data) then return PATH end -- already downloaded
			-- file exists but is corrupt/empty: fall through and fetch it again
		end
		local okG, data = pcall(function() return game:HttpGet(URL) end)
		if not okG then return nil, "download failed: " .. tostring(data) end
		if not validPng(data) then return nil, "downloaded data is not a PNG" end
		local okW, err = pcall(writefile, PATH, data)
		if not okW then return nil, "writefile failed: " .. tostring(err) end
		return PATH
	end

	local holder = Window.Holder
	if not holder then return end
	-- Shared logo overlay: every panel (menu, ESP preview, music panel) gets its own copy, built by
	-- L.make(host), so they all look the same when they move. L.on is the Settings toggle.
	local L = { on = true, asset = nil, list = {}, followers = {} }
	Window.Logo = L
	local EASE_IN  = TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local EASE_OUT = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local EASE_SCALE = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function play(inst, info, props) TweenService:Create(inst, info, props):Play() end

	L.make = function(host)
		-- Child of the panel itself: it moves with it for free, and is fully opaque at the peak.
		local overlay = Library:Create("Frame", {
			BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1), Visible = false, Active = false, ZIndex = 300, Parent = host,
		})
		local grad = Library:Create("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 37, 43)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(27, 26, 31)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 35, 30)),
			}),
			Rotation = 125, Parent = overlay,
		})
		local img = Library:Create("ImageLabel", {
			BackgroundTransparency = 1, ImageTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.9, 0.9),
			ScaleType = Enum.ScaleType.Fit, ZIndex = 301, Parent = overlay,
		})
		local scale = Instance.new("UIScale")
		scale.Scale = 0.94
		scale.Parent = img
		local o = { img = img }
		local shown, lastMove, outTween = false, 0, nil
		local driftA = TweenService:Create(grad, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.35, 0) })
		local driftB = TweenService:Create(grad, TweenInfo.new(7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 165 })
		local function driftStart()
			grad.Offset, grad.Rotation = Vector2.new(-0.35, 0), 125
			driftA:Play(); driftB:Play()
		end
		local function driftStop() driftA:Cancel(); driftB:Cancel() end

		local function idleWatch()
			task.spawn(function()
				while alive and shown do
					task.wait(0.05)
					if os.clock() - lastMove > 0.15 and not Library:Held() then
						break
					end
				end
				if not shown then return end
				shown = false
				play(img, EASE_OUT, { ImageTransparency = 1 })
				play(scale, EASE_OUT, { Scale = 0.94 })
				local t = TweenService:Create(overlay, EASE_OUT, { BackgroundTransparency = 1 })
				outTween = t
				t.Completed:Connect(function()
					if outTween == t and not shown then overlay.Visible = false; driftStop() end
				end)
				t:Play()
			end)
		end
		local function fadeIn()
			shown = true
			if outTween then outTween:Cancel(); outTween = nil end
			overlay.Visible = true
			driftStart()
			play(overlay, EASE_IN, { BackgroundTransparency = 0 })
			play(img, EASE_IN, { ImageTransparency = 0 })
			play(scale, EASE_SCALE, { Scale = 1 })
			idleWatch()
		end
		-- call this whenever the panel moves
		o.ping = function()
			if not (L.on and L.asset) then return end
			lastMove = os.clock()
			if not shown then fadeIn() end
		end
		o.reset = function()
			if shown then return end
			overlay.Visible = false
			driftStop()
			overlay.BackgroundTransparency, img.ImageTransparency = 1, 1
			scale.Scale = 0.94
		end
		o.hide = function() shown = false; o.reset() end
		if L.asset then img.Image = L.asset end
		table.insert(L.list, o)
		return o
	end

	local mainO = L.make(holder)

	task.spawn(function()
		local path, err = ensureLogo()
		if not path then notify("Logo: " .. tostring(err)); warn("[Egos] logo: " .. tostring(err)); return end
		if type(getcustomasset) ~= "function" then notify("Logo: getcustomasset unavailable"); return end
		local ok, asset = pcall(getcustomasset, path)
		if not (ok and asset) then notify("Logo: asset loading failed"); return end
		for _, o in ipairs(L.list) do o.img.Image = asset end
		pcall(function() game:GetService("ContentProvider"):PreloadAsync({ mainO.img }) end) -- no hitch on the first drag
		L.asset = asset
	end)

	-- the menu only ever changes Position while it is being dragged: this handler just stamps a time
	connect(holder:GetPropertyChangedSignal("Position"), function()
		mainO.ping()
		for _, f in ipairs(L.followers) do pcall(f) end -- panels docked to the menu move with it
	end)
	connect(holder:GetPropertyChangedSignal("Visible"), function()
		-- LinoriaLib's open/close fade tweens every descendant of the window, so put the overlay back
		-- to hidden both when the menu closes and once the open fade has finished
		if not holder.Visible then mainO.hide() else mainO.reset() end
		if holder.Visible then task.delay(0.35, function() if holder.Visible then mainO.reset() end end) end
	end)
end)()

local function indexOf(list, name)
	for i, v in ipairs(list) do if v == name then return i end end
	return 1
end

----------------------------------------------------------------
-- OWN BINDING SYSTEM (Toggle / Hold / Always) -- fully self-contained.
----------------------------------------------------------------
local MODES = { "Toggle", "Hold", "Always" }
local bindings = {}

local MOUSE_ALIASES = {
	mb1 = Enum.UserInputType.MouseButton1, m1 = Enum.UserInputType.MouseButton1, mousebutton1 = Enum.UserInputType.MouseButton1,
	mb2 = Enum.UserInputType.MouseButton2, m2 = Enum.UserInputType.MouseButton2, mousebutton2 = Enum.UserInputType.MouseButton2,
	mb3 = Enum.UserInputType.MouseButton3, m3 = Enum.UserInputType.MouseButton3, mousebutton3 = Enum.UserInputType.MouseButton3,
}

local function parseKey(v)
	if v == nil or type(v) == "boolean" or type(v) == "number" then return nil, false end
	if typeof(v) == "EnumItem" then
		if v.EnumType == Enum.KeyCode then
			if v == Enum.KeyCode.Unknown then return nil, true end
			return { kc = v }, false
		elseif v.EnumType == Enum.UserInputType then
			if v == Enum.UserInputType.MouseButton1 or v == Enum.UserInputType.MouseButton2 or v == Enum.UserInputType.MouseButton3 then
				return { ut = v }, false
			end
		end
		return nil, false
	end
	if type(v) == "table" then
		for _, k in ipairs({ "Key", "key", "KeyCode", "keycode", "Keycode", 1 }) do
			if v[k] ~= nil then
				local spec, clear = parseKey(v[k])
				if spec or clear then return spec, clear end
			end
		end
		return nil, false
	end
	if type(v) ~= "string" then return nil, false end
	local s = v:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^Enum%.KeyCode%.", ""):gsub("^Enum%.UserInputType%.", "")
	local low = s:lower()
	if low == "" or low == "none" or low == "nil" or low == "unbound" then return nil, true end
	if MOUSE_ALIASES[low] then return { ut = MOUSE_ALIASES[low] }, false end
	local ok, kc = pcall(function() return Enum.KeyCode[s] end)
	if ok and kc then return { kc = kc }, false end
	return nil, false
end

local function specMatches(spec, input)
	if not spec then return false end
	if spec.kc then
		return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == spec.kc
	end
	return input.UserInputType == spec.ut
end

local function specDown(spec)
	if not spec then return false end
	if spec.kc then return UIS:IsKeyDown(spec.kc) end
	return UIS:IsMouseButtonPressed(spec.ut)
end

-- Chat check: true while typing in chat or any text box (switch in Settings -> Menu)
getgenv().EgosTyping = function()
	local t = getgenv().Toggles
	if t and t.chat_check and not t.chat_check.Value then return false end
	if game:GetService("UserInputService"):GetFocusedTextBox() then return true end
	local ok, focused = pcall(function()
		return game:GetService("TextChatService").ChatInputBarConfiguration.IsFocused
	end)
	return ok and focused == true
end

local function newBinding(defaultKey, defaultMode, pickerId)
	local b = {
		key = (parseKey(defaultKey)),
		mode = (defaultMode == "Hold" or defaultMode == "Always") and defaultMode or "Toggle",
		enabled = false,
		latched = true,
		picker = pickerId,
		lastSig = nil,
	}
	function b:SetKey(v)
		local spec, clear = parseKey(v)
		if spec then self.key = spec
		elseif clear then self.key = nil end
	end
	function b:SetMode(m)
		if m ~= "Toggle" and m ~= "Hold" and m ~= "Always" then return end
		self.mode = m
	end
	function b:SetEnabled(v)
		v = v == true
		if v and not self.enabled then self.latched = true end
		self.enabled = v
	end
	function b:IsActive()
		if not self.enabled then return false end
		if not self.ignoreChat and getgenv().EgosTyping() then return false end
		if getgenv().EgosDevice == "Mobile" then
			if self.mode == "Always" then return true end
			if self.mode == "Hold" then return self.held == true end
			return self.latched
		end
		if self.mode == "Always" or not self.key then return true end
		if self.mode == "Hold" then
			return UIS:GetFocusedTextBox() == nil and specDown(self.key)
		end
		return self.latched
	end
	table.insert(bindings, b)
	return b
end

connect(UIS.InputBegan, function(input, gp)
	if UIS:GetFocusedTextBox() then return end
	for _, b in ipairs(bindings) do
		pcall(function()
			if b.enabled and b.mode == "Toggle" and specMatches(b.key, input) then
				if b.key.ut and gp then return end
				b.latched = not b.latched
			end
		end)
	end
end)

local bindAcc = 0
connect(RunService.Heartbeat, function(dt)
	bindAcc += dt
	if bindAcc < 0.1 then return end
	bindAcc = 0
	for _, b in ipairs(bindings) do
		if b.picker then
			local o = Options[b.picker]
			if o and o.Value ~= nil then
				local sig = tostring(o.Value)
				if b.lastSig ~= sig then
					b.lastSig = sig
					b:SetKey(o.Value)
				end
			end
		end
	end
end)

----------------------------------------------------------------
-- SHARED GAME HELPERS
----------------------------------------------------------------
local GUN_KINDS = { { "db", "doublebarrel" }, { "tac", "tacticalshotgun" }, { "rev", "revolver" }, { "smg", "smg" } }
local function GunKind(name)
	if type(name) ~= "string" then return nil end
	local n = name:lower():gsub("[^%w]", "")
	for _, e in ipairs(GUN_KINDS) do
		if n == e[2] or ((e[1] == "db" or e[1] == "tac" or e[1] == "rev") and n:find(e[2], 1, true)) then return e[1] end
	end
	return nil
end
-- "Dead" for every Dead Check in the script: zero health, or a knocked / downed state. Da Hood style
-- games keep a knocked player alive with BodyEffects.K.O set, other games use similar flags (a
-- BoolValue under BodyEffects, or an attribute on the character), so all the common ones count.
local KNOCK_FLAGS = { "K.O", "KO", "Knocked", "KnockedOut", "Downed", "Down", "Dead" }
local function isDead(p)
	local char = p.Character
	if not char then return true end
	local hum = char:FindFirstChildWhichIsA("Humanoid")
	if not hum or hum.Health <= 0 then return true end
	local be = char:FindFirstChild("BodyEffects")
	for _, name in ipairs(KNOCK_FLAGS) do
		local v = be and be:FindFirstChild(name)
		if v and v:IsA("BoolValue") and v.Value then return true end
		local a = char:GetAttribute(name)
		if a == true then return true end
	end
	return false
end
local isGrabbed
do
	-- Cached for 0.2s per character: the recursive GRABBING_CONSTRAINT search is expensive and this
	-- gets asked about every player many times a second.
	local cache = setmetatable({}, { __mode = "k" })
	isGrabbed = function(char)
		if not char then return false end
		local now = os.clock()
		local c = cache[char]
		if c and now - c.t < 0.2 then return c.v end
		local v
		local be = char:FindFirstChild("BodyEffects")
		local g = be and be:FindFirstChild("Grabbed")
		if g and g:IsA("BoolValue") and g.Value == true then
			v = true
		else
			v = char:FindFirstChild("GRABBING_CONSTRAINT", true) ~= nil
		end
		if c then c.t, c.v = now, v else cache[char] = { t = now, v = v } end
		return v
	end
end
local function getCrewId(player)
	local df   = player:FindFirstChild("DataFolder")
	local info = df and df:FindFirstChild("Information")
	local crew = info and info:FindFirstChild("Crew")
	if not crew then return nil end
	return crew.Value ~= "" and crew.Value or nil
end
local function sameCrew(player)
	local a, b = getCrewId(LP), getCrewId(player)
	if not a or not b then return false end
	return a == b
end
local PART_NAMES = {
	"HumanoidRootPart", "Head", "UpperTorso", "LowerTorso", "Torso",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
	"Left Arm", "Right Arm", "Left Leg", "Right Leg",
}
local SILENT_PART_NAMES = { "Closest", table.unpack(PART_NAMES) }
local sendAim
do
	local ev
	sendAim = function(pos)
		if not (ev and ev.Parent) then ev = RS:FindFirstChild("MainEvent") end
		if ev then pcall(ev.FireServer, ev, "UpdateMousePos", pos) end
	end
end
local function holdingGun()
	local ch = LP.Character
	return ch ~= nil and ch:FindFirstChildOfClass("Tool") ~= nil
end
local function localRootPos()
	local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function updateRayParams()
	if LP.Character then rayParams.FilterDescendantsInstances = { LP.Character } end
end
connect(LP.CharacterAdded, function() task.wait(); updateRayParams() end)
updateRayParams()
local visParams = RaycastParams.new()
visParams.FilterType = Enum.RaycastFilterType.Exclude
local function visibleFrom(origin, part, char)
	visParams.FilterDescendantsInstances = { LP.Character, char }
	return workspace:Raycast(origin, part.Position - origin, visParams) == nil
end

-- Shows `builder`'s controls only while every dependency holds. A dependency is a toggle id
-- (must be on) or { id, false } (must be off). Uses LinoriaLib's dependency boxes; if this
-- Linoria build doesn't have them the controls are simply always shown.
local function dependsOn(groupbox, deps, builder)
	if type(groupbox.AddDependencyBox) ~= "function" then
		builder(groupbox)
		return
	end
	local box = groupbox:AddDependencyBox()
	builder(box)
	local list = {}
	for _, d in ipairs(deps) do
		if type(d) == "table" then
			list[#list + 1] = { Toggles[d[1]], d[2] }
		else
			list[#list + 1] = { Toggles[d], true }
		end
	end
	box:SetupDependencies(list)
end

-- When a parent toggle goes off its child toggles go off too (they're hidden by then, and they
-- must not stay "on" behind the scenes).
local function clearChildren(...)
	for _, id in ipairs({ ... }) do
		local tg = Toggles[id]
		if tg and tg.Value then pcall(function() tg:SetValue(false) end) end
	end
end

-- Target velocity measured from how the target's position actually changes. Reading
-- AssemblyLinearVelocity is unreliable: anti-lock/desync spoofs it, which is what broke
-- prediction. Samples only count when the position really moved, so network update cadence
-- doesn't make it jitter.
local velTrack = setmetatable({}, { __mode = "k" })
local function measuredVel(p, root)
	local now = os.clock()
	local pos = root.Position
	local s = velTrack[p]
	if not s then
		velTrack[p] = { pos = pos, t = now, vel = Vector3.zero }
		return Vector3.zero
	end
	if (pos - s.pos).Magnitude > 0.001 then
		local el = now - s.t
		if el > 0.004 then
			local inst = (pos - s.pos) / el
			if inst.Magnitude < 300 then s.vel = s.vel:Lerp(inst, 0.6) else s.vel = Vector3.zero end
			s.pos, s.t = pos, now
		end
	elseif now - s.t > 0.2 then
		s.vel = s.vel * 0.8
	end
	return s.vel
end

-- Player List state. Settings are keyed by UserId so they survive switching players and a
-- player leaving/rejoining. Features: aim, trig, silent, esp, view (aimview).
--  * Blacklist : "only go after them". For a feature, once any blacklisted player is in the
--                server, that feature ONLY works on blacklisted players. "Applies to" picks the
--                features; with nothing ticked, every feature applies.
--  * Whitelist : "never touch them". Whitelisted players are skipped by the ticked features
--                (all of them start ticked when you turn it on).
-- A player can't be both. plAllowed(p, feature) is what every feature asks.
local PL_FEATURES = {
	{ key = "aim", text = "Aimbot" }, { key = "trig", text = "Triggerbot" },
	{ key = "silent", text = "Silent Aim" }, { key = "esp", text = "ESP" }, { key = "view", text = "Aimview" },
}
local PL = { cfg = {}, bl = { aim = 0, trig = 0, silent = 0, esp = 0, view = 0 }, selected = nil,
	perm = { white = {}, black = {} }, permInfo = {} } -- perm lists: UserId -> true, saved to a file
-- Perm whitelist/blacklist "Applies to" (right-click a perm row): which features that entry
-- covers, per-uid, stored in PL.permInfo[uid].applies. Default is every feature on, for both
-- lists, same as a fresh regular Whitelist's "everything ticked to start".
local function permDefaultApplies()
	local t = {}
	for _, f in ipairs(PL_FEATURES) do t[f.key] = true end
	return t
end
local function plCfg(uid)
	local c = PL.cfg[uid]
	if not c then
		c = { black = false, white = false, view = false, bl = {}, wl = {}, blAny = false }
		PL.cfg[uid] = c
	end
	return c
end
-- Counts, per feature, how many blacklisted players currently in the server apply to it. Only
-- players actually in the server count, so someone who left can't leave a feature stuck on nobody.
local function plRecount()
	for _, f in ipairs(PL_FEATURES) do PL.bl[f.key] = 0 end
	for uid, c in pairs(PL.cfg) do
		if c.black then
			local pl = Players:GetPlayerByUserId(uid)
			if pl and pl.Parent == Players then
				for _, f in ipairs(PL_FEATURES) do
					if c.bl[f.key] or not c.blAny then PL.bl[f.key] += 1 end
				end
			end
		end
	end
	for uid in pairs(PL.perm.black) do -- perm blacklist: only for the features its own Applies to covers
		local pl = Players:GetPlayerByUserId(uid)
		if pl and pl.Parent == Players then
			local ap = PL.permInfo[uid] and PL.permInfo[uid].applies
			for _, f in ipairs(PL_FEATURES) do
				if not ap or ap[f.key] then PL.bl[f.key] += 1 end
			end
		end
	end
end
local function plAllowed(p, feat)
	local uid = p.UserId
	local ap = PL.permInfo[uid] and PL.permInfo[uid].applies
	if PL.perm.white[uid] and (not ap or ap[feat]) then return false end -- perm whitelist: skipped for the features it applies to
	local c = PL.cfg[uid]
	if c and c.white and c.wl[feat] then return false end
	if PL.bl[feat] > 0 then
		if PL.perm.black[uid] and (not ap or ap[feat]) then return true end
		return c ~= nil and c.black == true and (c.bl[feat] == true or not c.blAny)
	end
	return true
end

-- Perm lists: saved to Egos/permlist.json (when the executor has file access) and applied by
-- UserId, so they work even before the player joins.
local PERM_FILE = "Egos/permlist.json"
local function permSave()
	pcall(function()
		if not (writefile and isfolder and makefolder) then return end
		if not isfolder("Egos") then makefolder("Egos") end
		local out = { white = {}, black = {} }
		for kind in pairs(out) do
			for uid in pairs(PL.perm[kind]) do
				local i = PL.permInfo[uid] or {}
				out[kind][#out[kind] + 1] = { id = uid, name = i.name, display = i.display, applies = i.applies }
			end
		end
		writefile(PERM_FILE, game:GetService("HttpService"):JSONEncode(out))
	end)
end
local function permLoad()
	pcall(function()
		if not (readfile and isfile and isfile(PERM_FILE)) then return end
		local data = game:GetService("HttpService"):JSONDecode(readfile(PERM_FILE))
		for _, kind in ipairs({ "white", "black" }) do
			for _, e in ipairs(data[kind] or {}) do
				if type(e.id) == "number" then
					PL.perm[kind][e.id] = true
					local applies = type(e.applies) == "table" and e.applies or permDefaultApplies()
					if e.name then
						PL.permInfo[e.id] = { name = e.name, display = e.display or e.name, applies = applies }
					else
						PL.permInfo[e.id] = { applies = applies } -- name/display get filled in by permRows()'s lazy lookup
					end
				end
			end
		end
	end)
end
-- Adding to one list removes the player from the other. Applies carries over if it already had
-- one (re-adding / switching lists); otherwise it starts with everything on.
local function permAdd(kind, uid, name, display)
	PL.perm[kind == "white" and "black" or "white"][uid] = nil
	PL.perm[kind][uid] = true
	local prev = PL.permInfo[uid]
	PL.permInfo[uid] = { name = name, display = display, applies = (prev and prev.applies) or permDefaultApplies() }
	permSave()
	plRecount()
	if PL.permChanged then PL.permChanged() end
end
local function permRemove(kind, uid)
	PL.perm[kind][uid] = nil
	permSave()
	plRecount()
	if PL.permChanged then PL.permChanged() end
end
permLoad()
plRecount()

----------------------------------------------------------------
-- ====================  LEGITBOT TAB  ===========================
----------------------------------------------------------------
local Trig = {
	dead = false, afterkillOn = false, afterkill = 150, crew = false, weapon = false, ff = false, ffDelay = 0, wall = false,
	hitFull = true, hitSet = {},
	dynrange = false, maxrange = 1000, shotrange = 150, smgrange = 1000,
	delay = 0, dyn = false, dmin = 10, dmax = 30,
	rapid = false, rapiddelay = 10,
}
local Aim = {
	method = "Camera", part = "HumanoidRootPart", aimmode = "Legit",
	dead = false, crew = false, wall = false,
	smooth = 40, adapt = false, ease = "Linear", easedir = "Out", visfov = false,
	fov = 180, pred = 0, jitter = 0,
	resolver = false, resall = false,
	range = 2000, weapon = false,
	instantwall = false, walldelay = 150, sticky = false,
	veldelayOn = false, veldelay = 50, airOnly = false,
}
local Silent = {
	part = "Closest", wall = false, hit = 100, force = true, showfov = false,
	range = 2000, weapon = false,
	sync = false, sticky = false, ignoreAir = false,
	fovSize = 150, radius = 150, dynFov = false, fovMin = 50, fovMax = 250, dynSpeed = 30,
	pred = false, predX = 40, predY = 20, predJump = 30, predFall = 30, velCheck = false, velSens = 50,
	deadCheck = false, grabCheck = false, ffCheck = false, ignoreHRP = false,
	syncTrig = false, target = nil, -- target = the player silent aim currently has in its FOV
	hbx = { enabled = false, visualize = false, x = 0, y = 0, z = 0, color = GOLD },
}

local TrigBind   = newBinding("None", "Toggle", "trig_key")
local AimBind    = newBinding("None", "Toggle", "aim_key")
local SilentBind = newBinding("None", "Toggle", "silent_key")
-- ESP master: same own-binding system and Mode dropdown as Triggerbot / Aimbot / Silent Aim
-- (no LinoriaLib calls on keypress, so no lag).
local EspBind = newBinding("None", "Toggle", "esp_key")
EspBind.ignoreChat = true -- visuals stay on while you type

-- Forward-declared: the actual FOV ring UIStrokes are created further down (with the rest of the
-- FOV GUI), but the color pickers that control them are built here with the rest of the Legitbot
-- UI. Both color picker callbacks only run on user interaction (or a config load, which happens at
-- the very end of the script), so by the time either fires these are already assigned.
local fovStroke, silentFovStroke

local function addKey(toggle, id, default)
	toggle:AddKeyPicker(id, {
		Default = default or "None",
		SyncToggleState = false,
		Mode = "Always",
		NoUI = true,
		Text = "Key",
	})
end

build("Legitbot", function()
	local tabbox = LegitbotTab:AddLeftTabbox()
	local aimSec  = tabbox:AddTab("Aimbot")
	local trigSec = tabbox:AddTab("Triggerbot")

	-- Section titles inside a tab: a divider line plus a heading label.
	local function divider(box)
		pcall(function() box:AddDivider() end)
	end
	local function heading(box, title)
		divider(box)
		box:AddLabel(title)
	end

	----------------------------------------------------------------
	-- TRIGGERBOT
	----------------------------------------------------------------
	addKey(trigSec:AddToggle("trig_enabled", { Text = "Enabled", Default = false,
		Callback = function(v) TrigBind:SetEnabled(v) end }), "trig_key", "None")
	trigSec:AddDropdown("trig_mode", { Text = "Mode", Values = MODES, Default = indexOf(MODES, "Toggle"),
		Callback = function(v) TrigBind:SetMode(v) end })
	trigSec:AddDropdown("trig_hitpart", { Text = "Hit Part", Values = { "Full Hitbox", "Head", "Torso", "Arms", "Legs" },
		Default = 1, Multi = true,
		Callback = function(set)
			Trig.hitSet = {}
			local any = false
			for name, on in pairs(set or {}) do
				if on then Trig.hitSet[name] = true; any = true end
			end
			Trig.hitFull = (not any) or Trig.hitSet["Full Hitbox"] == true
		end })

	heading(trigSec, "Target Checks")
	trigSec:AddToggle("trig_dead", { Text = "Dead Check", Default = false, Callback = function(v) Trig.dead = v end })
	trigSec:AddToggle("trig_crew", { Text = "Crew Check", Default = false, Callback = function(v) Trig.crew = v end })
	trigSec:AddToggle("trig_weapon", { Text = "Weapon Check", Default = false, Callback = function(v) Trig.weapon = v end })
	trigSec:AddToggle("trig_ff", { Text = "Forcefield Check", Default = false, Callback = function(v) Trig.ff = v end })
	dependsOn(trigSec, { "trig_ff" }, function(box)
		box:AddSlider("trig_ffdelay", { Text = "Reaction Delay", Default = 0, Min = 0, Max = 200, Rounding = 0, Suffix = "ms",
			Callback = function(v) Trig.ffDelay = math.clamp(v, 0, 200) end })
	end)
	trigSec:AddToggle("trig_wall", { Text = "Wall Check", Default = false,
		Callback = function(v) Trig.wall = v end })

	divider(trigSec)
	trigSec:AddToggle("trig_afterkill_on", { Text = "Shoot After Kill", Default = false,
		Callback = function(v) Trig.afterkillOn = v end })
	dependsOn(trigSec, { "trig_afterkill_on" }, function(box)
		box:AddSlider("trig_afterkill", { Text = "Shoot After Kill Time", Default = 150, Min = 0, Max = 500, Rounding = 0,
			Suffix = "ms", Callback = function(v) Trig.afterkill = v end })
	end)

	heading(trigSec, "Range Settings")
	trigSec:AddToggle("trig_dynrange", { Text = "Dynamic Range", Default = false,
		Callback = function(v) Trig.dynrange = v end })
	trigSec:AddSlider("trig_maxrange", { Text = "Max Range", Default = 1000, Min = 0, Max = 2000, Rounding = 0,
		Callback = function(v) Trig.maxrange = v end })
	trigSec:AddSlider("trig_shotrange", { Text = "Shotgun Range", Default = 150, Min = 0, Max = 1000, Rounding = 0,
		Callback = function(v) Trig.shotrange = v end })
	trigSec:AddSlider("trig_smgrange", { Text = "SMG/Rev Range", Default = 1000, Min = 0, Max = 2000, Rounding = 0,
		Callback = function(v) Trig.smgrange = v end })

	heading(trigSec, "Click Delay")
	trigSec:AddSlider("trig_delay", { Text = "Delay", Default = 0, Min = 0, Max = 300, Rounding = 0, Suffix = "ms",
		Callback = function(v) Trig.delay = v end })
	trigSec:AddToggle("trig_dyn", { Text = "Dynamic Delay", Default = false,
		Callback = function(v) Trig.dyn = v end })
	dependsOn(trigSec, { "trig_dyn" }, function(box)
		box:AddSlider("trig_dmin", { Text = "Delay Minimum", Default = 10, Min = 0, Max = 300, Rounding = 0, Suffix = "ms",
			Callback = function(v) Trig.dmin = v end })
		box:AddSlider("trig_dmax", { Text = "Delay Maximum", Default = 30, Min = 0, Max = 300, Rounding = 0, Suffix = "ms",
			Callback = function(v) Trig.dmax = v end })
	end)

	----------------------------------------------------------------
	-- AIMBOT
	----------------------------------------------------------------
	addKey(aimSec:AddToggle("aim_enabled", { Text = "Enabled", Default = false,
		Callback = function(v) AimBind:SetEnabled(v) end }), "aim_key", "None")
	aimSec:AddDropdown("aim_mode", { Text = "Mode", Values = MODES, Default = indexOf(MODES, "Toggle"),
		Callback = function(v) AimBind:SetMode(v) end })
	aimSec:AddDropdown("aim_method", { Text = "Method", Values = { "Camera", "Mouse" }, Default = 1,
		Callback = function(v) Aim.method = v end })
	aimSec:AddDropdown("aim_part", { Text = "Lock Part", Values = { "HumanoidRootPart", "Head", "Torso", "Closest part" },
		Default = 1, Callback = function(v) Aim.part = v end })
	aimSec:AddDropdown("aim_aimmode", { Text = "Aim Mode", Values = { "Legit", "Blatant" }, Default = 1,
		Callback = function(v) Aim.aimmode = v end })
	aimSec:AddToggle("aim_sticky", { Text = "Sticky Aim", Default = false,
		Callback = function(v) Aim.sticky = v end })

	heading(aimSec, "Target Settings")
	aimSec:AddSlider("aim_range", { Text = "Range", Default = 2000, Min = 0, Max = 2000, Rounding = 0, Suffix = " studs",
		Callback = function(v) Aim.range = v end })
	aimSec:AddToggle("aim_dead", { Text = "Dead Check", Default = false, Callback = function(v) Aim.dead = v end })
	aimSec:AddToggle("aim_crew", { Text = "Crew Check", Default = false, Callback = function(v) Aim.crew = v end })
	aimSec:AddToggle("aim_weapon", { Text = "Weapon Check", Default = false,
		Callback = function(v) Aim.weapon = v end })
	-- Wall Check drops a hidden target after a delay. "Instant Wall Check" (only shown while Wall
	-- Check is on) drops them the instant the ray to them hits anything else. The delay slider is
	-- only shown while Wall Check is on and Instant is off.
	aimSec:AddToggle("aim_wall", { Text = "Wall Check", Default = false,
		Callback = function(v) Aim.wall = v; if not v then clearChildren("aim_instantwall") end end })
	dependsOn(aimSec, { "aim_wall" }, function(box)
		box:AddToggle("aim_instantwall", { Text = "Instant Wall Check", Default = false,
			Callback = function(v) Aim.instantwall = v end })
	end)
	dependsOn(aimSec, { "aim_wall", { "aim_instantwall", false } }, function(box)
		box:AddSlider("aim_walldelay", { Text = "Wall Check Delay", Default = 150, Min = 0, Max = 500, Rounding = 0, Suffix = "ms",
			Callback = function(v) Aim.walldelay = v end })
	end)

	heading(aimSec, "Smoothing")
	aimSec:AddSlider("aim_smooth", { Text = "Smoothness", Default = 40, Min = 0, Max = 99, Rounding = 0,
		Callback = function(v) Aim.smooth = v end })
	aimSec:AddToggle("aim_adapt", { Text = "Adaptive", Default = false,
		Callback = function(v) Aim.adapt = v end })
	aimSec:AddDropdown("aim_ease", { Text = "Easing Style",
		Values = { "Linear", "Sine", "Quad", "Cubic", "Quart", "Quint", "Expo", "Circ", "Back", "Bounce", "Elastic" }, Default = 1,
		Callback = function(v) Aim.ease = v end })
	local easeDirs = { "In", "Out", "InOut" }
	aimSec:AddDropdown("aim_easedir", { Text = "Easing Direction", Values = easeDirs, Default = indexOf(easeDirs, "Out"),
		Callback = function(v) Aim.easedir = v end })
	aimSec:AddToggle("aim_veldelay_enabled", { Text = "Velocity Delay", Default = false,
		Callback = function(v) Aim.veldelayOn = v; if not v then clearChildren("aim_aironly") end end })
	dependsOn(aimSec, { "aim_veldelay_enabled" }, function(box)
		box:AddSlider("aim_veldelay", { Text = "Velocity Delay Amount", Default = 50, Min = 0, Max = 300, Rounding = 0, Suffix = "ms",
			Callback = function(v) Aim.veldelay = math.clamp(v, 0, 300) end })
		box:AddToggle("aim_aironly", { Text = "Only Air Velocity", Default = false,
			Callback = function(v) Aim.airOnly = v end })
	end)

	heading(aimSec, "FOV Settings")
	aimSec:AddToggle("aim_visfov", { Text = "Visualize FOV", Default = false, Callback = function(v) Aim.visfov = v end })
		:AddColorPicker("aim_fov_color", { Default = GOLD, Title = "FOV Color",
			Callback = function(c) if fovStroke then fovStroke.Color = c end end })
	aimSec:AddSlider("aim_fov", { Text = "FOV", Default = 180, Min = 0, Max = 180, Rounding = 0,
		Callback = function(v) Aim.fov = v end })

	divider(aimSec)
	aimSec:AddSlider("aim_pred", { Text = "Prediction", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
		Callback = function(v) Aim.pred = v / 100 end })

	divider(aimSec)
	aimSec:AddSlider("aim_jitter", { Text = "Jitter", Default = 0, Min = 0, Max = 5, Rounding = 0,
		Callback = function(v) Aim.jitter = v end })

	divider(aimSec)
	aimSec:AddToggle("aim_resolver", { Text = "Resolver", Default = false,
		Callback = function(v) Aim.resolver = v; if not v then clearChildren("aim_resall") end end })
	dependsOn(aimSec, { "aim_resolver" }, function(box)
		box:AddToggle("aim_resall", { Text = "Resolve All Players", Default = false,
			Callback = function(v) Aim.resall = v end })
	end)

	----------------------------------------------------------------
	-- SILENT AIM UI
	----------------------------------------------------------------
	if SILENT_BLOCKED then
		local blocked = LegitbotTab:AddRightGroupbox("Silent Aim")
		blocked:AddLabel("Silent aim is disabled in this game since it will get ur PERMA banned NO APPEAL", true)
		SilentBlockedBox = blocked
	else
	local silentTabbox = LegitbotTab:AddRightTabbox()
	local silentSec = silentTabbox:AddTab("Silent Aim") -- added first, so it's the one shown by default
	addKey(silentSec:AddToggle("silent_enabled", { Text = "Enabled", Default = false,
		Callback = function(v) SilentBind:SetEnabled(v) end }), "silent_key", "None")
	silentSec:AddDropdown("silent_mode", { Text = "Mode", Values = MODES, Default = indexOf(MODES, "Toggle"),
		Callback = function(v) SilentBind:SetMode(v) end })
	silentSec:AddDropdown("silent_hit_part", { Text = "Hit part", Values = SILENT_PART_NAMES, Default = 1,
		Callback = function(v) Silent.part = v end })
	silentSec:AddSlider("silent_hit_chance", { Text = "Hit chance", Default = 100, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
		Callback = function(v) Silent.hit = math.clamp(v, 0, 100); Silent.force = v >= 100 end })
	silentSec:AddToggle("silent_sync", { Text = "Sync with aimbot", Default = false,
		Callback = function(v) Silent.sync = v end })
	silentSec:AddToggle("silent_synctrig", { Text = "Sync with triggerbot", Default = false,
		Callback = function(v) Silent.syncTrig = v end })
	silentSec:AddToggle("silent_sticky", { Text = "Sticky target", Default = false,
		Callback = function(v) Silent.sticky = v end })
	silentSec:AddSlider("silent_range", { Text = "Range", Default = 2000, Min = 0, Max = 2000, Rounding = 0, Suffix = " studs",
		Callback = function(v) Silent.range = v end })
	silentSec:AddToggle("silent_showfov", { Text = "Show FOV", Default = false, Callback = function(v) Silent.showfov = v end })
		:AddColorPicker("silent_fov_color", { Default = WHITE, Title = "FOV Color",
			Callback = function(c) if silentFovStroke then silentFovStroke.Color = c end end })
	silentSec:AddSlider("silent_fov", { Text = "FOV", Default = 150, Min = 0, Max = 400, Rounding = 0,
		Callback = function(v) Silent.fovSize = math.clamp(v, 0, 400) end })
	silentSec:AddToggle("silent_dynfov", { Text = "Dynamic FOV", Default = false,
		Callback = function(v) Silent.dynFov = v end })
	dependsOn(silentSec, { "silent_dynfov" }, function(box)
		box:AddSlider("silent_fov_min", { Text = "Minimum FOV", Default = 50, Min = 0, Max = 400, Rounding = 0,
			Callback = function(v) Silent.fovMin = math.clamp(v, 0, 400) end })
		box:AddSlider("silent_fov_max", { Text = "Maximum FOV", Default = 250, Min = 0, Max = 400, Rounding = 0,
			Callback = function(v) Silent.fovMax = math.clamp(v, 0, 400) end })
		box:AddSlider("silent_fov_speed", { Text = "FOV Transition Speed", Default = 30, Min = 1, Max = 100, Rounding = 0,
			Callback = function(v) Silent.dynSpeed = math.clamp(v, 1, 100) end })
	end)

	heading(silentSec, "Prediction")
	silentSec:AddToggle("silent_pred", { Text = "Prediction", Default = false,
		Callback = function(v) Silent.pred = v; if not v then clearChildren("silent_velcheck") end end })
	dependsOn(silentSec, { "silent_pred" }, function(box)
		box:AddSlider("silent_pred_x", { Text = "Prediction X", Default = 40, Min = 0, Max = 100, Rounding = 0,
			Callback = function(v) Silent.predX = math.clamp(v, 0, 100) end })
		box:AddSlider("silent_pred_y", { Text = "Prediction Y", Default = 20, Min = 0, Max = 100, Rounding = 0,
			Callback = function(v) Silent.predY = math.clamp(v, 0, 100) end })
		box:AddSlider("silent_pred_jump", { Text = "Jump Prediction", Default = 30, Min = 0, Max = 100, Rounding = 0,
			Callback = function(v) Silent.predJump = math.clamp(v, 0, 100) end })
		box:AddSlider("silent_pred_fall", { Text = "Fall Prediction", Default = 30, Min = 0, Max = 100, Rounding = 0,
			Callback = function(v) Silent.predFall = math.clamp(v, 0, 100) end })
		box:AddToggle("silent_velcheck", { Text = "Velocity Check", Default = false,
			Callback = function(v) Silent.velCheck = v end })
	end)
	dependsOn(silentSec, { "silent_pred", "silent_velcheck" }, function(box)
		box:AddSlider("silent_velsens", { Text = "Velocity Sensitivity", Default = 50, Min = 0, Max = 100, Rounding = 0,
			Callback = function(v) Silent.velSens = math.clamp(v, 0, 100) end })
	end)

	heading(silentSec, "Checks")
	silentSec:AddToggle("silent_wall", { Text = "Wall Check", Default = false, Callback = function(v) Silent.wall = v end })
	silentSec:AddToggle("silent_weapon", { Text = "Weapon Check", Default = false,
		Callback = function(v) Silent.weapon = v end })
	silentSec:AddToggle("silent_ignoreair", { Text = "Ignore Air Part", Default = false,
		Callback = function(v) Silent.ignoreAir = v end })
	silentSec:AddToggle("silent_ignorehrp", { Text = "Ignore HumanoidRootPart", Default = false,
		Callback = function(v) Silent.ignoreHRP = v end })
	silentSec:AddToggle("silent_deadcheck", { Text = "Dead Check", Default = false,
		Callback = function(v) Silent.deadCheck = v end })
	silentSec:AddToggle("silent_grabcheck", { Text = "Grabbed Check", Default = false,
		Callback = function(v) Silent.grabCheck = v end })
	silentSec:AddToggle("silent_ffcheck", { Text = "ForceField Check", Default = false,
		Callback = function(v) Silent.ffCheck = v end })

	----------------------------------------------------------------
	-- SILENT AIM TAB: MISC (Rapid Fire + Hitbox Expander)
	----------------------------------------------------------------
	local silentMiscSec = silentTabbox:AddTab("Misc")
	SilentMiscSec = silentMiscSec
	silentMiscSec:AddToggle("trig_rapid", { Text = "Rapid Fire", Default = false,
		Callback = function(v) Trig.rapid = v end })
	dependsOn(silentMiscSec, { "trig_rapid" }, function(box)
		box:AddSlider("trig_rapiddelay", { Text = "Rapid Fire Delay", Default = 10, Min = 0, Max = 250, Rounding = 0,
			Suffix = "ms", Callback = function(v) Trig.rapiddelay = v end })
	end)

	heading(silentMiscSec, "Hitbox Expander")
	silentMiscSec:AddToggle("hbx_enabled", { Text = "Enable Hitbox Expander", Default = false,
		Callback = function(v) Silent.hbx.enabled = v end })
	-- FIX: DependencyBox doesn't implement AddColorPicker in this LinoriaLib build (only Toggles
	-- do, via chaining). Calling it directly on `box` threw and aborted the rest of this build()
	-- call, which is why the X/Y/Z sliders after it never appeared either. Color pickers now
	-- chain off the Visualize toggle itself (same pattern used by esp_healthbar / aim_visfov).
	dependsOn(silentMiscSec, { "hbx_enabled" }, function(box)
		local visToggle = box:AddToggle("hbx_visualize", { Text = "Visualize", Default = false,
			Callback = function(v) Silent.hbx.visualize = v end })
		visToggle:AddColorPicker("hbx_color", { Default = GOLD, Title = "Shell Color",
			Callback = function(c) Silent.hbx.color = c end })
		box:AddSlider("hbx_x", { Text = "X", Default = 0, Min = 0, Max = 20, Rounding = 1,
			Callback = function(v) Silent.hbx.x = v end })
		box:AddSlider("hbx_y", { Text = "Y", Default = 0, Min = 0, Max = 20, Rounding = 1,
			Callback = function(v) Silent.hbx.y = v end })
		box:AddSlider("hbx_z", { Text = "Z", Default = 0, Min = 0, Max = 20, Rounding = 1,
			Callback = function(v) Silent.hbx.z = v end })
	end)
	end
end)

----------------------------------------------------------------
-- TRIGGERBOT ENGINE
----------------------------------------------------------------
-- Which player owns the part the ray hit: looked up only on the hit.
local function playerFromPart(part)
	local model = part:FindFirstAncestorOfClass("Model")
	local pl = model and Players:GetPlayerFromCharacter(model)
	if pl and pl ~= LP then return pl end
	return nil
end
local trigWeaponClass
local function __iife()
	local SHOTGUNS = { "[TacticalShotgun]", "[Shotgun]", "[Drum-Shotgun]", "[Double-Barrel SG]", "[Double Barrel SG]" }
	local OTHERS = { "[Revolver]", "[Silencer]", "[Glock]", "[Rifle]", "[AUG]", "[AR]", "[SMG]", "[LMG]", "[P90]", "[AK47]" }
	local cls = {}
	local function norm(n) return (n:lower():gsub("[^%w]", "")) end
	for _, n in ipairs(SHOTGUNS) do cls[norm(n)] = "shotgun" end
	for _, n in ipairs(OTHERS) do cls[norm(n)] = "smg_rev" end
	local memo = {}
	trigWeaponClass = function()
		local char = LP.Character
		local c = char and char:FindFirstChildOfClass("Tool")
		if not c then return nil end
		local name = c.Name
		local cl = memo[name]
		if cl == nil then
			cl = false
			local k = GunKind(name)
			if k == "db" or k == "tac" then cl = "shotgun"
			elseif k == "rev" or k == "smg" then cl = "smg_rev"
			else cl = cls[norm(name)] or false end
			memo[name] = cl
		end
		return cl or nil
	end
end __iife()
local function trigRange()
	if not Trig.dynrange then return Trig.maxrange end
	local w = trigWeaponClass()
	if w == "shotgun" then return Trig.shotrange end
	if w == "smg_rev" then return Trig.smgrange end
	return Trig.maxrange
end
local TRIG_GROUPS = {
	Head = { Head = true },
	Torso = { UpperTorso = true, LowerTorso = true, Torso = true, HumanoidRootPart = true },
	Arms = { LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true, RightLowerArm = true,
		RightHand = true, ["Left Arm"] = true, ["Right Arm"] = true },
	Legs = { LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true, RightUpperLeg = true, RightLowerLeg = true,
		RightFoot = true, ["Left Leg"] = true, ["Right Leg"] = true },
}
-- Is the part the crosshair hit one of the selected hit parts? Accessories count as Head unless
-- they're attached to the body (back/waist/shoulder...).
local function trigPartOk(part)
	if Trig.hitFull then return true end
	local name = part.Name
	local acc = part:FindFirstAncestorOfClass("Accessory")
	if acc then
		local att = part:FindFirstChildWhichIsA("Attachment")
		local an = att and att.Name or ""
		name = (an:find("Back") or an:find("Waist") or an:find("Shoulder") or an:find("Body") or an:find("Neck")) and "UpperTorso" or "Head"
	end
	for group in pairs(Trig.hitSet) do
		local g = TRIG_GROUPS[group]
		if g and g[name] then return true end
	end
	return false
end
-- Forcefield check with a reaction delay: blocks while they have a forcefield, and for
-- Trig.ffDelay ms after it disappears, so you don't fire the instant they become shootable.
local ffState = setmetatable({}, { __mode = "k" })
local function trigFFBlocked(p)
	if not Trig.ff then return false end
	local ch = p.Character
	if not ch then return false end
	local s = ffState[p]
	if not s then s = { had = false, goneAt = 0 }; ffState[p] = s end
	if ch:FindFirstChildOfClass("ForceField") then
		s.had = true
		return true
	end
	if s.had then
		s.had, s.goneAt = false, os.clock()
	end
	return os.clock() - s.goneAt < Trig.ffDelay / 1000
end
local function getTriggerTarget()
	local localChar = LP.Character
	local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not localRoot or not cam then return nil end

	local range = trigRange()
	local unitRay = cam:ScreenPointToRay(mouse.X, mouse.Y)
	local dir = unitRay.Direction * range
	local origin = unitRay.Origin

	for _ = 1, 5 do
		local result = workspace:Raycast(origin, dir, rayParams)
		if not result then break end
		local p = playerFromPart(result.Instance)
		if p and not plAllowed(p, "trig") then p = nil end -- blacklisted / not whitelisted: shoot through them
		if p then
			if not trigPartOk(result.Instance) then return nil end
			if Trig.dead and isDead(p) then return nil end
			if Trig.crew and sameCrew(p) then return nil end
			if trigFFBlocked(p) then return nil end
			if Trig.weapon and not trigWeaponClass() then return nil end
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not root or (root.Position - localRoot.Position).Magnitude > range then return nil end
			if Trig.wall and not visibleFrom(localRoot.Position, root, p.Character) then return nil end
			return p
		end
		local hitPos = result.Position
		dir = dir - (hitPos - origin)
		origin = hitPos + unitRay.Direction * 0.01
		if dir.Magnitude < 1 then break end
	end
	return nil
end
-- Sync with triggerbot: the silent aim target counts as a trigger target. The triggerbot's own
-- checks (dead / crew / forcefield / weapon / range / wall) still decide whether it fires.
local function getSyncedSilentTarget()
	if not Silent.syncTrig then return nil end
	local p = Silent.target
	if not p or p.Parent ~= Players then return nil end
	if not plAllowed(p, "trig") then return nil end
	local tch = p.Character
	local lroot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	local root = tch and tch:FindFirstChild("HumanoidRootPart")
	if not (lroot and root) then return nil end
	if Trig.dead and isDead(p) then return nil end
	if Trig.crew and sameCrew(p) then return nil end
	if trigFFBlocked(p) then return nil end
	if Trig.weapon and not trigWeaponClass() then return nil end
	if (root.Position - lroot.Position).Magnitude > trigRange() then return nil end
	if Trig.wall and not visibleFrom(lroot.Position, root, tch) then return nil end
	return p
end
local function clickDelay()
	if Trig.dyn then
		local lo, hi = math.min(Trig.dmin, Trig.dmax), math.max(Trig.dmin, Trig.dmax)
		return math.random(lo, hi) / 1000
	end
	return Trig.delay / 1000
end
local trigFiring, trigLast, lastTgt, deadSeen = false, 0, nil, nil
connect(RunService.Heartbeat, function()
	if not TrigBind:IsActive() then trigFiring, lastTgt, deadSeen = false, nil, nil return end
	if not holdingGun() then trigFiring, lastTgt, deadSeen = false, nil, nil return end -- nothing to shoot with: no raycasts
	if trigFiring and os.clock() - trigLast > 1 then trigFiring = false end

	local tgt = getTriggerTarget() or getSyncedSilentTarget()
	if tgt then
		lastTgt, deadSeen = tgt, nil
	elseif lastTgt then
		local grace = Trig.afterkillOn and (Trig.afterkill / 1000) or 0
		if grace > 0 and isDead(lastTgt) then
			deadSeen = deadSeen or os.clock()
			if os.clock() - deadSeen <= grace then tgt = lastTgt else lastTgt = nil end
		else
			lastTgt, deadSeen = nil, nil
		end
	end

	if tgt and not trigFiring and (os.clock() - trigLast) > clickDelay() then
		trigFiring, trigLast = true, os.clock()
		local tool = LP.Character and LP.Character:FindFirstChildOfClass("Tool")
		if tool then
			task.spawn(function()
				pcall(function() tool:Activate() end)
				task.wait(math.max(clickDelay(), 0.02))
				trigFiring = false
			end)
		else
			trigFiring = false
		end
	end
end)

----------------------------------------------------------------
-- HITBOX EXPANDER ENGINE (settings live in Silent.hbx; UI is in Silent Aim > Misc)
----------------------------------------------------------------
-- Grab fix. The glitch was never the size itself: Roblox's Humanoid flips every character's
-- HumanoidRootPart back to CanCollide = true each physics step, so an expanded HRP became a big
-- solid box that your own character ran into (and that fought the grab weld). Now:
--  * every expanded HRP gets NoCollisionConstraints against your own parts, which physics
--    actually respects (CanCollide gets overwritten, constraints don't), so you can walk, carry
--    and grab straight through the expanded hitbox at any distance
--  * only a player who is actually in a grab (or standing at your grab while you are in one) is
--    put back to normal size for COOLDOWN seconds, instead of switching the whole expander off
--    whenever anyone is nearby or any grab happens anywhere
local function __iife()
	local orig = setmetatable({}, { __mode = "k" }) -- hrp -> { size, collide }
	local boxes = setmetatable({}, { __mode = "k" })
	local nocol = setmetatable({}, { __mode = "k" }) -- hrp -> { [localPart] = NoCollisionConstraint }
	local grabUntil = setmetatable({}, { __mode = "k" }) -- hrp -> time until which it stays normal size
	local COOLDOWN = 0.6
	local GRAB_REACH = 20
	-- A BoxHandleAdornment with a high transparency reads as a thin, semi-transparent shell
	-- around the hitbox -- the same visual language as a Roblox forcefield bubble.
	local function mkShell()
		local a = Instance.new("BoxHandleAdornment")
		a.AlwaysOnTop = false
		a.ZIndex = 0
		a.Transparency = 0.82
		a.Color3 = Silent.hbx.color
		return a
	end
	local function dropNoCollide(hrp)
		local t = nocol[hrp]
		if t then for _, c in pairs(t) do pcall(function() c:Destroy() end) end end
		nocol[hrp] = nil
	end
	-- keeps one constraint per (your part, their HRP); rebuilds after you respawn
	local function syncNoCollide(hrp)
		local lch = LP.Character
		if not lch then return end
		local t = nocol[hrp]
		if not t then t = {}; nocol[hrp] = t end
		for part, c in pairs(t) do
			if part.Parent ~= lch or not c.Parent then
				pcall(function() c:Destroy() end)
				t[part] = nil
			end
		end
		for _, part in ipairs(lch:GetChildren()) do
			-- only the parts that can really collide (root, head, torso pieces, anything solid):
			-- far fewer constraints than one per body part
			if part:IsA("BasePart") and not t[part] and (part.CanCollide or part.Name == "HumanoidRootPart"
				or part.Name == "Head" or part.Name == "Torso" or part.Name == "UpperTorso" or part.Name == "LowerTorso") then
				local c = Instance.new("NoCollisionConstraint")
				c.Part0, c.Part1 = part, hrp
				c.Parent = hrp
				t[part] = c
			end
		end
	end
	local function restore(hrp)
		local o = orig[hrp]
		if o and hrp.Parent then
			hrp.Size = o.size
			hrp.CanCollide = o.collide
		end
		orig[hrp] = nil
		dropNoCollide(hrp)
		local b = boxes[hrp]
		if b then b:Destroy(); boxes[hrp] = nil end
	end
	Silent.hbxRestore = function() for hrp in pairs(orig) do restore(hrp) end end

	local acc = 0
	local ncInfo = setmetatable({}, { __mode = "k" }) -- hrp -> { char = your character, t = last sync }
	-- The whole expander runs 20 times a second (it used to touch every player every frame).
	connect(RunService.Heartbeat, function(dt)
		local hbx = Silent.hbx
		if not hbx.enabled then
			if next(orig) ~= nil then for hrp in pairs(orig) do restore(hrp) end end
			return
		end
		acc += dt
		if acc < 0.05 then return end
		acc = 0
		local now = os.clock()
		local lch = LP.Character
		local lroot = localRootPos()
		local lrootPart = lch and lch:FindFirstChild("HumanoidRootPart")
		local lgrab = lch ~= nil and isGrabbed(lch)
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP then
				local ch = p.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
				if hrp then
					local busy = isGrabbed(ch)
					-- A grab weld can put both characters in the same physics assembly even when
					-- the game's Grabbed flag/constraint name isn't detectable. Never resize that HRP.
					if not busy and lrootPart and lrootPart.AssemblyRootPart and hrp.AssemblyRootPart == lrootPart.AssemblyRootPart then
						busy = true
					end
					if not busy and lgrab and lroot and (hrp.Position - lroot).Magnitude < GRAB_REACH then busy = true end
					if busy then grabUntil[hrp] = now + COOLDOWN end
					if now < (grabUntil[hrp] or 0) then
						if orig[hrp] then restore(hrp); ncInfo[hrp] = nil end
					else
						local o = orig[hrp]
						if not o then
							o = { size = hrp.Size, collide = hrp.CanCollide }
							orig[hrp] = o
						end
						-- constraint upkeep only when you respawn or once a second, not every tick
						local ni = ncInfo[hrp]
						if not ni then
							ni = { char = lch, t = 0 }
							ncInfo[hrp] = ni
						end
						if ni.char ~= lch or now - ni.t > 1 then
							ni.char, ni.t = lch, now
							syncNoCollide(hrp)
						end
						local want = o.size + Vector3.new(hbx.x, hbx.y, hbx.z) * 2
						if hrp.Size ~= want then hrp.Size = want end
						if hrp.CanCollide then hrp.CanCollide = false end
						if hbx.visualize then
							local b = boxes[hrp]
							if not b then
								b = mkShell()
								b.Adornee = hrp
								b.Parent = hrp
								boxes[hrp] = b
							end
							if b.Size ~= want then b.Size = want end
							if b.Color3 ~= hbx.color then b.Color3 = hbx.color end
						elseif boxes[hrp] then
							boxes[hrp]:Destroy()
							boxes[hrp] = nil
						end
					end
				end
			end
		end
	end)
	connect(Players.PlayerRemoving, function(p)
		local ch = p.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		if hrp then restore(hrp) end
	end)
end __iife()

----------------------------------------------------------------
-- RAPID FIRE
----------------------------------------------------------------
local function __iife()
	local rapidFiring = false
	local function getGun()
		local char = LP.Character
		if not char then return nil end
		for _, tool in next, char:GetChildren() do
			if tool:IsA("Tool") and tool:FindFirstChild("Ammo") then return tool end
		end
		return nil
	end
	connect(UIS.InputBegan, function(i, gp)
		if gp or i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if not Trig.rapid or rapidFiring then return end
		local gun = getGun()
		if not gun then return end
		rapidFiring = true
		task.spawn(function()
			while alive and rapidFiring and Trig.rapid and gun.Parent == LP.Character and not getgenv().EgosTyping() do
				gun:Activate()
				task.wait((Trig.rapiddelay or 10) / 1000)
			end
			rapidFiring = false
		end)
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then rapidFiring = false end
	end)
end __iife()

----------------------------------------------------------------
-- PLAYER TAB: FAKE MACRO
----------------------------------------------------------------
-- Legit-movement speed macro: hold the bind key (Toggle/Hold/Always like everything else) and hold
-- S. It only works while you're in first person or shift lock, and it no longer touches your
-- camera. While it runs it dashes you forward along your camera's flat look direction (frozen in
-- the air), keeps your character turned the way you're actually travelling, and keeps you at your
-- normal standing height so you can't sink into the ground. Weapon Check blocks it the instant
-- you're holding one of the guns Triggerbot recognizes (trigWeaponClass / GunKind).
local FM = { speed = 350, weaponCheck = true, needItem = false,
	on = false, char = nil, ws = nil, ar = nil, dir = nil, stand = nil }
local FMBind = newBinding("X", "Hold", "fakemacro_key")

local function heldWeaponIsTrigger()
	local char = LP.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not tool then return false end
	return trigWeaponClass() ~= nil or GunKind(tool.Name) ~= nil
end
-- first person (camera sitting in the head) or shift lock (mouse locked to the center)
local function fmViewOk()
	local cam = workspace.CurrentCamera
	if not cam then return false end
	if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then return true end
	local head = LP.Character and LP.Character:FindFirstChild("Head")
	return head ~= nil and (cam.CFrame.Position - head.Position).Magnitude < 1.5
end
local function fakeMacroActive()
	if not FMBind:IsActive() then return false end
	if UIS:GetFocusedTextBox() then return false end
	if getgenv().EgosDevice ~= "Mobile" and not UIS:IsKeyDown(Enum.KeyCode.S) then return false end
	if not fmViewOk() then return false end
	if FM.needItem and not holdingGun() then return false end -- optional: only works with any tool equipped
	if FM.weaponCheck and heldWeaponIsTrigger() then return false end
	return true
end

local function fmOn(hum, char)
	if FM.on then return end
	FM.on, FM.char = true, char
	FM.ws, FM.ar, FM.stand = hum.WalkSpeed, hum.AutoRotate, nil
end
local function fmOff()
	if not FM.on then return end
	local hum = FM.char and FM.char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			if FM.ws then hum.WalkSpeed = FM.ws end
			if FM.ar ~= nil then hum.AutoRotate = FM.ar end
		end)
	end
	FM.on, FM.char, FM.ws, FM.ar, FM.dir, FM.stand = false, nil, nil, nil, nil, nil
end

-- Runs every frame while the macro is engaged (see the bind below).
local function fmDrive(hum, root)
	if hum.WalkSpeed ~= FM.speed then hum.WalkSpeed = FM.speed end
	if hum.AutoRotate then hum.AutoRotate = false end
	if FM.dir then
		hum:Move(FM.dir, false)
		if root.CFrame.LookVector:Dot(FM.dir) < 0.9995 then
			local p = root.Position
			root.CFrame = CFrame.lookAt(p, p + FM.dir) -- always faces the way you're going
		end
	end
	-- Stay at standing height: the height above the floor is measured once while grounded, and if you
	-- ever drop below it (the slow sinking) you're lifted straight back up.
	local now = os.clock()
	if hum.FloorMaterial ~= Enum.Material.Air and now - (FM.rayT or 0) > 0.05 then
		FM.rayT = now
		local res = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), rayParams)
		if res then
			local gap = root.Position.Y - res.Position.Y
			if not FM.stand then
				FM.stand = gap
			elseif gap < FM.stand - 0.15 then
				root.CFrame = root.CFrame + Vector3.new(0, FM.stand - gap, 0)
			end
		end
	end
end

-- Bound AFTER the camera script (Camera + 1) so it re-drives the Humanoid after the game's own
-- controls already wrote their MoveDirection for this frame.
local FM_LOCK_STEP = "EgosFMLock"
pcall(RunService.UnbindFromRenderStep, RunService, FM_LOCK_STEP)
RunService:BindToRenderStep(FM_LOCK_STEP, Enum.RenderPriority.Camera.Value + 1, function()
	if not FM.on then return end
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then fmDrive(hum, root) end
end)
connect(RunService.Heartbeat, function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	if FM.on and FM.char ~= LP.Character then fmOff() end -- respawned
	if not fakeMacroActive() then
		fmOff()
		return
	end
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or hum.Health <= 0 then return end
	fmOn(hum, char)
	-- direction follows the camera only while grounded; airborne it stays what it was at takeoff
	if hum.FloorMaterial ~= Enum.Material.Air or not FM.dir then
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then
			local rl = root.CFrame.LookVector
			flat = Vector3.new(rl.X, 0, rl.Z)
		end
		if flat.Magnitude >= 0.01 then FM.dir = flat.Unit end
	end
end)

----------------------------------------------------------------
-- PLAYER TAB: JLAUNCH
----------------------------------------------------------------
-- One-shot action, not a held state: press the key, it launches you forward along your camera's
-- flat look direction with an upward kick. Distance slider scales the forward push.
local JL = { enabled = true, distance = 50 }
local JLKeyBind = newBinding("C", "Always", "jlaunch_key") -- only used for its auto-synced .key, Mode/enabled unused

local function doJlaunch()
	if getgenv().EgosTyping() then return end
	if not JL.enabled then return end
	local char = LP.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if not (root and hum and cam) or hum.Health <= 0 then return end
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then flat = root.CFrame.LookVector end
	flat = flat.Unit
	local speed = 14 + JL.distance * 1.6 -- tuned so the slider roughly reads as forward travel distance
	local upSpeed = 40
	-- A single one-shot AssemblyLinearVelocity set (even repeated only on Heartbeat) was still
	-- losing the race against whatever step the game's own movement controller runs on -- it only
	-- has to win once per frame to erase us. Reasserting on Heartbeat, Stepped AND RenderStepped
	-- for a short window covers every step a controller could plausibly use, so ours is
	-- guaranteed to be the last write at least once each frame.
	local deadline = os.clock() + 0.3
	local function reassert()
		if not alive or not root.Parent or os.clock() > deadline then return end
		root.AssemblyLinearVelocity = flat * speed + Vector3.new(0, upSpeed, 0)
	end
	local cHeartbeat, cStepped, cRender
	cHeartbeat = RunService.Heartbeat:Connect(reassert)
	cStepped = RunService.Stepped:Connect(reassert)
	cRender = RunService.RenderStepped:Connect(reassert)
	task.delay(0.3, function()
		cHeartbeat:Disconnect()
		cStepped:Disconnect()
		cRender:Disconnect()
	end)
end
connect(UIS.InputBegan, function(input, gp)
	if UIS:GetFocusedTextBox() then return end
	if specMatches(JLKeyBind.key, input) then
		if JLKeyBind.key.ut and gp then return end -- a mouse-button bind shouldn't fire through UI clicks
		doJlaunch()
	end
end)

----------------------------------------------------------------
-- PLAYER TAB: NO JUMP DELAY
----------------------------------------------------------------
-- Forces your jump height to the slider value (55 studs by default) and re-asserts
-- Humanoid.Jump = true every single Heartbeat for as long as Space is held -- any script-side
-- cooldown gating repeated jump inputs only ever sees "still wants to jump, still wants to jump",
-- so it never gets the gap it needs to block the next one.
local NJD = { enabled = false, height = 50 }
local njdOrig = setmetatable({}, { __mode = "k" })
local function effectiveJumpHeight(hum)
	-- Under UseJumpPower, JumpHeight can be a stale, unrelated number -- the real effective
	-- height in that mode comes from JumpPower via the standard projectile-height formula.
	if hum.UseJumpPower then
		local g = workspace.Gravity
		if g and g > 0 then return (hum.JumpPower ^ 2) / (2 * g) end
	end
	return hum.JumpHeight
end
local function njdApply(hum)
	if not njdOrig[hum] then njdOrig[hum] = { height = effectiveJumpHeight(hum), usedPower = hum.UseJumpPower } end
	-- NJD.height is 50-60 on the slider, where 50 = no change (your real default) and 60 = +10
	-- studs over it. The slider value was being used as the literal absolute height before, which
	-- is why 50 still jumped way higher than everyone else -- this game's real default clearly
	-- isn't 50 studs, whatever it actually is.
	local target = njdOrig[hum].height + (NJD.height - 50)
	if hum.UseJumpPower or hum.JumpHeight ~= target then
		hum.JumpHeight = target
		-- the client's own jump-impulse math only re-reads this on a UseJumpPower *change*, not
		-- on JumpHeight changing by itself -- so without flipping it, a slider move mid-game only
		-- ever took effect on your next character (fresh Humanoid, fresh read), i.e. after dying.
		hum.UseJumpPower = true
		hum.UseJumpPower = false
	end
end
local function njdRestore(hum)
	local o = njdOrig[hum]
	if o then
		if o.usedPower then
			hum.JumpHeight = o.height -- keep whatever height corresponds to its original power, then switch back
			hum.UseJumpPower = true
		else
			hum.JumpHeight = o.height
		end
	end
	njdOrig[hum] = nil
end
connect(RunService.Heartbeat, function()
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if NJD.enabled then
		if NJD.height > 50 then
			njdApply(hum)
		elseif njdOrig[hum] then
			njdRestore(hum) -- slider's back at 50: stop overriding height at all, truly default again
		end
		if UIS:GetFocusedTextBox() == nil and UIS:IsKeyDown(Enum.KeyCode.Space) then
			hum.Jump = true
		end
	elseif njdOrig[hum] then
		njdRestore(hum)
	end
end)

build("Player", function()
	local macroSec = PlayerMoveTab:AddLeftGroupbox("Fake Macro")
	addKey(macroSec:AddToggle("fakemacro_enabled", { Text = "Enabled", Default = false,
		Callback = function(v) FMBind:SetEnabled(v) end }), "fakemacro_key", "X")
	macroSec:AddDropdown("fakemacro_mode", { Text = "Mode", Values = MODES, Default = indexOf(MODES, "Hold"),
		Callback = function(v) FMBind:SetMode(v) end })
	macroSec:AddSlider("fakemacro_speed", { Text = "Speed", Default = 350, Min = 250, Max = 500, Rounding = 0, Suffix = " studs",
		Callback = function(v) FM.speed = v end })
	macroSec:AddToggle("fakemacro_weaponcheck", { Text = "Weapon Check", Default = true,
		Callback = function(v) FM.weaponCheck = v end })
	macroSec:AddToggle("fakemacro_needitem", { Text = "Only With Item Equipped", Default = false,
		Callback = function(v) FM.needItem = v end })

	local njdSec = PlayerMoveTab:AddLeftGroupbox("No Jump Delay")
	njdSec:AddToggle("njd_enabled", { Text = "Enabled", Default = false,
		Callback = function(v) NJD.enabled = v end })
	njdSec:AddSlider("njd_height", { Text = "Jump Height", Default = 50, Min = 50, Max = 60, Rounding = 0, Suffix = " studs",
		Callback = function(v) NJD.height = v end })

	local jlSec = PlayerMoveTab:AddRightGroupbox("Jlaunch")
	jlSec:AddToggle("jlaunch_enabled", { Text = "Enabled", Default = true,
		Callback = function(v) JL.enabled = v end })
	jlSec:AddLabel("Jlaunch key"):AddKeyPicker("jlaunch_key", { Default = "C", SyncToggleState = false, Mode = "Always", NoUI = true, Text = "Key" })
	jlSec:AddSlider("jlaunch_distance", { Text = "Distance", Default = 50, Min = 0, Max = 150, Rounding = 0, Suffix = " studs",
		Callback = function(v) JL.distance = v end })
end)

----------------------------------------------------------------
-- AIMBOT ENGINE
----------------------------------------------------------------
local function aimCanAcquire(p)
	if not p or not p.Parent or p == LP then return false end
	if not plAllowed(p, "aim") then return false end
	if Aim.crew and sameCrew(p) then return false end
	if Aim.weapon and not trigWeaponClass() then return false end
	local char = p.Character
	local hum = char and char:FindFirstChildWhichIsA("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if Aim.dead and isDead(p) then return false end
	local troot = char and char:FindFirstChild("HumanoidRootPart")
	local lroot = localRootPos()
	if troot and lroot and (troot.Position - lroot).Magnitude > Aim.range then return false end
	return true
end
local aimVisible
do
	-- Only the map counts as a wall: every player's character is excluded (so PERSON B walking in
	-- front of PERSON A doesn't hide A). The exclusion list is rebuilt twice a second, not per call.
	local ap = RaycastParams.new()
	ap.FilterType = Enum.RaycastFilterType.Exclude
	local exT, exLP = 0, nil
	aimVisible = function(p)
		local cam = workspace.CurrentCamera
		local char = p.Character
		local part = char and (char:FindFirstChild(Aim.part) or char:FindFirstChild("HumanoidRootPart"))
		if not (cam and part) then return false end
		local now = os.clock()
		if now - exT > 0.5 or exLP ~= LP.Character or not p.Character then
			exT, exLP = now, LP.Character
			local ex = { LP.Character }
			for _, q in ipairs(Players:GetPlayers()) do
				if q ~= LP and q.Character then ex[#ex + 1] = q.Character end
			end
			ap.FilterDescendantsInstances = ex
		end
		local origin = cam.CFrame.Position
		return workspace:Raycast(origin, part.Position - origin, ap) == nil
	end
end
local aimActive, lockedTarget = false, nil
-- Pixel distance from the screen center (the crosshair), or math.huge when off screen.
Aim.dist = function(root, cam)
	local sp, on = cam:WorldToViewportPoint(root.Position)
	if not (on and sp.Z > 0) then return math.huge end
	local vs = cam.ViewportSize
	return (Vector2.new(sp.X, sp.Y) - Vector2.new(vs.X / 2, vs.Y / 2)).Magnitude
end
Aim.inFov = function(root, cam)
	local sp, on = cam:WorldToViewportPoint(root.Position)
	if not (on and sp.Z > 0) then return false end
	local vs = cam.ViewportSize
	local radius = (Aim.fov / 180) * (vs.X / 2)
	return (Vector2.new(sp.X, sp.Y) - Vector2.new(vs.X / 2, vs.Y / 2)).Magnitude <= radius
end
local function aimAcquire()
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local radius = (Aim.fov / 180) * (cam.ViewportSize.X / 2)
	local best, bestD = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if aimCanAcquire(p) then
			local root = p.Character:FindFirstChild("HumanoidRootPart")
			if root then
				local sp, on = cam:WorldToViewportPoint(root.Position)
				if on and sp.Z > 0 then
					local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
					if d <= radius and d < bestD and (not Aim.wall or aimVisible(p)) then
						best, bestD = p, d
					end
				end
			end
		end
	end
	return best
end

local EASE_STYLES = {
	Linear = Enum.EasingStyle.Linear, Sine = Enum.EasingStyle.Sine, Quad = Enum.EasingStyle.Quad, Cubic = Enum.EasingStyle.Cubic,
	Quart = Enum.EasingStyle.Quart, Quint = Enum.EasingStyle.Quint, Expo = Enum.EasingStyle.Exponential, Circ = Enum.EasingStyle.Circular,
	Back = Enum.EasingStyle.Back, Bounce = Enum.EasingStyle.Bounce, Elastic = Enum.EasingStyle.Elastic,
}
local EASE_DIRS = { In = Enum.EasingDirection.In, Out = Enum.EasingDirection.Out, InOut = Enum.EasingDirection.InOut }
local FULL_ARC = math.rad(60)
local CONE_MIN, CONE_SPAN = 25, 30
local SPEED_MIN, SPEED_SPAN = 40, 280
local ACTIVE_SPEED = math.rad(20)
local WALK_FLOOR, WALK_MOVE = 0.55, 0.1

local function gauss(mean, sd)
	local u = math.max(math.random(), 1e-6)
	return mean + math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * math.random()) * sd
end
local function pullFraction(sharp, farness, dt)
	if sharp >= 1 then return 1 end
	if sharp <= 0 then return 0 end
	local ok, eased = pcall(TweenService.GetValue, TweenService, math.clamp(farness, 0, 1),
		EASE_STYLES[Aim.ease] or Enum.EasingStyle.Linear, EASE_DIRS[Aim.easedir] or Enum.EasingDirection.Out)
	eased = ok and math.clamp(eased, 0, 1) or math.clamp(farness, 0, 1)
	local k = (1 - math.exp(-sharp * 55 * dt)) * (0.02 + eased * 0.98)
	return k + (1 - k) * math.clamp((sharp - 0.75) / 0.25, 0, 1)
end
local function easedProgress(t)
	local ok, eased = pcall(TweenService.GetValue, TweenService, math.clamp(t, 0, 1),
		EASE_STYLES[Aim.ease] or Enum.EasingStyle.Linear, EASE_DIRS[Aim.easedir] or Enum.EasingDirection.Out)
	return (ok and math.clamp(eased, 0, 1)) or t
end

local ad = { tgt = nil, since = 0, delay = 0, lastLook = nil, vel = 0 }
local function resetAssist() ad.tgt, ad.lastLook, ad.vel = nil, nil, 0 end

local function baseLook(cf, aimPos, dt, target)
	local pos, look = cf.Position, cf.LookVector
	local to = aimPos - pos
	if to.Magnitude < 0.05 then return nil end
	local want = to.Unit
	if Aim.aimmode == "Blatant" then return want end
	local angle = math.acos(math.clamp(look:Dot(want), -1, 1))
	local sharp = math.clamp(1 - Aim.smooth / 100, 0.01, 1)

	if not Aim.adapt then
		local k = pullFraction(sharp, angle / FULL_ARC, dt)
		if k <= 0 then return nil end
		if k >= 1 then return want end
		return look:Lerp(want, k)
	end

	local now = os.clock()
	if ad.tgt ~= target then
		ad.tgt, ad.since, ad.vel = target, now, 0
		ad.delay = math.clamp(gauss(0.09, 0.015), 0.05, 0.13)
	end
	local myTurn = 0
	if ad.lastLook then myTurn = math.acos(math.clamp(look:Dot(ad.lastLook), -1, 1)) / dt end
	ad.lastLook = look
	if now - ad.since < ad.delay then return nil end

	local cone = math.rad(CONE_MIN + CONE_SPAN * sharp)
	if angle > cone then return nil end
	local prox = 1 - angle / cone
	local weight = prox * prox * (3 - 2 * prox)

	local active = math.clamp(myTurn / ACTIVE_SPEED, 0, 1)
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.MoveDirection.Magnitude > WALK_MOVE and active < WALK_FLOOR then active = WALK_FLOOR end

	local base = 0.35 + 0.45 * sharp
	local step = angle * (1 - math.exp(-(6 + 18 * sharp) * weight * (base + (1 - base) * active) * dt))
	local cap = math.rad(SPEED_MIN + SPEED_SPAN * sharp) * dt
	ad.vel = ad.vel * 0.55 + math.min(step, cap) * 0.45
	if angle < 1e-4 then return nil end
	return look:Lerp(want, math.clamp(ad.vel / angle, 0, 1))
end

-- Velocity Delay output (set each frame by vdUpdate): vdGain scales the VERTICAL pull only.
local vdGain, vdGainH, vdActive = 1, 1, false -- vertical / horizontal pull scale
local function ypOf(v) return math.atan2(-v.X, -v.Z), math.asin(math.clamp(v.Y, -1, 1)) end
local function nextLook(cf, aimPos, dt, target)
	local look = baseLook(cf, aimPos, dt, target)
	if vdActive and look then
		-- keep the direction the pull wanted but only move a fraction of the way on each axis:
		-- the aim can only ever pull LESS (yaw by vdGainH, pitch by vdGain), never push anywhere,
		-- so it can't fight your mouse
		local cy, cp = ypOf(cf.LookVector)
		local ry, rp = ypOf(look)
		local dy = (ry - cy + math.pi) % (2 * math.pi) - math.pi
		local ny = cy + dy * vdGainH
		local np = cp + (rp - cp) * vdGain
		look = Vector3.new(-math.sin(ny) * math.cos(np), math.sin(np), -math.cos(ny) * math.cos(np))
	end
	return look
end

local closestFor, closestName = nil, nil
local BODY_PARTS = {
	"Head", "UpperTorso", "LowerTorso", "Torso", "HumanoidRootPart",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
	"Left Arm", "Right Arm", "Left Leg", "Right Leg",
}
local function closestPart(char, cam, target)
	if closestFor ~= target then closestFor, closestName = target, nil end
	local vs = cam.ViewportSize
	local center = Vector2.new(vs.X / 2, vs.Y / 2)
	local radius = (Aim.fov / 180) * (vs.X / 2)
	local nearName, nearD, inName, inD, curD = nil, math.huge, nil, math.huge, nil
	for _, name in ipairs(BODY_PARTS) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local sp, on = cam:WorldToViewportPoint(p.Position)
			if on then
				local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
				if name == closestName then curD = d end
				if d < nearD then nearD, nearName = d, name end
				if d <= radius and d < inD then inD, inName = d, name end
			end
		end
	end
	local pick, pd = inName or nearName, inName and inD or nearD
	if pick and closestName and closestName ~= pick and curD and curD <= pd + 12 and (curD <= radius or not inName) then
		pick = closestName
	end
	closestName = pick
	return pick and char:FindFirstChild(pick) or nil
end
local function pickAimPart(char, mode, cam, target)
	local root = char:FindFirstChild("HumanoidRootPart")
	if mode == "Closest part" then return closestPart(char, cam, target) or root end
	if mode == "Torso" then return char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root end
	return char:FindFirstChild(mode) or root
end

-- VirtualInputManager:SendMouseMoveEvent is a Roblox Studio test-playback tool; it doesn't move
-- anything in a live game, which is why there was no visible movement at all before. The actual
-- primitives executors give cheats for this are mousemoverel/mousemoveabs, or an Input.MouseMove
-- table some expose instead -- checking all three rather than just one name.
local MOUSE_REL = (typeof(mousemoverel) == "function" and mousemoverel)
	or (typeof(Input) == "table" and typeof(Input.MouseMove) == "function"
		and function(dx, dy) Input.MouseMove(dx, dy) end)
	or nil
local MOUSE_ABS = (typeof(mousemoveabs) == "function" and mousemoveabs) or nil
local mouseWarned = false
-- Edge fallback: when the target swings just behind the camera (easy to hit in first person, where
-- the view is right at their head), aim toward the screen edge in their direction instead of
-- freezing -- the old code just returned and did nothing, which is why it lost tracking.
local function screenEdgeFor(cam, cf, worldPos)
	local vs = cam.ViewportSize
	local rel = cf:PointToObjectSpace(worldPos)
	local dir = Vector2.new(rel.X, -rel.Y)
	if dir.Magnitude < 1e-3 then dir = Vector2.new(0, 1) end
	dir = dir.Unit
	local half = Vector2.new(vs.X / 2 - 20, vs.Y / 2 - 20)
	local sx = dir.X ~= 0 and half.X / math.abs(dir.X) or math.huge
	local sy = dir.Y ~= 0 and half.Y / math.abs(dir.Y) or math.huge
	return Vector2.new(vs.X / 2, vs.Y / 2) + dir * math.min(sx, sy)
end
-- Tracked by hand for when the game locks the cursor (first person): UIS:GetMouseLocation() then
-- always reports the same spot (usually screen center), so reading it fresh every frame throws
-- away every move we already made and keeps re-sending the full correction -- that's what made it
-- fight itself and never settle. mouseVirtual is our own belief of where the (invisible) pointer
-- sits, updated by the exact deltas we send, so it stays accurate whether or not the OS agrees.
local mouseVirtual = nil
-- mousemoverel only moves whole pixels, so carry the leftover or slow smoothing never moves at all
Aim.remX, Aim.remY = 0, 0
Aim.send = function(mx, my, cur, inset)
	if MOUSE_REL then
		local rx, ry = Aim.remX + mx, Aim.remY + my
		local ix = rx >= 0 and math.floor(rx) or math.ceil(rx)
		local iy = ry >= 0 and math.floor(ry) or math.ceil(ry)
		Aim.remX, Aim.remY = rx - ix, ry - iy
		if ix == 0 and iy == 0 then return end
		MOUSE_REL(ix, iy)
	elseif MOUSE_ABS then
		-- absolute, so no remainder to carry: cur is re-read fresh from the real cursor each frame
		MOUSE_ABS(math.floor(cur.X + mx + 0.5), math.floor(cur.Y + my + 0.5))
	elseif not mouseWarned then
		mouseWarned = true
		notify("Mouse aim: this executor has no mousemoverel/mousemoveabs, can't move the cursor")
	end
end
local function mouseAssist(cam, cf, aimPos, dt, target)
	local inset = GuiService:GetGuiInset()
	local locked = UIS.MouseBehavior == Enum.MouseBehavior.LockCenter
		or UIS.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition
	local cur
	if locked then
		cur = mouseVirtual or (cam.ViewportSize / 2)
	else
		mouseVirtual = nil
		cur = UIS:GetMouseLocation() - inset
		-- free cursor: the camera stays put, so steer the cursor itself straight at the target
		local tp = cam:WorldToScreenPoint(aimPos)
		if tp.Z <= 0 then return end -- behind the camera: nowhere on screen to point at
		local dx, dy = tp.X - cur.X, tp.Y - cur.Y
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist < 1 then return end
		local k = 0.6 -- Blatant: near instant without overshooting on high sensitivity
		if Aim.aimmode ~= "Blatant" then
			k = math.min(pullFraction(math.clamp(1 - Aim.smooth / 100, 0.01, 1), math.clamp(dist / 400, 0, 1), dt), 0.6)
		end
		local mx, my = dx * k, dy * k
		if vdActive and Aim.aimmode ~= "Blatant" then mx, my = mx * vdGainH, my * vdGain end
		Aim.send(mx, my, cur, inset)
		return
	end
	local destX, destY, k
	if Aim.aimmode == "Blatant" then
		local tp = cam:WorldToScreenPoint(aimPos)
		if tp.Z <= 0 then
			local e = screenEdgeFor(cam, cf, aimPos)
			destX, destY, k = e.X, e.Y, 1
		else
			destX, destY, k = tp.X, tp.Y, 1
		end
	elseif Aim.adapt then
		local look = nextLook(cf, aimPos, dt, target)
		if not look or look.Magnitude < 1e-4 then return end
		local sp, vis = cam:WorldToScreenPoint(cf.Position + look.Unit * 100)
		if not vis or sp.Z <= 0 then
			local e = screenEdgeFor(cam, cf, aimPos)
			destX, destY, k = e.X, e.Y, 1
		else
			destX, destY, k = sp.X, sp.Y, 1
		end
	else
		local tp = cam:WorldToScreenPoint(aimPos)
		local behind = tp.Z <= 0
		local tx, ty = tp.X, tp.Y
		if behind then
			local e = screenEdgeFor(cam, cf, aimPos)
			tx, ty = e.X, e.Y
		end
		local dx, dy = tx - cur.X, ty - cur.Y
		local dist = math.sqrt(dx * dx + dy * dy)
		if behind then
			if dist < 1 then return end
			destX, destY, k = tx, ty, 0.08 -- gentle nudge toward them while they're out of view
		else
			if dist < 2 then return end
			k = pullFraction(math.clamp(1 - Aim.smooth / 100, 0.01, 1), math.clamp(dist / 400, 0, 1), dt)
			if k <= 0 then return end
			destX, destY = tx, ty
		end
	end
	local mx, my = (destX - cur.X) * k, (destY - cur.Y) * k
	if vdActive and not Aim.adapt and Aim.aimmode ~= "Blatant" then mx, my = mx * vdGainH, my * vdGain end
	if locked then
		local vs = cam.ViewportSize
		mouseVirtual = Vector2.new(math.clamp(cur.X + mx, 0, vs.X), math.clamp(cur.Y + my, 0, vs.Y))
	end
	Aim.send(mx, my, cur, inset)
end

local fovGui = Instance.new("ScreenGui")
fovGui.Name = "EgosFov"
fovGui.ResetOnSpawn = false
fovGui.IgnoreGuiInset = true
fovGui.Parent = PlayerGui
local fovCircle = Instance.new("Frame")
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.Position = UDim2.fromScale(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.BorderSizePixel = 0
fovCircle.Visible = false
fovCircle.Parent = fovGui
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = fovCircle
end
fovStroke = Instance.new("UIStroke")
fovStroke.Thickness = 2
fovStroke.Color = GOLD
fovStroke.Parent = fovCircle
Silent.menuIsOpen = function() -- on Silent (not a new local): the main chunk is at Lua's 200-local limit
	return Window.Holder ~= nil and Window.Holder.Visible == true
end
connect(RunService.RenderStepped, function()
	local cam = workspace.CurrentCamera
	-- shown while the aimbot is active, or while the menu is open so slider changes are visible live
	local on = ((AimBind:IsActive() or Silent.menuIsOpen()) and Aim.visfov and cam) and true or false
	if fovCircle.Visible ~= on then fovCircle.Visible = on end
	if on then
		local d = math.floor((Aim.fov / 180) * cam.ViewportSize.X + 0.5)
		if fovCircle.Size.X.Offset ~= d then fovCircle.Size = UDim2.fromOffset(d, d) end
	end
end)

local silentFovRing = Instance.new("Frame")
silentFovRing.AnchorPoint = Vector2.new(0.5, 0.5)
silentFovRing.BackgroundTransparency = 1
silentFovRing.BorderSizePixel = 0
silentFovRing.Visible = false
silentFovRing.Parent = fovGui
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = silentFovRing
end
silentFovStroke = Instance.new("UIStroke")
silentFovStroke.Thickness = 1
silentFovStroke.Color = Color3.new(1, 1, 1)
silentFovStroke.Transparency = 0
silentFovStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
silentFovStroke.Parent = silentFovRing
connect(RunService.RenderStepped, function()
	local show = (SilentBind:IsActive() or Silent.menuIsOpen()) and Silent.showfov and true or false
	if silentFovRing.Visible ~= show then silentFovRing.Visible = show end
	if show then
		local r = math.max(math.floor((Silent.dynFov and Silent.radius) or Silent.fovSize or 150), 1)
		local m = UIS:GetMouseLocation()
		if silentFovRing.Size.X.Offset ~= r * 2 then silentFovRing.Size = UDim2.fromOffset(r * 2, r * 2) end
		silentFovRing.Position = UDim2.fromOffset(math.floor(m.X + 0.5), math.floor(m.Y + 0.5))
	end
end)

local function zeroVel(p)
	local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	-- If a grab weld joins the target to our character, their HRP and ours share one
	-- physics assembly. Zeroing the target's velocity would freeze the local carrier too.
	local localRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if localRoot and localRoot.AssemblyRootPart and root.AssemblyRootPart == localRoot.AssemblyRootPart then return end
	root.AssemblyLinearVelocity = Vector3.zero
end
connect(RunService.Heartbeat, function()
	if not Aim.resolver then return end
	if Aim.resall then
		for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then zeroVel(p) end end
	elseif aimActive and lockedTarget then
		zeroVel(lockedTarget)
	end
end)

local wallLostAt, wallLastLook = nil, nil
-- Ends the current lock. Unless the bind is Always, nothing new gets locked until the keybind is
-- used again (released / toggled), so a target dying or leaving never auto-picks the next player.
Aim.rearm = false
Aim.pending = nil -- the player you slipped off of; the lock resumes on him when he is lockable again
Aim.endLock = function(slipped)
	local was = lockedTarget
	aimActive, lockedTarget = false, nil
	resetAssist()
	wallLostAt = nil
	if slipped and was then
		-- you drifted off him (FOV / wall): keep waiting on THIS player, as long as the bind stays held
		Aim.pending = was
	else
		Aim.rearm = true
		Aim.pending = nil
	end
end
-- Velocity Delay. On a movement event the pull on that axis dips and eases back up over the delay
-- (shaped by the aimbot's easing style). The dip is moderate, so it still feels locked on, and it
-- is humanized: every event gets its own random duration/dip, the pull wobbles a little while it
-- recovers, and horizontal tracking recovers faster than vertical (people track sideways easier).
--  * vertical events (always): jump start, fall start, apex turn.
--  * horizontal events (unless "Only Air Velocity"): they start running, stop, or turn.
-- It only ever scales the pull down, so it can't fight your mouse. It also keeps a delayed copy of
-- the target's velocity (vd.vel) that Prediction uses, so the lead follows the same delay.
local vd = { tgt = nil, ySign = 0, yStart = nil, hStart = nil, href = Vector3.zero, hLast = 0,
	yVar = 1, hVar = 1, seed = math.random() * 100, vel = nil }
-- Two phases per event: HOLD (the aim barely follows on that axis) and then CATCH-UP (the pull
-- ramps back to full, shaped by the aimbot's easing style, so it moves again and closes the gap).
local function vdRamp(start, now, hold, catch, g0, var, seed)
	if not start then return 1, false end
	local el = now - start
	local h = hold * var
	if el < h then
		return math.clamp(g0 * (1 + 0.2 * math.noise(now * 3.1, seed, 0)), 0.01, 0.6), true
	end
	local u = (el - h) / (catch * var)
	if u >= 1 then return 1, false end
	local pr = 0.5 * easedProgress(u) + 0.5 * (u * u * (3 - 2 * u))
	return math.clamp(g0 + (1 - g0) * pr, g0, 1), true
end
local function vdUpdate(target, mvel, dt)
	local now = os.clock()
	local vy = mvel.Y
	local hv = Vector3.new(mvel.X, 0, mvel.Z)
	vdGain, vdGainH, vdActive = 1, 1, false
	if Aim.veldelay <= 0 then
		vd.tgt, vd.vel = nil, mvel
		return
	end
	if vd.tgt ~= target then
		vd.tgt, vd.yStart, vd.hStart, vd.vel = target, nil, nil, mvel
		vd.ySign = vy > 3 and 1 or (vy < -3 and -1 or 0)
		vd.href, vd.hLast = hv, 0
	end
	-- vertical events
	local ns = vd.ySign
	if vy > 3 then ns = 1 elseif vy < -3 then ns = -1 elseif math.abs(vy) < 1.2 then ns = 0 end
	if ns ~= vd.ySign then
		vd.ySign = ns
		vd.yStart = ns ~= 0 and now or nil -- jump / fall / apex turn starts it, landing ends it
		vd.yVar = 0.85 + math.random() * 0.3
	end
	-- horizontal events
	if Aim.airOnly then
		vd.hStart, vd.href = nil, hv
	elseif (hv - vd.href).Magnitude > 5 and now - vd.hLast > 0.1 then
		vd.hStart, vd.hLast, vd.href = now, now, hv
		vd.hVar = 0.85 + math.random() * 0.3
	else
		vd.href = vd.href:Lerp(hv, 1 - math.exp(-dt * 3))
	end
	local d = Aim.veldelay / 1000
	local hold = d * 2.4 -- how long it sits still: 50ms -> 0.12s, 300ms -> 0.72s
	local catch = 0.12 + d * 1.1 -- how long it then takes to close the gap
	local gY, aY = vdRamp(vd.yStart, now, hold, catch, 0.03, vd.yVar, vd.seed)
	if vd.yStart and not aY then vd.yStart = nil end
	local g0H = 0.26 - 0.16 * (Aim.veldelay / 300) -- sideways tracking is held less hard than up/down
	local gH, aH = vdRamp(vd.hStart, now, hold * 0.55, catch, g0H, vd.hVar, vd.seed + 17)
	if vd.hStart and not aH then vd.hStart = nil end
	vdGain, vdGainH, vdActive = gY, gH, aY or aH
	-- delayed velocity for prediction: follows the real one at the same (reduced) pace
	local pv = vd.vel or mvel
	local rH, rY = 1 - math.exp(-dt * 10 * gH), 1 - math.exp(-dt * 10 * gY) -- was *14: slower recovery, reinforces the stronger dip
	vd.vel = Vector3.new(pv.X + (mvel.X - pv.X) * rH, pv.Y + (mvel.Y - pv.Y) * rY, pv.Z + (mvel.Z - pv.Z) * rH)
end

connect(RunService.RenderStepped, function(dt)
	local on = AimBind:IsActive()
	if not on then
		aimActive, lockedTarget = false, nil
		Aim.rearm, Aim.pending = false, nil -- keybind released / toggled off: the next press may lock again
		resetAssist()
		wallLostAt, wallLastLook, vd.tgt = nil, nil, nil
		return
	end
	if not aimActive then
		if AimBind.mode ~= "Always" then
			-- You slipped off someone (very high smoothness, they left the FOV): while the keybind is
			-- still held, the moment THAT player is back in the FOV you lock onto him again. Nobody
			-- else is picked up for you.
			local pp = Aim.pending
			if pp then
				if pp.Parent ~= Players or not aimCanAcquire(pp) then
					Aim.pending, Aim.rearm = nil, true -- he died / left / became invalid: press the keybind again
					return
				end
				local cam0 = workspace.CurrentCamera
				local proot = pp.Character and pp.Character:FindFirstChild("HumanoidRootPart")
				if cam0 and proot and Aim.inFov(proot, cam0) and (not Aim.wall or aimVisible(pp)) then
					Aim.pending = nil
					lockedTarget, aimActive = pp, true
				else
					return
				end
			end
		end
		if not aimActive then
		if Aim.rearm and AimBind.mode ~= "Always" then return end -- lock again only with the keybind
		local nowc = os.clock() -- looking for a target ~25x/second is plenty
		if nowc - (ad.acq or 0) < 0.04 then return end
		ad.acq = nowc
		lockedTarget = aimAcquire()
		aimActive = lockedTarget ~= nil
		if not aimActive then resetAssist() return end
		end
	end
	if lockedTarget and not aimCanAcquire(lockedTarget) then lockedTarget = nil end
	if lockedTarget and not lockedTarget.Character then return end
	if not lockedTarget then
		Aim.endLock() -- target died / left / became invalid
		wallLastLook, vd.tgt = nil, nil
		return
	end

	local cam = workspace.CurrentCamera
	-- Target switching. Without Sticky Aim the lock follows whoever is closest to the crosshair, so if
	-- PERSON B moves in front of you, you go to B. With Sticky Aim you stay on PERSON A and nobody
	-- else is picked up while you're locked on him.
	if cam and not Aim.sticky then
		local nowc = os.clock()
		if nowc - (ad.sw or 0) >= 0.04 then
			ad.sw = nowc
			local best = aimAcquire()
			if best and best ~= lockedTarget then
				local br = best.Character and best.Character:FindFirstChild("HumanoidRootPart")
				local lr = lockedTarget.Character and lockedTarget.Character:FindFirstChild("HumanoidRootPart")
				if br and lr and Aim.dist(br, cam) + 12 < Aim.dist(lr, cam) then -- small margin: no flip-flopping
					lockedTarget = best
				end
			end
		end
	end

	local char = lockedTarget.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (cam and root) then return end

	-- Locking off: once the target leaves the FOV circle (easy to do with very high smoothness) the
	-- lock ends even with the keybind still held, and the next target is picked normally.
	if not Aim.inFov(root, cam) then
		Aim.endLock(true) -- slipped off him
		return
	end

	if Aim.wall then
		if aimVisible(lockedTarget) then
			wallLostAt = nil
		elseif Aim.instantwall then
			-- Instant Wall check: the ray to the target hit something that isn't them -> drop now.
			Aim.endLock(true)
			return
		else
			-- Wall check: no pulling while hidden; let go once the delay has passed.
			wallLostAt = wallLostAt or os.clock()
			if os.clock() - wallLostAt >= Aim.walldelay / 1000 then
				Aim.endLock(true)
			end
			return
		end
	else
		wallLostAt = nil
	end

	local part = pickAimPart(char, Aim.part, cam, lockedTarget) or root
	local aimPos = part.Position
	-- Velocity is measured from position change (AssemblyLinearVelocity gets spoofed by anti-lock,
	-- which is what threw prediction off, Blatant mode most of all).
	local mvel = measuredVel(lockedTarget, root)
	-- Velocity Delay first (legit only): sets the pull gains and the delayed velocity.
	if Aim.veldelayOn and Aim.aimmode ~= "Blatant" then
		vdUpdate(lockedTarget, mvel, dt)
	else
		vdGain, vdGainH, vdActive, vd.tgt, vd.yStart, vd.hStart, vd.vel = 1, 1, false, nil, nil, nil, nil
	end
	-- Prediction uses the delayed velocity while Velocity Delay is on, so the lead eases with the
	-- same delay instead of snapping, and still applies during it.
	local pvel = vd.vel or mvel
	if Aim.pred > 0 then -- same lead in Legit and Blatant (Resolver no longer switches it off)
		local comp = 1
		if Aim.aimmode ~= "Blatant" then
			comp = 1 + 2 * math.clamp((Aim.smooth - 60) / 40, 0, 1) ^ 2 -- keeps the lead effective at very high smoothness
		end
		aimPos += pvel * Aim.pred * comp
	end
	if Aim.aimmode ~= "Blatant" and Aim.jitter > 0 then
		local j = Aim.jitter
		aimPos += Vector3.new((math.random() - 0.5) * j, (math.random() - 0.5) * j, (math.random() - 0.5) * j)
	end

	local cf = cam.CFrame
	if Aim.method == "Mouse" and getgenv().EgosDevice ~= "Mobile" then -- phones have no cursor: use the camera
		mouseAssist(cam, cf, aimPos, dt, lockedTarget)
		return
	end
	local look = nextLook(cf, aimPos, dt, lockedTarget)
	if look and look.Magnitude > 1e-4 then
		cam.CFrame = CFrame.lookAt(cf.Position, cf.Position + look.Unit)
	elseif look then
		cam.CFrame = CFrame.lookAt(cf.Position, aimPos)
	end
end)

----------------------------------------------------------------
-- SILENT AIM ENGINE
----------------------------------------------------------------
local silentOn, silentSpoof, silentReal = false, nil, nil
local silentMissOff, silentNextRoll, silentLastTarget = Vector3.zero, 0, nil
local silentFlickSaved = nil

-- R6/R15 equivalents, so a picked part still resolves on the other rig type (curzs: Core.Fallback).
local SILENT_FALLBACK = {
	UpperTorso = "Torso", LowerTorso = "Torso", Torso = "UpperTorso",
	LeftUpperArm = "Left Arm", LeftLowerArm = "Left Arm", LeftHand = "Left Arm",
	RightUpperArm = "Right Arm", RightLowerArm = "Right Arm", RightHand = "Right Arm",
	LeftUpperLeg = "Left Leg", LeftLowerLeg = "Left Leg", LeftFoot = "Left Leg",
	RightUpperLeg = "Right Leg", RightLowerLeg = "Right Leg", RightFoot = "Right Leg",
	["Left Arm"] = "LeftUpperArm", ["Right Arm"] = "RightUpperArm",
	["Left Leg"] = "LeftUpperLeg", ["Right Leg"] = "RightUpperLeg",
}
local function silentPartMatches(name)
	return name == Silent.part or SILENT_FALLBACK[Silent.part] == name
end

-- Body parts per character, refreshed every 1.5s instead of GetChildren on every call.
local partCache = setmetatable({}, { __mode = "k" })
local function bodyParts(char)
	local c = partCache[char]
	local now = os.clock()
	if not c or now - c.t > 1.5 then
		local list = {}
		for _, part in ipairs(char:GetChildren()) do
			if part:IsA("BasePart") then list[#list + 1] = part end
		end
		c = { t = now, list = list }
		partCache[char] = c
	end
	return c.list
end

local function silentPick(char, origin)
	-- "Closest" picks from every body part; HumanoidRootPart is only in the pool unless Ignore
	-- HumanoidRootPart is on (which also turns a HumanoidRootPart hit part into "Closest").
	local all = Silent.part == "Closest" or (Silent.ignoreHRP and Silent.part == "HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local best, bestD = nil, math.huge
	for _, part in ipairs(bodyParts(char)) do
		if part.Parent then
			local ok
			if all then ok = not (Silent.ignoreHRP and part.Name == "HumanoidRootPart") else ok = silentPartMatches(part.Name) end
			if ok then
				local sp, on = cam:WorldToViewportPoint(part.Position)
				if on then
					local d = (Vector2.new(sp.X, sp.Y) - origin).Magnitude
					if d < bestD then best, bestD = part, d end
				end
			end
		end
	end
	return best
end

-- Current targeting radius: the FOV slider, or the smoothed dynamic radius.
local function silentRadius()
	return math.max((Silent.dynFov and Silent.radius) or Silent.fovSize, 1)
end
-- Dynamic FOV: the closer the nearest enemy, the bigger the radius (between Minimum and Maximum);
-- Silent.radius eases toward that goal at FOV Transition Speed.
local function silentUpdateRadius(dt)
	if not Silent.dynFov then
		Silent.radius = Silent.fovSize
		return
	end
	local lo, hi = math.min(Silent.fovMin, Silent.fovMax), math.max(Silent.fovMin, Silent.fovMax)
	local lroot = localRootPos()
	local nearest
	if lroot then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP then
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r then
					local d = (r.Position - lroot).Magnitude
					if not nearest or d < nearest then nearest = d end
				end
			end
		end
	end
	local goal = nearest and (lo + (hi - lo) * math.clamp(1 - nearest / 300, 0, 1)) or hi
	local cur = Silent.radius or goal
	local rate = 1 + Silent.dynSpeed * 0.3
	Silent.radius = cur + (goal - cur) * (1 - math.exp(-dt * rate))
end

-- Prediction lead: where the target will be, as an offset from its current part position.
local function silentLead(p, char)
	if not Silent.pred then return Vector3.zero end
	local root = char:FindFirstChild("HumanoidRootPart")
	local vel = root and measuredVel(p, root) or Vector3.zero
	if Silent.velCheck then
		local minSpeed = (100 - Silent.velSens) * 0.2
		local speed = vel.Magnitude
		if speed < minSpeed or speed > 300 then return Vector3.zero end
	end
	local tx = Silent.predX / 100 * 0.25
	local ty = Silent.predY / 100 * 0.25
	if vel.Y > 2 then
		ty += Silent.predJump / 100 * 0.25
	elseif vel.Y < -2 then
		ty += Silent.predFall / 100 * 0.25
	end
	return Vector3.new(vel.X * tx, vel.Y * ty, vel.Z * tx)
end

-- Everything that makes a player a valid silent target, in one place: alive, target checks, in
-- range, a pickable part on screen within `radius` of the cursor, and visible if Wall check is on.
local function silentCandidate(p, mp, radius)
	if not plAllowed(p, "silent") then return nil end
	local cam = workspace.CurrentCamera
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (cam and char and hum and hum.Health > 0) then return nil end
	if Silent.deadCheck and isDead(p) then return nil end
	if Silent.grabCheck and isGrabbed(char) then return nil end
	if Silent.ffCheck and char:FindFirstChildOfClass("ForceField") then return nil end
	if Silent.ignoreAir and hum.FloorMaterial == Enum.Material.Air then return nil end
	local troot = char:FindFirstChild("HumanoidRootPart")
	local lroot = localRootPos()
	if lroot and troot and (troot.Position - lroot).Magnitude > Silent.range then return nil end
	-- cheap cull: if the root is further from the cursor than the radius plus the character's own
	-- on-screen size, none of its parts can be inside the FOV, so skip the per-part loop
	if troot then
		local rp = cam:WorldToViewportPoint(troot.Position)
		if rp.Z <= 0 then return nil end
		local sizePx = 7 * cam.ViewportSize.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2) * rp.Z)
		if (Vector2.new(rp.X, rp.Y) - mp).Magnitude > radius + sizePx then return nil end
	end
	local part = silentPick(char, mp)
	if not part then return nil end
	local sp, on = cam:WorldToViewportPoint(part.Position)
	if not on then return nil end
	local d = (Vector2.new(sp.X, sp.Y) - mp).Magnitude
	if d > radius then return nil end
	if Silent.wall and not visibleFrom(cam.CFrame.Position, part, char) then return nil end
	return part, d
end
-- Default targeting: the player whose part is closest to the mouse.
local function silentNearest(mp)
	local radius = silentRadius()
	local best, bestD = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then
			local part, d = silentCandidate(p, mp, radius)
			if part and d < bestD then best, bestD = p, d end
		end
	end
	return best
end

-- Continuous flick, ported from curzs V3's Core.flickAt: a plain CFrame.lookAt(camPos, aim) aims
-- from the camera's dead center, but this game fires along the MOUSE'S screen ray through the
-- camera. flickAt corrects for that with the cross product between the cursor's ray and the vector
-- to the target, so the camera orientation used is the one whose ray-through-the-cursor actually
-- points at the target. It runs every Heartbeat while a target is locked.
local function silentFlickAt(camPos, aim)
	local c = workspace.CurrentCamera
	if not c then return end
	if silentFlickSaved then c.CFrame = silentFlickSaved end
	local real = c.CFrame
	local base = CFrame.lookAt(camPos, aim)
	c.CFrame = base
	local mp = UIS:GetMouseLocation()
	local ray = c:ViewportPointToRay(mp.X, mp.Y).Direction.Unit
	local toTarget = (aim - camPos).Unit
	local axis = ray:Cross(toTarget)
	silentFlickSaved = real
	if axis.Magnitude >= 1e-5 then
		local angle = math.acos(math.clamp(ray:Dot(toTarget), -1, 1))
		c.CFrame = CFrame.new(camPos) * CFrame.fromAxisAngle(axis.Unit, angle) * base.Rotation
	end
end
-- Puts the real camera back at the very START of the render frame (RenderPriority.First, same as
-- curzs's BindToRenderStep(..., Core.unflick)), before the camera script reads the CFrame.
local unflickBind = "EgosUnflick"
pcall(RunService.UnbindFromRenderStep, RunService, unflickBind)
RunService:BindToRenderStep(unflickBind, Enum.RenderPriority.First.Value, function()
	if silentFlickSaved then
		local c = workspace.CurrentCamera
		if c then c.CFrame = silentFlickSaved end
		silentFlickSaved = nil
	end
end)

-- Stops silent aim cleanly (out of FOV, key released, no gun, ...). If it was active, the real
-- cursor position is sent once so the server's aim snaps back immediately.
local function silentRelease()
	local was = silentOn
	silentOn, silentSpoof, silentLastTarget = false, nil, nil
	Silent.target = nil
	if was and not SILENT_BLOCKED and holdingGun() then
		pcall(function() sendAim(mouse.Hit.Position) end)
	end
end

-- Keeps the server's mouse position pinned to the target (UpdateMos Method). curzs sends from
-- Heartbeat, Stepped, RenderStepped and the click itself, so whichever step the game's gun script
-- reads on, the value is current.
local function silentPush()
	if silentOn and silentSpoof and SilentBind:IsActive() and holdingGun() then
		local aim = Silent.force and silentReal or silentSpoof
		if aim then sendAim(aim) end
	end
end
connect(RunService.Stepped, silentPush)
connect(RunService.RenderStepped, silentPush)
connect(UIS.InputBegan, function(input, processed)
	if not processed
		and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2) then
		silentPush()
	end
end)

connect(RunService.Heartbeat, function(dt)
	-- Works the same for Toggle / Hold / Always: everything hangs off SilentBind:IsActive().
	if SILENT_BLOCKED or not SilentBind:IsActive() then
		silentRelease()
		return
	end
	-- Nothing to aim with -> no work at all (this is what keeps Always mode cheap).
	if not holdingGun() or (Silent.weapon and not trigWeaponClass()) then
		silentRelease()
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then silentRelease() return end
	local mp = UIS:GetMouseLocation()
	silentUpdateRadius(dt)
	local radius = silentRadius()

	-- The target has to be inside the FOV every tick; the moment it isn't, silent aim lets go.
	local target
	if Silent.sync then
		local lt = aimActive and lockedTarget or nil
		if lt and lt.Parent == Players and silentCandidate(lt, mp, radius) then target = lt end
	else
		local last = silentLastTarget
		if Silent.sticky and last and last.Parent == Players and silentCandidate(last, mp, radius * 1.8) then
			target = last
		end
		target = target or silentNearest(mp)
	end

	local char = target and target.Character
	local part = char and silentPick(char, mp)
	if not part then
		silentRelease()
		return
	end

	local hc = Silent.hit / 100
	local real = part.Position + silentLead(target, char)
	silentReal = real
	local now = os.clock()
	if now >= silentNextRoll then
		silentNextRoll = now + 0.3 + math.random() * 0.3
		if math.random() < (1 - hc) ^ 1.2 then
			local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			silentMissOff = (dir.Magnitude > 0 and dir.Unit or Vector3.yAxis) * (3 + math.random() * 4)
		else
			silentMissOff = Vector3.zero
		end
	end
	if Silent.force or hc >= 1 then
		silentSpoof = real
	else
		local goal = real + silentMissOff
		if silentLastTarget ~= target or not silentSpoof then
			silentSpoof = goal
		else
			silentSpoof = silentSpoof:Lerp(goal, 1 - math.exp(-dt * (2 + 38 * hc ^ 1.3)))
		end
	end
	silentLastTarget = target
	silentOn = true
	Silent.target = target

	local aim = Silent.force and silentReal or silentSpoof
	sendAim(aim)
	local head = LP.Character and LP.Character:FindFirstChild("Head")
	silentFlickAt(head and head.Position or cam.CFrame.Position, aim)
end)

----------------------------------------------------------------
-- ====================  VISUALS TAB (ESP)  ======================
----------------------------------------------------------------
local ESP = {
	enabled = false, box = false, boxType = "Corner", name = false, dist = false, weapon = false, health = false,
	boxColor = GOLD, nameColor = WHITE, distColor = WHITE,
	weaponColor = WHITE,
	healthHigh = Color3.fromRGB(70, 255, 110), healthLow = Color3.fromRGB(255, 60, 60),
	tracer = false, tracerColor = GOLD, tracerOrigin = "Bottom", tracerTarget = "Feet", tracerThick = 1,
}

build("Visuals", function()
	local section = VisualsTab:AddLeftGroupbox("ESP")
	addKey(section:AddToggle("esp_enabled", { Text = "Enabled", Default = false,
		Callback = function(v) EspBind:SetEnabled(v) end }), "esp_key", "None")
	section:AddDropdown("esp_mode", { Text = "Mode", Values = MODES, Default = indexOf(MODES, "Toggle"),
		Callback = function(v) EspBind:SetMode(v) end })

	section:AddToggle("esp_names", { Text = "Names", Default = false, Callback = function(v) ESP.name = v end })
		:AddColorPicker("esp_name_color", { Default = WHITE, Title = "Name Color",
			Callback = function(c) ESP.nameColor = c end })
	section:AddToggle("esp_boxes", { Text = "Boxes", Default = false, Callback = function(v) ESP.box = v end })
		:AddColorPicker("esp_box_color", { Default = GOLD, Title = "Box Color",
			Callback = function(c) ESP.boxColor = c end })
	section:AddDropdown("esp_box_type", { Text = "Box Type", Values = { "Corner", "Full" }, Default = 1,
		Callback = function(v) ESP.boxType = v end })
	local hpToggle = section:AddToggle("esp_healthbar", { Text = "Healthbar", Default = false,
		Callback = function(v) ESP.health = v end })
	hpToggle:AddColorPicker("esp_hp_high", { Default = Color3.fromRGB(70, 255, 110), Title = "High HP Color",
		Callback = function(c) ESP.healthHigh = c end })
	hpToggle:AddColorPicker("esp_hp_low", { Default = Color3.fromRGB(255, 60, 60), Title = "Low HP Color",
		Callback = function(c) ESP.healthLow = c end })
	section:AddToggle("esp_distance", { Text = "Distance", Default = false, Callback = function(v) ESP.dist = v end })
		:AddColorPicker("esp_dist_color", { Default = WHITE, Title = "Distance Color",
			Callback = function(c) ESP.distColor = c end })
	section:AddToggle("esp_weapon", { Text = "Weapon", Default = false, Callback = function(v) ESP.weapon = v end })
		:AddColorPicker("esp_weapon_color", { Default = WHITE, Title = "Weapon Color",
			Callback = function(c) ESP.weaponColor = c end })

	local trSec = VisualsTab:AddRightGroupbox("Tracers")
	trSec:AddToggle("esp_tracer", { Text = "Tracer", Default = false, Callback = function(v) ESP.tracer = v end })
		:AddColorPicker("esp_tracer_color", { Default = GOLD, Title = "Tracer Color",
			Callback = function(c) ESP.tracerColor = c end })
	trSec:AddDropdown("esp_tracer_origin", { Text = "Tracer origin", Values = { "Mouse", "Top", "Center", "Bottom" },
		Default = 4, Callback = function(v) ESP.tracerOrigin = v end })
	trSec:AddDropdown("esp_tracer_target", { Text = "Tracer target", Values = { "Feet", "Torso", "Head" },
		Default = 1, Callback = function(v) ESP.tracerTarget = v end })
	trSec:AddSlider("esp_tracer_thick", { Text = "Tracer thickness", Default = 1, Min = 1, Max = 4, Rounding = 0,
		Callback = function(v) ESP.tracerThick = v end })
end)

----------------------------------------------------------------
-- ESP LAYOUT + DOCKED ESP PREVIEW (Scythe.cc style)
-- One layout is used by BOTH the real ESP and the preview, so they can never disagree.
----------------------------------------------------------------
ESP.pos = { name = "Top", dist = "Bottom", weapon = "Bottom", hp = "Left" } -- Top / Bottom / Left / Right
ESP.items = { name = { key = "name" }, dist = { key = "dist" }, weapon = { key = "weapon" } }
ESP.list, ESP.wc = {}, {}
ESP.previewOn, ESP.previewSpin = false, true

;(function()
	local LAY = {
		hasHp = false, ext = { Top = 0, Bottom = 0, Left = 0, Right = 0 },
		hp = { x = 0, y = 0, w = 0, h = 0, vertical = true },
		pos = { name = { cx = 0, ty = 0 }, dist = { cx = 0, ty = 0 }, weapon = { cx = 0, ty = 0 } },
	}
	-- x,y,fw,fh = the box. list[1..n] = { key, w, h }. Returns LAY (shared table: read it right away).
	-- Corner box geometry, shared by the real ESP and the preview: 8 segments { x1, y1, x2, y2 }.
	local CS = {}
	for i = 1, 8 do CS[i] = { 0, 0, 0, 0 } end
	ESP.cornerSegs = function(x, y, fw, fh)
		local l = math.max(math.floor(math.min(fw, fh) * 0.28), 3)
		local r, b = x + fw, y + fh
		local function set(i, x1, y1, x2, y2) local c = CS[i]; c[1], c[2], c[3], c[4] = x1, y1, x2, y2 end
		set(1, x, y, x + l, y);   set(2, x, y, x, y + l)
		set(3, r, y, r - l, y);   set(4, r, y, r, y + l)
		set(5, x, b, x + l, b);   set(6, x, b, x, b - l)
		set(7, r, b, r - l, b);   set(8, r, b, r, b - l)
		return CS
	end
	ESP.layout = function(x, y, fw, fh, hpOn, list, n)
		local ext = LAY.ext
		ext.Top, ext.Bottom, ext.Left, ext.Right = 3, 3, 3, 3
		LAY.hasHp = hpOn and true or false
		if hpOn then
			local s, h = ESP.pos.hp, LAY.hp
			if s == "Right" then
				h.x, h.y, h.w, h.h, h.vertical = x + fw + 2, y - 1, 5, fh + 2, true; ext.Right = 10
			elseif s == "Top" then
				h.x, h.y, h.w, h.h, h.vertical = x - 1, y - 7, fw + 2, 5, false; ext.Top = 10
			elseif s == "Bottom" then
				h.x, h.y, h.w, h.h, h.vertical = x - 1, y + fh + 2, fw + 2, 5, false; ext.Bottom = 10
			else
				h.x, h.y, h.w, h.h, h.vertical = x - 7, y - 1, 5, fh + 2, true; ext.Left = 10
			end
		end
		local sideL, sideR = 0, 0
		for i = 1, n do
			local it = list[i]
			local s, p = ESP.pos[it.key], LAY.pos[it.key]
			if s == "Top" then
				p.cx, p.ty = x + fw / 2, y - ext.Top - it.h
				ext.Top += it.h + 1
			elseif s == "Left" then
				p.cx, p.ty = x - ext.Left - it.w / 2, y + sideL
				sideL += it.h + 1
			elseif s == "Right" then
				p.cx, p.ty = x + fw + ext.Right + it.w / 2, y + sideR
				sideR += it.h + 1
			else
				p.cx, p.ty = x + fw / 2, y + fh + ext.Bottom
				ext.Bottom += it.h + 1
			end
		end
		return LAY
	end
end)()

;(function()
	local CAS = game:GetService("ContextActionService")
	local TextService = game:GetService("TextService")
	local gui = Library.ScreenGui
	local FONT = Library.Font
	local WIN_W = 250
	local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
	local GREY = Color3.fromRGB(170, 170, 170)
	local SLOTS = { "Top", "Bottom", "Left", "Right" }
	local KEYS = { "name", "dist", "weapon" }

	local function mk(class, props)
		local o = Instance.new(class)
		for k, v in pairs(props) do if k ~= "Parent" then o[k] = v end end
		if props.Parent then o.Parent = props.Parent end
		return o
	end
	local function theme(o, map) pcall(function() Library:AddToRegistry(o, map) end) end
	local function stroke(p, col, th, tr, mode)
		return mk("UIStroke", { Color = col, Thickness = th, Transparency = tr or 0,
			LineJoinMode = Enum.LineJoinMode.Miter, ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Contextual, Parent = p })
	end
	local function plabel(parent, text, props)
		local p = { BackgroundTransparency = 1, Font = FONT, Text = text, TextSize = 13, TextColor3 = WHITE,
			TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 1, ZIndex = 9, Parent = parent }
		for k, v in pairs(props or {}) do p[k] = v end
		local l = mk("TextLabel", p)
		stroke(l, BLACK, 1)
		return l
	end

	local function pointer()
		local t = getgenv().EgosTouch
		if t then return Vector2.new(t.Position.X, t.Position.Y) + game:GetService("GuiService"):GetGuiInset() end
		return UIS:GetMouseLocation()
	end
	-- ───────── window (a sibling of the menu inside Linoria's own ScreenGui) ─────────
	local winOuter = mk("Frame", { BackgroundColor3 = BLACK, BorderColor3 = BLACK, Size = UDim2.fromOffset(WIN_W, 400),
		Visible = false, ZIndex = 2, Parent = gui })
	local win = mk("Frame", { BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor,
		BorderMode = Enum.BorderMode.Inset, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = winOuter })
	theme(win, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
	local accentBar = mk("Frame", { BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2), ZIndex = 4, Parent = win })
	theme(accentBar, { BackgroundColor3 = "AccentColor" })
	Silent.espPreviewGui = winOuter -- destroyed by the existing unload cleanup
	local espO = Window.Logo and Window.Logo.make(winOuter) -- same logo overlay as the menu
	if Window.Logo then
		-- docked: the preview moves together with the menu, so it shows the logo too
		table.insert(Window.Logo.followers, function()
			if not ESP.detached and winOuter.Visible and espO then espO.ping() end
		end)
	end
	plabel(win, "ESP Preview", { Position = UDim2.fromOffset(7, 4), Size = UDim2.new(1, -70, 0, 16) })

	local resetBtn = mk("TextButton", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -5), Size = UDim2.fromOffset(52, 14), Font = FONT, Text = "[reset]", TextSize = 12,
		TextColor3 = GREY, AutoButtonColor = false, ZIndex = 9, Parent = win })
	stroke(resetBtn, BLACK, 1)

	local hintDefault = "LMB rotate | wheel zoom"
	local hint = plabel(win, hintDefault, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -19),
		Size = UDim2.new(1, -16, 0, 14), TextSize = 11, TextColor3 = Color3.fromRGB(150, 150, 150),
		TextTruncate = Enum.TextTruncate.AtEnd, Visible = false }) -- no help text in the window any more

	local vpOuter = mk("Frame", { BackgroundColor3 = BLACK, BorderColor3 = BLACK, Position = UDim2.fromOffset(8, 24),
		Size = UDim2.new(1, -16, 1, -54), ZIndex = 4, Parent = win })
	local vpInner = mk("Frame", { BackgroundColor3 = Color3.fromRGB(16, 16, 16), BorderColor3 = Library.OutlineColor,
		BorderMode = Enum.BorderMode.Inset, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 5, Parent = vpOuter })
	local vp = mk("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(170, 170, 170), LightColor = WHITE, LightDirection = Vector3.new(-0.4, -0.8, -0.6),
		ZIndex = 6, Parent = vpInner })
	local cam = mk("Camera", { FieldOfView = 40, Parent = vp })
	vp.CurrentCamera = cam
	local overlay = mk("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true,
		ZIndex = 7, Parent = vpInner })
	local loading = plabel(overlay, "loading avatar...", { Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, TextColor3 = Color3.fromRGB(150, 150, 150), ZIndex = 20 })

	-- ESP visuals (same layering as the real Drawing objects)
	local function rect(z, col, th)
		local f = mk("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = z, Parent = overlay })
		return f, stroke(f, col, th, 0, Enum.ApplyStrokeMode.Border)
	end
	local function solid(z, col, round)
		local f = mk("Frame", { BackgroundColor3 = col, BorderSizePixel = 0, Visible = false, ZIndex = z, Parent = overlay })
		if round then mk("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f }) end
		return f
	end
	local lineOut, line = solid(9, BLACK), solid(10, WHITE)
	lineOut.AnchorPoint, line.AnchorPoint = Vector2.new(0.5, 0.5), Vector2.new(0.5, 0.5)
	local dotOut, dot = solid(9, BLACK, true), solid(10, WHITE, true)
	dotOut.AnchorPoint, dot.AnchorPoint = Vector2.new(0.5, 0.5), Vector2.new(0.5, 0.5)
	local boxOut = rect(11, BLACK, 3)
	local box, boxStroke = rect(12, WHITE, 1)
	local cornOut, corn = {}, {}
	for i = 1, 8 do cornOut[i] = solid(11, BLACK); corn[i] = solid(12, WHITE) end
	local hpBack, hpFill = solid(13, BLACK), solid(14, Color3.fromRGB(70, 255, 110))

	local ghostStrokes = {}
	local function ghost(w, h, centered)
		local f = mk("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 15,
			AnchorPoint = centered and Vector2.new(0.5, 0.5) or Vector2.zero, Size = UDim2.fromOffset(w, h), Parent = overlay })
		local s = stroke(f, Library.AccentColor, 1, 0.65, Enum.ApplyStrokeMode.Border)
		ghostStrokes[#ghostStrokes + 1] = s
		return { frame = f, stroke = s }
	end
	local hpGhosts = {}
	for _, s in ipairs(SLOTS) do hpGhosts[s] = ghost(5, 20, false) end

	local L = {}
	for _, key in ipairs(KEYS) do
		local lbl = plabel(overlay, "", { AnchorPoint = Vector2.new(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundColor3 = BLACK, ZIndex = 17, Visible = false, Active = true })
		L[key] = { lbl = lbl, w = 40, h = 14, cur = nil, text = nil, ghosts = {} }
		for _, s in ipairs(SLOTS) do L[key].ghosts[s] = ghost(40, 14, true) end
	end
	local hpHit = mk("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Active = true, Visible = false,
		ZIndex = 18, Parent = overlay })

	-- ───────── avatar: R6, idle pose, accessories placed by hand ─────────
	local model, ref, baseDist, loadId, loadStarted = nil, nil, 8, 0, false
	local function setStatus(t) loading.Visible = true; loading.Text = t end
	local function withTimeout(sec, fn)
		local done, result = false, nil
		task.spawn(function()
			local ok, r = pcall(fn)
			if ok then result = r end
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < sec do task.wait(0.1) end
		return result
	end
	local function fromDescriptionR6()
		return withTimeout(15, function()
			local desc = Players:GetHumanoidDescriptionFromUserId(LP.UserId)
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
		end)
	end
	local function fromCharacter()
		local char = LP.Character
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if not h or h.RigType ~= Enum.HumanoidRigType.R6 then return nil end
		return withTimeout(5, function()
			local saved = {}
			for _, d in ipairs(char:GetDescendants()) do
				local ok, v = pcall(function() return d.Archivable end)
				if ok and v == false then saved[#saved + 1] = d; pcall(function() d.Archivable = true end) end
			end
			local was = char.Archivable
			char.Archivable = true
			local clone = char:Clone()
			char.Archivable = was
			for _, d in ipairs(saved) do pcall(function() d.Archivable = false end) end
			return clone
		end)
	end
	local function fromUserId()
		return withTimeout(10, function() return Players:CreateHumanoidModelFromUserId(LP.UserId) end)
	end
	local function resolveJoints(m, rootPart)
		local adj = {}
		for _, j in ipairs(m:GetDescendants()) do
			if (j:IsA("Motor6D") or j:IsA("Weld")) and j.Part0 and j.Part1 then
				adj[j.Part0] = adj[j.Part0] or {}
				adj[j.Part1] = adj[j.Part1] or {}
				table.insert(adj[j.Part0], j)
				table.insert(adj[j.Part1], j)
			end
		end
		local seen, queue, qi = { [rootPart] = true }, { rootPart }, 1
		while queue[qi] do
			local p = queue[qi]
			qi += 1
			for _, j in ipairs(adj[p] or {}) do
				local child, cf
				if j.Part0 == p then child, cf = j.Part1, p.CFrame * j.C0 * j.C1:Inverse()
				else child, cf = j.Part0, p.CFrame * j.C1 * j.C0:Inverse() end
				if child and not seen[child] then
					seen[child] = true
					child.CFrame = cf
					table.insert(queue, child)
				end
			end
		end
		for _, a in ipairs(m:GetChildren()) do
			local handle = a:IsA("Accessory") and a:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") and not seen[handle] then
				for _, att in ipairs(handle:GetChildren()) do
					if att:IsA("Attachment") then
						local body
						for part in pairs(seen) do
							local b = part:FindFirstChild(att.Name)
							if b and b:IsA("Attachment") then body = b break end
						end
						if body then handle.CFrame = body.WorldCFrame * att.CFrame:Inverse() break end
					end
				end
			end
		end
	end
	local function prepare(m)
		if not m then return false, "nothing returned" end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BaseScript") or d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("SurfaceGui")
				or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("Tool") or d:IsA("Animator") or d:IsA("AnimationController") then
				pcall(function() d:Destroy() end)
			end
		end
		local parts = 0
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				parts += 1
				d.Anchored = true
				pcall(function() d.LocalTransparencyModifier = 0 end)
			elseif d:IsA("Motor6D") then
				pcall(function() d.Transform = CFrame.new() end)
			end
		end
		if parts == 0 then return false, "no parts" end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
		local rootPart = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		if not rootPart then return false, "no root part" end
		m.Name = "PreviewModel"
		pcall(function() m.PrimaryPart = rootPart end)
		pcall(function() m:PivotTo(CFrame.new()) end)
		m.Parent = vp
		resolveJoints(m, rootPart)
		local _, size = m:GetBoundingBox()
		if size.Magnitude < 1 then m.Parent = nil return false, "empty bounds" end
		local head = m:FindFirstChild("Head")
		local rp = rootPart.Position
		local topY = head and (head.Position.Y + head.Size.Y / 2 + 0.1) or (rp.Y + 2.8)
		local botY = rp.Y - math.max((hum and hum.HipHeight or 2) + 1, 3)
		local focus = Vector3.new(rp.X, (topY + botY) / 2, rp.Z)
		if model then model:Destroy() end
		model = m
		baseDist = ((topY - botY) / 2) / math.tan(math.rad(cam.FieldOfView / 2)) * 1.6
		ref = { head = head, root = rootPart, hum = hum, focus = focus }
		cam.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0, -baseDist), focus)
		loading.Visible = false
		return true
	end
	local function loadAvatar()
		loadId += 1
		local id = loadId
		task.spawn(function()
			setStatus("loading avatar...")
			local sources = {
				{ "building R6 from your avatar", fromDescriptionR6 },
				{ "cloning your R6 character", fromCharacter },
				{ "building from userId", fromUserId },
			}
			local why = "?"
			for _, s in ipairs(sources) do
				if not winOuter.Parent or id ~= loadId then return end
				setStatus(s[1] .. "...")
				local ok, m = pcall(s[2])
				local good, reason = prepare(ok and m or nil)
				if good then return end
				why = s[1] .. ": " .. tostring(reason)
			end
			if winOuter.Parent and id == loadId then setStatus("avatar failed (" .. why .. ")\nclick [reset] to retry") end
		end)
	end

	-- ───────── docking: attached to the menu, only while the Visuals tab is open ─────────
	local tabOn = false
	local show0, hide0 = VisualsTab.ShowTab, VisualsTab.HideTab
	VisualsTab.HideTab = function(self) tabOn = false; return hide0(self) end
	VisualsTab.ShowTab = function(self) show0(self); tabOn = true end

	local dockSide, dockLastX, flipT0, flipFrom = nil, 0, -10, 0
	local FLIP_TIME = 0.28
	ESP.detached, ESP.detPos, ESP.detH = false, nil, 420
	local TRANS = 0.32
	local trans = nil -- glide between docked and free positions
	local popScale = Instance.new("UIScale")
	popScale.Parent = winOuter
	-- a small lift when the preview detaches or docks again
	local function pop()
		popScale.Scale = 1
		local up = TweenService:Create(popScale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.03 })
		up.Completed:Connect(function()
			TweenService:Create(popScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end)
		up:Play()
	end
	local function startTrans()
		trans = { t0 = os.clock(), pos = winOuter.AbsolutePosition, size = winOuter.AbsoluteSize }
	end
	-- where the docked window would sit right now
	local function dockSlot(holder)
		local ap, as = holder.AbsolutePosition, holder.AbsoluteSize
		local sw = gui.AbsoluteSize.X
		local right = ap.X + as.X + 3
		local x = (right + WIN_W > sw) and (ap.X - WIN_W - 3) or right
		return Vector2.new(x, ap.Y)
	end
	ESP.detach = function(pos)
		ESP.detached = true
		ESP.detPos = pos
		ESP.detH = winOuter.AbsoluteSize.Y
		dockSide = nil
		pop()
	end
	ESP.attach = function()
		startTrans()
		ESP.detached = false
		dockSide = nil
		pop()
	end
	local function updateDock()
		local holder = Window.Holder
		local show = ESP.previewOn and holder and holder.Visible and (ESP.detached or tabOn)
		winOuter.Visible = show and true or false
		if not show then dockSide = nil; trans = nil return end
		local tpos, tsize
		if ESP.detached then
			local sw, sh = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
			local p = ESP.detPos or Vector2.new(20, 60)
			p = Vector2.new(math.clamp(p.X, 0, math.max(sw - WIN_W, 0)), math.clamp(p.Y, 0, math.max(sh - 60, 0)))
			ESP.detPos = p
			tpos, tsize = p, Vector2.new(WIN_W, ESP.detH)
		else
			local ap, as = holder.AbsolutePosition, holder.AbsoluteSize
			local sw = gui.AbsoluteSize.X
			local side = (ap.X + as.X + 3 + WIN_W > sw) and "left" or "right"
			local x = (side == "right") and (ap.X + as.X + 3) or (ap.X - WIN_W - 3)
			if dockSide ~= nil and side ~= dockSide then flipT0, flipFrom = os.clock(), dockLastX end
			dockSide = side
			local t = (os.clock() - flipT0) / FLIP_TIME
			if t < 1 then x = flipFrom + (x - flipFrom) * (1 - (1 - t) ^ 3) end
			dockLastX = x
			tpos, tsize = Vector2.new(x, ap.Y), Vector2.new(WIN_W, as.Y)
		end
		if trans then
			local t = (os.clock() - trans.t0) / TRANS
			if t >= 1 then
				trans = nil
			else
				local e = 1 - (1 - t) ^ 3
				tpos = trans.pos:Lerp(tpos, e)
				tsize = trans.size:Lerp(tsize, e)
			end
		end
		winOuter.Size = UDim2.fromOffset(tsize.X, tsize.Y)
		winOuter.Position = UDim2.fromOffset(tpos.X, tpos.Y)
	end

	-- ───────── input ─────────
	local State = { yaw = 0.35, pitch = 0.12, zoom = 1 }
	local rotating, lastMouse = false, nil
	local drag, hover = nil, nil
	local overWin = false
	vpOuter.MouseEnter:Connect(function() overWin = true end)
	vpOuter.MouseLeave:Connect(function() overWin = false end)
	local function overPreview() return winOuter.Visible and overWin end
	-- GetMouseLocation includes the top-bar inset, AbsolutePosition doesn't (unless the gui ignores
	-- the inset): that mismatch was the Mouse tracer origin being offset in the preview.
	local function mouseLocal()
		local m = pointer()
		if not gui.IgnoreGuiInset then m = m - GuiService:GetGuiInset() end
		return m - overlay.AbsolutePosition
	end

	-- Drag the preview by its title bar, like the menu: it detaches as soon as you move it. Let go
	-- close to the menu (or double-click the title bar) and it glides back and docks again.
	local dragWin, lastClick = nil, 0
	local hdr = mk("TextButton", { BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 22), ZIndex = 8, Parent = win })
	hdr.InputBegan:Connect(function(i)
		if (i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch) then return end
		local now = os.clock()
		if ESP.detached and now - lastClick < 0.35 then
			lastClick, dragWin = 0, nil
			ESP.attach()
			return
		end
		lastClick = now
		local ap = winOuter.AbsolutePosition
		dragWin = { m0 = pointer(), p0 = Vector2.new(ap.X, ap.Y), moved = false }
	end)
	connect(UIS.InputChanged, function(i)
		if not dragWin or (i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch) then return end
		local d = pointer() - dragWin.m0
		if not dragWin.moved then
			if d.Magnitude < 5 then return end
			dragWin.moved = true
			if not ESP.detached then ESP.detach(dragWin.p0) end
		end
		ESP.detPos = dragWin.p0 + d
		if espO then espO.ping() end
	end)
	connect(UIS.InputEnded, function(i)
		if (i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch) or not dragWin then return end
		local w = dragWin
		dragWin = nil
		if w.moved and ESP.detached and ESP.detPos and Window.Holder then
			if (ESP.detPos - dockSlot(Window.Holder)).Magnitude < 70 then ESP.attach() end
		end
	end)

	local hpCur, hpVertical = nil, true
	local function beginDrag(kind, p0)
		drag = { kind = kind, p0 = p0, in0 = pointer() }
		hover = (kind == "hp") and ESP.pos.hp or ESP.pos[kind]
	end
	local function dragPoint() return drag.p0 + (pointer() - drag.in0) end

	for _, key in ipairs(KEYS) do
		local l = L[key]
		l.lbl.InputBegan:Connect(function(i)
			if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) and l.cur then beginDrag(key, l.cur) end
		end)
	end
	hpHit.InputBegan:Connect(function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) and hpCur then
			beginDrag("hp", Vector2.new(hpCur.x + hpCur.w / 2, hpCur.y + hpCur.h / 2))
		end
	end)

	connect(UIS.InputBegan, function(i)
		local t = i.UserInputType == Enum.UserInputType.Touch and Enum.UserInputType.MouseButton1 or i.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.MouseButton2 then return end
		if not overPreview() then return end
		task.defer(function()
			if drag then return end
			rotating, lastMouse = true, pointer()
		end)
	end)
	connect(UIS.InputEnded, function(i)
		local t = i.UserInputType == Enum.UserInputType.Touch and Enum.UserInputType.MouseButton1 or i.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 then rotating, lastMouse = false, nil end
		if t == Enum.UserInputType.MouseButton1 and drag then
			local d, h = drag, hover
			drag, hover = nil, nil
			if h then ESP.pos[d.kind] = h end
		end
	end)

	pcall(function() CAS:UnbindAction("EgosPreviewWheel") end)
	CAS:BindActionAtPriority("EgosPreviewWheel", function(_, _, input)
		if not winOuter.Parent then
			pcall(function() CAS:UnbindAction("EgosPreviewWheel") end)
			return Enum.ContextActionResult.Pass
		end
		if overPreview() then
			State.zoom = math.clamp(State.zoom * (1 - input.Position.Z * 0.1), 0.35, 2.5)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, 3000, Enum.UserInputType.MouseWheel)

	resetBtn.MouseButton1Click:Connect(function()
		State.yaw, State.pitch, State.zoom = 0.35, 0.12, 1
		if not ref then loadAvatar() end
	end)
	resetBtn.MouseEnter:Connect(function() resetBtn.TextColor3 = Library.AccentColor end)
	resetBtn.MouseLeave:Connect(function() resetBtn.TextColor3 = GREY end)

	-- ───────── render ─────────
	local yaw, pitch, zoom = State.yaw, State.pitch, State.zoom
	local function project(world, cf, W, H, tanHalf)
		local rel = cf:PointToObjectSpace(world)
		local depth = -rel.Z
		local d = math.max(depth, 0.05)
		local p = Vector2.new((0.5 + 0.5 * rel.X / (tanHalf * d * (W / H))) * W, (0.5 - 0.5 * rel.Y / (tanHalf * d)) * H)
		return p, depth > 0 and p.X >= 0 and p.X <= W and p.Y >= 0 and p.Y <= H
	end
	local function edgePoint(cf, worldPos, W, H)
		local rel = cf:PointToObjectSpace(worldPos)
		local dir = Vector2.new(rel.X, -rel.Y)
		if dir.Magnitude < 1e-3 then dir = Vector2.new(0, 1) end
		dir = dir.Unit
		local half = Vector2.new(W / 2 - 20, H / 2 - 20)
		local sx = dir.X ~= 0 and half.X / math.abs(dir.X) or math.huge
		local sy = dir.Y ~= 0 and half.Y / math.abs(dir.Y) or math.huge
		return Vector2.new(W / 2, H / 2) + dir * math.min(sx, sy)
	end
	local function setLine(f, a, b, th)
		local d = b - a
		f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
		f.Size = UDim2.fromOffset(d.Magnitude, th)
		f.Rotation = math.deg(math.atan2(d.Y, d.X))
	end
	local function textSize(text)
		local c = ESP.wc["p:" .. text]
		if not c then
			local ok, sz = pcall(function() return TextService:GetTextSize(text, 13, FONT, Vector2.new(400, 50)) end)
			c = ok and sz.X or #text * 7
			ESP.wc["p:" .. text] = c
		end
		return c + 8
	end

	connect(RunService.RenderStepped, function(dt)
		updateDock()
		if rotating then
			local m = pointer()
			if lastMouse then
				local d = m - lastMouse
				State.yaw += d.X * 0.012
				State.pitch = math.clamp(State.pitch + d.Y * 0.01, -1.2, 1.2)
			end
			lastMouse = m
		elseif ESP.previewSpin then
			State.yaw -= dt * 0.035
		end

		if not winOuter.Visible then rotating, drag, lastMouse = false, nil, nil return end
		if not loadStarted then loadStarted = true; loadAvatar() end
		if not ref then return end
		local W, H = overlay.AbsoluteSize.X, overlay.AbsoluteSize.Y
		if W < 20 or H < 20 then return end

		local ac = Library.AccentColor
		for _, s in ipairs(ghostStrokes) do s.Color = ac end

		local k = 1 - math.exp(-dt * 14)
		yaw += (State.yaw - yaw) * k
		pitch += (State.pitch - pitch) * k
		zoom += (State.zoom - zoom) * k
		local center = ref.focus
		local cp = math.cos(pitch)
		local camPos = center + Vector3.new(math.sin(yaw) * cp, math.sin(pitch), -math.cos(yaw) * cp) * (baseDist * zoom)
		local cf = CFrame.lookAt(camPos, center)
		cam.CFrame = cf
		local tanHalf = math.tan(math.rad(cam.FieldOfView / 2))

		local head, rootPart, hum = ref.head, ref.root, ref.hum
		local rootPos = rootPart.Position
		local topWorld = head and (head.Position + Vector3.new(0, head.Size.Y / 2 + 0.1, 0)) or (rootPos + Vector3.new(0, 2.8, 0))
		local botWorld = rootPos - Vector3.new(0, math.max((hum and hum.HipHeight or 2) + 1, 3), 0)
		local rp = project(rootPos, cf, W, H, tanHalf)
		local top = project(topWorld, cf, W, H, tanHalf)
		local bot = project(botWorld, cf, W, H, tanHalf)
		local bh = math.max(math.abs(bot.Y - top.Y), 4)
		local bw = bh * 0.55
		local x, y = math.floor(rp.X - bw / 2), math.floor(math.min(top.Y, bot.Y))
		local fw, fh = math.floor(bw), math.floor(bh)

		-- box
		local isCorner = ESP.box and ESP.boxType == "Corner"
		local isFull = ESP.box and not isCorner
		boxOut.Visible, box.Visible = isFull, isFull
		if isFull then
			local at, size = UDim2.fromOffset(x, y), UDim2.fromOffset(fw, fh)
			boxOut.Position, boxOut.Size, box.Position, box.Size = at, size, at, size
			boxStroke.Color = ESP.boxColor
		end
		if isCorner then
			local segs = ESP.cornerSegs(x, y, fw, fh)
			for i = 1, 8 do
				local sg = segs[i]
				local px, py = math.min(sg[1], sg[3]), math.min(sg[2], sg[4])
				local sw2, sh2 = math.max(math.abs(sg[3] - sg[1]), 1), math.max(math.abs(sg[4] - sg[2]), 1)
				cornOut[i].Position, cornOut[i].Size = UDim2.fromOffset(px - 1, py - 1), UDim2.fromOffset(sw2 + 2, sh2 + 2)
				corn[i].Position, corn[i].Size = UDim2.fromOffset(px, py), UDim2.fromOffset(sw2, sh2)
				corn[i].BackgroundColor3 = ESP.boxColor
			end
		end
		for i = 1, 8 do cornOut[i].Visible, corn[i].Visible = isCorner, isCorner end

		-- label list (same structure the real ESP builds)
		local list, n = ESP.list, 0
		local realDist = (rootPos - camPos).Magnitude
		local texts = { name = LP.DisplayName, dist = "[" .. math.floor(realDist) .. "m]", weapon = "Revolver" }
		for _, key in ipairs(KEYS) do
			if ESP[key] then
				n += 1
				local it = ESP.items[key]
				it.w, it.h = textSize(texts[key]), 14
				list[n] = it
			end
		end

		-- while dragging: where each slot would put the dragged thing
		local anchors, rects
		local dk = drag and drag.kind
		if dk then
			anchors, rects = {}, {}
			local old = ESP.pos[dk]
			for _, s in ipairs(SLOTS) do
				ESP.pos[dk] = s
				local Lr = ESP.layout(x, y, fw, fh, ESP.health, list, n)
				if dk == "hp" then
					local r = Lr.hp
					rects[s] = { x = r.x, y = r.y, w = r.w, h = r.h, v = r.vertical }
				elseif Lr.pos[dk] then
					anchors[s] = Vector2.new(Lr.pos[dk].cx, Lr.pos[dk].ty + 7)
				end
			end
			ESP.pos[dk] = old
		end
		local Lr = ESP.layout(x, y, fw, fh, ESP.health, list, n)

		-- health bar (any of the 4 sides)
		local wantHp = ESP.health
		hpBack.Visible, hpFill.Visible, hpHit.Visible = wantHp, wantHp, wantHp
		for _, g in pairs(hpGhosts) do g.frame.Visible = false end
		if wantHp then
			local hpDrag = dk == "hp"
			local tg
			if hpDrag then
				local m = dragPoint()
				local best, bd = hover, math.huge
				for s, r in pairs(rects) do
					local d = (Vector2.new(r.x + r.w / 2, r.y + r.h / 2) - m).Magnitude
					if d < bd then best, bd = s, d end
				end
				hover = best
				local r = rects[hover]
				tg = { x = r.x, y = r.y, w = r.w, h = r.h, v = r.v }
			else
				local r = Lr.hp
				tg = { x = r.x, y = r.y, w = r.w, h = r.h, v = r.vertical }
			end
			if not hpCur then hpCur = { x = tg.x, y = tg.y, w = tg.w, h = tg.h } end
			local kk = 1 - math.exp(-dt * (hpDrag and 35 or 16))
			hpCur.x += (tg.x - hpCur.x) * kk
			hpCur.y += (tg.y - hpCur.y) * kk
			hpCur.w += (tg.w - hpCur.w) * kk
			hpCur.h += (tg.h - hpCur.h) * kk
			hpVertical = tg.v
			local frac = 0.05 + 0.95 * (0.5 + 0.5 * math.sin(os.clock() * 0.9))
			local bx, by, bw2, bh2 = math.floor(hpCur.x), math.floor(hpCur.y), math.floor(hpCur.w), math.floor(hpCur.h)
			hpBack.Position, hpBack.Size = UDim2.fromOffset(bx, by), UDim2.fromOffset(bw2, bh2)
			hpHit.Position, hpHit.Size = UDim2.fromOffset(bx - 4, by - 4), UDim2.fromOffset(bw2 + 8, bh2 + 8)
			if hpVertical then
				local fillH = math.max(math.floor((bh2 - 2) * frac), 1)
				hpFill.Position, hpFill.Size = UDim2.fromOffset(bx + 1, by + 1 + (bh2 - 2) - fillH), UDim2.fromOffset(math.max(bw2 - 2, 1), fillH)
			else
				local fillW = math.max(math.floor((bw2 - 2) * frac), 1)
				hpFill.Position, hpFill.Size = UDim2.fromOffset(bx + 1, by + 1), UDim2.fromOffset(fillW, math.max(bh2 - 2, 1))
			end
			hpFill.BackgroundColor3 = ESP.healthLow:Lerp(ESP.healthHigh, frac)
			if hpDrag then
				for s, g in pairs(hpGhosts) do
					local r = rects[s]
					g.frame.Visible = true
					g.frame.Position, g.frame.Size = UDim2.fromOffset(r.x, r.y), UDim2.fromOffset(r.w, r.h)
					g.stroke.Transparency = (s == hover) and 0 or 0.65
				end
			end
		else
			hpCur = nil
			if dk == "hp" then drag = nil end
		end

		-- tracer
		local showTr = false
		if ESP.tracer then
			local o, from = ESP.tracerOrigin, nil
			if o == "Mouse" then
				local m = mouseLocal()
				from = m -- follows the real mouse, also outside the preview
			elseif o == "Top" then from = Vector2.new(W / 2, 0)
			elseif o == "Center" then from = Vector2.new(W / 2, H / 2)
			else from = Vector2.new(W / 2, H) end
			local mode = ESP.tracerTarget
			local tw = (mode == "Head") and topWorld or ((mode == "Torso") and rootPos or botWorld)
			local tp, tOn = project(tw, cf, W, H, tanHalf)
			local to = tOn and tp or edgePoint(cf, tw, W, H)
			if (to - from).Magnitude > 2 then
				showTr = true
				local col, th = ESP.tracerColor, ESP.tracerThick
				setLine(lineOut, from, to, th + 2)
				setLine(line, from, to, th)
				line.BackgroundColor3 = col
				dotOut.Position, dotOut.Size = UDim2.fromOffset(to.X, to.Y), UDim2.fromOffset((3 + th) * 2, (3 + th) * 2)
				dot.Position, dot.Size = UDim2.fromOffset(to.X, to.Y), UDim2.fromOffset((2 + th) * 2, (2 + th) * 2)
				dot.BackgroundColor3 = col
			end
		end
		lineOut.Visible, line.Visible, dotOut.Visible, dot.Visible = showTr, showTr, showTr, showTr

		-- text labels (name / distance / weapon) in any of the 4 slots
		local hintText = hintDefault
		local colors = { name = ESP.nameColor, dist = ESP.distColor, weapon = ESP.weaponColor }
		for _, key in ipairs(KEYS) do
			local l = L[key]
			if not ESP[key] then
				l.lbl.Visible = false
				for _, g in pairs(l.ghosts) do g.frame.Visible = false end
				if dk == key then drag = nil end
			else
				local text = texts[key]
				if text ~= l.text then
					l.text = text
					l.w, l.h = textSize(text), 14
					l.lbl.Text = text
					l.lbl.Size = UDim2.fromOffset(l.w, l.h)
				end
				l.lbl.TextColor3 = colors[key]
				l.lbl.Visible = true
				local pp = Lr.pos[key]
				local target = Vector2.new(pp.cx, pp.ty + l.h / 2)
				local dragging = dk == key
				if dragging then
					local m = dragPoint()
					target = Vector2.new(math.clamp(m.X, l.w / 2 + 2, math.max(W - l.w / 2 - 2, l.w / 2 + 2)), m.Y)
					local best, bd = hover, math.huge
					for s, a in pairs(anchors) do
						local d = (a - target).Magnitude
						if d < bd then best, bd = s, d end
					end
					hover = best
					hintText = "release to snap: " .. tostring(hover)
				end
				l.cur = l.cur and l.cur:Lerp(target, 1 - math.exp(-dt * (dragging and 35 or 16))) or target
				l.lbl.Position = UDim2.fromOffset(l.cur.X, l.cur.Y)
				l.lbl.BackgroundTransparency = dragging and 0.5 or 1
				for _, s in ipairs(SLOTS) do
					local g = l.ghosts[s]
					g.frame.Visible = dragging
					if dragging and anchors[s] then
						g.frame.Size = UDim2.fromOffset(l.w, l.h)
						g.frame.Position = UDim2.fromOffset(anchors[s].X, anchors[s].Y)
						g.stroke.Transparency = (s == hover) and 0 or 0.65
					end
				end
			end
		end
		if dk == "hp" then hintText = "release to snap: " .. tostring(hover) end
		hint.Text = hintText
	end)
end)()

build("Visuals (ESP Preview)", function()
	local sec = VisualsTab:AddLeftGroupbox("ESP Preview")
	sec:AddToggle("esp_preview_enabled", { Text = "ESP Preview", Default = false,
		Callback = function(v) ESP.previewOn = v end })
	dependsOn(sec, { "esp_preview_enabled" }, function(box)
		box:AddToggle("esp_preview_spin", { Text = "Spin", Default = true,
			Callback = function(v) ESP.previewSpin = v end })
	end)
end)

----------------------------------------------------------------
-- REAL-PLAYER ESP RENDERER (Drawing API)
----------------------------------------------------------------
local hasDrawing = type(Drawing) ~= "nil"
local espDraw = {}
local ESP_BLACK = Color3.new(0, 0, 0)
local function mkDraw(class, props)
	local o = Drawing.new(class)
	for k, v in pairs(props) do pcall(function() o[k] = v end) end
	return o
end
local function espGet(p)
	local e = espDraw[p]
	if not e and hasDrawing then
		e = {
			boxOut = mkDraw("Square", { Thickness = 3, Filled = false, Color = ESP_BLACK, Visible = false, ZIndex = 1 }),
			box    = mkDraw("Square", { Thickness = 1, Filled = false, Color = WHITE, Visible = false, ZIndex = 2 }),
			hpBack = mkDraw("Square", { Thickness = 1, Filled = true, Color = ESP_BLACK, Visible = false, ZIndex = 1 }),
			hpFill = mkDraw("Square", { Thickness = 1, Filled = true, Color = WHITE, Visible = false, ZIndex = 2 }),
			lineOut = mkDraw("Line", { Thickness = 3, Color = ESP_BLACK, Visible = false, ZIndex = 1 }),
			line    = mkDraw("Line", { Thickness = 1, Color = WHITE, Visible = false, ZIndex = 2 }),
			dotOut  = mkDraw("Circle", { Thickness = 1, NumSides = 16, Radius = 4, Filled = true, Color = ESP_BLACK, Visible = false, ZIndex = 1 }),
			dot     = mkDraw("Circle", { Thickness = 1, NumSides = 16, Radius = 3, Filled = true, Color = WHITE, Visible = false, ZIndex = 2 }),
			nameT   = mkDraw("Text", { Size = 13, Center = true, Outline = true, Font = 2, Color = WHITE, Visible = false, ZIndex = 3 }),
			distT   = mkDraw("Text", { Size = 13, Center = true, Outline = true, Font = 2, Color = WHITE, Visible = false, ZIndex = 3 }),
			weaponT = mkDraw("Text", { Size = 13, Center = true, Outline = true, Font = 2, Color = WHITE, Visible = false, ZIndex = 3 }),
		}
		espDraw[p] = e
	end
	return e
end
-- Writing a Drawing property is the expensive part of ESP, so every write goes through S(), which
-- skips it when the value hasn't changed since the last write.
local espShadow = setmetatable({}, { __mode = "k" })
local function S(o, k, v)
	local s = espShadow[o]
	if not s then s = {}; espShadow[o] = s end
	if s[k] ~= v then
		s[k] = v
		o[k] = v
	end
end
local function espHide(p)
	local e = espDraw[p]
	if not e then return end
	for k, o in pairs(e) do
		if k == "cOut" or k == "cLine" then
			for _, l in ipairs(o) do S(l, "Visible", false) end
		else
			S(o, "Visible", false)
		end
	end
end
local function edgePointScreen(cam, worldPos, vs)
	local rel = cam.CFrame:PointToObjectSpace(worldPos)
	local dir = Vector2.new(rel.X, -rel.Y)
	if dir.Magnitude < 1e-3 then dir = Vector2.new(0, 1) end
	dir = dir.Unit
	local half = Vector2.new(vs.X / 2 - 20, vs.Y / 2 - 20)
	local sx = dir.X ~= 0 and half.X / math.abs(dir.X) or math.huge
	local sy = dir.Y ~= 0 and half.Y / math.abs(dir.Y) or math.huge
	return Vector2.new(vs.X / 2, vs.Y / 2) + dir * math.min(sx, sy)
end
local function espUpdate(p, cam, vs)
	if not hasDrawing then return end
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum  = char and char:FindFirstChildWhichIsA("Humanoid")
	if not (root and hum and hum.Health > 0) then espHide(p) return end
	if not plAllowed(p, "esp") then espHide(p) return end

	local e = espGet(p)
	if not e then return end

	local head = char:FindFirstChild("Head")
	local rootPos = root.Position
	local pos, onScreen = cam:WorldToViewportPoint(rootPos)
	if not (onScreen and pos.Z > 0) then espHide(p) return end

	local topWorld = head and (head.Position + Vector3.new(0, head.Size.Y / 2 + 0.1, 0)) or (rootPos + Vector3.new(0, 2.8, 0))
	local botWorld = rootPos - Vector3.new(0, math.max(hum.HipHeight + 1, 3), 0)
	local top = cam:WorldToViewportPoint(topWorld)
	local bot = cam:WorldToViewportPoint(botWorld)
	local h = math.max(math.abs(bot.Y - top.Y), 4)
	local w = h * 0.55
	local x = math.floor(pos.X - w / 2)
	local y = math.floor(math.min(top.Y, bot.Y))
	local fh, fw = math.floor(h), math.floor(w)

	local corner = ESP.box and ESP.boxType == "Corner"
	if ESP.box and not corner then
		local at, size = Vector2.new(x, y), Vector2.new(fw, fh)
		S(e.boxOut, "Position", at); S(e.boxOut, "Size", size)
		S(e.box, "Position", at); S(e.box, "Size", size)
		S(e.box, "Color", ESP.boxColor)
		S(e.boxOut, "Visible", true); S(e.box, "Visible", true)
	else
		S(e.boxOut, "Visible", false); S(e.box, "Visible", false)
	end
	local co, cl = e.cOut, e.cLine
	if corner then
		if not co then
			co, cl = {}, {}
			for i = 1, 8 do
				co[i] = mkDraw("Line", { Thickness = 3, Color = ESP_BLACK, Visible = false, ZIndex = 1 })
				cl[i] = mkDraw("Line", { Thickness = 1, Color = WHITE, Visible = false, ZIndex = 2 })
			end
			e.cOut, e.cLine = co, cl
		end
		local segs = ESP.cornerSegs(x, y, fw, fh)
		for i = 1, 8 do
			local sg = segs[i]
			local a, b = Vector2.new(sg[1], sg[2]), Vector2.new(sg[3], sg[4])
			local o, l = co[i], cl[i]
			S(o, "From", a); S(o, "To", b)
			S(l, "From", a); S(l, "To", b); S(l, "Color", ESP.boxColor)
			S(o, "Visible", true); S(l, "Visible", true)
		end
	elseif co then
		for i = 1, 8 do S(co[i], "Visible", false); S(cl[i], "Visible", false) end
	end

	-- text labels: gathered into one list, then laid out by the shared ESP.layout (same one the preview uses)
	local list, n, items = ESP.list, 0, ESP.items
	local sN, sD, sW = false, false, false
	local it
	if ESP.name then
		n += 1; it = items.name
		it.obj, it.text, it.col = e.nameT, p.DisplayName, ESP.nameColor
		list[n] = it; sN = true
	end
	if ESP.dist then
		n += 1; it = items.dist
		it.obj, it.text, it.col = e.distT, "[" .. math.floor((rootPos - cam.CFrame.Position).Magnitude) .. "m]", ESP.distColor
		list[n] = it; sD = true
	end
	if ESP.weapon then
		local tool = char:FindFirstChildOfClass("Tool")
		n += 1; it = items.weapon
		it.obj, it.text, it.col = e.weaponT, tool and (tool.Name:gsub("[%[%]]", "")) or "none", ESP.weaponColor
		list[n] = it; sW = true
	end
	local wc = ESP.wc
	for i = 1, n do
		it = list[i]
		S(it.obj, "Text", it.text)
		local tw2 = wc[it.text]
		if not tw2 then
			tw2 = it.obj.TextBounds.X
			if tw2 < 1 then tw2 = #it.text * 7 end
			wc[it.text] = tw2
		end
		it.w, it.h = tw2, 13
	end

	local Lr = ESP.layout(x, y, fw, fh, ESP.health, list, n)

	if ESP.health and Lr.hasHp then
		local r = Lr.hp
		local frac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
		S(e.hpBack, "Position", Vector2.new(r.x, r.y)); S(e.hpBack, "Size", Vector2.new(r.w, r.h))
		if r.vertical then
			local barH = math.max(math.floor((r.h - 2) * frac), 1)
			S(e.hpFill, "Position", Vector2.new(r.x + 1, r.y + 1 + (r.h - 2) - barH))
			S(e.hpFill, "Size", Vector2.new(r.w - 2, barH))
		else
			local barW = math.max(math.floor((r.w - 2) * frac), 1)
			S(e.hpFill, "Position", Vector2.new(r.x + 1, r.y + 1))
			S(e.hpFill, "Size", Vector2.new(barW, r.h - 2))
		end
		S(e.hpFill, "Color", ESP.healthLow:Lerp(ESP.healthHigh, frac))
		S(e.hpBack, "Visible", true); S(e.hpFill, "Visible", true)
	else
		S(e.hpBack, "Visible", false); S(e.hpFill, "Visible", false)
	end

	for i = 1, n do
		it = list[i]
		local pp = Lr.pos[it.key]
		S(it.obj, "Color", it.col)
		S(it.obj, "Position", Vector2.new(pp.cx, pp.ty))
		S(it.obj, "Visible", true)
	end
	if not sN then S(e.nameT, "Visible", false) end
	if not sD then S(e.distT, "Visible", false) end
	if not sW then S(e.weaponT, "Visible", false) end

	local showTr = false
	if ESP.tracer then
		local o = ESP.tracerOrigin
		local from
		if o == "Mouse" then from = UIS:GetMouseLocation()
		elseif o == "Top" then from = Vector2.new(vs.X / 2, 0)
		elseif o == "Center" then from = Vector2.new(vs.X / 2, vs.Y / 2)
		else from = Vector2.new(vs.X / 2, vs.Y) end

		local mode = ESP.tracerTarget
		local tw = (mode == "Head") and topWorld or ((mode == "Torso") and rootPos or botWorld)
		local tp, tOn = cam:WorldToViewportPoint(tw)
		local to
		if tOn and tp.Z > 0 then to = Vector2.new(tp.X, tp.Y) else to = edgePointScreen(cam, tw, vs) end

		if (to - from).Magnitude > 2 then
			showTr = true
			local col, th3 = ESP.tracerColor, ESP.tracerThick
			S(e.lineOut, "From", from); S(e.lineOut, "To", to); S(e.lineOut, "Thickness", th3 + 2)
			S(e.line, "From", from); S(e.line, "To", to); S(e.line, "Thickness", th3); S(e.line, "Color", col)
			S(e.dotOut, "Position", to); S(e.dotOut, "Radius", 3 + th3)
			S(e.dot, "Position", to); S(e.dot, "Radius", 2 + th3); S(e.dot, "Color", col)
		end
	end
	S(e.lineOut, "Visible", showTr); S(e.line, "Visible", showTr)
	S(e.dotOut, "Visible", showTr); S(e.dot, "Visible", showTr)
end
-- Drawing objects are created up front (creating ~11 per player on the first enable was a hitch),
-- and the per-frame hide loop only runs once when ESP turns off instead of every frame.
task.spawn(function()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then pcall(espGet, p) end
		task.wait() -- one player per frame instead of a big hitch at load
	end
end)
connect(Players.PlayerAdded, function(p) pcall(espGet, p) end)
local espWasOn = false
local espAcc = 0
connect(RunService.RenderStepped, function(dt)
	if not EspBind:IsActive() then
		if espWasOn then
			espWasOn = false
			espAcc = 0
			for p in pairs(espDraw) do espHide(p) end
		end
		return
	end
	espWasOn = true
	-- Redrawing every single render frame is wasted work ESP doesn't need -- ~45 updates/sec is
	-- visually identical but costs noticeably less, especially with several players on screen.
	espAcc += dt
	if espAcc < 1 / 45 then return end
	espAcc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vs = cam.ViewportSize
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then espUpdate(p, cam, vs) end
	end
end)
connect(Players.PlayerRemoving, function(p)
	local e = espDraw[p]
	if e then
		for k, o in pairs(e) do
			if k == "cOut" or k == "cLine" then
				for _, l in ipairs(o) do pcall(function() l:Remove() end) end
			else
				pcall(function() o:Remove() end)
			end
		end
		espDraw[p] = nil
	end
end)

----------------------------------------------------------------
-- ====================  MISC: AIMVIEW (3D)  =====================
----------------------------------------------------------------
local AV = {
	all = false, list = false, tool = false, self = false,
	color = GOLD, thick = 0.15, dist = 1000, marker = false,
	sel = {},
	pl = {}, -- players with Aimview forced on from the Player List
}
-- (scoped in a do-block: keeps the main chunk under Lua's 200-local limit)
local function __iife()
local avFolder = Instance.new("Folder")
avFolder.Name = "EgosAimview"
avFolder.Parent = workspace
local avParams = RaycastParams.new()
avParams.FilterType = Enum.RaycastFilterType.Exclude
local avViews = {}

local function avMakePart(ball)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if ball then part.Shape = Enum.PartType.Ball end
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	return part
end
local function avGet(p)
	local v = avViews[p]
	if not v then
		v = { line = avMakePart(false), dot = avMakePart(true) }
		avViews[p] = v
	end
	return v
end
local function avHide(v)
	v.line.Parent = nil
	v.dot.Parent = nil
end
local function avOrigin(char)
	local tool = char:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then return handle.Position end
	local root = char:FindFirstChild("HumanoidRootPart") -- never the head: it must not wobble with head movement
	return root and (root.Position + Vector3.new(0, 1.5, 0)) or nil
end
local function avAimPoint(p, char, origin, cam)
	if p == LP then
		local m = UIS:GetMouseLocation()
		local ray = cam:ViewportPointToRay(m.X, m.Y)
		avParams.FilterDescendantsInstances = { char, avFolder }
		local res = workspace:Raycast(ray.Origin, ray.Direction * AV.dist, avParams)
		return res and res.Position or (ray.Origin + ray.Direction * AV.dist)
	end
	local be = char:FindFirstChild("BodyEffects")
	local mp = be and be:FindFirstChild("MousePos")
	if mp and mp:IsA("Vector3Value") and mp.Value ~= Vector3.zero then return mp.Value end
	-- This game either hasn't set BodyEffects.MousePos for them yet, or doesn't replicate it at
	-- all -- rather than draw nothing, fall back to the direction they're actually facing
	-- (Head/HumanoidRootPart LookVector) so the line still shows something real instead of
	-- vanishing outright. The real mouse position above is still used whenever it's available.
	local head = char:FindFirstChild("Head")
	local part = head or char:FindFirstChild("HumanoidRootPart")
	if not part then return nil end
	return part.Position + part.CFrame.LookVector * AV.dist
end
local function avDraw(p, cam)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum and hum.Health > 0) then return false end
	local origin = avOrigin(char)
	if not origin then return false end
	local aim = avAimPoint(p, char, origin, cam)
	if not aim then return false end
	local delta = aim - origin
	local len = delta.Magnitude
	if len < 0.05 then return false end
	-- the line runs all the way to where their mouse points (it used to stop at the first wall/fence
	-- in the way); only capped at Max distance. No raycast here any more.
	if len > AV.dist then
		aim = origin + delta.Unit * AV.dist
		len = AV.dist
	end
	local v = avGet(p)
	if v.color ~= AV.color then
		v.color = AV.color
		v.line.Color = AV.color
		v.dot.Color = AV.color
	end
	v.line.Size = Vector3.new(AV.thick, AV.thick, len)
	v.line.CFrame = CFrame.lookAt(origin, aim) * CFrame.new(0, 0, -len / 2)
	if v.line.Parent ~= avFolder then v.line.Parent = avFolder end
	if AV.marker then
		v.dot.Size = Vector3.one * math.max(AV.thick * 3.5, 0.5)
		v.dot.Position = aim
		if v.dot.Parent ~= avFolder then v.dot.Parent = avFolder end
	elseif v.dot.Parent then
		v.dot.Parent = nil
	end
	return true
end
local avAcc = 0
connect(RunService.RenderStepped, function(dt)
	local active = AV.all or AV.list or AV.self or next(AV.pl) ~= nil or (AV.tool and next(AV.sel) ~= nil)
	if not active then
		-- This early-out, added for the FPS throttle below, was skipping the hide/cleanup loop at
		-- the bottom of this function entirely whenever everything got toggled off -- so a line
		-- that was visible the instant you disabled aimview just stayed there forever. Still need
		-- to run the cleanup before bailing.
		if next(avViews) ~= nil then
			for _, v in pairs(avViews) do avHide(v) end
		end
		return
	end
	-- ~30 updates/sec reads as smooth for a line that mostly tracks someone's aim, and costs a
	-- lot less than a raycast + redraw on every single render frame.
	avAcc += dt
	if avAcc < 1 / 30 then return end
	avAcc = 0
	local cam = workspace.CurrentCamera
	local seen = {}
	if cam then
		for _, p in ipairs(Players:GetPlayers()) do
			local want
			if p == LP then want = AV.self
			else want = (AV.all or (AV.sel[p] == true and (AV.list or AV.tool)) or AV.pl[p] == true) and plAllowed(p, "view") end -- tool picks show up automatically
			if want and avDraw(p, cam) then seen[p] = true end
		end
	end
	for p, v in pairs(avViews) do
		if not seen[p] then avHide(v) end
	end
end)
connect(Players.PlayerRemoving, function(p)
	local v = avViews[p]
	if v then
		pcall(function() v.line:Destroy() end)
		pcall(function() v.dot:Destroy() end)
		avViews[p] = nil
	end
	AV.sel[p] = nil
	AV.pl[p] = nil
end)

local avTool
local function avSyncDropdown()
	local o = Options.aimview_list
	if not o then return end
	local t = {}
	for p in pairs(AV.sel) do t[p.Name] = true end
	pcall(function() o:SetValue(t) end)
end
local function avGiveTool()
	if avTool and avTool.Parent then return end
	local bp = LP:FindFirstChildOfClass("Backpack")
	if not bp then return end
	local tool = Instance.new("Tool")
	tool.Name = "Aimview"
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.ToolTip = "Click a player to add or remove them from the Aimview list"
	tool.Activated:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then return end
		local m = UIS:GetMouseLocation()
		local ray = cam:ViewportPointToRay(m.X, m.Y)
		avParams.FilterDescendantsInstances = { LP.Character, avFolder }
		local res = workspace:Raycast(ray.Origin, ray.Direction * 2000, avParams)
		local model = res and res.Instance:FindFirstAncestorOfClass("Model")
		local target = model and Players:GetPlayerFromCharacter(model)
		if not target or target == LP then return end
		if AV.sel[target] then
			AV.sel[target] = nil
			notify("Aimview: removed " .. target.Name)
		else
			AV.sel[target] = true
			notify("Aimview: added " .. target.Name)
		end
		avSyncDropdown()
	end)
	tool.Parent = bp
	avTool = tool
end
local function avRemoveTool()
	if avTool then pcall(function() avTool:Destroy() end) end
	avTool = nil
end
connect(LP.CharacterAdded, function()
	if not AV.tool then return end
	task.wait(0.6)
	if AV.tool then avGiveTool() end
end)

build("Misc", function()
	-- Lives in the Misc sub-tab beside Silent Aim (or, in a SILENT_BLOCKED game, in the Silent Aim
	-- placeholder box so the feature isn't lost there) rather than the top-level Misc tab.
	local avTarget = SilentMiscSec or SilentBlockedBox
	if not avTarget then return end
	pcall(function() avTarget:AddDivider() end)
	avTarget:AddLabel("Aimview")
	avTarget:AddToggle("aimview_all", { Text = "All Players", Default = false,
		Callback = function(v) AV.all = v end })
	avTarget:AddToggle("aimview", { Text = "Picked Players", Default = false,
		Callback = function(v) AV.list = v end })

	local function playerNames()
		local items = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP then table.insert(items, p.Name) end
		end
		table.sort(items)
		return items
	end
	local function applyAvSel(selected)
		AV.sel = {}
		if type(selected) == "table" then
			for name, on in pairs(selected) do
				if on == true then
					local p = Players:FindFirstChild(name)
					if p and p:IsA("Player") then AV.sel[p] = true end
				end
			end
		end
	end
	avTarget:AddDropdown("aimview_list", { AllowNull = true, Text = "Aimview list", Values = playerNames(), Multi = true,
		Callback = applyAvSel })
	avTarget:AddToggle("aimview_tool", { Text = "Aimview tool", Default = false,
		Callback = function(v)
			AV.tool = v
			if v then avGiveTool() else avRemoveTool() end
		end })
	avTarget:AddToggle("aimview_self", { Text = "Show own aim", Default = false,
		Callback = function(v) AV.self = v end })
	avTarget:AddToggle("aimview_marker", { Text = "Hit marker", Default = false,
		Callback = function(v) AV.marker = v end })
		:AddColorPicker("aimview_color", { Default = GOLD, Title = "Aimview Color",
			Callback = function(c) AV.color = c end })
	avTarget:AddSlider("aimview_thick", { Text = "Thickness", Default = 15, Min = 5, Max = 60, Rounding = 0,
		Callback = function(v) AV.thick = v / 100 end })
	avTarget:AddSlider("aimview_dist", { Text = "Max distance", Default = 1000, Min = 100, Max = 3000, Rounding = 0,
		Callback = function(v) AV.dist = v end })

	local function refreshAvList()
		local o = Options.aimview_list
		if not o then return end
		pcall(function() o:SetValues(playerNames()) end)
		local t = {}
		for p in pairs(AV.sel) do
			if p.Parent == Players then t[p.Name] = true end
		end
		pcall(function() o:SetValue(t) end)
	end
	connect(Players.PlayerAdded, function() task.wait(0.3); refreshAvList() end)
	connect(Players.PlayerRemoving, function() task.wait(0.3); refreshAvList() end)
end)

AV.removeTool, AV.folder = avRemoveTool, avFolder -- for the unload cleanup
end __iife()

----------------------------------------------------------------
-- ====================  MISC: AUTO STIM  ========================
----------------------------------------------------------------
-- Reads your inventory for a Stim (tool name contains "Stim", same match curzs V3 uses). No
-- teleporting: if you don't own one, nothing happens. Equips it, uses it, then puts back the
-- tool you were holding.
local AutoStim = { on = false, thr = 50, busy = false, cool = 0 }
local function findStim()
	for _, holder in ipairs({ LP.Character, LP:FindFirstChildOfClass("Backpack") }) do
		if holder then
			for _, t in ipairs(holder:GetChildren()) do
				if t:IsA("Tool") and t.Name:find("Stim", 1, true) then return t end
			end
		end
	end
	return nil
end
local function autoStimTick()
	if not AutoStim.on or AutoStim.busy or os.clock() < AutoStim.cool then return end
	local ch = LP.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if hum.Health / math.max(hum.MaxHealth, 1) * 100 >= AutoStim.thr then return end
	local stim = findStim()
	if not stim then return end
	AutoStim.busy = true
	task.spawn(function()
		pcall(function()
			local prev = ch:FindFirstChildOfClass("Tool")
			if prev == stim then prev = nil end
			if stim.Parent ~= ch then hum:EquipTool(stim) end
			local t0 = os.clock()
			while stim.Parent ~= ch and os.clock() - t0 < 0.3 do RunService.Heartbeat:Wait() end
			if stim.Parent == ch then
				stim:Activate()
				stim:Activate()
			end
			if prev then
				task.wait(0.2)
				local bp = LP:FindFirstChildOfClass("Backpack")
				if alive and prev.Parent == bp and hum.Health > 0 then hum:EquipTool(prev) end
			end
		end)
		AutoStim.cool = os.clock() + 0.3
		AutoStim.busy = false
	end)
end
connect(RunService.Heartbeat, autoStimTick)

build("Auto Stim", function()
	local stimSec = MiscTab:AddRightGroupbox("Stim")
	stimSec:AddToggle("autostim_enabled", { Text = "Auto Stim", Default = false,
		Callback = function(v) AutoStim.on = v end })
	dependsOn(stimSec, { "autostim_enabled" }, function(box)
		box:AddSlider("autostim_health", { Text = "Use below health", Default = 50, Min = 0, Max = 100, Rounding = 0,
			Callback = function(v) AutoStim.thr = math.clamp(v, 0, 100) end })
	end)
end)

----------------------------------------------------------------
-- ====================  MISC: CHAT SPY  ==========================
----------------------------------------------------------------
-- Not a custom log window -- some games (Da Hood included) ship with the real Roblox chat hidden
-- or closed, so there's no history to see at all. This just forces the actual, normal Roblox chat
-- UI back on (both the legacy CoreGui chat and, for games on the newer chat system, its window),
-- restoring whatever it was when toggled back off.
local ChatSpy = { enabled = false, prevCoreChat = nil, prevTCSEnabled = nil }
local function chatSpySet(on)
	pcall(function()
		local StarterGui = game:GetService("StarterGui")
		if on then
			if ChatSpy.prevCoreChat == nil then
				local ok, cur = pcall(function() return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat) end)
				ChatSpy.prevCoreChat = ok and cur or false
			end
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
		elseif ChatSpy.prevCoreChat ~= nil then
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, ChatSpy.prevCoreChat)
		end
	end)
	pcall(function()
		local TCS = game:FindService("TextChatService")
		local cfg = TCS and TCS:FindFirstChildOfClass("ChatWindowConfiguration")
		if not cfg then return end
		if on then
			if ChatSpy.prevTCSEnabled == nil then ChatSpy.prevTCSEnabled = cfg.Enabled end
			cfg.Enabled = true
		elseif ChatSpy.prevTCSEnabled ~= nil then
			cfg.Enabled = ChatSpy.prevTCSEnabled
		end
	end)
end

build("Chat Spy", function()
	local sec = MiscTab:AddRightGroupbox("Chat Spy")
	sec:AddToggle("chatspy_enabled", { Text = "Enabled", Default = false,
		Callback = function(v)
			ChatSpy.enabled = v
			chatSpySet(v)
		end })
end)


----------------------------------------------------------------
-- ====================  MISC: MUSIC  =============================
----------------------------------------------------------------
local function __iife()
	local DIR = "Egos/Music"
	local SoundService = game:GetService("SoundService")
	pcall(function()
		if not (isfolder and makefolder) then return end
		if not isfolder("Egos") then makefolder("Egos") end
		if not isfolder(DIR) then makefolder(DIR) end
	end)

	local MM = { list = {}, idx = nil, sound = nil, playing = false, paused = false, volume = 0.5 }
	local function rescan()
		table.clear(MM.list)
		if not (listfiles and isfile) then return end
		local ok, files = pcall(listfiles, DIR)
		if ok and files then
			for _, path in ipairs(files) do
				if path:lower():match("%.mp3$") and isfile(path) then
					table.insert(MM.list, { name = path:match("[^\\/]+$") or path, path = path })
				end
			end
		end
		table.sort(MM.list, function(a, b) return a.name:lower() < b.name:lower() end)
	end
	rescan()

	local function destroySound()
		if MM.sound then pcall(function() MM.sound:Stop(); MM.sound:Destroy() end) end
		MM.sound = nil
	end
	local function playIndex(i)
		local track = MM.list[i]
		if not track then return false end
		if type(getcustomasset) ~= "function" then
			notify("Music: this executor can't load local files (getcustomasset missing)")
			return false
		end
		destroySound()
		local ok, assetId = pcall(getcustomasset, track.path)
		if not (ok and assetId) then
			notify("Music: couldn't load " .. track.name)
			return false
		end
		local s = Instance.new("Sound")
		s.Name = "EgosMusic"
		s.SoundId = assetId
		s.Volume = MM.volume
		s.Parent = SoundService
		s:Play()
		MM.sound, MM.idx, MM.playing, MM.paused = s, i, true, false
		return true
	end
	local function playPause()
		if MM.sound and MM.playing then
			pcall(function() MM.sound:Pause() end)
			MM.playing, MM.paused = false, true
		elseif MM.sound and MM.paused then
			pcall(function() MM.sound:Resume() end)
			MM.playing, MM.paused = true, false
		elseif #MM.list > 0 then
			playIndex(MM.idx or 1)
		else
			notify("Music: no mp3s in the folder yet")
		end
	end
	local function nextTrack()
		if #MM.list == 0 then return end
		playIndex((MM.idx or 0) % #MM.list + 1)
	end
	local function prevTrack()
		if #MM.list == 0 then return end
		local n = (MM.idx or 1) - 1
		if n < 1 then n = #MM.list end
		playIndex(n)
	end
	local function stopTrack()
		destroySound()
		MM.playing, MM.paused, MM.idx = false, false, nil
	end
	local function setVolume(pct)
		MM.volume = math.clamp(pct / 100, 0, 1)
		if MM.sound then MM.sound.Volume = MM.volume end
	end
	local function seekTo(fraction)
		if MM.sound and MM.sound.TimeLength > 0 then
			MM.sound.TimePosition = math.clamp(fraction, 0, 1) * MM.sound.TimeLength
		end
	end

	----------------------------------------------------------------
	-- floating panel, styled like the rest of the menu: flat bordered boxes, no rounded corners,
	-- Library's own colors and font, and it re-themes itself if the accent color ever changes.
	----------------------------------------------------------------
	local old = PlayerGui:FindFirstChild("EgosMusicPanel")
	if old then old:Destroy() end
	local gui = Instance.new("ScreenGui")
	gui.Name = "EgosMusicPanel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Parent = PlayerGui

	local function themed(obj, props)
		pcall(function() Library:AddToRegistry(obj, props, true) end)
	end
	local function mk(class, props, parent)
		local o = Instance.new(class)
		for k, v in pairs(props) do o[k] = v end
		o.Parent = parent
		return o
	end
	local function box(size, pos, parent)
		local b = mk("Frame", { Size = size, Position = pos or UDim2.new(), BackgroundColor3 = Library.MainColor, BorderColor3 = Library.OutlineColor }, parent)
		themed(b, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor" })
		return b
	end
	local function label(text, size, pos, parent, dim)
		local l = mk("TextLabel", {
			BackgroundTransparency = 1, Size = size, Position = pos, Font = Library.Font, TextSize = 13,
			TextColor3 = Library.FontColor, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = text,
		}, parent)
		if dim then l.TextTransparency = 0.35 end
		themed(l, { TextColor3 = "FontColor" })
		return l
	end

	local PW, PH = 260, 330
	local panel = mk("Frame", {
		Size = UDim2.fromOffset(PW, PH), Position = UDim2.fromOffset(60, 90),
		BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, Visible = false, Active = true,
	}, gui)
	themed(panel, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
	local musicO = Window.Logo and Window.Logo.make(panel) -- logo shows while the panel is dragged

	local head = box(UDim2.new(1, 0, 0, 22), nil, panel)
	local accentLine = mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0 }, head)
	themed(accentLine, { BackgroundColor3 = "AccentColor" })
	label("Music", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(6, 0), head)
	local closeBtn = mk("TextButton", {
		BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -22, 0, 0),
		Font = Library.Font, TextSize = 13, TextColor3 = Library.FontColor, Text = "X", AutoButtonColor = false,
	}, head)
	themed(closeBtn, { TextColor3 = "FontColor" })
	closeBtn.MouseButton1Click:Connect(function() panel.Visible = false end)

	local nowLbl = label("Nothing playing", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 30), panel, true)

	local listFrame = mk("ScrollingFrame", {
		Size = UDim2.new(1, -16, 0, 150), Position = UDim2.fromOffset(8, 50),
		BackgroundColor3 = Library.MainColor, BorderColor3 = Library.OutlineColor,
		ScrollBarThickness = 3, ScrollBarImageColor3 = Library.AccentColor,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, panel)
	themed(listFrame, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor", ScrollBarImageColor3 = "AccentColor" })
	local listLayout = mk("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
	local rows = {}
	local function refreshList()
		for _, r in ipairs(rows) do r:Destroy() end
		table.clear(rows)
		for i, track in ipairs(MM.list) do
			local on = MM.idx == i
			local row = mk("TextButton", {
				Size = UDim2.new(1, 0, 0, 20), BackgroundColor3 = on and Library.AccentColor or Library.MainColor,
				BackgroundTransparency = on and 0.75 or 0, BorderSizePixel = 0, AutoButtonColor = false,
				Font = Library.Font, TextSize = 12, TextColor3 = on and Library.AccentColor or Library.FontColor,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "  " .. track.name,
			}, listFrame)
			themed(row, on and { BackgroundColor3 = "AccentColor", TextColor3 = "AccentColor" } or { BackgroundColor3 = "MainColor", TextColor3 = "FontColor" })
			row.MouseButton1Click:Connect(function() playIndex(i) end)
			rows[i] = row
		end
	end
	refreshList()

	-- seek bar
	local seekBack = box(UDim2.new(1, -16, 0, 6), UDim2.fromOffset(8, 208), panel)
	local seekFill = mk("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0 }, seekBack)
	themed(seekFill, { BackgroundColor3 = "AccentColor" })
	local seeking = false
	local function doSeek(input)
		local rel = math.clamp((input.Position.X - seekBack.AbsolutePosition.X) / seekBack.AbsoluteSize.X, 0, 1)
		seekTo(rel)
	end
	seekBack.InputBegan:Connect(function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then seeking = true; doSeek(i) end
	end)
	connect(UIS.InputChanged, function(i)
		if seeking and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then doSeek(i) end
	end)
	connect(UIS.InputEnded, function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then seeking = false end
	end)

	-- transport buttons
	local function btn(x, w, text, fn)
		local b = box(UDim2.fromOffset(w, 24), UDim2.fromOffset(x, 222), panel)
		local lbl = label(text, UDim2.fromScale(1, 1), UDim2.new(), b)
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		local hit = mk("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1) }, b)
		hit.MouseButton1Click:Connect(fn)
		return b, lbl
	end
	btn(8, 54, "Prev", prevTrack)
	local _, playLbl = btn(66, 54, "Play", playPause)
	btn(124, 54, "Next", nextTrack)
	btn(182, 54, "Stop", stopTrack)

	-- volume
	label("Volume", UDim2.fromOffset(50, 16), UDim2.fromOffset(8, 256), panel, true)
	local volBack = box(UDim2.new(1, -66, 0, 6), UDim2.fromOffset(58, 261), panel)
	local volFill = mk("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0 }, volBack)
	themed(volFill, { BackgroundColor3 = "AccentColor" })
	local volDrag = false
	local function doVol(input)
		local rel = math.clamp((input.Position.X - volBack.AbsolutePosition.X) / volBack.AbsoluteSize.X, 0, 1)
		setVolume(rel * 100)
		volFill.Size = UDim2.fromScale(rel, 1)
	end
	volBack.InputBegan:Connect(function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then volDrag = true; doVol(i) end
	end)
	connect(UIS.InputChanged, function(i)
		if volDrag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then doVol(i) end
	end)
	connect(UIS.InputEnded, function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then volDrag = false end
	end)
	volFill.Size = UDim2.fromScale(MM.volume, 1)

	local rescanBtn, rescanLbl = (function()
		local b = box(UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 280), panel)
		local lbl = label("Rescan folder", UDim2.fromScale(1, 1), UDim2.new(), b, true)
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		local hit = mk("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1) }, b)
		return hit, lbl
	end)()
	rescanBtn.MouseButton1Click:Connect(function()
		rescan()
		refreshList()
		notify("Music: found " .. #MM.list .. " mp3" .. (#MM.list == 1 and "" or "s"))
	end)

	-- drag by the title bar
	local dragging, dragStart, startPos = false, nil, nil
	head.InputBegan:Connect(function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging, dragStart, startPos = true, i.Position, panel.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			if musicO then musicO.ping() end
		end
	end)
	connect(UIS.InputEnded, function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then dragging = false end
	end)

	-- the music panel closes together with the main menu
	local function mainMenuOpen()
		local ok, open = pcall(function()
			if Window.Holder then return Window.Holder.Visible end
			if type(Library.Toggled) == "boolean" then return Library.Toggled end
			return true
		end)
		return (not ok) or open ~= false
	end
	connect(RunService.Heartbeat, function()
		if panel.Visible and not mainMenuOpen() then panel.Visible = false end
	end)

	connect(RunService.Heartbeat, function()
		if not panel.Visible then return end
		local track = MM.idx and MM.list[MM.idx]
		if track then
			nowLbl.Text = (MM.playing and "Playing: " or (MM.paused and "Paused: " or "")) .. track.name
			playLbl.Text = MM.playing and "Pause" or "Play"
		else
			nowLbl.Text = "Nothing playing"
			playLbl.Text = "Play"
		end
		if MM.sound and MM.sound.TimeLength > 0 and not seeking then
			seekFill.Size = UDim2.fromScale(math.clamp(MM.sound.TimePosition / MM.sound.TimeLength, 0, 1), 1)
		elseif not MM.sound then
			seekFill.Size = UDim2.fromScale(0, 1)
		end
		for i, r in ipairs(rows) do
			local on = MM.idx == i
			r.BackgroundColor3 = on and Library.AccentColor or Library.MainColor
			r.BackgroundTransparency = on and 0.75 or 0
			r.TextColor3 = on and Library.AccentColor or Library.FontColor
		end
	end)

	-- Help page: a real, readable panel instead of a notification toast that vanishes after a
	-- few seconds -- same visual language as the main music panel (bordered boxes, drag-by-title).
	local HELP_TEXT = table.concat({
		"Finding music",
		"Find a song anywhere -- YouTube, SoundCloud, wherever -- and save the audio as an mp3 file.",
		"",
		"Adding it to the player",
		"Drop that mp3 file into the Egos/Music folder on your PC (wherever your executor keeps its files). You don't need to rename it or convert it to anything else.",
		"",
		"Seeing it in the list",
		"Open the Music Panel and click Rescan at the bottom. It'll scan the folder again and the new track will show up in the list above.",
		"",
		"Playing it",
		"Click a track in the list to play it, or use Prev/Play/Next/Stop. Drag the bar underneath the list to seek through the track, and the slider at the bottom to adjust volume.",
		"",
		"Notes",
		"This only works if your executor supports reading/writing local files and loading a local file as a playable sound (most do). If a track won't load, the executor is telling you it can't do one of those two things -- that's not something this script can work around.",
	}, "\n")
	local helpPanel = mk("Frame", {
		Size = UDim2.fromOffset(360, 300), Position = UDim2.fromOffset(60, 90),
		BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, Visible = false, Active = true,
	}, gui)
	themed(helpPanel, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
	local helpHead = box(UDim2.new(1, 0, 0, 22), nil, helpPanel)
	local helpAccent = mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0 }, helpHead)
	themed(helpAccent, { BackgroundColor3 = "AccentColor" })
	label("Music Help", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(6, 0), helpHead)
	local helpClose = mk("TextButton", {
		BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -22, 0, 0),
		Font = Library.Font, TextSize = 13, TextColor3 = Library.FontColor, Text = "X", AutoButtonColor = false,
	}, helpHead)
	themed(helpClose, { TextColor3 = "FontColor" })
	helpClose.MouseButton1Click:Connect(function() helpPanel.Visible = false end)

	local helpScroll = mk("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 30), Size = UDim2.new(1, -16, 1, -38),
		BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, ScrollBarImageColor3 = Library.AccentColor,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, helpPanel)
	themed(helpScroll, { ScrollBarImageColor3 = "AccentColor" })
	local helpText = mk("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, Font = Library.Font, TextSize = 13, TextColor3 = Library.FontColor,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = HELP_TEXT,
	}, helpScroll)
	themed(helpText, { TextColor3 = "FontColor" })

	-- drag by the title bar, same as the main panel
	local helpDragging, helpDragStart, helpStartPos = false, nil, nil
	helpHead.InputBegan:Connect(function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			helpDragging, helpDragStart, helpStartPos = true, i.Position, helpPanel.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if helpDragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - helpDragStart
			helpPanel.Position = UDim2.new(helpStartPos.X.Scale, helpStartPos.X.Offset + d.X, helpStartPos.Y.Scale, helpStartPos.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then helpDragging = false end
	end)
	connect(RunService.Heartbeat, function()
		if helpPanel.Visible and not mainMenuOpen() then helpPanel.Visible = false end
	end)

	build("Music", function()
		local sec = MiscTab:AddLeftGroupbox("Music")
		sec:AddButton("Open Music Panel", function()
			panel.Visible = not panel.Visible
			if panel.Visible then rescan(); refreshList() end
		end)
		sec:AddButton("Help", function()
			helpPanel.Visible = not helpPanel.Visible
		end)
	end)

	Silent.musicGui = gui -- so the main cleanup below can destroy it
end __iife()

----------------------------------------------------------------
-- ====================  MISC: ZHD (Auto Quickreset)  ============
----------------------------------------------------------------
-- Only exists in PlaceId 138014591158268. Fires QuickResetRequest as soon as you're down
-- (BodyEffects.Dead), after the delay, unless you're in a ranked match / battle royale or a
-- quick reset is already running.
if game.PlaceId == 138014591158268 then
	local AQR = { on = false, delay = 0, busy = false }
	local function aqrCharacter()
		local ch = LP.Character
		if not ch then return nil end
		local be = ch:FindFirstChild("BodyEffects")
		local dead = be and be:FindFirstChild("Dead")
		if not dead or not dead.Value then return nil end
		if ch:GetAttribute("RankedMatch") then return nil end
		local br = RS:FindFirstChild("BattleRoyale")
		if br then
			local ok, v = pcall(function() return br.Value end)
			if ok and v then return nil end
		end
		return ch
	end
	task.spawn(function()
		while alive do
			task.wait(0.05)
			if not AQR.on or AQR.busy then continue end
			local ch = aqrCharacter()
			if not ch or ch:GetAttribute("QuickResetAt") then continue end
			AQR.busy = true
			task.wait(AQR.delay / 1000)
			if alive and AQR.on and aqrCharacter() == ch and not ch:GetAttribute("QuickResetAt") then
				local remote = RS:FindFirstChild("QuickResetRequest")
				if remote then pcall(function() remote:FireServer() end) end
			end
			AQR.busy = false
		end
	end)
	build("ZHD", function()
		local sec = MiscTab:AddRightGroupbox("ZHD")
		sec:AddToggle("aqr_enabled", { Text = "Auto Quickreset", Default = false,
			Callback = function(v) AQR.on = v end })
		sec:AddSlider("aqr_delay", { Text = "Delay", Default = 0, Min = 0, Max = 2000, Rounding = 0, Suffix = "ms",
			Callback = function(v) AQR.delay = math.clamp(v, 0, 2000) end })
	end)
end

----------------------------------------------------------------
-- ====================  PLAYER LIST  ============================
----------------------------------------------------------------
build("PlayerList", function()
	local leftBox = PlayerTab:AddLeftGroupbox("Players")
	local rightBox = PlayerTab:AddRightGroupbox("Selected Player")
	local cLeft, cRight = leftBox.Container, rightBox.Container
	if not (cLeft and cRight) then
		warn("[Egos] Player List needs LinoriaLib groupbox containers; tab left empty")
		return
	end

	local function themed(obj, props)
		pcall(function() Library:AddToRegistry(obj, props, true) end)
	end
	local font = Library.Font or Enum.Font.Code
	local function mkText(parent, pos, size, textSize, dim, z)
		local l = Instance.new("TextLabel")
		l.ZIndex = z or 8
		l.BackgroundTransparency = 1
		l.Position, l.Size = pos, size
		l.Font = font
		l.TextSize = textSize
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.TextColor3 = dim and Color3.fromRGB(150, 150, 150) or Library.FontColor
		if not dim then themed(l, { TextColor3 = "FontColor" }) end
		l.Parent = parent
		return l
	end
	local THUMB = "rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48"

	local loading = false -- true while toggles are being set from saved data (callbacks must not write)
	local entries = {}

	-- Search box above the list: filters by username or display name as you type.
	local searchText = ""
	local applyFilter
	leftBox:AddInput("pl_search", { Text = "Search", Default = "", Placeholder = "name or display name...",
		Callback = function(v)
			searchText = tostring(v or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
			if applyFilter then applyFilter() end
		end })

	----------------------------------------------------------------
	-- LEFT: scrollable player list
	----------------------------------------------------------------
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.new(1, -4, 0, 410)
	wrap.BackgroundColor3 = Library.MainColor
	wrap.BorderColor3 = Library.OutlineColor
	wrap.ZIndex = 5
	wrap.Parent = cLeft
	themed(wrap, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor" })

	local list = Instance.new("ScrollingFrame")
	list.Position, list.Size = UDim2.fromOffset(1, 1), UDim2.new(1, -2, 1, -2)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 3
	list.ScrollBarImageColor3 = Library.AccentColor
	themed(list, { ScrollBarImageColor3 = "AccentColor" })
	list.CanvasSize = UDim2.new()
	list.ZIndex = 6
	list.Parent = wrap
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 2), UDim.new(0, 2), UDim.new(0, 4)
	pad.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 0)
	layout.Parent = list
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 4)
	end)

	----------------------------------------------------------------
	-- RIGHT: header (avatar + names)
	----------------------------------------------------------------
	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, -4, 0, 48)
	head.BackgroundColor3 = Library.MainColor
	head.BorderColor3 = Library.OutlineColor
	head.ZIndex = 5
	head.Parent = cRight
	themed(head, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor" })
	local hAvatar = Instance.new("ImageLabel")
	hAvatar.Position, hAvatar.Size = UDim2.fromOffset(4, 4), UDim2.fromOffset(40, 40)
	hAvatar.BackgroundColor3 = Library.BackgroundColor
	hAvatar.BorderColor3 = Library.OutlineColor
	hAvatar.ZIndex = 6
	hAvatar.Parent = head
	themed(hAvatar, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
	local hName = mkText(head, UDim2.fromOffset(50, 5), UDim2.new(1, -54, 0, 20), 15, false, 6)
	local hUser = mkText(head, UDim2.fromOffset(50, 26), UDim2.new(1, -54, 0, 16), 12, true, 6)

	local function updateHeader(p)
		if p then
			hAvatar.Image = string.format(THUMB, p.UserId)
			hName.Text = p.DisplayName
			hUser.Text = "@" .. p.Name
		else
			hAvatar.Image = ""
			hName.Text = "No player selected"
			hUser.Text = "Click a player on the left"
		end
	end

	----------------------------------------------------------------
	-- RIGHT: Blacklist / Whitelist / Aimview (real Linoria toggles, loaded per selected player)
	----------------------------------------------------------------
	local function setT(id, v)
		local tg = Toggles[id]
		if tg and tg.Value ~= (v == true) then
			local old = loading
			loading = true
			pcall(function() tg:SetValue(v == true) end)
			loading = old
		end
	end

	local function statusText(p)
		local s = {}
		if PL.perm.white[p.UserId] then s[#s + 1] = "PW" end
		if PL.perm.black[p.UserId] then s[#s + 1] = "PB" end
		local c = PL.cfg[p.UserId]
		if not c then return table.concat(s, " ") end
		if c.black then s[#s + 1] = "BL" end
		if c.white then s[#s + 1] = "WL" end
		if c.view then s[#s + 1] = "AV" end
		return table.concat(s, " ")
	end
	local function refreshEntry(p)
		local e = entries[p]
		if not e then return end
		e.status.Text = statusText(p)
		e.btn.BackgroundTransparency = (PL.selected == p) and 0.55 or 1
		e.btn.BackgroundColor3 = Library.AccentColor
	end
	local function changed(p)
		local c = PL.cfg[p.UserId]
		if c then
			c.blAny = false
			for _, on in pairs(c.bl) do if on then c.blAny = true end end
		end
		plRecount()
		AV.pl[p] = (c and c.view and p.Parent == Players) and true or nil
		refreshEntry(p)
	end
	local function sel()
		return PL.selected, PL.selected and plCfg(PL.selected.UserId)
	end

	rightBox:AddToggle("pl_black", { Text = "Blacklist", Default = false,
		Callback = function(v)
			if loading then return end
			local p, c = sel()
			if not p then setT("pl_black", false) return end
			c.black = v
			if v and c.white then -- can't be both
				c.white = false
				setT("pl_white", false)
				for _, f in ipairs(PL_FEATURES) do c.wl[f.key] = false; setT("pl_wl_" .. f.key, false) end
			end
			if not v then
				for _, f in ipairs(PL_FEATURES) do c.bl[f.key] = false; setT("pl_bl_" .. f.key, false) end
			end
			changed(p)
		end })
	dependsOn(rightBox, { "pl_black" }, function(box)
		box:AddLabel("Applies to:")
		for _, f in ipairs(PL_FEATURES) do
			box:AddToggle("pl_bl_" .. f.key, { Text = f.text, Default = false,
				Callback = function(v)
					if loading then return end
					local p, c = sel()
					if not p then setT("pl_bl_" .. f.key, false) return end
					c.bl[f.key] = v
					changed(p)
				end })
		end
		pcall(function() box:AddDivider() end) -- separates the list from the Whitelist toggle below
	end)

	rightBox:AddToggle("pl_white", { Text = "Whitelist", Default = false,
		Callback = function(v)
			if loading then return end
			local p, c = sel()
			if not p then setT("pl_white", false) return end
			c.white = v
			if v then
				if c.black then -- can't be both
					c.black = false
					setT("pl_black", false)
					for _, f in ipairs(PL_FEATURES) do c.bl[f.key] = false; setT("pl_bl_" .. f.key, false) end
				end
				for _, f in ipairs(PL_FEATURES) do c.wl[f.key] = true; setT("pl_wl_" .. f.key, true) end -- everything on to start
			else
				for _, f in ipairs(PL_FEATURES) do c.wl[f.key] = false; setT("pl_wl_" .. f.key, false) end
			end
			changed(p)
		end })
	dependsOn(rightBox, { "pl_white" }, function(box)
		box:AddLabel("Applies to:")
		for _, f in ipairs(PL_FEATURES) do
			box:AddToggle("pl_wl_" .. f.key, { Text = f.text, Default = false,
				Callback = function(v)
					if loading then return end
					local p, c = sel()
					if not p then setT("pl_wl_" .. f.key, false) return end
					c.wl[f.key] = v
					changed(p)
				end })
		end
	end)

	pcall(function() rightBox:AddDivider() end)
	rightBox:AddToggle("pl_view", { Text = "Aimview", Default = false,
		Callback = function(v)
			if loading then return end
			local p, c = sel()
			if not p then setT("pl_view", false) return end
			c.view = v
			changed(p)
		end })

	-- Spectate Target: your camera follows the selected player until you turn it off
	local spec = { target = nil, conn = nil }
	local function stopSpectate()
		if spec.conn then spec.conn:Disconnect(); spec.conn = nil end
		if spec.target then
			spec.target = nil
			local cam = workspace.CurrentCamera
			local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
			if cam and hum then cam.CameraSubject = hum end
		end
		setT("pl_spec", false)
	end
	PL.stopSpectate = stopSpectate
	local function specStep()
		local sp = spec.target
		if not sp then return end
		if sp.Parent ~= Players then stopSpectate() return end -- they left
		local hum = sp.Character and sp.Character:FindFirstChildOfClass("Humanoid")
		local cam = workspace.CurrentCamera
		if hum and cam and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
	end
	rightBox:AddToggle("pl_spec", { Text = "Spectate Target", Default = false,
		Callback = function(v)
			if loading then return end
			if v then
				if not PL.selected then setT("pl_spec", false) return end
				spec.target = PL.selected
				if not spec.conn then spec.conn = RunService.RenderStepped:Connect(specStep) end
			elseif spec.target then
				stopSpectate()
			end
		end })
	pcall(function() rightBox:AddDivider() end)
	rightBox:AddButton({ Text = "Teleport To Target", Func = function()
		local p = PL.selected
		if not p then notify("Teleport: no player selected") return end
		local tch = p.Character
		local troot = tch and tch:FindFirstChild("HumanoidRootPart")
		local char = LP.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (troot and root) then notify("Teleport: can't right now") return end
		root.CFrame = troot.CFrame * CFrame.new(0, 0, 3) -- just behind them, not inside their hitbox
	end })

	----------------------------------------------------------------
	-- PERM SETTINGS: Perm Whitelist / Perm Blacklist (by username or UserId, saved to a file)
	----------------------------------------------------------------
	pcall(function() rightBox:AddDivider() end)
	rightBox:AddLabel("Perm Settings")
	local permBox = PlayerTab:AddRightTabbox()
	local permLists = {}

	local function makeList(parent, height)
		local w = Instance.new("Frame")
		w.Size = UDim2.new(1, -4, 0, height)
		w.BackgroundColor3 = Library.MainColor
		w.BorderColor3 = Library.OutlineColor
		w.ZIndex = 5
		w.Parent = parent
		themed(w, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor" })
		local sf = Instance.new("ScrollingFrame")
		sf.Position, sf.Size = UDim2.fromOffset(1, 1), UDim2.new(1, -2, 1, -2)
		sf.BackgroundTransparency = 1
		sf.BorderSizePixel = 0
		sf.ScrollBarThickness = 3
		sf.ScrollBarImageColor3 = Library.AccentColor
		themed(sf, { ScrollBarImageColor3 = "AccentColor" })
		sf.CanvasSize = UDim2.new()
		sf.ZIndex = 6
		sf.Parent = w
		local pd = Instance.new("UIPadding")
		pd.PaddingTop, pd.PaddingLeft, pd.PaddingRight = UDim.new(0, 2), UDim.new(0, 2), UDim.new(0, 4)
		pd.Parent = sf
		local ly = Instance.new("UIListLayout")
		ly.SortOrder = Enum.SortOrder.LayoutOrder
		ly.Padding = UDim.new(0, 0)
		ly.Parent = sf
		ly:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			sf.CanvasSize = UDim2.fromOffset(0, ly.AbsoluteContentSize.Y + 4)
		end)
		return w, sf
	end

	----------------------------------------------------------------
	-- "Applies to" popup: right-click a Perm Whitelist/Blacklist row to open a small LinoriaLib-
	-- styled window beside the mouse, same look as the rest of the menu, listing the 5 features
	-- with a checkbox each. Starts fully ticked (matches a fresh regular Whitelist's default).
	----------------------------------------------------------------
	local openAppliesPopup -- forward-declared: permRows (below) wires rows to call this

	local permPopupGui = Instance.new("ScreenGui")
	permPopupGui.Name = "EgosPermPopup"
	permPopupGui.ResetOnSpawn = false
	permPopupGui.IgnoreGuiInset = true
	permPopupGui.DisplayOrder = 2000000000 -- max out within whichever layer it lands in
	do
		-- LinoriaLib's own window is drawn in the protected CoreGui layer (via gethui()) when the
		-- executor provides it, which always renders above anything parented to PlayerGui
		-- regardless of DisplayOrder -- that's why this was showing up underneath the menu.
		-- Parenting here the same way puts it in the same layer as the menu, above it.
		local ok, h = pcall(function() return type(gethui) == "function" and gethui() end)
		permPopupGui.Parent = (ok and h) or PlayerGui
	end
	Silent.permPopupGui = permPopupGui -- destroyed alongside everything else on Unload

	local function ppMk(class, props, parent)
		local o = Instance.new(class)
		for k, v in pairs(props) do o[k] = v end
		o.Parent = parent
		return o
	end
	local ROW_H = 20
	-- Full-screen, invisible, sits BEHIND the popup (lower ZIndex, same parent gui so ZIndex
	-- ordering is guaranteed) and only catches clicks while the popup is open. The popup's own
	-- buttons are on top of it, so clicking them never reaches the catcher -- only a genuine
	-- click elsewhere does.
	local ppCatcher = ppMk("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false, Text = "",
		Visible = false, ZIndex = 1,
	}, permPopupGui)
	local permPopup = ppMk("Frame", {
		Size = UDim2.fromOffset(150, ROW_H + #PL_FEATURES * ROW_H + 6), Visible = false, Active = true,
		BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, ZIndex = 50,
	}, permPopupGui)
	themed(permPopup, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
	local ppHead = ppMk("Frame", { Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = Library.MainColor, BorderColor3 = Library.OutlineColor, ZIndex = 51 }, permPopup)
	themed(ppHead, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor" })
	local ppAccent = ppMk("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0, ZIndex = 52 }, ppHead)
	themed(ppAccent, { BackgroundColor3 = "AccentColor" })
	mkText(ppHead, UDim2.fromOffset(4, 2), UDim2.new(1, -8, 1, -2), 13, false, 52).Text = "Applies to"

	local ppBoxes = {}
	for i, f in ipairs(PL_FEATURES) do
		local row = ppMk("TextButton", {
			Size = UDim2.new(1, -8, 0, ROW_H), Position = UDim2.fromOffset(4, ROW_H + (i - 1) * ROW_H),
			BackgroundTransparency = 1, AutoButtonColor = false, Text = "", ZIndex = 51,
		}, permPopup)
		local chk = ppMk("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(0, 4),
			BackgroundColor3 = Library.AccentColor, BorderColor3 = Library.OutlineColor, ZIndex = 52 }, row)
		themed(chk, { BackgroundColor3 = "AccentColor", BorderColor3 = "OutlineColor" })
		mkText(row, UDim2.fromOffset(18, 0), UDim2.new(1, -18, 1, 0), 13, false, 52).Text = f.text
		ppBoxes[f.key] = chk
	end
	local ppCtx = { uid = nil }
	local function ppRefresh()
		local info = ppCtx.uid and PL.permInfo[ppCtx.uid]
		local ap = (info and info.applies) or {}
		for key, chk in pairs(ppBoxes) do
			chk.BackgroundTransparency = ap[key] and 0 or 1
		end
	end
	for _, row in ipairs(permPopup:GetChildren()) do
		if row:IsA("TextButton") then
			local key
			for k, chk in pairs(ppBoxes) do if chk.Parent == row then key = k end end
			if key then
				row.MouseButton1Click:Connect(function()
					local info = ppCtx.uid and PL.permInfo[ppCtx.uid]
					if not info then return end
					info.applies = info.applies or permDefaultApplies()
					info.applies[key] = not info.applies[key]
					permSave()
					plRecount()
					ppRefresh()
				end)
			end
		end
	end
	local function ppClose()
		permPopup.Visible = false
		ppCatcher.Visible = false
	end
	openAppliesPopup = function(uid)
		ppCtx.uid = uid
		local info = PL.permInfo[uid]
		if info and not info.applies then info.applies = permDefaultApplies() end
		ppRefresh()
		local m = UIS:GetMouseLocation()
		local vpX = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 1920
		permPopup.Position = UDim2.fromOffset(math.min(m.X + 10, vpX - permPopup.Size.X.Offset - 4), m.Y)
		permPopup.Visible = true
		ppCatcher.Visible = true
	end
	ppCatcher.MouseButton1Click:Connect(ppClose)
	ppCatcher.MouseButton2Click:Connect(ppClose)

	local permRows
	permRows = function(kind)
		local ui = permLists[kind]
		if not ui then return end
		for _, ch in ipairs(ui.list:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
		local ids = {}
		for uid in pairs(PL.perm[kind]) do ids[#ids + 1] = uid end
		local function nm(uid)
			local i = PL.permInfo[uid]
			return ((i and i.display) or tostring(uid)):lower()
		end
		table.sort(ids, function(a, b) return nm(a) < nm(b) end)
		for i, uid in ipairs(ids) do
			local live = Players:GetPlayerByUserId(uid)
			if live then
				local prevApplies = PL.permInfo[uid] and PL.permInfo[uid].applies
				PL.permInfo[uid] = { name = live.Name, display = live.DisplayName, applies = prevApplies or permDefaultApplies() }
			end
			local info = PL.permInfo[uid]
			if not info or not info.name then -- saved without names: look them up once, then redraw
				local keepApplies = (info and info.applies) or permDefaultApplies()
				PL.permInfo[uid] = { name = tostring(uid), display = tostring(uid), applies = keepApplies }
				task.spawn(function()
					local ok, infos = pcall(function() return Players:GetUserInfosByUserIdsAsync({ uid }) end)
					if ok and infos and infos[1] and PL.perm[kind][uid] then
						local cur = PL.permInfo[uid]
						PL.permInfo[uid] = { name = infos[1].Username, display = infos[1].DisplayName, applies = (cur and cur.applies) or keepApplies }
						permRows(kind)
					end
				end)
				info = PL.permInfo[uid]
			end
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.BackgroundTransparency = 1
			row.BorderSizePixel = 0
			row.Active = true -- so right-click (InputBegan) is received for the Applies-to popup
			row.ZIndex = 7
			row.LayoutOrder = i
			row.Parent = ui.list
			local av = Instance.new("ImageLabel")
			av.Position, av.Size = UDim2.fromOffset(3, 3), UDim2.fromOffset(28, 28)
			av.BackgroundColor3 = Library.BackgroundColor
			av.BorderColor3 = Library.OutlineColor
			av.Image = string.format(THUMB, uid)
			av.ZIndex = 8
			av.Parent = row
			themed(av, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
			mkText(row, UDim2.fromOffset(37, 2), UDim2.new(1, -68, 0, 16), 13, false).Text = info.display
			mkText(row, UDim2.fromOffset(37, 18), UDim2.new(1, -68, 0, 13), 11, true).Text = "@" .. info.name
			row.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton2 then openAppliesPopup(uid) end
			end)
			row.TouchLongPress:Connect(function() openAppliesPopup(uid) end)
			local x = Instance.new("TextButton")
			x.Position, x.Size = UDim2.new(1, -26, 0, 5), UDim2.fromOffset(22, 24)
			x.BackgroundTransparency = 1
			x.BorderSizePixel = 0
			x.AutoButtonColor = false
			x.Font = font
			x.TextSize = 16
			x.Text = "X"
			x.TextColor3 = Color3.new(1, 1, 1) -- white X
			x.ZIndex = 8
			x.Parent = row
			x.MouseButton1Click:Connect(function() permRemove(kind, uid) end)
		end
	end
	PL.permChanged = function()
		permRows("white")
		permRows("black")
		for p in pairs(entries) do refreshEntry(p) end
	end

	-- resolve a username or UserId, then add it to the list
	local function addPerm(kind, text)
		text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if text == "" then return end
		task.spawn(function()
			local uid
			if text:match("^%d+$") then
				uid = tonumber(text)
			else
				local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(text) end)
				if ok then uid = id end
			end
			if not uid then notify("Couldn't find that user") return end
			if uid == LP.UserId then notify("That's you") return end
			local name, display
			local live = Players:GetPlayerByUserId(uid)
			if live then
				name, display = live.Name, live.DisplayName
			else
				local ok, infos = pcall(function() return Players:GetUserInfosByUserIdsAsync({ uid }) end)
				if ok and infos and infos[1] then
					name, display = infos[1].Username, infos[1].DisplayName
				else
					local ok2, n = pcall(function() return Players:GetNameFromUserIdAsync(uid) end)
					if not ok2 then notify("Couldn't find that user") return end
					name, display = n, n
				end
			end
			permAdd(kind, uid, name, display)
		end)
	end

	for _, kind in ipairs({ "white", "black" }) do
		local tab = permBox:AddTab(kind == "white" and "Perm Whitelist" or "Perm Blacklist")
		local id = "pl_perm_" .. kind
		-- not "Finished": that only updates .Value on Enter, which is why Add used to do nothing
		tab:AddInput(id, { Text = "Username or UserId", Default = "", Placeholder = "name or id, then Add / Enter" })
		tab:AddButton({ Text = "Add", Func = function()
			local o = Options[id]
			if o and o.Value and o.Value ~= "" then
				addPerm(kind, o.Value)
				pcall(function() o:SetValue("") end)
			end
		end })
		local _, sf = makeList(tab.Container, 150)
		permLists[kind] = { list = sf }
		pcall(function() tab:Resize() end)
		permRows(kind)
	end
	-- Enter adds too: if the focused box holds exactly what one of the inputs holds, add it
	connect(UIS.InputBegan, function(input)
		if input.KeyCode ~= Enum.KeyCode.Return and input.KeyCode ~= Enum.KeyCode.KeypadEnter then return end
		local fb = UIS:GetFocusedTextBox()
		if not fb or fb.Text == "" then return end
		for _, kind in ipairs({ "white", "black" }) do
			local o = Options["pl_perm_" .. kind]
			if o and o.Value == fb.Text then
				addPerm(kind, fb.Text)
				pcall(function() o:SetValue("") end)
				return
			end
		end
	end)
	connect(UIS.TextBoxFocusReleased, function(fb)
		if getgenv().EgosDevice ~= "Mobile" then return end
		if not fb or fb.Text == "" then return end
		for _, kind in ipairs({ "white", "black" }) do
			local o = Options["pl_perm_" .. kind]
			if o and o.Value == fb.Text then
				addPerm(kind, fb.Text)
				pcall(function() o:SetValue("") end)
				return
			end
		end
	end)

	-- load a player's saved settings into the toggles
	local function loadSaved(p)
		local c = p and PL.cfg[p.UserId]
		loading = true
		local function S(id, v)
			local tg = Toggles[id]
			if tg then pcall(function() tg:SetValue(v == true) end) end
		end
		S("pl_black", c and c.black)
		S("pl_white", c and c.white)
		S("pl_view", c and c.view)
		S("pl_spec", p ~= nil and spec.target == p)
		for _, f in ipairs(PL_FEATURES) do
			S("pl_bl_" .. f.key, c and c.bl[f.key])
			S("pl_wl_" .. f.key, c and c.wl[f.key])
		end
		loading = false
	end
	local function selectPlayer(p)
		PL.selected = p
		loadSaved(p)
		updateHeader(p)
		for q in pairs(entries) do refreshEntry(q) end
	end

	----------------------------------------------------------------
	-- list entries (one per player, no duplicates, kept in name order)
	----------------------------------------------------------------
	local function reorder()
		local ps = {}
		for p in pairs(entries) do ps[#ps + 1] = p end
		table.sort(ps, function(a, b) return a.DisplayName:lower() < b.DisplayName:lower() end)
		for i, p in ipairs(ps) do entries[p].btn.LayoutOrder = i end
		if applyFilter then applyFilter() end
	end
	local function addEntry(p)
		if p == LP or entries[p] then return end
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 34)
		btn.BackgroundColor3 = Library.AccentColor
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 7
		btn.Parent = list
		local av = Instance.new("ImageLabel")
		av.Position, av.Size = UDim2.fromOffset(3, 3), UDim2.fromOffset(28, 28)
		av.BackgroundColor3 = Library.BackgroundColor
		av.BorderColor3 = Library.OutlineColor
		av.Image = string.format(THUMB, p.UserId)
		av.ZIndex = 8
		av.Parent = btn
		themed(av, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
		mkText(btn, UDim2.fromOffset(37, 2), UDim2.new(1, -78, 0, 16), 13, false).Text = p.DisplayName
		mkText(btn, UDim2.fromOffset(37, 18), UDim2.new(1, -78, 0, 13), 11, true).Text = "@" .. p.Name
		local st = mkText(btn, UDim2.new(1, -40, 0, 2), UDim2.fromOffset(36, 30), 10, true)
		st.TextXAlignment = Enum.TextXAlignment.Right
		entries[p] = { btn = btn, status = st }
		btn.MouseButton1Click:Connect(function()
			if PL.selected == p then selectPlayer(nil) else selectPlayer(p) end -- click again = nobody selected
		end)
		local c = PL.cfg[p.UserId]
		if c and c.view then AV.pl[p] = true end -- came back: Aimview setting is still there
		refreshEntry(p)
		reorder()
		plRecount()
	end
	local function removeEntry(p)
		local e = entries[p]
		if e then
			entries[p] = nil
			pcall(function() e.btn:Destroy() end)
		end
		AV.pl[p] = nil
		if PL.selected == p then selectPlayer(nil) end
		reorder()
		task.delay(0.3, plRecount) -- once they're really gone from Players
	end

	-- search filter: hides list rows that don't match (username or display name)
	applyFilter = function()
		for p, e in pairs(entries) do
			e.btn.Visible = searchText == ""
				or p.Name:lower():find(searchText, 1, true) ~= nil
				or p.DisplayName:lower():find(searchText, 1, true) ~= nil
		end
	end

	updateHeader(nil)
	for _, p in ipairs(Players:GetPlayers()) do addEntry(p) end
	connect(Players.PlayerAdded, addEntry)
	connect(Players.PlayerRemoving, removeEntry)

	pcall(function() leftBox:Resize() end)
	pcall(function() rightBox:Resize() end)
end)

-- Menu effects state (Settings > Menu). The effects themselves are further down.
local FX = { particles = false, blur = false }

----------------------------------------------------------------
-- ====================  SETTINGS TAB  ===========================
----------------------------------------------------------------
build("Settings", function()
	local menu = SettingsTab:AddLeftGroupbox("Menu")
	menu:AddToggle("script_notify", { Text = "Notifications", Default = true,
		Callback = function(v) ScriptSettings.notifications = v end })
	menu:AddToggle("fx_particles", { Text = "Particles", Default = false,
		Callback = function(v) FX.particles = v end })
	menu:AddToggle("fx_blur", { Text = "Blur", Default = false,
		Callback = function(v) FX.blur = v end })
	menu:AddToggle("wm_owner", { Text = "Owner watermark", Default = true,
		Callback = function(v) Window.WM.owner = v; if Window.WM.refresh then Window.WM.refresh() end end })
	menu:AddToggle("wm_stats", { Text = "FPS & ping", Default = true,
		Callback = function(v) Window.WM.stats = v; if Window.WM.refresh then Window.WM.refresh() end end })
	menu:AddToggle("logo_overlay", { Text = "Logo when moving", Default = true,
		Callback = function(v) if Window.Logo then Window.Logo.on = v end end })
	menu:AddButton({ Text = "Unload", Func = function()
		if _G.EgosCleanup then pcall(_G.EgosCleanup); _G.EgosCleanup = nil end
	end })
	menu:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
	Library.ToggleKeybind = Options.MenuKeybind

	menu:AddToggle("chat_check", { Text = "Chat check", Default = true,
		Tooltip = "Aimbot, triggerbot, silent aim, macro and jlaunch pause while you type." })
	menu:AddButton({ Text = "Redo loader", Func = function()
		pcall(function() writefile("Egos/device.json", "{}") end)
		local run = getgenv().EgosRun
		task.defer(function()
			if _G.EgosCleanup then pcall(_G.EgosCleanup); _G.EgosCleanup = nil end
			task.wait(0.2)
			run() -- same script, starting at the loader again
		end)
	end })
end)
build("Settings (themes)", function()
	ThemeManager:SetLibrary(Library)
	pcall(function()
		ThemeManager:SetDefaultTheme({
			FontColor = "FFFFFF", MainColor = "19181C", AccentColor = "C6A970",
			BackgroundColor = "0F0F13", OutlineColor = "37312B",
		})
	end)
	ThemeManager:SetFolder("Egos")
	ThemeManager:ApplyToTab(SettingsTab)
	-- NOTE: ThemeManager has no public call to rename its built-in "Default" entry, so the
	-- gold/obsidian Egos palette above applies as the built-in theme, labeled "Default".
end)
build("Settings (configs)", function()
	SaveManager:SetLibrary(Library)
	SaveManager:IgnoreThemeSettings()
	local ignore = { "MenuKeybind", "device_mode", "fx_particles", "fx_blur", "reexec_auto", "reexec_stealth", "pl_black", "pl_white", "pl_view", "pl_spec", "pl_perm_white", "pl_perm_black", "pl_search" }
	for _, f in ipairs(PL_FEATURES) do
		ignore[#ignore + 1] = "pl_bl_" .. f.key
		ignore[#ignore + 1] = "pl_wl_" .. f.key
	end
	for name in pairs(Options) do
		if type(name) == "string" and name:lower():find("theme") then
			ignore[#ignore + 1] = name
		end
	end
	SaveManager:SetIgnoreIndexes(ignore)
	SaveManager:SetFolder("Egos")
	SaveManager:BuildConfigSection(SettingsTab)
end)

build("Settings (re-execute)", function()
	local sec = SettingsTab:AddRightGroupbox("Re-execute")
	sec:AddToggle("reexec_auto", { Text = "Auto Execute", Default = Reexec.auto,
		Callback = function(v)
			Reexec.auto = v
			Reexec.save()
			if v then
				local ok, why = Reexec.queue()
				if not ok then
					warn("[Egos] Auto Execute: " .. tostring(why)) -- visible even with Stealth on
					notify("Auto Execute: " .. tostring(why))
				end
			end
		end })
	sec:AddToggle("reexec_stealth", { Text = "Stealth Execute", Default = Reexec.stealth,
		Callback = function(v)
			Reexec.stealth = v
			Reexec.save()
		end })

	local credSec = SettingsTab:AddRightGroupbox("Credits")
	credSec:AddButton({ Text = "Join discord", Func = function()
		local invite = "https://discord.gg/3rxn8MKdHw"
		local copied = false
		if type(setclipboard) == "function" then
			copied = pcall(setclipboard, invite)
		elseif type(toclipboard) == "function" then
			copied = pcall(toclipboard, invite)
		elseif type(Clipboard) == "table" and type(Clipboard.set) == "function" then
			copied = pcall(Clipboard.set, invite)
		end
		if copied then
			notify("Discord invite copied to clipboard!")
		else
			notify("Clipboard unavailable")
			warn("[Egos] Clipboard function unavailable. Discord: " .. invite)
		end
	end })
	credSec:AddLabel("ego made this script\240\159\145\128")
	credSec:AddLabel("join the discord to get more scripts from us", true)
	credSec:AddLabel("this is version 6", true)
end)

-- Menu effects: gold dust + background blur, only while the menu is open. Kept light on purpose:
-- at most 16 particles, each is one frame moved by the tween engine (no per-frame script work), and
-- everything is removed the moment the menu closes or the toggles go off.
local function __iife()
	local Lighting = game:GetService("Lighting")
	for _, o in ipairs(Lighting:GetChildren()) do
		if o.Name == "EgosFXBlur" then o:Destroy() end
	end
	local oldGui = PlayerGui:FindFirstChild("EgosFX")
	if oldGui then oldGui:Destroy() end

	local gui = Instance.new("ScreenGui") -- in PlayerGui, so it sits behind the (CoreGui-level) menu
	gui.Name = "EgosFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = PlayerGui
	local layer = Instance.new("Frame")
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.ClipsDescendants = true
	layer.Visible = false
	layer.Parent = gui
	local blur = Instance.new("BlurEffect")
	blur.Name = "EgosFXBlur"
	blur.Size = 0
	blur.Parent = Lighting
	FX.gui, FX.blur = gui, blur

	FX.isOpen = function()
		local ok, open = pcall(function()
			if Window.Holder then return Window.Holder.Visible end
			if type(Library.Toggled) == "boolean" then return Library.Toggled end
			return false
		end)
		return ok and open == true
	end

	local colors = { GOLD, GOLD_SOFT, CREAM }
	local function spawnParticle()
		local size = math.random(13, 24) / 10
		local x0 = math.random(2, 98) / 100
		local x1 = math.clamp(x0 + math.random(-55, 55) / 1000, 0.01, 0.99)
		local dur = math.random(14, 22)
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(x0, 1.04)
		dot.Size = UDim2.fromOffset(size * 2, size * 2)
		dot.BackgroundColor3 = colors[math.random(1, #colors)]
		dot.BackgroundTransparency = 1
		dot.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = dot
		dot.Parent = layer
		TweenService:Create(dot, TweenInfo.new(1.5), { BackgroundTransparency = 0.25 }):Play()
		local mv = TweenService:Create(dot, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(x1, -0.06) })
		mv.Completed:Connect(function() dot:Destroy() end)
		mv:Play()
		task.delay(dur * 0.78, function()
			if dot.Parent then
				TweenService:Create(dot, TweenInfo.new(dur * 0.22), { BackgroundTransparency = 1 }):Play()
			end
		end)
	end

	task.spawn(function()
		local acc, lastBlur = 0, 0
		while alive do
			task.wait(0.1)
			local open = FX.isOpen()
			local pOn = open and FX.particles
			layer.Visible = pOn
			if pOn then
				acc += 0.1
				if acc >= 0.4 then
					acc = 0
					if #layer:GetChildren() < 16 then spawnParticle() end
				end
			elseif #layer:GetChildren() > 0 then
				layer:ClearAllChildren()
			end
			local target = (open and FX.blur) and 18 or 0
			if target ~= lastBlur then
				lastBlur = target
				TweenService:Create(blur, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = target }):Play()
			end
		end
	end)
end __iife()

-- Egos theme: gold accent on an obsidian panel, white text. ThemeManager owns its own color
-- pickers and re-applies its default theme (blue) after this script sets Library colors, so the
-- palette is pushed through those pickers too, and applied again after boot.
local function applyEgosTheme()
	pcall(function()
		local palette = {
			AccentColor = GOLD, MainColor = PANEL, BackgroundColor = OBSIDIAN,
			OutlineColor = BRONZE, FontColor = WHITE,
		}
		for name, col in pairs(palette) do
			local o = Options[name]
			if o and o.SetValueRGB then pcall(function() o:SetValueRGB(col) end) end
			Library[name] = col
		end
		Library.AccentColorDark = Library:GetDarkerColor(GOLD)
		Library:UpdateColorsUsingRegistry()
	end)
end

----------------------------------------------------------------
-- BOOT SEQUENCE
----------------------------------------------------------------
-- Linoria doesn't fire callbacks for defaults at creation, so every value gets pushed into the
-- script state once here. :SetValue() runs the callback AND the element's own redraw (the old
-- t.Callback(t.Value) route skipped the redraw). KeyPickers (SetValue = rebind) and ColorPickers
-- (SetValue expects an HSV table, not a Color3) are skipped.
-- Every SetValue normally re-evaluates ALL dependency boxes (and resizes the groupboxes). Doing
-- that after each of ~200 values is the slow part of loading, so it's paused for the pass and run
-- once at the end.
local realUDB = Library.UpdateDependencyBoxes
Library.UpdateDependencyBoxes = function() end
;(function() -- own function: these loops need registers the main body no longer has
	for _, t in pairs(Toggles) do
		pcall(function() t:SetValue(t.Value) end)
	end
	for _, o in pairs(Options) do
		if o.Type ~= "KeyPicker" and o.Type ~= "ColorPicker" and o.SetValue then
			pcall(function() o:SetValue(o.Value) end)
		end
	end
end)()
----------------------------------------------------------------
-- MOBILE: the normal LinoriaLib menu (every setting), plus logo button and screen buttons
----------------------------------------------------------------
;(function()
	if getgenv().EgosDevice ~= "Mobile" then return end
	local HttpService = game:GetService("HttpService")
	local POS_FILE = "Egos/buttons.json"
	local positions = {}
	pcall(function()
		if isfile(POS_FILE) then positions = HttpService:JSONDecode(readfile(POS_FILE)) end
	end)
	local function savePositions()
		pcall(function() writefile(POS_FILE, HttpService:JSONEncode(positions)) end)
	end
	local cam = workspace.CurrentCamera
	local function new(class, props) return Library:Create(class, props) end
	local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r), Parent = o }) end

	if Window.Holder then
		local scale = new("UIScale", { Parent = Window.Holder })
		local function fit()
			local vp = cam.ViewportSize
			Library.UIScale = math.min(1, (vp.X - 16) / WINDOW_W, (vp.Y - 16) / WINDOW_H)
			scale.Scale = Library.UIScale
		end
		connect(cam:GetPropertyChangedSignal("ViewportSize"), fit)
		fit()
	end
	local function menuOpen() return Window.Holder ~= nil and Window.Holder.Visible end

	local FEATURES = {
		{ id = "aim",    text = "Aimbot",  pos = { 0.78, 0.30 }, bind = AimBind,    mode = "aim_mode",       toggle = "aim_enabled" },
		{ id = "trig",   text = "Trigger", pos = { 0.88, 0.30 }, bind = TrigBind,   mode = "trig_mode",      toggle = "trig_enabled" },
		{ id = "esp",    text = "ESP",     pos = { 0.78, 0.48 }, bind = EspBind,    mode = "esp_mode",       toggle = "esp_enabled" },
		{ id = "macro",  text = "Macro",   pos = { 0.88, 0.48 }, bind = FMBind,     mode = "fakemacro_mode", toggle = "fakemacro_enabled" },
		{ id = "jl",     text = "Jlaunch", pos = { 0.68, 0.48 }, toggle = "jlaunch_enabled" },
		{ id = "rapid",  text = "Rapid",   pos = { 0.68, 0.66 }, toggle = "trig_rapid" },
	}
	if not SILENT_BLOCKED then
		table.insert(FEATURES, 3, { id = "silent", text = "Silent", pos = { 0.68, 0.30 }, bind = SilentBind, mode = "silent_mode", toggle = "silent_enabled" })
	end
	local MODE_NAMES = { Toggle = "Tap on/off", Hold = "Hold", Always = "Always on" }

	local editing = false
	local function pill(text, width, parent, props, fn)
		local btn = new("TextButton", { Size = UDim2.fromOffset(width, 34), BackgroundColor3 = PANEL,
			BorderSizePixel = 0, AutoButtonColor = false, Font = Library.Font, TextSize = 14, TextColor3 = WHITE,
			Text = text, ZIndex = 220, Parent = parent })
		for k, v in pairs(props) do btn[k] = v end
		corner(btn, 8)
		new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = GOLD, Thickness = 1, Parent = btn })
		connect(btn.Activated, fn)
		return btn
	end

	local editBtn, doneBtn, sheet
	local function setEditing(v)
		editing = v
		doneBtn.Visible = v
		if not v then sheet.Visible = false end
	end
	local top = { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2) }
	editBtn = pill("Edit screen buttons", 180, Library.ScreenGui, top, function()
		task.spawn(function() Library:Toggle() end)
		setEditing(true)
	end)
	doneBtn = pill("Done  (drag = move, tap = change)", 290, Library.ScreenGui, top, function() setEditing(false) end)
	doneBtn.Visible = false

	-- per-button size and shape, saved next to the positions
	local STYLE_FILE = "Egos/button_style.json"
	local styles = {}
	pcall(function()
		if isfile(STYLE_FILE) then styles = HttpService:JSONDecode(readfile(STYLE_FILE)) end
	end)
	local function saveStyles()
		pcall(function() writefile(STYLE_FILE, HttpService:JSONEncode(styles)) end)
	end
	local function styleOf(id)
		styles[id] = styles[id] or {}
		return styles[id]
	end
	local function sizeOf(id)
		return (styles[id] and styles[id].size) or (id == "menu" and 56) or (Options.mb_size and Options.mb_size.Value) or 60
	end
	local function shapeOf(id) return (styles[id] and styles[id].shape) or "Rounded" end
	local MIN_SIZE, MAX_SIZE = 36, 120

	sheet = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(290, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = OBSIDIAN,
		BorderSizePixel = 0, Active = true, Visible = false, ZIndex = 219, Parent = Library.ScreenGui })
	corner(sheet, 10)
	new("UIStroke", { Color = GOLD, Thickness = 1, Parent = sheet })
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = sheet })
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = sheet })
	local sheetScale = new("UIScale", { Parent = sheet })

	local function text(parent, props)
		local l = new("TextLabel", { BackgroundTransparency = 1, Font = Library.Font, TextSize = 14,
			TextColor3 = WHITE, Text = "", ZIndex = 220, Parent = parent })
		for k, v in pairs(props) do l[k] = v end
		return l
	end
	local function paint(btn, on)
		btn.BackgroundColor3 = on and GOLD or PANEL
		btn.TextColor3 = on and OBSIDIAN or WHITE
		local st = btn:FindFirstChildOfClass("UIStroke")
		if st then st.Color = on and GOLD or BRONZE end
	end
	local function row(height, order)
		return new("Frame", { Size = UDim2.fromOffset(266, height), BackgroundTransparency = 1, LayoutOrder = order,
			ZIndex = 219, Parent = sheet })
	end
	local function heading(name, order)
		text(row(16, order), { Size = UDim2.fromScale(1, 1), Text = name, TextSize = 12, TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Left })
	end

	local header = row(34, 1)
	local title = text(header, { Size = UDim2.new(1, -40, 1, 0), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left })
	paint(pill("X", 30, header, { Position = UDim2.new(1, -30, 0, 3), Size = UDim2.fromOffset(30, 28) },
		function() sheet.Visible = false end), false)
	new("Frame", { Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = BRONZE,
		BorderSizePixel = 0, ZIndex = 220, Parent = header })

	local current
	local modeButtons = {}
	local modeHead = row(16, 2)
	text(modeHead, { Size = UDim2.fromScale(1, 1), Text = "Mode", TextSize = 12, TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Left })
	local modeRow = row(34, 3)
	for i, mode in ipairs(MODES) do
		modeButtons[mode] = pill(MODE_NAMES[mode], 84, modeRow, { TextSize = 12,
			Position = UDim2.fromOffset((i - 1) * 91, 0), Size = UDim2.fromOffset(84, 34) }, function()
				if current and current.bind and Options[current.mode] then
					current.bind.held, current.bind.latched = false, false
					Options[current.mode]:SetValue(mode)
				end
				for m, btn in pairs(modeButtons) do paint(btn, m == mode) end
			end)
	end
	heading("Size", 4)

	-- size slider
	local sizeRow = row(30, 5)
	local sizeText = text(sizeRow, { Position = UDim2.new(1, -40, 0, 0), Size = UDim2.new(0, 40, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right })
	local bar = new("TextButton", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -62, 1, 0), Text = "",
		BackgroundTransparency = 1, ZIndex = 221, Parent = sizeRow })
	local track = new("Frame", { Position = UDim2.new(0, 0, 0.5, -6), Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = BRONZE, BorderSizePixel = 0, ZIndex = 222, Parent = bar })
	corner(track, 4)
	local fill = new("Frame", { BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 223, Parent = track })
	corner(fill, 4)
	local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 224, Parent = track })
	corner(knob, 10)
	local function showSize()
		if not current then return end
		local v = sizeOf(current.id)
		sizeText.Text = tostring(v)
		local a = math.clamp((v - MIN_SIZE) / (MAX_SIZE - MIN_SIZE), 0, 1)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
	end
	local sliding
	local function slideTo(x)
		local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		styleOf(current.id).size = math.floor(MIN_SIZE + (MAX_SIZE - MIN_SIZE) * a + 0.5)
		showSize()
	end
	connect(bar.InputBegan, function(i)
		if not current then return end
		if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		sliding = i
		slideTo(i.Position.X)
	end)
	connect(UIS.InputChanged, function(i)
		if not sliding then return end
		if i == sliding or (sliding.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then
			slideTo(i.Position.X)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if sliding and (i == sliding or i.UserInputType == Enum.UserInputType.MouseButton1) then
			sliding = nil
			saveStyles()
		end
	end)

	-- shape dropdown: a field with an arrow; it opens a boxed list with a preview of each shape
	heading("Shape", 6)
	local dropOpen = false
	local choices = {}
	local dropHead = pill("", 266, sheet, { LayoutOrder = 7, Size = UDim2.fromOffset(266, 40) }, function() end)
	local arrow = new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://7733717447", -- lucide chevron-down
		ImageColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.fromOffset(18, 18), ZIndex = 221, Parent = dropHead })
	local function preview(parent, shape)
		local f = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
			Size = UDim2.fromOffset(18, 18), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 222, Parent = parent })
		return f, new("UICorner", { CornerRadius = shape == "Square" and UDim.new(0, 3) or UDim.new(0.5, 0), Parent = f })
	end
	local _, headCorner = preview(dropHead, "Rounded")
	local list = new("Frame", { Size = UDim2.fromOffset(266, 84), BackgroundColor3 = PANEL, BorderSizePixel = 0,
		LayoutOrder = 8, Visible = false, ZIndex = 220, Parent = sheet })
	corner(list, 8)
	new("UIStroke", { Color = BRONZE, Thickness = 1, Parent = list })
	local function showShape()
		if not current then return end
		local now = shapeOf(current.id)
		dropHead.Text = now
		headCorner.CornerRadius = now == "Square" and UDim.new(0, 3) or UDim.new(0.5, 0)
		arrow.Rotation = dropOpen and 180 or 0
		list.Visible = dropOpen
		for shape, c in pairs(choices) do
			c.row.BackgroundTransparency = shape == now and 0 or 1
			c.row.TextColor3 = shape == now and GOLD or WHITE
			c.tick.Visible = shape == now
		end
		sheetScale.Scale = math.min(1, (cam.ViewportSize.Y - 20) / ((current.bind and 430 or 340) + (dropOpen and 90 or 0)))
	end
	connect(dropHead.Activated, function()
		dropOpen = not dropOpen
		showShape()
	end)
	for i, shape in ipairs({ "Rounded", "Square" }) do
		local r = new("TextButton", { Position = UDim2.fromOffset(4, 4 + (i - 1) * 39), Size = UDim2.new(1, -8, 0, 37),
			BackgroundColor3 = BRONZE, BorderSizePixel = 0, AutoButtonColor = false, Font = Library.Font, TextSize = 14,
			Text = shape, TextColor3 = WHITE, ZIndex = 221, Parent = list })
		corner(r, 6)
		preview(r, shape)
		local mark = new("ImageLabel", { BackgroundTransparency = 1, Image = "rbxassetid://7733715400", -- lucide check
			ImageColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -18, 0.5, 0),
			Size = UDim2.fromOffset(16, 16), ZIndex = 222, Parent = r })
		choices[shape] = { row = r, tick = mark }
		connect(r.Activated, function()
			if not current then return end
			styleOf(current.id).shape = shape
			saveStyles()
			dropOpen = false
			showShape()
		end)
	end

	local removeBtn
	local function showRemove()
		if not current then return end
		local t = Toggles["mb_" .. current.id]
		removeBtn.Visible = t ~= nil -- the menu button can't be removed
		if not t then return end
		removeBtn.Text = t.Value and "Remove this button" or "Put button back"
		removeBtn.TextColor3 = t.Value and Color3.fromRGB(235, 110, 100) or GOLD
		removeBtn:FindFirstChildOfClass("UIStroke").Color = removeBtn.TextColor3
	end
	removeBtn = pill("", 266, sheet, { LayoutOrder = 11 }, function()
		local t = current and Toggles["mb_" .. current.id]
		if t then t:SetValue(not t.Value) end
		showRemove()
	end)

	local function openSheet(f)
		current, dropOpen = f, false
		title.Text = f.text .. " button"
		modeHead.Visible, modeRow.Visible = f.bind ~= nil, f.bind ~= nil
		for mode, btn in pairs(modeButtons) do paint(btn, f.bind ~= nil and f.bind.mode == mode) end
		showSize()
		showShape()
		showRemove()
		-- shrink the panel on short screens so every row stays reachable
		sheetScale.Scale = math.min(1, (cam.ViewportSize.Y - 20) / (f.bind and 420 or 320))
		sheet.Visible = true
	end

	local section = SettingsTab:AddLeftGroupbox("Screen Buttons")
	section:AddSlider("mb_size", { Text = "All button sizes", Default = 60, Min = 36, Max = 120, Rounding = 0,
		Callback = function()
			if not Library:Held() then return end -- a config load must not wipe per-button sizes
			for id, st in pairs(styles) do if id ~= "menu" then st.size = nil end end
			saveStyles()
		end })
	for _, f in ipairs(FEATURES) do
		section:AddToggle("mb_" .. f.id, { Text = "Show " .. f.text, Default = true })
	end
	section:AddButton({ Text = "Edit screen buttons", Func = function()
		task.spawn(function() Library:Toggle() end)
		setEditing(true)
	end })
	section:AddButton({ Text = "Reset positions", Func = function()
		positions = {}
		savePositions()
		for _, f in ipairs(FEATURES) do f.btn.Position = UDim2.fromScale(f.pos[1], f.pos[2]) end
	end })

	----------------------------------------------------------------
	-- round screen buttons
	----------------------------------------------------------------
	local function floating(id, size, default, canDrag, onDown, onUp)
		local p = positions[id] or default
		local btn = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]),
			Size = UDim2.fromOffset(size, size), BackgroundColor3 = PANEL, BackgroundTransparency = 0.15,
			AutoButtonColor = false, Font = Library.Font, TextSize = 12, TextColor3 = WHITE, Text = "",
			TextWrapped = true, ZIndex = 200, Parent = Library.ScreenGui })
		corner(btn, 999)
		local ring = new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = BRONZE, Thickness = 2, Parent = btn })
		local active, from, start, dragged
		connect(btn.InputBegan, function(i)
			if active then return end
			if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
			active, from, start, dragged = i, i.Position, btn.Position, false
			if onDown then onDown() end
		end)
		connect(UIS.InputChanged, function(i)
			if not active or not canDrag() then return end
			if i ~= active and not (active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then return end
			local d = i.Position - from
			if not dragged and Vector2.new(d.X, d.Y).Magnitude < 8 then return end
			dragged = true
			btn.Position = UDim2.new(start.X.Scale, start.X.Offset + d.X, start.Y.Scale, start.Y.Offset + d.Y)
		end)
		connect(UIS.InputEnded, function(i)
			if not active then return end
			if i ~= active and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
			active = nil
			if onUp then onUp(dragged) end
			if dragged then
				local vp = Library.ScreenGui.AbsoluteSize
				local c = btn.AbsolutePosition + btn.AbsoluteSize / 2 - Library.ScreenGui.AbsolutePosition
				positions[id] = { math.clamp(c.X / vp.X, 0.03, 0.97), math.clamp(c.Y / vp.Y, 0.05, 0.95) }
				btn.Position = UDim2.fromScale(positions[id][1], positions[id][2])
				savePositions()
			end
		end)
		return btn, ring
	end

	-- menu button. The logo PNG has wide transparent padding and sits high, so draw it 3x and nudge it down
	local menuBtn = floating("menu", 56, { 0.08, 0.25 }, function() return true end, nil, function(dragged)
		if dragged then return end
		if editing then openSheet({ id = "menu", text = "Menu" }) return end
		task.spawn(function() Library:Toggle() end)
	end)
	menuBtn.Text, menuBtn.TextSize, menuBtn.TextColor3 = "A", 24, GOLD
	local logo = new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.57), Size = UDim2.fromScale(3, 3), ScaleType = Enum.ScaleType.Fit,
		ZIndex = 201, Parent = menuBtn })

	-- Rapid: fires for as long as the button is held
	local rapidHeld = false
	local function rapidLoop()
		task.spawn(function()
			while alive and rapidHeld and not getgenv().EgosTyping() do
				local char = LP.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if tool and tool:FindFirstChild("Ammo") then tool:Activate() end
				task.wait(math.max((Options.trig_rapiddelay and Options.trig_rapiddelay.Value or 10) / 1000, 0.01))
			end
		end)
	end

	for _, f in ipairs(FEATURES) do
		f.btn, f.ring = floating(f.id, 60, f.pos, function() return editing end,
			function()
				if editing then return end
				if f.id == "rapid" then rapidHeld = true; rapidLoop()
				elseif f.bind and f.bind.mode == "Hold" then f.bind.held = true end
			end,
			function(dragged)
				if f.id == "rapid" then rapidHeld = false end
				if f.bind then f.bind.held = false end
				if dragged then return end
				if editing then openSheet(f)
				elseif f.id == "jl" then doJlaunch()
				elseif f.bind and f.bind.mode == "Toggle" then f.bind.latched = not f.bind.latched end
			end)
	end

	local acc = 0
	connect(RunService.Heartbeat, function(dt)
		acc += dt
		if acc < 0.05 then return end
		acc = 0
		if Window.Logo and Window.Logo.asset and logo.Image ~= Window.Logo.asset then
			logo.Image = Window.Logo.asset
			menuBtn.Text = ""
		end
		local open = menuOpen()
		editBtn.Visible = open and not editing
		local function style(btn, id)
			local size = sizeOf(id)
			btn.Size = UDim2.fromOffset(size, size)
			local c = btn:FindFirstChildOfClass("UICorner")
			if c then c.CornerRadius = shapeOf(id) == "Square" and UDim.new(0, 6) or UDim.new(0.5, 0) end
		end
		style(menuBtn, "menu")
		for _, f in ipairs(FEATURES) do
			local bind = f.bind
			local featureOn = Toggles[f.toggle] and Toggles[f.toggle].Value
			style(f.btn, f.id)
			local kept = Toggles["mb_" .. f.id].Value
			f.btn.Visible = not open and (editing or (kept and featureOn)) and true or false
			local on = (bind ~= nil and bind:IsActive()) or (f.id == "rapid" and rapidHeld)
			f.ring.Color = on and GOLD or BRONZE
			f.btn.TextColor3 = on and GOLD or WHITE
			local state = bind and (bind.mode == "Toggle" and (on and "ON" or "OFF") or bind.mode == "Hold" and "HOLD" or "AUTO")
			f.btn.Text = state and (f.text .. "\n" .. state) or f.text
			local removed = editing and not kept
			f.btn.BackgroundTransparency = removed and 0.75 or 0.15
			f.btn.TextTransparency = removed and 0.35 or 0
			f.ring.Transparency = removed and 0.3 or 0
			if removed then
				f.ring.Color = Color3.fromRGB(235, 110, 100)
				f.btn.TextColor3 = Color3.fromRGB(235, 110, 100)
				f.btn.Text = f.text .. "\nREMOVED"
			end
		end
	end)
end)()

pcall(function() SaveManager:LoadAutoloadConfig() end)
Library.UpdateDependencyBoxes = realUDB
pcall(function() realUDB(Library) end)
applyEgosTheme()
-- Re-check repeatedly over the first few seconds, not just once: whatever restores an old theme
-- selection on top of ours (an autoloaded config, ThemeManager's own setup) isn't something we can
-- verify the exact timing of from outside, so this keeps winning the race for as long as it takes
-- instead of gambling on a single delay being long enough.
task.spawn(function()
	for _ = 1, 10 do
		task.wait(0.5)
		if not alive then return end
		if Library.AccentColor ~= GOLD then applyEgosTheme() end
		-- Best-effort, selection only: if ThemeManager's own theme-picker dropdown exists, keep it
		-- pointed at "Default" -- the entry SetDefaultTheme configured above.
		pcall(function()
			for _, o in pairs(Options) do
				if type(o.Values) == "table" and o.SetValue then
					for _, v in ipairs(o.Values) do
						if v == "Default" then
							if o.Value ~= "Default" then pcall(function() o:SetValue("Default") end) end
							break
						end
					end
				end
			end
		end)
	end
end)

----------------------------------------------------------------
-- TITLE LETTER-FADE (gold <-> cream <-> gold, one gradient across the whole label so every
-- letter is always in sync with the ones next to it)
----------------------------------------------------------------
local function __iife()
	local function findTitleLabel()
		-- Built with table.insert: a nil first entry in a { ... } literal would make ipairs stop
		-- before reaching anything (Library.Gui is nil in LinoriaLib, which is why the fade never ran).
		local roots = {}
		if Library.ScreenGui then table.insert(roots, Library.ScreenGui) end
		if Library.Gui then table.insert(roots, Library.Gui) end
		if #roots == 0 then -- only scan the big containers when LinoriaLib doesn't tell us where its gui is
			if type(gethui) == "function" then
				local ok, h = pcall(gethui)
				if ok and h then table.insert(roots, h) end
			end
			table.insert(roots, PlayerGui)
			pcall(function() table.insert(roots, game:GetService("CoreGui")) end)
		end
		for _, root in ipairs(roots) do
			local ok, label = pcall(function()
				for _, inst in ipairs(root:GetDescendants()) do
					if inst:IsA("TextLabel") and inst.Text == WINDOW_TITLE then return inst end
				end
			end)
			if ok and label then return label end
		end
		return nil
	end
	task.spawn(function()
		local label
		for _ = 1, 8 do
			task.wait(0.25) -- LinoriaLib needs a moment to finish building the window
			if not alive then return end
			label = findTitleLabel()
			if label then break end
		end
		if not label then return end -- best-effort: no title instance found
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD),
			ColorSequenceKeypoint.new(0.5, CREAM),
			ColorSequenceKeypoint.new(1, GOLD),
		})
		grad.Parent = label
		local gAcc = 0
		connect(RunService.RenderStepped, function(dt)
			gAcc += dt
			if gAcc < 0.05 then return end
			gAcc = 0
			if FX.isOpen and not FX.isOpen() then return end -- menu hidden: nothing to animate
			grad.Offset = Vector2.new(((os.clock() * 0.2) % 2) - 1, 0)
		end)
	end)
end __iife()

----------------------------------------------------------------
-- WATERMARK beside the title: "Egos.lua | 11phhs | 144 fps · 42 ms". Refreshes once a second (not
-- every frame); every part can be switched off in Settings > Menu.
----------------------------------------------------------------

;(function()
	local WM = Window.WM
	local Stats = game:GetService("Stats")
	local frames = 0
	connect(RunService.RenderStepped, function() frames += 1 end)
	local function getPing()
		local ok, v = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
		if ok and type(v) == "number" then return math.floor(v + 0.5) end
		local ok2, p = pcall(function() return LP:GetNetworkPing() end)
		return ok2 and math.floor(p * 1000 + 0.5) or 0
	end
	task.spawn(function()
		local title
		for _ = 1, 20 do
			task.wait(0.25)
			if not alive then return end
			if Window.Holder then
				for _, d in ipairs(Window.Holder:GetDescendants()) do
					if d:IsA("TextLabel") and d.Text == WINDOW_TITLE then title = d break end
				end
			end
			if title then break end
		end
		if not title then return end
		local tw = title.TextBounds.X
		if tw < 1 then tw = (Library:GetTextBounds(title.Text, title.Font, title.TextSize)) end
		local x = title.Position.X.Offset + tw + 10
		-- cloned from the title so font and stroke are identical, a touch smaller, and with the
		-- same gold<->cream shimmer as the gears and tab icons
		local wm = title:Clone()
		for _, ch in ipairs(wm:GetChildren()) do ch:Destroy() end
		wm.RichText = false
		wm.Text = ""
		wm.TextSize = math.max(title.TextSize - 2, 12)
		wm.TextColor3 = Color3.new(1, 1, 1)
		wm.TextXAlignment = Enum.TextXAlignment.Left
		wm.Position = UDim2.new(title.Position.X.Scale, x, title.Position.Y.Scale, title.Position.Y.Offset)
		wm.Size = UDim2.new(1, -x, title.Size.Y.Scale, title.Size.Y.Offset)
		wm.Parent = title.Parent
		local wmGrad = Instance.new("UIGradient")
		wmGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.5, CREAM), ColorSequenceKeypoint.new(1, GOLD),
		})
		wmGrad.Parent = wm
		local gAcc = 0
		connect(RunService.RenderStepped, function(dt)
			gAcc += dt
			if gAcc < 1 / 30 or not wm.Visible then return end
			gAcc = 0
			if not (Window.Holder and Window.Holder.Visible) then return end
			wmGrad.Offset = Vector2.new(((os.clock() * 0.35) % 2) - 1, 0)
		end)

		local fps, ping = 0, 0
		local SEP = "|"
		local function render()
			local parts = {}
			if WM.owner then parts[#parts + 1] = "11phhs" end
			if WM.stats then parts[#parts + 1] = fps .. " fps  \194\183  " .. ping .. " ms" end
			if #parts == 0 then wm.Visible = false return end
			wm.Visible = true
			wm.Text = SEP .. "  " .. table.concat(parts, "  " .. SEP .. "  ")
		end
		WM.refresh = render
		local last = os.clock()
		while alive do
			task.wait(1)
			local now = os.clock()
			fps = math.floor(frames / math.max(now - last, 0.001) + 0.5)
			frames, last = 0, now
			ping = getPing()
			render()
		end
	end)
end)()

----------------------------------------------------------------
-- CLEANUP
----------------------------------------------------------------
_G.EgosCleanup = function()
	alive = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	pcall(function() if Silent.hbxRestore then Silent.hbxRestore() end end)
	pcall(RunService.UnbindFromRenderStep, RunService, unflickBind)
	pcall(RunService.UnbindFromRenderStep, RunService, FM_LOCK_STEP)
	pcall(fmOff)
	pcall(function() game:GetService("ContextActionService"):UnbindAction("EgosPreviewWheel") end)
	if silentFlickSaved then
		local c = workspace.CurrentCamera
		if c then pcall(function() c.CFrame = silentFlickSaved end) end
		silentFlickSaved = nil
	end
	silentOn, silentSpWoof, silentLastTarget = false, nil, nil
	if AV.removeTool then pcall(AV.removeTool) end
	pcall(function() if AV.folder then AV.folder:Destroy() end end)
	if PL.stopSpectate then pcall(PL.stopSpectate) end
	pcall(function() if _G.EgosDiscordReminderGui then _G.EgosDiscordReminderGui:Destroy(); _G.EgosDiscordReminderGui = nil end; _G.EgosShowDiscordReminder = nil end)
	pcall(function()
		if FX.gui then FX.gui:Destroy() end
		if FX.blur then FX.blur:Destroy() end
		if Silent.musicGui then Silent.musicGui:Destroy() end
		if Silent.permPopupGui then Silent.permPopupGui:Destroy() end
		if Silent.espPreviewGui then Silent.espPreviewGui:Destroy() end
	end)
	for _, e in pairs(espDraw) do
		for k, o in pairs(e) do
			if k == "cOut" or k == "cLine" then
				for _, l in ipairs(o) do pcall(function() l:Remove() end) end
			else
				pcall(function() o:Remove() end)
			end
		end
	end
	pcall(function() fovGui:Destroy() end)
	pcall(function() Library:Unload() end)
end

notify("Egos loaded")
end
getgenv().EgosRun()

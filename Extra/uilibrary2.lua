--[[
	Lumen UI Library
	─────────────────────────────────────────────────────────────
    local Lumen = require(game:GetService("ReplicatedStorage"):WaitForChild("Lumen"))

	local Window = Lumen:CreateWindow({
		Title    = "Skyline",
		SubTitle = "v1.0",
		Keybind  = Enum.KeyCode.RightShift,   -- show / hide
		-- Size  = Vector2.new(660, 430),
		-- Theme = { Accent = Color3.fromRGB(255, 90, 120) },  -- override any colour
	})

	local Main    = Window:AddTab("Player", "rbxassetid://7733960981")  -- icon optional
	local Section = Main:AddSection("Movement")

	Section:AddToggle("Sprint", {
		Name = "Auto sprint", Description = "Always run", Default = false,
		Callback = function(on) print("Sprint", on) end,
	})
	Section:AddSlider("Speed", {
		Name = "Walk speed", Min = 0, Max = 100, Default = 16, Increment = 1, Suffix = " sps",
		Callback = function(v) end,
	})
	Section:AddRangeSlider("Range", {
		Name = "Damage range", Min = 0, Max = 100, Default = { 20, 80 }, Increment = 1,
		MinGap = 0,   -- optional: smallest allowed distance between the two handles
		Callback = function(low, high) print("Range", low, high) end,
	})
	Section:AddDropdown("Team", { Name = "Team", Items = {"Red","Blue","Green"}, Default = "Red" })
	Section:AddDropdown("Tools", { Name = "Tools", Items = {"Sword","Bow"}, Multi = true })
	Section:AddInput("Msg", { Name = "Message", Placeholder = "Say something…" })
	Section:AddKeybind("Dash", { Name = "Dash", Default = Enum.KeyCode.Q, Callback = function() end })
	Section:AddButton("Reset", function() end)
	local info = Section:AddLabel("Ready.")   -- info:Set("New text")

	Window:Notify({ Title = "Loaded", Message = "Welcome!", Type = "Success", Duration = 4 })

	-- Values by id:    Window.Flags.Speed.Value
	--                  Window.Flags.Range.Value[1], Window.Flags.Range.Value[2]
	--                  local low, high = Window.Flags.Range:Get()
	-- Save / restore:  local cfg = Window:GetConfig();  Window:LoadConfig(cfg)
]]

local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TextService      = game:GetService("TextService")

-- ════════════════════════════════════════════════════════════
--  Theme
-- ════════════════════════════════════════════════════════════
local DefaultTheme = {
	Background = Color3.fromRGB(11, 12, 17),
	Panel      = Color3.fromRGB(17, 18, 25),
	Row        = Color3.fromRGB(22, 24, 33),
	RowHover   = Color3.fromRGB(29, 31, 43),
	Field      = Color3.fromRGB(13, 14, 20),
	Line       = Color3.fromRGB(38, 40, 55),
	Text       = Color3.fromRGB(235, 237, 245),
	Muted      = Color3.fromRGB(137, 142, 165),
	Dim        = Color3.fromRGB(84, 88, 108),
	Accent     = Color3.fromRGB(124, 92, 255),
	Accent2    = Color3.fromRGB(45, 212, 191),
	Success    = Color3.fromRGB(52, 211, 153),
	Warning    = Color3.fromRGB(251, 191, 36),
	Danger     = Color3.fromRGB(248, 113, 113),
}

local Lumen = { Version = "1.1.0" }

-- ════════════════════════════════════════════════════════════
--  Helpers
-- ════════════════════════════════════════════════════════════
local FONT_REG, FONT_MED, FONT_BOLD = Enum.Font.Gotham, Enum.Font.GothamMedium, Enum.Font.GothamBold

local function new(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else inst[k] = v end
	end
	for _, child in ipairs(children or {}) do child.Parent = inst end
	if parent then inst.Parent = parent end
	return inst
end

local function tween(obj, props, time, style, dir)
	local t = TweenService:Create(obj, TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function stroke(color, thickness, transparency)
	return new("UIStroke", {
		Color = color, Thickness = thickness or 1, Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function padding(t, b, l, r)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or 0),
		PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or 0),
	})
end

local function list(pad, extra)
	local p = { Padding = UDim.new(0, pad or 0), SortOrder = Enum.SortOrder.LayoutOrder }
	for k, v in pairs(extra or {}) do p[k] = v end
	return new("UIListLayout", p)
end

local function gradient(c1, c2, rotation)
	return new("UIGradient", { Color = ColorSequence.new(c1, c2), Rotation = rotation or 0 })
end

local function fire(callback, ...)
	if not callback then return end
	local ok, err = pcall(callback, ...)
	if not ok then warn("[Lumen] callback error: " .. tostring(err)) end
end

local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function getParent(custom)
	if custom then return custom end

	if gethui then
		local ok, ui = pcall(gethui)
		if ok and ui then return ui end
	end

	local ok, core = pcall(function() return game:GetService("CoreGui") end)
	if ok and core then
		local writable = pcall(function() Instance.new("Folder", core):Destroy() end)
		if writable then return core end
	end

	local lp = Players.LocalPlayer
	return lp and lp:WaitForChild("PlayerGui")
end

-- ════════════════════════════════════════════════════════════
--  Notifications
-- ════════════════════════════════════════════════════════════
function Lumen:Notify(o)
	o = o or {}
	local T        = self._theme or DefaultTheme
	local title    = o.Title or "Notice"
	local message  = o.Message or ""
	local duration = o.Duration or 4

	if not (self._notifHolder and self._notifHolder.Parent) then
		local gui = new("ScreenGui", {
			Name = "LumenNotifications", ResetOnSpawn = false, DisplayOrder = 1000,
			IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = getParent(),
		})
		self._notifHolder = new("Frame", {
			Size = UDim2.new(0, 300, 1, -24), Position = UDim2.new(1, -312, 0, 12),
			BackgroundTransparency = 1, Parent = gui,
		}, { list(8) })
	end

	local kinds = {
		Info    = { T.Accent,  "i" },
		Success = { T.Success, "✓" },
		Warning = { T.Warning, "!" },
		Error   = { T.Danger,  "×" },
	}
	local kind = kinds[o.Type or "Info"] or kinds.Info

	local msgH = 0
	if message ~= "" then
		msgH = TextService:GetTextSize(message, 12, FONT_REG, Vector2.new(236, 10000)).Y
	end
	local height = math.max(56, 30 + msgH + 14)

	local wrapper = new("Frame", {
		Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1,
		LayoutOrder = math.floor(os.clock() * 1000), Parent = self._notifHolder,
	})
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 330, 0, 0),
		BackgroundColor3 = T.Panel, ClipsDescendants = true, Parent = wrapper,
	}, { corner(12), stroke(T.Line) })

	local badge = new("Frame", {
		Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(14, 14),
		BackgroundColor3 = kind[1], BackgroundTransparency = 0.82, Parent = card,
	}, { corner(13) })
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = kind[2],
		TextColor3 = kind[1], TextSize = 14, Font = FONT_BOLD, Parent = badge,
	})
	new("TextLabel", {
		Size = UDim2.new(0, 236, 0, 16), Position = UDim2.fromOffset(50, 12),
		BackgroundTransparency = 1, Text = title, TextColor3 = T.Text, TextSize = 13,
		Font = FONT_BOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = card,
	})
	if message ~= "" then
		new("TextLabel", {
			Size = UDim2.new(0, 236, 0, msgH), Position = UDim2.fromOffset(50, 30),
			BackgroundTransparency = 1, Text = message, TextColor3 = T.Muted, TextSize = 12,
			Font = FONT_REG, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Parent = card,
		})
	end
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2),
		BackgroundColor3 = kind[1], BorderSizePixel = 0, Parent = card,
	})

	local closed = false
	local function dismiss()
		if closed then return end
		closed = true
		tween(card, { Position = UDim2.new(0, 330, 0, 0) }, 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.wait(0.25)
		tween(wrapper, { Size = UDim2.new(1, 0, 0, 0) }, 0.18)
		task.wait(0.2)
		wrapper:Destroy()
	end

	new("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = card,
	}).MouseButton1Click:Connect(function() task.spawn(dismiss) end)

	tween(card, { Position = UDim2.new(0, 0, 0, 0) }, 0.35, Enum.EasingStyle.Back)
	tween(bar, { Size = UDim2.new(0, 0, 0, 2) }, duration, Enum.EasingStyle.Linear)
	task.delay(duration, function() task.spawn(dismiss) end)
end

-- ════════════════════════════════════════════════════════════
--  Window
-- ════════════════════════════════════════════════════════════
function Lumen:CreateWindow(opts)
	opts = opts or {}

	local T = {}
	for k, v in pairs(DefaultTheme) do T[k] = v end
	for k, v in pairs(opts.Theme or {}) do T[k] = v end
	self._theme = T

	local title     = opts.Title or "Lumen"
	local subtitle  = opts.SubTitle or ""
	local toggleKey = opts.Keybind or Enum.KeyCode.RightShift
	local size      = opts.Size or Vector2.new(660, 430)

	local conns = {}
	local function connect(signal, fn)
		local c = signal:Connect(fn)
		table.insert(conns, c)
		return c
	end

	local function label(props)
		local p = {
			BackgroundTransparency = 1, BorderSizePixel = 0, Text = "", Font = FONT_MED,
			TextSize = 13, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left,
		}
		for k, v in pairs(props) do p[k] = v end
		return new("TextLabel", p)
	end

	-- ── Root ────────────────────────────────────────────────
	local gui = new("ScreenGui", {
		Name = "Lumen_" .. title, ResetOnSpawn = false, DisplayOrder = 100, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = getParent(opts.Parent),
	})

	local holder = new("Frame", {
		Name = "Holder", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y), BackgroundTransparency = 1, Parent = gui,
	})
	local fitScale = new("UIScale", { Parent = holder })
	local function fit()
		local vp = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(vp.X / (size.X + 40), vp.Y / (size.Y + 40)), 0.5, 1)
	end
	fit()
	connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)

	new("ImageLabel", {
		Size = UDim2.new(1, 70, 1, 70), Position = UDim2.fromOffset(-35, -28),
		BackgroundTransparency = 1, Image = "rbxassetid://6014261993",
		ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.45,
		ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(49, 49, 450, 450), Parent = holder,
	})

	local main = new("CanvasGroup", {
		Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Background, Parent = holder,
	}, { corner(16), stroke(T.Line) })
	local popScale = new("UIScale", { Parent = main })

	-- ── Sidebar ─────────────────────────────────────────────
	local sidebar = new("Frame", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.new(0, 176, 1, -16),
		BackgroundColor3 = T.Panel, Parent = main,
	}, { corner(12), stroke(T.Line, 1, 0.3) })

	local brand = new("Frame", {
		Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, Parent = sidebar,
	})
	local logo = new("Frame", {
		Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(12, 12),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = brand,
	}, { corner(10), gradient(T.Accent, T.Accent2, 45) })
	label({
		Size = UDim2.fromScale(1, 1), Text = string.upper(string.sub(title, 1, 1)),
		Font = FONT_BOLD, TextSize = 17, TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = logo,
	})
	label({
		Size = UDim2.new(1, -62, 0, 16), Position = UDim2.fromOffset(54, 12),
		Text = title, Font = FONT_BOLD, TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = brand,
	})
	label({
		Size = UDim2.new(1, -62, 0, 14), Position = UDim2.fromOffset(54, 29),
		Text = subtitle, Font = FONT_REG, TextSize = 11, TextColor3 = T.Muted,
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = brand,
	})

	local tabList = new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 62), Size = UDim2.new(1, -16, 1, -128),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sidebar,
	}, { list(4) })

	local profile = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, 48), BackgroundColor3 = T.Row, Parent = sidebar,
	}, { corner(10) })
	local avatar = new("ImageLabel", {
		Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = T.Field, Parent = profile,
	}, { corner(16) })
	local lp = Players.LocalPlayer
	if lp then
		task.spawn(function()
			local ok, img = pcall(Players.GetUserThumbnailAsync, Players, lp.UserId,
				Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			if ok and avatar.Parent then avatar.Image = img end
		end)
		label({
			Size = UDim2.new(1, -52, 0, 15), Position = UDim2.fromOffset(46, 9),
			Text = lp.DisplayName, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, Parent = profile,
		})
		label({
			Size = UDim2.new(1, -52, 0, 13), Position = UDim2.fromOffset(46, 25),
			Text = "@" .. lp.Name, Font = FONT_REG, TextSize = 10, TextColor3 = T.Muted,
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = profile,
		})
	end

	-- ── Content area ────────────────────────────────────────
	local content = new("Frame", {
		Position = UDim2.fromOffset(192, 0), Size = UDim2.new(1, -200, 1, 0),
		BackgroundTransparency = 1, Parent = main,
	})
	local topbar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, Parent = content,
	})
	local pageTitle = label({
		Size = UDim2.new(1, -260, 1, 0), Position = UDim2.fromOffset(4, 0),
		Font = FONT_BOLD, TextSize = 18, TextTruncate = Enum.TextTruncate.AtEnd, Parent = topbar,
	})

	local search = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -72, 0.5, 0),
		Size = UDim2.fromOffset(150, 28), BackgroundColor3 = T.Panel,
		PlaceholderText = "Search…", PlaceholderColor3 = T.Dim, Text = "",
		TextColor3 = T.Text, TextSize = 12, Font = FONT_REG, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = topbar,
	}, { corner(8), stroke(T.Line), padding(0, 0, 10, 10) })

	local winBtns = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(64, 28), BackgroundTransparency = 1, Parent = topbar,
	}, { list(8, { FillDirection = Enum.FillDirection.Horizontal }) })

	local function winButton(glyph, hoverColor, order, cb)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(28, 28), BackgroundColor3 = T.Panel, Text = glyph,
			TextColor3 = T.Muted, TextSize = 16, Font = FONT_BOLD, AutoButtonColor = false,
			LayoutOrder = order, Parent = winBtns,
		}, { corner(8), stroke(T.Line, 1, 0.3) })
		b.MouseEnter:Connect(function() tween(b, { BackgroundColor3 = hoverColor, TextColor3 = Color3.new(1, 1, 1) }, 0.12) end)
		b.MouseLeave:Connect(function() tween(b, { BackgroundColor3 = T.Panel, TextColor3 = T.Muted }, 0.12) end)
		b.MouseButton1Click:Connect(cb)
		return b
	end

	local pages = new("Frame", {
		Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 1, -60),
		BackgroundTransparency = 1, Parent = content,
	})

	-- ── Show / hide ─────────────────────────────────────────
	local visible = true
	local reopen

	local function setVisible(v)
		visible = v
		if v then
			holder.Visible = true
			main.GroupTransparency = 1
			popScale.Scale = 0.94
			tween(main, { GroupTransparency = 0 }, 0.2)
			tween(popScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
		else
			tween(main, { GroupTransparency = 1 }, 0.15)
			tween(popScale, { Scale = 0.96 }, 0.15)
			task.delay(0.16, function()
				if not visible then holder.Visible = false end
			end)
		end
		if reopen then reopen.Visible = (not v) and UserInputService.TouchEnabled end
	end

	reopen = new("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.new(1, 1, 1),
		Text = string.upper(string.sub(title, 1, 1)), TextColor3 = Color3.new(1, 1, 1),
		TextSize = 18, Font = FONT_BOLD, Visible = false, AutoButtonColor = false, Parent = gui,
	}, { corner(23), gradient(T.Accent, T.Accent2, 45) })
	reopen.MouseButton1Click:Connect(function() setVisible(true) end)

	local W = { Flags = {}, Gui = gui, _tabs = {}, _active = nil }

	winButton("–", T.RowHover, 1, function()
		setVisible(false)
		if not UserInputService.TouchEnabled then
			Lumen:Notify({
				Title = title .. " hidden", Message = "Press " .. toggleKey.Name .. " to bring it back.",
				Type = "Info", Duration = 3,
			})
		end
	end)
	winButton("×", T.Danger, 2, function() W:Destroy() end)

	connect(UserInputService.InputBegan, function(input, processed)
		if processed then return end
		if input.KeyCode == toggleKey then setVisible(not visible) end
	end)

	-- ── Dragging ────────────────────────────────────────────
	local dragging, dragStart, startPos
	for _, handle in ipairs({ topbar, brand }) do
		connect(handle.InputBegan, function(input)
			if isPointer(input) then
				dragging, dragStart, startPos = true, input.Position, holder.Position
				local c
				c = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						dragging = false
						c:Disconnect()
					end
				end)
			end
		end)
	end
	connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			local d = (input.Position - dragStart) / fitScale.Scale
			holder.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)

	-- ── Search filter ───────────────────────────────────────
	local function applyFilter()
		local tab = W._active
		if not tab then return end
		local q = string.lower(search.Text)
		for _, sec in ipairs(tab.Sections) do
			local any = false
			for _, r in ipairs(sec.Rows) do
				local match = q == "" or string.find(r.name, q, 1, true) ~= nil
				r.frame.Visible = match
				any = any or match
			end
			sec.frame.Visible = any or q == ""
		end
	end
	connect(search:GetPropertyChangedSignal("Text"), applyFilter)
	search.Focused:Connect(function() tween(search:FindFirstChildOfClass("UIStroke"), { Color = T.Accent }, 0.15) end)
	search.FocusLost:Connect(function() tween(search:FindFirstChildOfClass("UIStroke"), { Color = T.Line }, 0.15) end)

	-- ════════════════════════════════════════════════════════
	--  Tabs
	-- ════════════════════════════════════════════════════════
	function W:AddTab(name, icon)
		local tab = { Name = name, Sections = {} }

		local btn = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = T.Row, BackgroundTransparency = 1,
			Text = "", AutoButtonColor = false, LayoutOrder = #W._tabs + 1, Parent = tabList,
		}, { corner(9) })
		local bar = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(3, 0), BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0, Parent = btn,
		}, { corner(2), gradient(T.Accent, T.Accent2, 90) })
		local img
		if icon then
			img = new("ImageLabel", {
				Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(13, 9),
				BackgroundTransparency = 1, Image = icon, ImageColor3 = T.Muted, Parent = btn,
			})
		end
		local text = label({
			Size = UDim2.new(1, -(icon and 44 or 20), 1, 0),
			Position = UDim2.fromOffset(icon and 40 or 16, 0), Text = name,
			TextColor3 = T.Muted, Parent = btn,
		})

		local page = new("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, ScrollBarImageColor3 = T.Line, CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
			Visible = false, Parent = pages,
		}, { list(14), padding(2, 12, 0, 8) })
		tab._page = page

		local function paint(active)
			tween(btn, { BackgroundTransparency = active and 0 or 1 }, 0.15)
			tween(bar, { Size = UDim2.fromOffset(3, active and 16 or 0) }, 0.2)
			tween(text, { TextColor3 = active and T.Text or T.Muted }, 0.15)
			if img then tween(img, { ImageColor3 = active and T.Accent2 or T.Muted }, 0.15) end
		end
		tab._paint = paint

		btn.MouseEnter:Connect(function()
			if W._active ~= tab then tween(btn, { BackgroundTransparency = 0.6 }, 0.12) end
		end)
		btn.MouseLeave:Connect(function()
			if W._active ~= tab then tween(btn, { BackgroundTransparency = 1 }, 0.12) end
		end)
		btn.MouseButton1Click:Connect(function() W:SelectTab(tab) end)

		table.insert(W._tabs, tab)
		if #W._tabs == 1 then W:SelectTab(tab) end

		-- ════════════════════════════════════════════════════
		--  Sections
		-- ════════════════════════════════════════════════════
		function tab:AddSection(sectionName)
			local sec = { Rows = {} }

			local frame = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1, LayoutOrder = #tab.Sections + 1, Parent = page,
			}, { list(8) })
			sec.frame = frame

			local header = new("Frame", {
				Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = 0, Parent = frame,
			})
			new("Frame", {
				Size = UDim2.fromOffset(10, 3), Position = UDim2.new(0, 2, 0.5, -1),
				BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = header,
			}, { corner(2), gradient(T.Accent, T.Accent2, 0) })
			label({
				Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(20, 0),
				Text = string.upper(sectionName), Font = FONT_BOLD, TextSize = 11,
				TextColor3 = T.Muted, Parent = header,
			})

			local rows = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1, LayoutOrder = 1, Parent = frame,
			}, { list(6) })

			table.insert(tab.Sections, sec)

			-- Base row: title (+ optional description) on the left
			local function makeRow(name, desc, height, reserve, leftHeight)
				local hasDesc = desc and desc ~= ""
				height = height or (hasDesc and 54 or 44)
				local row = new("Frame", {
					Name = name, Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = T.Row,
					LayoutOrder = #sec.Rows + 1, Parent = rows,
				}, { corner(10), stroke(T.Line, 1, 0.35) })
				local left = new("Frame", {
					Position = UDim2.fromOffset(14, 0),
					Size = UDim2.new(1, -(14 + (reserve or 20)), 0, leftHeight or height),
					BackgroundTransparency = 1, Parent = row,
				}, { list(2, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
				local titleLbl = label({
					Size = UDim2.new(1, 0, 0, 16), Text = name, LayoutOrder = 1,
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = left,
				})
				local descLbl
				if hasDesc then
					descLbl = label({
						Size = UDim2.new(1, 0, 0, 13), Text = desc, Font = FONT_REG, TextSize = 11,
						TextColor3 = T.Muted, LayoutOrder = 2, TextTruncate = Enum.TextTruncate.AtEnd, Parent = left,
					})
				end
				table.insert(sec.Rows, { frame = row, name = string.lower(name .. " " .. (desc or "")) })
				row.MouseEnter:Connect(function() tween(row, { BackgroundColor3 = T.RowHover }, 0.12) end)
				row.MouseLeave:Connect(function() tween(row, { BackgroundColor3 = T.Row }, 0.12) end)
				return row, titleLbl, descLbl
			end

			local function clickArea(row, height)
				return new("TextButton", {
					Size = UDim2.new(1, 0, 0, height or 44), BackgroundTransparency = 1,
					Text = "", AutoButtonColor = false, Parent = row,
				})
			end

			local function register(id, element)
				if id then W.Flags[id] = element end
				return element
			end

			-- ── Toggle ──────────────────────────────────────
			function sec:AddToggle(id, o)
				o = o or {}
				local value = o.Default == true
				local row = makeRow(o.Name or id, o.Description, nil, 66)
				local el = { Type = "Toggle", Value = value }

				local track = new("Frame", {
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
					Size = UDim2.fromOffset(42, 22), BackgroundColor3 = T.Field, Parent = row,
				}, { corner(11), stroke(T.Line) })
				local fill = gradient(T.Accent, T.Accent2, 0)
				fill.Parent = track
				fill.Enabled = false
				local thumb = new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
					Size = UDim2.fromOffset(16, 16), BackgroundColor3 = T.Muted, Parent = track,
				}, { corner(8) })

				local function render(animate)
					local t = animate and 0.18 or 0
					fill.Enabled = value
					tween(track, { BackgroundColor3 = value and Color3.new(1, 1, 1) or T.Field }, t)
					tween(thumb, {
						Position = value and UDim2.new(0, 23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
						BackgroundColor3 = value and Color3.new(1, 1, 1) or T.Muted,
					}, t)
				end
				render(false)

				function el:Set(v, silent)
					v = v == true
					if v == value then return end
					value = v
					el.Value = v
					render(true)
					if not silent then fire(o.Callback, v) end
				end
				function el:Get() return value end

				clickArea(row, row.Size.Y.Offset).MouseButton1Click:Connect(function() el:Set(not value) end)
				return register(id, el)
			end

			-- ── Slider ──────────────────────────────────────
			function sec:AddSlider(id, o)
				o = o or {}
				local min, max = o.Min or 0, o.Max or 100
				local inc      = o.Increment or 1
				local suffix   = o.Suffix or ""
				local decimals = 0
				local frac = string.match(tostring(inc), "%.(%d+)$")
				if frac then decimals = #frac end

				local function snap(v)
					v = math.clamp(v, min, max)
					v = math.floor((v - min) / inc + 0.5) * inc + min
					return math.clamp(tonumber(string.format("%.6f", v)), min, max)
				end

				local value = snap(o.Default or min)
				local row = makeRow(o.Name or id, o.Description, 66, 110, 42)
				local el = { Type = "Slider", Value = value }

				local valueLbl = label({
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 13),
					Size = UDim2.fromOffset(100, 16), TextXAlignment = Enum.TextXAlignment.Right,
					Font = FONT_BOLD, TextColor3 = T.Accent2, Parent = row,
				})
				local hit = new("Frame", {
					Position = UDim2.fromOffset(14, 42), Size = UDim2.new(1, -28, 0, 20),
					BackgroundTransparency = 1, Parent = row,
				})
				local bar = new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = T.Field, Parent = hit,
				}, { corner(3), stroke(T.Line, 1, 0.3) })
				local fill = new("Frame", {
					Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bar,
				}, { corner(3), gradient(T.Accent, T.Accent2, 0) })
				local knob = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14),
					BackgroundColor3 = Color3.new(1, 1, 1), Parent = bar,
				}, { corner(7), stroke(T.Accent, 2) })

				local function render()
					local pct = (max == min) and 0 or (value - min) / (max - min)
					fill.Size = UDim2.fromScale(pct, 1)
					knob.Position = UDim2.new(pct, 0, 0.5, 0)
					valueLbl.Text = string.format("%." .. decimals .. "f", value) .. suffix
				end
				render()

				function el:Set(v, silent)
					v = snap(tonumber(v) or value)
					if v == value then return end
					value = v
					el.Value = v
					render()
					if not silent then fire(o.Callback, v) end
				end
				function el:Get() return value end

				local sliding = false
				local function fromX(x)
					local pct = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
					el:Set(min + pct * (max - min))
				end
				hit.InputBegan:Connect(function(input)
					if isPointer(input) then
						sliding = true
						page.ScrollingEnabled = false
						tween(knob, { Size = UDim2.fromOffset(18, 18) }, 0.12)
						fromX(input.Position.X)
					end
				end)
				connect(UserInputService.InputChanged, function(input)
					if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement
						or input.UserInputType == Enum.UserInputType.Touch) then
						fromX(input.Position.X)
					end
				end)
				connect(UserInputService.InputEnded, function(input)
					if sliding and isPointer(input) then
						sliding = false
						page.ScrollingEnabled = true
						tween(knob, { Size = UDim2.fromOffset(14, 14) }, 0.12)
					end
				end)
				return register(id, el)
			end

			-- ── Range slider (two handles: min + max) ───────
			-- AddRangeSlider("Id", { Name, Description, Min, Max, Default = {low, high},
			--                        Increment, MinGap, Suffix, Callback = function(low, high) })
			function sec:AddRangeSlider(id, o)
				o = o or {}
				local min, max = o.Min or 0, o.Max or 100
				local inc      = o.Increment or 1
				local suffix   = o.Suffix or ""
				local gap      = math.max(o.MinGap or 0, 0)
				local decimals = 0
				local frac = string.match(tostring(inc), "%.(%d+)$")
				if frac then decimals = #frac end

				local function snap(v)
					v = math.clamp(v, min, max)
					v = math.floor((v - min) / inc + 0.5) * inc + min
					return math.clamp(tonumber(string.format("%.6f", v)), min, max)
				end

				local dLow, dHigh = min, max
				if type(o.Default) == "table" then
					dLow  = tonumber(o.Default[1]) or min
					dHigh = tonumber(o.Default[2]) or max
				end
				local low, high = snap(dLow), snap(dHigh)
				if low > high then low, high = high, low end

				local row = makeRow(o.Name or id, o.Description, 66, 160, 42)
				local el = { Type = "RangeSlider", Value = { low, high } }

				local valueLbl = label({
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 13),
					Size = UDim2.fromOffset(150, 16), TextXAlignment = Enum.TextXAlignment.Right,
					Font = FONT_BOLD, TextColor3 = T.Accent2, Parent = row,
				})
				local hit = new("Frame", {
					Position = UDim2.fromOffset(14, 42), Size = UDim2.new(1, -28, 0, 20),
					BackgroundTransparency = 1, Parent = row,
				})
				local bar = new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = T.Field, Parent = hit,
				}, { corner(3), stroke(T.Line, 1, 0.3) })
				local fill = new("Frame", {
					Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bar,
				}, { corner(3), gradient(T.Accent, T.Accent2, 0) })
				local knobLow = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14),
					BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1, Parent = bar,
				}, { corner(7), stroke(T.Accent, 2) })
				local knobHigh = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14),
					BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1, Parent = bar,
				}, { corner(7), stroke(T.Accent, 2) })

				local function fmt(v)
					return string.format("%." .. decimals .. "f", v) .. suffix
				end

				local function render()
					local span = max - min
					local pLow  = (span == 0) and 0 or (low  - min) / span
					local pHigh = (span == 0) and 0 or (high - min) / span
					fill.Position = UDim2.fromScale(pLow, 0)
					fill.Size     = UDim2.fromScale(pHigh - pLow, 1)
					knobLow.Position  = UDim2.new(pLow,  0, 0.5, 0)
					knobHigh.Position = UDim2.new(pHigh, 0, 0.5, 0)
					valueLbl.Text = fmt(low) .. "  –  " .. fmt(high)
				end
				render()

				local function commit(l, h, silent)
					if l == low and h == high then return end
					low, high = l, h
					el.Value = { low, high }
					render()
					if not silent then fire(o.Callback, low, high) end
				end

				function el:Set(v, silent)
					if type(v) ~= "table" then return end
					local l = snap(tonumber(v[1]) or low)
					local h = snap(tonumber(v[2]) or high)
					if l > h then l, h = h, l end
					commit(l, h, silent)
				end
				function el:Get() return low, high end

				-- ── Dragging ──
				local active = nil -- "low" | "high" | nil

				local function valueAt(x)
					local pct = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
					return snap(min + pct * (max - min))
				end

				local function drag(x)
					local v = valueAt(x)
					if active == "low" then
						commit(snap(math.min(v, high - gap)), high)
					elseif active == "high" then
						commit(low, snap(math.max(v, low + gap)))
					end
				end

				local function grow(knob, big)
					tween(knob, { Size = big and UDim2.fromOffset(18, 18) or UDim2.fromOffset(14, 14) }, 0.12)
				end

				hit.InputBegan:Connect(function(input)
					if not isPointer(input) then return end
					local v = valueAt(input.Position.X)
					local dl, dh = math.abs(v - low), math.abs(v - high)
					if dl == dh then
						-- handles overlap: pick the one that can move toward the click
						active = (v < low) and "low" or "high"
					else
						active = (dl < dh) and "low" or "high"
					end
					knobLow.ZIndex  = (active == "low")  and 2 or 1
					knobHigh.ZIndex = (active == "high") and 2 or 1
					page.ScrollingEnabled = false
					grow(active == "low" and knobLow or knobHigh, true)
					drag(input.Position.X)
				end)
				connect(UserInputService.InputChanged, function(input)
					if active and (input.UserInputType == Enum.UserInputType.MouseMovement
						or input.UserInputType == Enum.UserInputType.Touch) then
						drag(input.Position.X)
					end
				end)
				connect(UserInputService.InputEnded, function(input)
					if active and isPointer(input) then
						grow(active == "low" and knobLow or knobHigh, false)
						active = nil
						page.ScrollingEnabled = true
					end
				end)

				return register(id, el)
			end

			-- ── Button ──────────────────────────────────────
			-- AddButton("Name", callback)   or   AddButton({ Name, Description, ButtonText, Callback })
			function sec:AddButton(a, b)
				local o = type(a) == "table" and a or { Name = a, Callback = b }
				local row = makeRow(o.Name or "Button", o.Description, nil, 94)
				local pill = new("Frame", {
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
					Size = UDim2.fromOffset(70, 26), BackgroundColor3 = Color3.new(1, 1, 1), Parent = row,
				}, { corner(8), gradient(T.Accent, T.Accent2, 20) })
				label({
					Size = UDim2.fromScale(1, 1), Text = o.ButtonText or "Run", TextSize = 12,
					Font = FONT_BOLD, TextColor3 = Color3.new(1, 1, 1),
					TextXAlignment = Enum.TextXAlignment.Center, Parent = pill,
				})
				local click = clickArea(row, row.Size.Y.Offset)
				click.MouseButton1Down:Connect(function() tween(pill, { Size = UDim2.fromOffset(64, 24) }, 0.08) end)
				click.MouseButton1Up:Connect(function() tween(pill, { Size = UDim2.fromOffset(70, 26) }, 0.12, Enum.EasingStyle.Back) end)
				click.MouseLeave:Connect(function() tween(pill, { Size = UDim2.fromOffset(70, 26) }, 0.12) end)
				click.MouseButton1Click:Connect(function() fire(o.Callback) end)
				return { Type = "Button" }
			end

			-- ── Text input ──────────────────────────────────
			function sec:AddInput(id, o)
				o = o or {}
				local row = makeRow(o.Name or id, o.Description, 52, 176)
				local el = { Type = "Input", Value = o.Default or "" }
				local box = new("TextBox", {
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
					Size = UDim2.fromOffset(154, 28), BackgroundColor3 = T.Field,
					PlaceholderText = o.Placeholder or "Type here…", PlaceholderColor3 = T.Dim,
					Text = el.Value, TextColor3 = T.Text, TextSize = 12, Font = FONT_REG,
					ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
				}, { corner(7), stroke(T.Line), padding(0, 0, 9, 9) })
				local st = box:FindFirstChildOfClass("UIStroke")

				box.Focused:Connect(function() tween(st, { Color = T.Accent }, 0.15) end)
				box.FocusLost:Connect(function(enter)
					tween(st, { Color = T.Line }, 0.15)
					if o.Numeric then box.Text = string.gsub(box.Text, "[^%d%.%-]", "") end
					el.Value = box.Text
					if enter or o.CallbackOnBlur ~= false then fire(o.Callback, box.Text, enter) end
				end)

				function el:Set(v, silent)
					box.Text = tostring(v or "")
					el.Value = box.Text
					if not silent then fire(o.Callback, box.Text, false) end
				end
				function el:Get() return box.Text end
				return register(id, el)
			end

			-- ── Dropdown (single or multi) ──────────────────
			function sec:AddDropdown(id, o)
				o = o or {}
				local items  = o.Items or {}
				local multi  = o.Multi == true
				local chosen = {}
				local open   = false

				local row = makeRow(o.Name or id, o.Description, 44, 200, 44)
				row.ClipsDescendants = true
				local el = { Type = "Dropdown", Value = multi and {} or nil }

				local current = label({
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -34, 0, 0),
					Size = UDim2.fromOffset(160, 44), TextXAlignment = Enum.TextXAlignment.Right,
					Font = FONT_REG, TextSize = 12, TextColor3 = T.Accent2,
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
				})
				local chevron = label({
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0),
					Size = UDim2.fromOffset(14, 44), Text = "›", Font = FONT_BOLD, TextSize = 18,
					TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Center, Parent = row,
				})
				chevron.Rotation = 90

				local optList = new("ScrollingFrame", {
					Position = UDim2.fromOffset(8, 48), Size = UDim2.new(1, -16, 0, 0),
					BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
					ScrollBarImageColor3 = T.Line, CanvasSize = UDim2.new(),
					AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = row,
				}, { list(2) })

				local buttons = {}

				local function listHeight()
					return math.max(math.min(#items, 5) * 30 - 2, 0)
				end

				local function refreshValue()
					local names = {}
					for _, item in ipairs(items) do
						if chosen[item] then table.insert(names, item) end
					end
					if multi then
						el.Value = names
						current.Text = #names > 0 and table.concat(names, ", ") or "None"
					else
						el.Value = names[1]
						current.Text = names[1] or "Select…"
					end
					for item, b in pairs(buttons) do
						local on = chosen[item] == true
						tween(b.btn, { TextColor3 = on and T.Text or T.Muted, BackgroundTransparency = on and 0.85 or 1 }, 0.12)
						b.dot.Visible = on
					end
				end

				local function setOpen(v)
					open = v
					tween(row, { Size = UDim2.new(1, 0, 0, v and (48 + listHeight() + 8) or 44) }, 0.22)
					tween(optList, { Size = UDim2.new(1, -16, 0, listHeight()) }, 0.22)
					tween(chevron, { Rotation = v and 270 or 90 }, 0.2)
				end

				local function build()
					for _, b in pairs(buttons) do b.btn:Destroy() end
					table.clear(buttons)
					for i, item in ipairs(items) do
						local btn = new("TextButton", {
							Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = T.Accent, BackgroundTransparency = 1,
							Text = tostring(item), Font = FONT_MED, TextSize = 12, TextColor3 = T.Muted,
							TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
							LayoutOrder = i, Parent = optList,
						}, { corner(7), padding(0, 0, 10, 10) })
						local dot = new("Frame", {
							AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
							Size = UDim2.fromOffset(6, 6), BackgroundColor3 = T.Accent2,
							Visible = false, Parent = btn,
						}, { corner(3) })
						buttons[item] = { btn = btn, dot = dot }
						btn.MouseEnter:Connect(function()
							if not chosen[item] then tween(btn, { TextColor3 = T.Text }, 0.1) end
						end)
						btn.MouseLeave:Connect(function()
							if not chosen[item] then tween(btn, { TextColor3 = T.Muted }, 0.1) end
						end)
						btn.MouseButton1Click:Connect(function()
							if multi then
								chosen[item] = not chosen[item] or nil
							else
								chosen = { [item] = true }
								setOpen(false)
							end
							refreshValue()
							fire(o.Callback, el.Value)
						end)
					end
				end

				local function select(v)
					chosen = {}
					if multi and type(v) == "table" then
						for _, item in ipairs(v) do chosen[item] = true end
					elseif v ~= nil then
						chosen[v] = true
					end
				end

				select(o.Default)
				if not multi and o.Default == nil and items[1] and o.AllowNone ~= true then
					chosen = { [items[1]] = true }
				end
				build()
				refreshValue()

				function el:Set(v, silent)
					select(v)
					refreshValue()
					if not silent then fire(o.Callback, el.Value) end
				end
				function el:Get() return el.Value end
				function el:Refresh(newItems)
					items = newItems or {}
					for item in pairs(chosen) do
						if not table.find(items, item) then chosen[item] = nil end
					end
					build()
					refreshValue()
					if open then setOpen(true) end
				end

				clickArea(row, 44).MouseButton1Click:Connect(function() setOpen(not open) end)
				return register(id, el)
			end

			-- ── Keybind ─────────────────────────────────────
			function sec:AddKeybind(id, o)
				o = o or {}
				local row = makeRow(o.Name or id, o.Description, nil, 110)
				local value = o.Default
				local listening = false
				local el = { Type = "Keybind", Value = value }

				local pill = new("TextButton", {
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
					Size = UDim2.fromOffset(90, 26), BackgroundColor3 = T.Field, Text = "",
					AutoButtonColor = false, Parent = row,
				}, { corner(8), stroke(T.Line) })
				local pillStroke = pill:FindFirstChildOfClass("UIStroke")
				local pillText = label({
					Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
					TextSize = 12, Parent = pill,
				})

				local function render()
					pillText.Text = listening and "Press a key…" or (value and value.Name or "None")
					pillText.TextColor3 = listening and T.Accent2 or (value and T.Text or T.Dim)
					tween(pillStroke, { Color = listening and T.Accent or T.Line }, 0.12)
				end
				render()

				function el:Set(v, silent)
					if type(v) == "string" then v = Enum.KeyCode[v] end
					value = v or nil
					el.Value = value
					render()
					if not silent then fire(o.ChangedCallback, value) end
				end
				function el:Get() return value end

				pill.MouseButton1Click:Connect(function()
					listening = true
					render()
				end)
				connect(UserInputService.InputBegan, function(input, processed)
					if listening then
						if input.UserInputType == Enum.UserInputType.Keyboard then
							listening = false
							if input.KeyCode == Enum.KeyCode.Backspace then
								el:Set(nil)
							elseif input.KeyCode ~= Enum.KeyCode.Escape then
								el:Set(input.KeyCode)
							else
								render()
							end
						end
						return
					end
					if not processed and value and input.KeyCode == value then fire(o.Callback) end
				end)
				return register(id, el)
			end

			-- ── Label ───────────────────────────────────────
			function sec:AddLabel(text)
				local row = new("Frame", {
					Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundColor3 = T.Row, LayoutOrder = #sec.Rows + 1, Parent = rows,
				}, { corner(10), stroke(T.Line, 1, 0.35), padding(12, 12, 14, 14) })
				local lbl = label({
					Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
					Text = text, Font = FONT_REG, TextSize = 12, TextColor3 = T.Muted,
					TextWrapped = true, Parent = row,
				})
				local entry = { frame = row, name = string.lower(text) }
				table.insert(sec.Rows, entry)
				return {
					Set = function(_, newText) lbl.Text = newText; entry.name = string.lower(newText) end,
					Get = function() return lbl.Text end,
				}
			end

			return sec
		end

		return tab
	end

	function W:SelectTab(tab)
		if type(tab) == "string" then
			for _, t in ipairs(W._tabs) do if t.Name == tab then tab = t break end end
		end
		if type(tab) ~= "table" then return end
		for _, t in ipairs(W._tabs) do
			t._page.Visible = (t == tab)
			t._paint(t == tab)
		end
		W._active = tab
		pageTitle.Text = tab.Name
		if search.Text ~= "" then search.Text = "" end
		applyFilter()
	end

	-- ── Config helpers ──────────────────────────────────────
	function W:GetConfig()
		local out = {}
		for id, el in pairs(W.Flags) do
			if el.Type == "Keybind" then
				out[id] = el.Value and el.Value.Name or false
			elseif type(el.Value) == "table" then
				out[id] = table.clone(el.Value)
			else
				out[id] = el.Value
			end
		end
		return out
	end

	function W:LoadConfig(cfg)
		for id, v in pairs(cfg or {}) do
			local el = W.Flags[id]
			if el and el.Set then el:Set(v ~= false and v or nil) end
		end
	end

	function W:Notify(o) Lumen:Notify(o) end
	function W:SetVisible(v) setVisible(v) end
	function W:Toggle() setVisible(not visible) end

	function W:Destroy()
		for _, c in ipairs(conns) do c:Disconnect() end
		table.clear(conns)
		gui:Destroy()
	end

	setVisible(true)
	return W
end

return Lumen

--// EgoHub · Snipe For Animals — v7.5
local hub = ...
local plr = game:GetService("Players").LocalPlayer
local pg = plr:WaitForChild("PlayerGui")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local VU = game:GetService("VirtualUser")

local LOGO    = "rbxassetid://126551699543223"
local VERSION = "7.5"
local DISCORD = (hub and hub.discord) or "https://discord.gg/3rxn8MKdHw"
local TFILE   = "Ego_sfa_theme.txt"

local SHEET = ""
local EXTRA = {
    autoShoot = "rbxassetid://96588279714066",
    theme     = "rbxassetid://79531779398920",
    autoAim   = "rbxassetid://123011433279664",
    autoTrain = "rbxassetid://126797029466815",
}
local COLS, CW, CH, INSET, SRC = 4, 204, 205, 0.07, 1024

local THEMES = {
    { name = "Gold",      card = Color3.fromRGB(9, 8, 7),     plate = Color3.fromRGB(17, 16, 13), plate2 = Color3.fromRGB(23, 21, 17), border = Color3.fromRGB(66, 54, 30),  gdark = Color3.fromRGB(196, 146, 44), accent = Color3.fromRGB(248, 222, 146), hi = Color3.fromRGB(255, 249, 224), text = Color3.fromRGB(242, 238, 228), muted = Color3.fromRGB(152, 145, 128), ink = Color3.fromRGB(18, 14, 5) },
    { name = "Gold+",     card = Color3.fromRGB(12, 10, 6),   plate = Color3.fromRGB(26, 21, 11), plate2 = Color3.fromRGB(38, 30, 13), border = Color3.fromRGB(120, 92, 32), gdark = Color3.fromRGB(255, 168, 24), accent = Color3.fromRGB(255, 226, 120), hi = Color3.fromRGB(255, 255, 245), text = Color3.fromRGB(255, 250, 236), muted = Color3.fromRGB(186, 168, 128), ink = Color3.fromRGB(20, 12, 0) },
    { name = "Void",      card = Color3.fromRGB(6, 5, 10),    plate = Color3.fromRGB(14, 12, 22), plate2 = Color3.fromRGB(21, 18, 33), border = Color3.fromRGB(52, 40, 86),  gdark = Color3.fromRGB(88, 62, 168),  accent = Color3.fromRGB(182, 158, 255), hi = Color3.fromRGB(240, 232, 255), text = Color3.fromRGB(232, 228, 244), muted = Color3.fromRGB(134, 126, 160), ink = Color3.fromRGB(10, 7, 20) },
    { name = "Mint",      card = Color3.fromRGB(5, 10, 8),    plate = Color3.fromRGB(12, 22, 18), plate2 = Color3.fromRGB(18, 32, 26), border = Color3.fromRGB(34, 78, 60),  gdark = Color3.fromRGB(38, 158, 110), accent = Color3.fromRGB(146, 242, 198), hi = Color3.fromRGB(228, 255, 244), text = Color3.fromRGB(226, 242, 234), muted = Color3.fromRGB(126, 158, 142), ink = Color3.fromRGB(4, 20, 14) },
    { name = "Bloodrave", card = Color3.fromRGB(11, 5, 6),    plate = Color3.fromRGB(23, 10, 12), plate2 = Color3.fromRGB(34, 14, 17), border = Color3.fromRGB(96, 28, 36),  gdark = Color3.fromRGB(196, 28, 46),  accent = Color3.fromRGB(255, 92, 108), hi = Color3.fromRGB(255, 214, 218), text = Color3.fromRGB(246, 230, 232), muted = Color3.fromRGB(162, 126, 130), ink = Color3.fromRGB(20, 4, 6) },
    { name = "Hacker",    card = Color3.fromRGB(4, 9, 6),     plate = Color3.fromRGB(10, 20, 13), plate2 = Color3.fromRGB(15, 30, 19), border = Color3.fromRGB(26, 74, 44),  gdark = Color3.fromRGB(36, 200, 104), accent = Color3.fromRGB(96, 255, 148), hi = Color3.fromRGB(220, 255, 232), text = Color3.fromRGB(220, 244, 228), muted = Color3.fromRGB(112, 154, 126), ink = Color3.fromRGB(2, 18, 10) },
}

local RARITY = {
    chick = "Common", bunny = "Common", pig = "Common", mushroomman = "Common", fox = "Common", meerkat = "Common",
    sheep = "Uncommon", horse = "Uncommon", cow = "Uncommon", owl = "Uncommon", deer = "Uncommon", boar = "Uncommon",
    zebra = "Uncommon", hyena = "Uncommon", rhino = "Uncommon", monkey = "Uncommon", sloth = "Uncommon",
    tapir = "Uncommon", fennec = "Uncommon", vulture = "Uncommon", walrus = "Uncommon",
    scarecrow = "Rare", bull = "Rare", bear = "Rare", moose = "Rare", rhinoguard = "Rare", giraffe = "Rare",
    tikiman = "Rare", jaguar = "Rare", mummy = "Rare", cobra = "Rare", snowman = "Rare", polarbear = "Rare",
    troll = "Rare", anaconda = "Rare", dolphin = "Rare",
    foreststag = "Epic", lion = "Epic", elephant = "Epic", gorilla = "Epic", peacockemperor = "Epic",
    mummycroc = "Epic", sandworm = "Epic", mammoth = "Epic", sabertooth = "Epic", crocodile = "Epic",
    plaguedoctor = "Epic", orca = "Epic", whale = "Epic", pufferfish = "Epic", anglerfish = "Epic", raptor = "Epic",
    featherserpent = "Legendary", scorpionking = "Legendary", anubis = "Legendary", wendigo = "Legendary",
    glacierbear = "Legendary", witch = "Legendary", swampthing = "Legendary", coralwhale = "Legendary",
    seaserpent = "Legendary", shark = "Legendary", narwhal = "Legendary", triceratops = "Legendary",
    stegosaurus = "Legendary", jackinthebox = "Legendary", circusseal = "Legendary", skeletonhorse = "Legendary",
    yeti = "Mythic", basilisk = "Mythic", bonecentipede = "Mythic", starjelly = "Mythic",
    ghostpirate = "Mythic", seaking = "Mythic", voidangler = "Mythic", stegofortress = "Mythic",
    bonechief = "Mythic", boxerkangaroo = "Mythic", jestermonkey = "Mythic", werewolf = "Mythic",
    skeletonking = "Mythic", lavabull = "Mythic", volcanoturtle = "Mythic", mountainram = "Mythic",
    worldserpent = "Secret", kraken = "Secret", leviathan = "Secret", pterodactyl = "Secret", trex = "Secret",
    strongmangorilla = "Secret", clownlion = "Secret", headlesshorseman = "Secret", spiderqueen = "Secret",
    lavatitan = "Secret", firedemon = "Secret", papertiger = "Secret", samurai = "Secret", drillmole = "Secret",
    ufocow = "Secret", warboar = "Secret",
    brachiosaurus = "Ancient", puppetmaster = "Ancient", balloonhydra = "Ancient", bonedragon = "Ancient",
    demonbull = "Ancient", hellhound = "Ancient", luckycat = "Ancient", hoarddragon = "Ancient",
    sawmantis = "Ancient", rocketrhino = "Ancient", fenrir = "Ancient", unicorn = "Ancient",
    centaur = "Ancient", griffin = "Ancient", floatbeast = "Ancient",
    vampire = "Divine", nightmare = "Divine", magmadragon = "Divine", demonking = "Divine", kirin = "Divine",
    kitsune = "Divine", mechagorilla = "Divine", mecharex = "Divine", wyvern = "Divine", dragon = "Divine",
    minotaur = "Divine", cerberus = "Divine", alienhound = "Divine", hammerraptor = "Divine",
    clouddragon = "Ethereal", clockworkowl = "Ethereal", lasershark = "Ethereal", chickemperor = "Ethereal",
    dragonknight = "Ethereal", hydra = "Ethereal", pegasus = "Ethereal", sixarmape = "Ethereal", nebulaeay = "Ethereal",
    shadowdragon = "Cosmic", threeheadeddragon = "Cosmic", thunderdragon = "Cosmic", acidrex = "Cosmic",
    plasmadragon = "Cosmic",
    antennaelk = "Eternal",
}

local RCOL = {
    Common = Color3.fromRGB(150, 143, 126),
    Uncommon = Color3.fromRGB(126, 206, 140),
    Rare = Color3.fromRGB(112, 170, 255),
    Epic = Color3.fromRGB(196, 138, 255),
    Legendary = Color3.fromRGB(255, 170, 72),
    Mythic = Color3.fromRGB(255, 96, 96),
    Secret = Color3.fromRGB(255, 120, 210),
    Ancient = Color3.fromRGB(120, 226, 226),
    Divine = Color3.fromRGB(255, 226, 130),
    Ethereal = Color3.fromRGB(232, 232, 255),
    Cosmic = Color3.fromRGB(170, 140, 255),
    Eternal = Color3.fromRGB(255, 255, 255),
}

local ZONES = {
    { name = "Farm",         ids = { "chick", "bunny", "pig", "sheep", "horse", "cow", "scarecrow", "bull" } },
    { name = "Forest",       ids = { "mushroomman", "fox", "owl", "deer", "boar", "bear", "moose", "foreststag" } },
    { name = "Savanna",      ids = { "meerkat", "zebra", "hyena", "rhino", "rhinoguard", "giraffe", "lion", "elephant" } },
    { name = "Jungle",       ids = { "monkey", "sloth", "tapir", "tikiman", "jaguar", "gorilla", "peacockemperor", "featherserpent" } },
    { name = "Desert",       ids = { "fennec", "vulture", "mummy", "cobra", "mummycroc", "sandworm", "scorpionking", "anubis" } },
    { name = "Snow",         ids = { "walrus", "snowman", "polarbear", "mammoth", "sabertooth", "wendigo", "glacierbear", "yeti" } },
    { name = "Swamp",        ids = { "troll", "anaconda", "crocodile", "plaguedoctor", "witch", "swampthing", "basilisk", "bonecentipede" } },
    { name = "Ocean",        ids = { "dolphin", "orca", "whale", "coralwhale", "seaserpent", "starjelly", "ghostpirate", "worldserpent" } },
    { name = "Deep Sea",     ids = { "pufferfish", "anglerfish", "shark", "narwhal", "seaking", "voidangler", "kraken", "leviathan" } },
    { name = "Dino",         ids = { "raptor", "triceratops", "stegosaurus", "stegofortress", "bonechief", "pterodactyl", "trex", "brachiosaurus" } },
    { name = "Circus",       ids = { "jackinthebox", "circusseal", "boxerkangaroo", "jestermonkey", "strongmangorilla", "clownlion", "puppetmaster", "balloonhydra" } },
    { name = "Spooky",       ids = { "skeletonhorse", "werewolf", "skeletonking", "headlesshorseman", "spiderqueen", "bonedragon", "vampire", "nightmare" } },
    { name = "Volcano",      ids = { "lavabull", "volcanoturtle", "lavatitan", "firedemon", "demonbull", "hellhound", "magmadragon", "demonking" } },
    { name = "Sakura",       ids = { "mountainram", "papertiger", "samurai", "luckycat", "hoarddragon", "kirin", "kitsune", "clouddragon" } },
    { name = "Robot City",   ids = { "drillmole", "ufocow", "sawmantis", "rocketrhino", "mechagorilla", "mecharex", "clockworkowl", "lasershark" } },
    { name = "Kingdom",      ids = { "warboar", "fenrir", "unicorn", "wyvern", "dragon", "chickemperor", "dragonknight", "shadowdragon" } },
    { name = "Myth",         ids = { "centaur", "griffin", "minotaur", "cerberus", "hydra", "pegasus", "threeheadeddragon", "thunderdragon" } },
    { name = "Alien Planet", ids = { "floatbeast", "alienhound", "hammerraptor", "sixarmape", "nebulaeay", "acidrex", "plasmadragon", "antennaelk" } },
}

local function norm(s)
    return (s:lower():gsub("%s+", ""))
end

local function pretty(n)
    return (n:gsub("^%l", string.upper))
end

local TH = THEMES[1]

if pg:FindFirstChild("EgoSFA") then pg.EgoSFA:Destroy() end

local function tween(inst, props, dur, style, dir)
    local t = TS:Create(inst, TweenInfo.new(dur or 0.16, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

local reg = { card = {}, plate = {}, plate2 = {}, border = {}, accentStroke = {}, accentText = {}, accentBg = {}, text = {}, muted = {}, ink = {}, grads = {} }
local repainters = {}

local function add(role, inst) table.insert(reg[role], inst) return inst end

local function grad(parent, rot)
    local g = Instance.new("UIGradient")
    g.Rotation = rot or 90
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, TH.gdark),
        ColorSequenceKeypoint.new(0.40, TH.accent),
        ColorSequenceKeypoint.new(0.50, TH.hi),
        ColorSequenceKeypoint.new(0.60, TH.accent),
        ColorSequenceKeypoint.new(1.00, TH.gdark),
    })
    g.Parent = parent
    table.insert(reg.grads, g)
    return g
end

local function sheen(g)
    task.spawn(function()
        while g.Parent and g.Parent.Parent do
            g.Offset = Vector2.new(0, -0.6)
            local t = TS:Create(g, TweenInfo.new(3.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Offset = Vector2.new(0, 0.6) })
            t:Play()
            local ok = pcall(function() t.Completed:Wait() end)
            if not ok then break end
            task.wait(2.2)
        end
    end)
end

local function toast(msg)
    if hub and hub.toast then return hub.toast(msg) end
    local t = Instance.new("TextLabel")
    t.Size = UDim2.fromOffset(280, 34)
    t.Position = UDim2.new(0.5, -140, 0.85, 0)
    t.BackgroundColor3 = TH.card
    t.TextColor3 = TH.accent
    t.Font = Enum.Font.GothamMedium
    t.TextSize = 11
    t.TextWrapped = true
    t.Text = msg
    t.Parent = pg
    Instance.new("UICorner", t).CornerRadius = UDim.new(0, 8)
    local s = Instance.new("UIStroke")
    s.Color = TH.border
    s.Transparency = 0.2
    s.Parent = t
    task.delay(4, function() t:Destroy() end)
end

local TeleportService = game:GetService("TeleportService")


local function rejoin()
    toast(queued and "Rejoining…" or "Rejoining — hub will not auto-reopen")
    local ok = pcall(function()
        if game.JobId ~= "" then
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, plr)
        else
            TeleportService:Teleport(game.PlaceId, plr)
        end
    end)
    if not ok then
        pcall(function() TeleportService:Teleport(game.PlaceId, plr) end)
    end
end

local UI_PARENT = pg
pcall(function()
    if type(gethui) == "function" then UI_PARENT = gethui() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "EgoSFA"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 2000000
gui.Parent = UI_PARENT

task.spawn(function()
    while true do
        task.wait(0.5)
        if gui.Parent ~= UI_PARENT then
            pcall(function() gui.Parent = UI_PARENT end)
        end
    end
end)

local glow = Instance.new("Frame")
glow.Size = UDim2.new(1, 10, 1, 10)
glow.Position = UDim2.new(0, -5, 0, -5)
glow.BackgroundTransparency = 1
Instance.new("UICorner", glow).CornerRadius = UDim.new(0, 18)

local gs = Instance.new("UIStroke")
gs.Color = TH.accent
gs.Thickness = 5
gs.Transparency = 0.86
gs.Parent = glow
add("accentStroke", gs)

local card = Instance.new("Frame")
card.Size = UDim2.fromOffset(254, 300)
card.Position = UDim2.new(0, 12, 0.5, -150)
card.BackgroundColor3 = TH.card
card.BorderSizePixel = 0
card.ClipsDescendants = false
card.Parent = gui
add("card", card)

glow.Parent = card
glow.ZIndex = -1

Instance.new("UICorner", card).CornerRadius = UDim.new(0, 13)

local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.2
stroke.Transparency = 0.1
stroke.Parent = card
grad(stroke, 45)

task.spawn(function()
    while card.Parent do
        tween(gs, { Transparency = 0.62 }, 2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        task.wait(2.3)
        tween(gs, { Transparency = 0.9 }, 2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        task.wait(2.3)
    end
end)

local function iconInto(parent, size, key, cell, centered)
    local src = key and EXTRA[key]
    local useSheet = (not src or src == "") and SHEET ~= "" and cell
    if (not src or src == "") and not useSheet then return nil end

    local holder = Instance.new("Frame")
    holder.Size = UDim2.fromOffset(size, size)
    if centered then
        holder.Position = UDim2.new(0.5, -size / 2, 0.5, -size / 2)
    else
        holder.Position = UDim2.new(0, 0, 0.5, -size / 2)
    end
    holder.BackgroundTransparency = 1
    holder.Parent = parent

    local im = Instance.new("ImageLabel")
    im.Size = UDim2.fromScale(1, 1)
    im.BackgroundTransparency = 1
    im.ScaleType = Enum.ScaleType.Crop

    if useSheet then
        im.Image = SHEET
        im.ImageRectOffset = Vector2.new((cell % COLS) * CW, math.floor(cell / COLS) * CH)
        im.ImageRectSize = Vector2.new(CW, CH)
    else
        im.Image = src
        local off = SRC * INSET
        im.ImageRectOffset = Vector2.new(off, off)
        im.ImageRectSize = Vector2.new(SRC - off * 2, SRC - off * 2)
    end

    im.Parent = holder
    return holder
end

local state = {}
state.species = {}
getgenv().EgoSFA = state

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -90, 0, 12)
status.Position = UDim2.new(0, 11, 1, -18)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 8
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextColor3 = TH.gdark
status.Text = "ready"
status.Parent = card
add("accentText", status)

local foot = Instance.new("TextLabel")
foot.Size = UDim2.fromOffset(76, 12)
foot.Position = UDim2.new(1, -87, 1, -18)
foot.BackgroundTransparency = 1
foot.Font = Enum.Font.Gotham
foot.TextSize = 7
foot.TextXAlignment = Enum.TextXAlignment.Right
foot.TextColor3 = Color3.fromRGB(98, 92, 80)
foot.Text = "v" .. VERSION .. " · " .. tostring(game.PlaceId)
foot.Parent = card

local head = Instance.new("Frame")
head.Size = UDim2.new(1, 0, 0, 44)
head.BackgroundTransparency = 1
head.Active = true
head.ZIndex = 4
head.Parent = card

local mark = Instance.new("ImageLabel")
mark.Image = LOGO
mark.ScaleType = Enum.ScaleType.Fit
mark.Size = UDim2.fromOffset(28, 28)
mark.Position = UDim2.new(0, 11, 0, 8)
mark.BackgroundColor3 = TH.plate
mark.BorderSizePixel = 0
mark.ZIndex = 4
mark.Parent = head
add("plate", mark)
Instance.new("UICorner", mark).CornerRadius = UDim.new(0, 8)
local mstroke = Instance.new("UIStroke")
mstroke.Thickness = 1
mstroke.Transparency = 0.35
mstroke.Color = TH.gdark
mstroke.Parent = mark
add("accentStroke", mstroke)

local title = Instance.new("TextLabel")
title.Size = UDim2.fromOffset(44, 20)
title.Position = UDim2.new(0, 45, 0, 5)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Garamond
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = TH.accent
title.Text = "Ego"
title.ZIndex = 4
title.Parent = head
add("accentText", title)
sheen(grad(title))

local titleHUB = Instance.new("TextLabel")
titleHUB.Size = UDim2.fromOffset(38, 20)
titleHUB.Position = UDim2.new(0, 83, 0, 5)
titleHUB.BackgroundTransparency = 1
titleHUB.Font = Enum.Font.Garamond
titleHUB.TextSize = 16
titleHUB.TextXAlignment = Enum.TextXAlignment.Left
titleHUB.TextColor3 = TH.hi
titleHUB.Text = "HUB"
titleHUB.ZIndex = 4
titleHUB.Parent = head
sheen(grad(titleHUB))

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1, -130, 0, 10)
sub.Position = UDim2.new(0, 45, 0, 24)
sub.BackgroundTransparency = 1
sub.Font = Enum.Font.Gotham
sub.TextSize = 7
sub.TextXAlignment = Enum.TextXAlignment.Left
sub.TextColor3 = TH.muted
sub.Text = "SNIPE FOR ANIMALS"
sub.ZIndex = 4
sub.Parent = head
add("muted", sub)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(20, 20)
closeBtn.Position = UDim2.new(1, -27, 0, 11)
closeBtn.BackgroundColor3 = TH.plate2
closeBtn.TextColor3 = TH.accent
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
closeBtn.AutoButtonColor = false
closeBtn.Text = "×"
closeBtn.ZIndex = 4
closeBtn.Parent = head
add("plate2", closeBtn)
add("accentText", closeBtn)
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
local cst = Instance.new("UIStroke")
cst.Transparency = 0.3
cst.Color = TH.border
cst.Parent = closeBtn
add("border", cst)

local hrule = Instance.new("Frame")
hrule.Size = UDim2.new(1, -22, 0, 1)
hrule.Position = UDim2.new(0, 11, 0, 43)
hrule.BorderSizePixel = 0
hrule.BackgroundTransparency = 0.3
hrule.BackgroundColor3 = TH.border
hrule.ZIndex = 3
hrule.Parent = card
add("plate", hrule)

local side = Instance.new("Frame")
side.Size = UDim2.fromOffset(54, 210)
side.Position = UDim2.new(0, 11, 0, 52)
side.BackgroundTransparency = 1
side.Parent = card
Instance.new("UIListLayout", side).Padding = UDim.new(0, 4)

local vrule = Instance.new("Frame")
vrule.Size = UDim2.new(0, 1, 0, 210)
vrule.Position = UDim2.new(0, 71, 0, 52)
vrule.BorderSizePixel = 0
vrule.BackgroundTransparency = 0.55
vrule.BackgroundColor3 = TH.border
vrule.Parent = card
add("plate", vrule)

local content = Instance.new("ScrollingFrame")
content.Size = UDim2.fromOffset(164, 210)
content.Position = UDim2.new(0, 78, 0, 52)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 2
content.ScrollBarImageTransparency = 0.25
content.CanvasSize = UDim2.new(0, 0, 0, 0)
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.ScrollingDirection = Enum.ScrollingDirection.Y
content.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
content.Parent = card
add("accentBg", content)

local bubble = Instance.new("ImageButton")
bubble.Image = LOGO
bubble.ScaleType = Enum.ScaleType.Fit
bubble.Size = UDim2.fromOffset(36, 36)
bubble.Position = UDim2.new(0, 12, 0.5, -18)
bubble.BackgroundColor3 = TH.plate
bubble.BorderSizePixel = 0
bubble.AutoButtonColor = false
bubble.Visible = false
bubble.Parent = gui
add("plate", bubble)
Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 10)
local bst = Instance.new("UIStroke")
bst.Transparency = 0.35
bst.Color = TH.gdark
bst.Parent = bubble
add("accentStroke", bst)

--// fov ring
local aimCircle = Instance.new("Frame")
aimCircle.AnchorPoint = Vector2.new(0.5, 0.5)
aimCircle.Position = UDim2.fromScale(0.5, 0.5)
aimCircle.BackgroundTransparency = 1
aimCircle.Visible = false
aimCircle.ZIndex = 1
aimCircle.Parent = gui
Instance.new("UICorner", aimCircle).CornerRadius = UDim.new(1, 0)
local acs = Instance.new("UIStroke")
acs.Color = TH.accent
acs.Thickness = 1
acs.Transparency = 0.65
acs.Parent = aimCircle
add("accentStroke", acs)

local function setCircle()
    local r = tonumber(state.fov) or 90
    aimCircle.Size = UDim2.fromOffset(r * 2, r * 2)
end
setCircle()

--// HUD
local hud = Instance.new("Frame")
hud.Size = UDim2.fromOffset(150, 112)
hud.Position = UDim2.new(1, -162, 0, 14)
hud.BackgroundColor3 = TH.card
hud.BorderSizePixel = 0
hud.Visible = false
hud.Parent = gui
Instance.new("UICorner", hud).CornerRadius = UDim.new(0, 10)

local hudStroke = Instance.new("UIStroke")
hudStroke.Color = TH.border
hudStroke.Transparency = 0.15
hudStroke.Parent = hud
add("border", hudStroke)

table.insert(repainters, function()
    hud.BackgroundColor3 = TH.card
    hudStroke.Color = TH.border
end)

local hudHead = Instance.new("Frame")
hudHead.Size = UDim2.new(1, 0, 0, 18)
hudHead.BackgroundTransparency = 1
hudHead.Active = true
hudHead.Parent = hud

local hudTitle = Instance.new("TextLabel")
hudTitle.Size = UDim2.new(1, -26, 1, 0)
hudTitle.Position = UDim2.new(0, 8, 0, 0)
hudTitle.BackgroundTransparency = 1
hudTitle.Font = Enum.Font.GothamBold
hudTitle.TextSize = 7
hudTitle.TextXAlignment = Enum.TextXAlignment.Left
hudTitle.TextColor3 = TH.muted
hudTitle.Text = "HUD"
hudTitle.Parent = hudHead
add("muted", hudTitle)

local hudHide = Instance.new("TextButton")
hudHide.Size = UDim2.fromOffset(14, 14)
hudHide.Position = UDim2.new(1, -18, 0, 2)
hudHide.BackgroundTransparency = 1
hudHide.Font = Enum.Font.GothamBold
hudHide.TextSize = 10
hudHide.TextColor3 = TH.muted
hudHide.AutoButtonColor = false
hudHide.Text = "×"
hudHide.Parent = hudHead
add("muted", hudHide)

local hudVals = {}

local function hudRow(y, label, key)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.fromOffset(64, 13)
    l.Position = UDim2.new(0, 8, 0, y)
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.Gotham
    l.TextSize = 8
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3 = TH.muted
    l.Text = label
    l.Parent = hud
    add("muted", l)

    local v = Instance.new("TextLabel")
    v.Size = UDim2.new(1, -80, 0, 13)
    v.Position = UDim2.new(0, 72, 0, y)
    v.BackgroundTransparency = 1
    v.Font = Enum.Font.GothamBold
    v.TextSize = 8
    v.TextXAlignment = Enum.TextXAlignment.Right
    v.TextColor3 = TH.accent
    v.Text = "—"
    v.Parent = hud
    add("accentText", v)
    hudVals[key] = v
end

hudRow(20, "TARGET", "target")
hudRow(34, "KILLS", "kills")
hudRow(48, "CASH", "cash")
hudRow(62, "PING", "ping")

local hudRejoin = Instance.new("TextButton")
hudRejoin.Size = UDim2.new(1, -16, 0, 18)
hudRejoin.Position = UDim2.new(0, 8, 1, -26)
hudRejoin.BackgroundColor3 = TH.accent
hudRejoin.AutoButtonColor = false
hudRejoin.Font = Enum.Font.GothamBold
hudRejoin.TextSize = 8
hudRejoin.TextColor3 = TH.ink
hudRejoin.Text = "REJOIN"
hudRejoin.Parent = hud
Instance.new("UICorner", hudRejoin).CornerRadius = UDim.new(0, 5)
sheen(grad(hudRejoin))
table.insert(repainters, function()
    hudRejoin.BackgroundColor3 = TH.accent
    hudRejoin.TextColor3 = TH.ink
end)
hudRejoin.MouseButton1Click:Connect(rejoin)

task.spawn(function()
    while hud.Parent do
        if hud.Visible then
            local ok, p = pcall(function()
                return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
            end)
            hudVals.ping.Text = (ok and p) and (math.floor(p) .. " ms") or "—"
            hudVals.kills.Text = tostring(state.kills or 0)
            hudVals.cash.Text = tostring(state.cash or 0)
            hudVals.target.Text = tostring(state.target or "—")
        end
        task.wait(0.7)
    end
end)

local hudDrag, hudFrom, hudGrab, hudTouch = false, nil, Vector2.zero, nil

hudHead.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        hudDrag = true
        hudFrom = input.Position
        hudTouch = input.UserInputType == Enum.UserInputType.Touch and input or nil
        hudGrab = Vector2.new(input.Position.X - hud.AbsolutePosition.X, input.Position.Y - hud.AbsolutePosition.Y)
    end
end)

UIS.InputChanged:Connect(function(input)
    if not hudDrag then return end
    local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
    local isTouch = input.UserInputType == Enum.UserInputType.Touch and hudTouch ~= nil and input == hudTouch
    if not isMouse and not isTouch then return end
    if (input.Position - hudFrom).Magnitude < 22 then return end

    local cam = workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local sz = hud.AbsoluteSize
    hud.Position = UDim2.fromOffset(
        math.clamp(input.Position.X - hudGrab.X, 0, math.max(vp.X - sz.X, 0)),
        math.clamp(input.Position.Y - hudGrab.Y, 0, math.max(vp.Y - sz.Y, 0))
    )
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        hudDrag = false
        hudTouch = nil
    end
end)

--// targeting
local BULLET_SPEED = 800
local SMOOTH_K = { Low = 14, Med = 8, High = 4.5 }

local function isAnimal(m)
    return m:IsA("Model")
        and (m:GetAttribute("HerdId") ~= nil or m:FindFirstChild("Hitbox") ~= nil)
end

local function heldTool()
    local c = plr.Character
    if not c then return nil end
    return c:FindFirstChildWhichIsA("Tool")
end

local function aimPartOf(m)
    if state.aimPart == "Head" then
        return m:FindFirstChild("Head") or m:FindFirstChild("Root") or m:FindFirstChild("Hitbox")
    end
    return m:FindFirstChild("Body") or m:FindFirstChild("Root") or m:FindFirstChild("Hitbox")
end

local function clearLine(from, to, model)
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = { plr.Character or plr }
    local hit = workspace:Raycast(from, to - from, rp)
    if not hit then return true end
    if hit.Instance.Transparency > 0.9 then return true end
    return hit.Instance:IsDescendantOf(model)
end

local function visibleCheck(m, part, camPos)
    if not state.visibleOnly then return true end
    return clearLine(camPos, part.Position, m)
end

local function wallCheck(m, camPos)
    if not state.wallCheck then return true end
    local points = {}
    local h = m:FindFirstChild("Head")
    local r = m:FindFirstChild("Root") or m:FindFirstChild("Hitbox")
    if h then table.insert(points, h.Position) end
    if r then table.insert(points, r.Position) end
    if #points == 0 then return true end
    for _, p in ipairs(points) do
        if clearLine(camPos, p, m) then return true end
    end
    return false
end

local function pickTarget()
    local herd = workspace:FindFirstChild("HerdView")
    if not herd then return nil end
    local cam = workspace.CurrentCamera
    if not cam then return nil end

    local vp = cam.ViewportSize
    local fov = tonumber(state.fov) or 90
    local myPos = cam.CFrame.Position
    local best, bestDist = nil, math.huge

    for _, m in ipairs(herd:GetChildren()) do
        if isAnimal(m) and state.species[norm(m.Name)] == true then
            local part = aimPartOf(m)
            if part then
                local pos = part.Position
                local dist = (pos - myPos).Magnitude
                if dist < 700 and dist < bestDist then
                    local sp, onScreen = cam:WorldToViewportPoint(pos)
                    if onScreen and sp.Z > 0 then
                        local dx, dy = sp.X - vp.X / 2, sp.Y - vp.Y / 2
                        if math.sqrt(dx * dx + dy * dy) <= fov then
                            if visibleCheck(m, part, myPos) and wallCheck(m, myPos) then
                                best = { model = m, pos = pos }
                                bestDist = dist
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

local function nearestTicked()
    local herd = workspace:FindFirstChild("HerdView")
    if not herd then return nil end
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    local best, bestDist = nil, math.huge
    for _, m in ipairs(herd:GetChildren()) do
        if isAnimal(m) and state.species[norm(m.Name)] == true then
            local part = aimPartOf(m)
            if part then
                local d = (part.Position - root.Position).Magnitude
                if d < bestDist then
                    best = { model = m, part = part }
                    bestDist = d
                end
            end
        end
    end
    return best
end

RunService.RenderStepped:Connect(function(dt)
    if not gui.Parent then return end
    if not state.autoAim then
        aimCircle.Visible = false
        state.target = nil
        return
    end

    aimCircle.Visible = not state.autoFarm

    local cam = workspace.CurrentCamera
    if not cam then return end

    local t
    if state.autoFarm then
        local n = nearestTicked()
        if n then
            t = { model = n.model, pos = n.part.Position }
        end
    else
        t = pickTarget()
    end

    if not t then
        state.target = nil
        if not state.autoFarm then status.Text = "no target in view" end
        return
    end

    state.target = t.model.Name
    local goalPos = t.pos

    if state.prediction then
        local mover = t.model:FindFirstChild("Root") or t.model:FindFirstChild("Hitbox")
        if mover then
            local vel = mover.AssemblyLinearVelocity
            if vel.Magnitude > 0.5 then
                local travel = (t.pos - cam.CFrame.Position).Magnitude / BULLET_SPEED
                goalPos = t.pos + vel * travel
            end
        end
    end

    if state.smoothing == "Off" then
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, goalPos)
    else
        local k = SMOOTH_K[state.smoothing] or 8
        local alpha = 1 - math.exp(-k * dt)
        cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, goalPos), alpha)
    end
end)

--// shooting
local shootRates = { Fast = 0.12, Med = 0.25, Slow = 0.45 }
local AMMO_WORDS = { "ammo", "clip", "mag", "bullet", "round", "reserve" }

local function isAmmoName(n)
    n = n:lower()
    for _, w in ipairs(AMMO_WORDS) do
        if n:find(w) then return true end
    end
    return false
end

local ammoMax = setmetatable({}, { __mode = "k" })

local function topUp()
    local tool = heldTool()
    for _, h in ipairs({ tool, plr.Character }) do
        if h then
            for _, d in ipairs(h:GetDescendants()) do
                if (d:IsA("IntValue") or d:IsA("NumberValue")) and isAmmoName(d.Name) then
                    local top = ammoMax[d]
                    if not top or d.Value > top then
                        top = d.Value
                        ammoMax[d] = top
                    end
                    if top < 1 then top = 1 end
                    if d.Value ~= top then
                        pcall(function() d.Value = top end)
                    end
                end
            end
        end
    end
end

local function reloadRemote()
    for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if d.Name:lower():find("reload") and d:IsA("RemoteEvent") then
            return d
        end
    end
    return nil
end

local GUN_WORDS = { "gun", "rifle", "shotgun", "pistol", "sniper", "smg", "carbine", "bow", "revolver", "lmg" }

local function equipGun()
    if heldTool() then return end
    local bp = plr:FindFirstChild("Backpack")
    local char = plr.Character
    local hum = char and char:FindFirstChildWhichIsA("Humanoid")
    if not bp or not hum then return end

    local pick
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            local n = t.Name:lower()
            for _, w in ipairs(GUN_WORDS) do
                if n:find(w) then
                    pick = t
                    break
                end
            end
            if pick then break end
            pick = pick or t
        end
    end
    if pick then pcall(function() hum:EquipTool(pick) end) end
end

--// input
local VIM
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local fireBtn, fireAt = nil, 0

local function tapAt(pos)
    if not VIM then return false end
    local ok = pcall(function()
        VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
        task.wait(0.05)
        VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
    end)
    return ok
end

local function holdAt(pos, ms)
    if not VIM then return false end
    local ok = pcall(function()
        VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
        task.wait((ms or 150) / 1000)
        VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
    end)
    return ok
end

local function tapTouch(pos)
    if not VIM then return false end
    local id = math.random(1, 99999)
    local ok = pcall(function()
        VIM:SendTouchEvent(id, Enum.UserInputState.Begin, pos.X, pos.Y, game)
        task.wait(0.03)
        VIM:SendTouchEvent(id, Enum.UserInputState.Change, pos.X, pos.Y, game)
        task.wait(0.05)
        VIM:SendTouchEvent(id, Enum.UserInputState.End, pos.X, pos.Y, game)
    end)
    return ok
end

local function clickAt(pos)
    tapTouch(pos)
    tapAt(pos)
end

local function connFire(obj, evName)
    local n = 0
    pcall(function()
        local sig = obj[evName]
        if sig and type(getconnections) == "function" then
            for _, c in ipairs(getconnections(sig)) do
                pcall(function() c:Fire() end)
                n = n + 1
            end
        end
    end)
    return n
end

local FIRE_EVENTS = { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "InputBegan", "InputEnded" }

local function connFireAll(obj)
    local n = 0
    for _, ev in ipairs(FIRE_EVENTS) do
        n = n + connFire(obj, ev)
    end
    if obj:IsA("TextBox") then
        pcall(function() obj:CaptureFocus() end)
        task.wait(0.03)
        pcall(function() obj:ReleaseFocus(true) end)
        n = n + connFire(obj, "FocusLost")
    end
    return n
end

local function isPressable(d)
    return (d:IsA("GuiButton") or d:IsA("TextBox"))
        and d.Visible
        and d.AbsoluteSize.X > 4
        and not d:IsDescendantOf(gui)
end

local function labelOf(d)
    if d:IsA("TextButton") or d:IsA("TextBox") then
        return tostring(d.Text)
    end
    return ""
end

local function ancestryScore(d)
    local score = 0
    local p = d.Parent
    local depth = 0
    while p and depth < 4 and not p:IsA("ScreenGui") do
        local n = p.Name:lower()
        if n:find("fire") or n:find("shoot") then score = score + 1 end
        p = p.Parent
        depth = depth + 1
    end
    return score
end

local function findFireButton()
    if fireBtn and fireBtn.Parent and fireBtn.Visible and os.clock() - fireAt < 2 then
        return fireBtn
    end
    fireBtn, fireAt = nil, os.clock()

    local best, bestScore = nil, -math.huge
    for _, d in ipairs(pg:GetDescendants()) do
        if isPressable(d) then
            local n = d.Name:lower()
            local t = labelOf(d):lower()
            local score = 0
            if n == "fire" or t == "fire" then
                score = 40
            elseif n:find("fire") or t:find("fire") then
                score = 30
            elseif n:find("shoot") or t:find("shoot") then
                score = 20
            else
                score = ancestryScore(d) * 10
            end
            if score > 0 then
                score = score + math.min(d.AbsoluteSize.X * d.AbsoluteSize.Y / 400, 8)
                if score > bestScore then
                    best, bestScore = d, score
                end
            end
        end
    end

    fireBtn = best
    return best
end

local function pressFire()
    local b = findFireButton()
    if not b then
        local tool = heldTool()
        if tool then
            pcall(function() tool:Activate() end)
            return true
        end
        return false
    end
    return tapAt(b.AbsolutePosition + b.AbsoluteSize / 2)
end

--// sell popup
local sellDbg

--// two tap spots, as a fraction of the screen
--// 1 = the sell prompt   2 = the green YES under it
--// x: left edge 0 → right edge 1   ·   y: top 0 → bottom 1
local SPOTS = {
    Vector2.new(0.653, 0.245),
    Vector2.new(0.668, 0.328),
}
local CONT_X, CONT_Y = 0.50, 0.93

local function textOf(d)
    local ok, t = pcall(function() return d.Text end)
    if ok and type(t) == "string" then return t:lower() end
    return ""
end

local function sellGui()
    for _, g in ipairs(pg:GetChildren()) do
        if g:IsA("ScreenGui") then
            local n = g.Name:lower()
            if n:find("limitedsell", 1, true) then
                local on = true
                pcall(function() on = g.Enabled end)
                if on then return g end
            end
        end
    end
    return nil
end

local function findSellButton()
    local g = sellGui()
    if not g then return nil end
    local fallback
    for _, d in ipairs(g:GetDescendants()) do
        if (d:IsA("GuiButton") or d:IsA("TextBox")) and d.Visible and d.AbsoluteSize.X > 10 then
            local n = d.Name:lower()
            local t = textOf(d)
            if n:find("sell", 1, true) or t:find("sell", 1, true) then
                return d
            end
            fallback = fallback or d
        end
    end
    return fallback
end

local function viewport()
    local cam = workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local function continuePoint()
    local vp = viewport()
    return Vector2.new(vp.X * CONT_X, vp.Y * CONT_Y)
end

--// the clicker: no detection gate, taps on a fixed beat, alternates the two spots
local TAP_EVERY = 3
local tapAt2, taps, spotIdx = 0, 0, 1

task.spawn(function()
    while gui.Parent do
        task.wait(0.02)
        if not (state.autoSell or state.autoFarm) then
            spotIdx = 1
            if sellDbg then sellDbg.Text = "clicker: off" end
            continue
        end
        if os.clock() - tapAt2 < TAP_EVERY then continue end
        tapAt2 = os.clock()
        taps = taps + 1

        local ok, err = pcall(function()
            if state.autoSell then
                local vp = viewport()
                local s = SPOTS[spotIdx]
                local which = spotIdx
                spotIdx = spotIdx % #SPOTS + 1
                local p = Vector2.new(vp.X * s.X, vp.Y * s.Y)
                clickAt(p)
                state.kills = (state.kills or 0) + 1
                if sellDbg then
                    sellDbg.Text = "tap spot " .. which .. " @ "
                        .. math.floor(p.X) .. "," .. math.floor(p.Y) .. " · " .. taps
                end
            else
                local p = continuePoint()
                clickAt(p)
                if sellDbg then
                    sellDbg.Text = "tapping continue " .. math.floor(p.X) .. "," .. math.floor(p.Y) .. " · " .. taps
                end
            end
            if sellGui() then state.screenAt = os.clock() end
        end)
        if not ok and sellDbg then sellDbg.Text = "err: " .. tostring(err) end
    end
end)

task.spawn(function()
    while gui.Parent do
        task.wait(shootRates[state.fireRate] or 0.25)
        if not state.autoShoot then continue end
        if os.clock() - (state.screenAt or 0) < 0.8 then continue end

        if state.infiniteAmmo then topUp() end

        if state.instantReload then
            topUp()
            local r = reloadRemote()
            if r then pcall(function() r:FireServer() end) end
        end

        if state.noSpread and state.target then
            local cam = workspace.CurrentCamera
            local herd = workspace:FindFirstChild("HerdView")
            local m = herd and herd:FindFirstChild(state.target)
            local part = m and aimPartOf(m)
            if cam and part then
                local sp = cam:WorldToViewportPoint(part.Position)
                local vp = cam.ViewportSize
                local dx, dy = sp.X - vp.X / 2, sp.Y - vp.Y / 2
                if math.sqrt(dx * dx + dy * dy) > 7 then continue end
            end
        end

        pressFire()
        state.shots = (state.shots or 0) + 1
    end
end)

--// auto clicker
task.spawn(function()
    while gui.Parent do
        task.wait(tonumber(state.clickRate) or 0.25)
        if not state.autoClicker then continue end
        local cam = workspace.CurrentCamera
        if not cam then continue end
        local vp = cam.ViewportSize
        tapAt(Vector2.new(vp.X * 0.5, vp.Y * 0.62))
    end
end)

--// auto farm movement — two point patrol, A → B → A
local POINTS = {
    Vector3.new(0.22, 3.82, -9.25),   -- A
    Vector3.new(0.04, 3.86, 22.80),   -- B
}
local REACHED = 3.5
local LEG_TIMEOUT = 14
local patrolIdx = 1
local legAt = 0
local farmMoveAt, farmStuckAt, farmLastPos, farmEquipAt = 0, 0, nil, 0

task.spawn(function()
    while gui.Parent do
        task.wait(0.1)
        if not state.autoFarm then
            patrolIdx = 1
            farmLastPos = nil
            continue
        end

        local char = plr.Character
        local hum = char and char:FindFirstChildWhichIsA("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then continue end

        if not heldTool() and os.clock() - farmEquipAt > 0.7 then
            farmEquipAt = os.clock()
            equipGun()
        end

        --// dummy pad takes the wheel while it is working
        if state.dummyPad then
            status.Text = "holding at dummy pad"
            continue
        end

        local t = nearestTicked()
        local goal = POINTS[patrolIdx]
        local dist = (goal - root.Position).Magnitude

        if dist <= REACHED or os.clock() - legAt > LEG_TIMEOUT then
            patrolIdx = patrolIdx % #POINTS + 1
            legAt = os.clock()
            farmLastPos = root.Position
            status.Text = "point reached — moving to " .. patrolIdx
            task.wait(0.2)
            continue
        end

        if not farmLastPos or (root.Position - farmLastPos).Magnitude > 1.5 then
            farmLastPos = root.Position
            farmStuckAt = os.clock()
        elseif os.clock() - farmStuckAt > 1.1 then
            farmStuckAt = os.clock()
            hum.Jump = true
        end

        if os.clock() - farmMoveAt > 0.45 then
            farmMoveAt = os.clock()
            hum:MoveTo(goal)
        end

        status.Text = "walking to point " .. patrolIdx .. (t and (" · " .. t.model.Name) or "")
    end
end)

--// auto upgrade
local function nearestPrompt(words)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    local best, bestDist = nil, math.huge
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local txt = (tostring(d.ActionText) .. " " .. tostring(d.ObjectText)):lower()
            for _, w in ipairs(words) do
                if txt:find(w) then
                    local p = d.Parent
                    local part = p and (p:IsA("BasePart") and p or p:FindFirstChildWhichIsA("BasePart"))
                    if part then
                        local dist = (part.Position - root.Position).Magnitude
                        if dist < bestDist then
                            best = { prompt = d, pos = part.Position }
                            bestDist = dist
                        end
                    end
                    break
                end
            end
        end
    end
    return best
end

--// afk dummy pads live under Workspace.AfkStations.<id>.Sign.Screen.PadPrompt
local function partOfPrompt(d)
    local p = d.Parent
    if p and not p:IsA("BasePart") then
        p = p:FindFirstAncestorOfClass("BasePart")
    end
    return p
end

local function nearestPad()
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local stations = workspace:FindFirstChild("AfkStations")
    if not stations then return nil end

    local best, bestDist = nil, math.huge
    local loose

    for _, d in ipairs(stations:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local part = partOfPrompt(d)
            if part then
                local dist = (part.Position - root.Position).Magnitude
                if dist < bestDist and tostring(d.ActionText):lower():find("upgrade") then
                    best = { prompt = d, part = part }
                    bestDist = dist
                end
                if not loose or dist < loose.dist then
                    loose = { prompt = d, part = part, dist = dist }
                end
            end
        end
    end

    return best or loose
end

local UP_REACH = 5
local UP_EVERY = 0.4
local upAt, upTries, upStuckAt, upLastPos = 0, 0, 0, nil

task.spawn(function()
    while gui.Parent do
        task.wait(0.25)
        state.dummyPad = nil

        if not state.autoUpDummy then
            upTries = 0
            upLastPos = nil
            continue
        end

        local char = plr.Character
        local hum = char and char:FindFirstChildWhichIsA("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then continue end

        local pad = nearestPad()
        if not pad then
            status.Text = "no afk pad in this area"
            continue
        end

        state.dummyPad = pad.part

        local dist = (pad.part.Position - root.Position).Magnitude
        if dist > UP_REACH then
            hum:MoveTo(pad.part.Position)

            if not upLastPos or (root.Position - upLastPos).Magnitude > 1.5 then
                upLastPos = root.Position
                upStuckAt = os.clock()
            elseif os.clock() - upStuckAt > 1.2 then
                upStuckAt = os.clock()
                hum.Jump = true
            end

            status.Text = "walking to pad · " .. math.floor(dist) .. "m"
            continue
        end

        upLastPos = root.Position

        if os.clock() - upAt < UP_EVERY then continue end
        upAt = os.clock()
        upTries = upTries + 1

        local fired = false
        pcall(function()
            if type(fireproximityprompt) == "function" then
                fireproximityprompt(pad.prompt)
                fired = true
            end
        end)
        if not fired then
            pcall(function()
                pad.prompt:InputHoldBegin()
                task.wait(0.09)
                pad.prompt:InputHoldEnd()
            end)
        end

        status.Text = "upgrading dummy · " .. upTries
    end
end)

task.spawn(function()
    while gui.Parent do
        task.wait(0.5)
        if state.autoUpGuns then
            local char = plr.Character
            local hum = char and char:FindFirstChildWhichIsA("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not hum or not root then continue end

            local hit = nearestPrompt({ "upgrade", "buy", "gun", "rifle" })
            if not hit then
                status.Text = "no gun upgrade found"
                continue
            end

            if (hit.pos - root.Position).Magnitude > 8 then
                hum:MoveTo(hit.pos)
                status.Text = "walking to gun upgrade"
            else
                pcall(function()
                    hit.prompt:InputHoldBegin()
                    task.wait(0.12)
                    hit.prompt:InputHoldEnd()
                end)
                status.Text = "upgrading gun"
            end
        end
    end
end)

plr.Idled:Connect(function()
    if not state.antiAfk then return end
    local vu = game:GetService("VirtualUser")
    vu:CaptureController()
    vu:ClickButton2(Vector2.new())
end)

local pages = {}
local tabs = {}

local function page(name, cell, key)
    local p = Instance.new("Frame")
    p.Size = UDim2.new(1, 0, 0, 0)
    p.AutomaticSize = Enum.AutomaticSize.Y
    p.BackgroundTransparency = 1
    p.Visible = false
    p.Parent = content
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, 4)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = p

    local h = Instance.new("Frame")
    h.Size = UDim2.new(1, 0, 0, 16)
    h.BackgroundTransparency = 1
    h.LayoutOrder = 0
    h.Parent = p

    local has = iconInto(h, 14, key, cell) ~= nil

    local hl = Instance.new("TextLabel")
    hl.Size = UDim2.new(1, has and -20 or 0, 0, 16)
    hl.Position = UDim2.new(0, has and 18 or 0, 0, 0)
    hl.BackgroundTransparency = 1
    hl.Font = Enum.Font.GothamBold
    hl.TextSize = 9
    hl.TextXAlignment = Enum.TextXAlignment.Left
    hl.TextColor3 = TH.accent
    hl.Text = name
    hl.Parent = h
    add("accentText", hl)
    sheen(grad(hl))

    local sep = Instance.new("Frame")
    sep.Size = UDim2.new(1, 0, 0, 1)
    sep.BorderSizePixel = 0
    sep.BackgroundTransparency = 0.45
    sep.BackgroundColor3 = TH.border
    sep.LayoutOrder = 1
    sep.Parent = p
    add("plate", sep)

    pages[name] = p
    return p
end

local function tab(name, cell, order, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 34)
    b.BackgroundColor3 = TH.plate
    b.AutoButtonColor = false
    b.Text = ""
    b.LayoutOrder = order
    b.Parent = side
    add("plate", b)
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    local s = Instance.new("UIStroke")
    s.Transparency = 0.5
    s.Color = TH.border
    s.Parent = b
    add("border", s)

    iconInto(b, 18, key, cell, true)

    tabs[name] = { btn = b, stroke = s }
    return b
end

local function paintTabs(active)
    for name, t in pairs(tabs) do
        local on = name == active
        tween(t.btn, { BackgroundColor3 = on and TH.plate2 or TH.plate }, 0.16)
        tween(t.stroke, { Transparency = on and 0 or 0.5 }, 0.16)
    end
end

local function showPage(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    content.CanvasPosition = Vector2.zero
    paintTabs(name)
end

local function rowFrame(parent, order)
    local r = Instance.new("Frame")
    r.Size = UDim2.new(1, 0, 0, 26)
    r.BackgroundColor3 = TH.plate
    r.BorderSizePixel = 0
    r.LayoutOrder = order
    r.Parent = parent
    add("plate", r)
    Instance.new("UICorner", r).CornerRadius = UDim.new(0, 7)
    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, 6)
    p.PaddingRight = UDim.new(0, 6)
    p.Parent = r
    return r
end

local function rowLabel(r, key, cell, text)
    local has = iconInto(r, 14, key, cell) ~= nil

    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, has and -66 or -48, 1, 0)
    l.Position = UDim2.new(0, has and 20 or 0, 0, 0)
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 10
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3 = TH.text
    l.Text = text
    l.Parent = r
    add("text", l)
    return l
end

local function toggleRow(parent, cell, text, key, order, onToggle)
    local r = rowFrame(parent, order)
    rowLabel(r, key, cell, text)

    local sw = Instance.new("TextButton")
    sw.Size = UDim2.fromOffset(32, 17)
    sw.Position = UDim2.new(1, -32, 0.5, -8)
    sw.BackgroundColor3 = TH.plate2
    sw.AutoButtonColor = false
    sw.Text = ""
    sw.Parent = r
    Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)
    local s = Instance.new("UIStroke")
    s.Transparency = 0.4
    s.Color = TH.border
    s.Parent = sw

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(12, 12)
    knob.Position = UDim2.new(0, 3, 0.5, -6)
    knob.BackgroundColor3 = TH.muted
    knob.Parent = sw
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local on = false
    state[key] = false

    local function paint(animate)
        local target = on and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
        if animate then
            tween(knob, { Position = target, BackgroundColor3 = on and TH.ink or TH.muted }, 0.16)
            tween(sw, { BackgroundColor3 = on and TH.accent or TH.plate2 }, 0.16)
            tween(s, { Transparency = on and 0 or 0.4 }, 0.16)
        else
            knob.Position = target
            sw.BackgroundColor3 = on and TH.accent or TH.plate2
            knob.BackgroundColor3 = on and TH.ink or TH.muted
            s.Transparency = on and 0 or 0.4
        end
    end
    table.insert(repainters, paint)

    local function setOn(v, animate, silent)
        on = v
        state[key] = v
        paint(animate)
        if not silent then
            print("[EgoHub/sfa] " .. key .. " = " .. tostring(v))
            status.Text = key .. " → " .. (v and "ON" or "OFF")
        end
        if onToggle then onToggle(v) end
    end

    sw.MouseButton1Click:Connect(function() setOn(not on, true) end)
    return { row = r, set = setOn }
end

local function cycleRow(parent, cell, text, key, options, order, onPick)
    local r = rowFrame(parent, order)
    rowLabel(r, key, cell, text)

    local idx = 1
    state[key] = options[1]

    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(52, 17)
    b.Position = UDim2.new(1, -52, 0.5, -8)
    b.BackgroundColor3 = TH.plate2
    b.AutoButtonColor = false
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.TextColor3 = TH.accent
    b.Text = options[1]
    b.Parent = r
    add("accentText", b)
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
    local s = Instance.new("UIStroke")
    s.Transparency = 0.35
    s.Color = TH.border
    s.Parent = b
    add("border", s)

    local function setIdx(i, silent)
        idx = i
        state[key] = options[idx]
        b.Text = options[idx]
        if not silent then
            print("[EgoHub/sfa] " .. key .. " = " .. tostring(options[idx]))
            status.Text = key .. " → " .. tostring(options[idx])
        end
    end

    b.MouseButton1Click:Connect(function()
        setIdx(idx % #options + 1)
        if onPick then onPick(options[idx], idx) end
    end)
    return { row = r, setIdx = setIdx, get = function() return idx end }
end

local function actionRow(parent, cell, text, fn, order)
    local r = rowFrame(parent, order)
    rowLabel(r, nil, cell, text)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(44, 17)
    b.Position = UDim2.new(1, -44, 0.5, -8)
    b.BackgroundColor3 = TH.accent
    b.AutoButtonColor = false
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.TextColor3 = TH.ink
    b.Text = "RUN"
    b.Parent = r
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
    sheen(grad(b))
    table.insert(repainters, function()
        b.BackgroundColor3 = TH.accent
        b.TextColor3 = TH.ink
    end)
    b.MouseButton1Click:Connect(fn)
    return r
end

--// zone / species filter
local speciesBoxes = {}
local zoneBoxes = {}

local function paintSpecies(key, on, animate)
    local box = speciesBoxes[key]
    if not box then return end
    local bg = on and TH.accent or TH.plate2
    if animate then
        tween(box, { BackgroundColor3 = bg }, 0.12)
    else
        box.BackgroundColor3 = bg
    end
end

local function setSpecies(key, on)
    state.species[key] = on
    paintSpecies(key, on, true)
end

local function zoneAllOn(zone)
    for _, id in ipairs(zone.ids) do
        if state.species[id] ~= true then return false end
    end
    return true
end

local function paintZone(zone)
    local box = zoneBoxes[zone.name]
    if not box then return end
    box.BackgroundColor3 = zoneAllOn(zone) and TH.accent or TH.plate2
end

local function setZone(zone, on)
    for _, id in ipairs(zone.ids) do
        state.species[id] = on
        paintSpecies(id, on, true)
    end
    paintZone(zone)
end

local function buildTargetList(parent, order)
    local head2 = Instance.new("Frame")
    head2.Size = UDim2.new(1, 0, 0, 18)
    head2.BackgroundTransparency = 1
    head2.LayoutOrder = order
    head2.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromOffset(60, 18)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 8
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = TH.accent
    lbl.Text = "TARGETS"
    lbl.Parent = head2
    add("accentText", lbl)

    local function mini(text, x, fn)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(34, 14)
        b.Position = UDim2.new(1, x, 0, 2)
        b.BackgroundColor3 = TH.plate2
        b.AutoButtonColor = false
        b.Font = Enum.Font.GothamBold
        b.TextSize = 7
        b.TextColor3 = TH.accent
        b.Text = text
        b.Parent = head2
        add("plate2", b)
        add("accentText", b)
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        b.MouseButton1Click:Connect(fn)
        return b
    end

    mini("ALL", -72, function()
        for _, zone in ipairs(ZONES) do setZone(zone, true) end
    end)
    mini("NONE", -34, function()
        for _, zone in ipairs(ZONES) do setZone(zone, false) end
    end)

    local list = Instance.new("ScrollingFrame")
    list.Size = UDim2.new(1, 0, 0, 148)
    list.BackgroundColor3 = TH.card
    list.BorderSizePixel = 0
    list.ScrollBarThickness = 2
    list.ScrollBarImageColor3 = TH.accent
    list.CanvasSize = UDim2.new(0, 0, 0, 0)
    list.AutomaticCanvasSize = Enum.AutomaticSize.Y
    list.ScrollingDirection = Enum.ScrollingDirection.Y
    list.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
    list.LayoutOrder = order + 1
    list.Parent = parent
    add("plate", list)
    Instance.new("UICorner", list).CornerRadius = UDim.new(0, 6)

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 4)
    pad.PaddingRight = UDim.new(0, 4)
    pad.PaddingTop = UDim.new(0, 4)
    pad.PaddingBottom = UDim.new(0, 4)
    pad.Parent = list

    local lay = Instance.new("UIListLayout")
    lay.Padding = UDim.new(0, 2)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    lay.Parent = list

    local n = 0

    for _, zone in ipairs(ZONES) do
        n = n + 1

        local zr = Instance.new("Frame")
        zr.Size = UDim2.new(1, 0, 0, 18)
        zr.BackgroundColor3 = TH.plate2
        zr.BorderSizePixel = 0
        zr.LayoutOrder = n
        zr.Parent = list
        add("plate2", zr)
        Instance.new("UICorner", zr).CornerRadius = UDim.new(0, 5)

        local zt = Instance.new("TextLabel")
        zt.Size = UDim2.new(1, -26, 1, 0)
        zt.Position = UDim2.new(0, 6, 0, 0)
        zt.BackgroundTransparency = 1
        zt.Font = Enum.Font.GothamBold
        zt.TextSize = 8
        zt.TextXAlignment = Enum.TextXAlignment.Left
        zt.TextColor3 = TH.accent
        zt.Text = zone.name
        zt.Parent = zr
        add("accentText", zt)

        local zbox = Instance.new("TextButton")
        zbox.Size = UDim2.fromOffset(13, 13)
        zbox.Position = UDim2.new(1, -18, 0.5, -6.5)
        zbox.BackgroundColor3 = TH.plate2
        zbox.AutoButtonColor = false
        zbox.Text = ""
        zbox.Parent = zr
        Instance.new("UICorner", zbox).CornerRadius = UDim.new(0, 3)
        zoneBoxes[zone.name] = zbox
        table.insert(repainters, function()
            zbox.BackgroundColor3 = zoneAllOn(zone) and TH.accent or TH.plate2
        end)
        zbox.MouseButton1Click:Connect(function()
            setZone(zone, not zoneAllOn(zone))
        end)

        for _, k in ipairs(zone.ids) do
            n = n + 1
            state.species[k] = false

            local r = Instance.new("Frame")
            r.Size = UDim2.new(1, 0, 0, 18)
            r.BackgroundColor3 = TH.plate
            r.BorderSizePixel = 0
            r.LayoutOrder = n
            r.Parent = list
            add("plate", r)
            Instance.new("UICorner", r).CornerRadius = UDim.new(0, 5)

            local bar = Instance.new("Frame")
            bar.Size = UDim2.new(0, 2, 1, -6)
            bar.Position = UDim2.new(0, 0, 0, 3)
            bar.BackgroundColor3 = RCOL[RARITY[k]] or TH.muted
            bar.BorderSizePixel = 0
            bar.Parent = r
            Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 1)

            local t = Instance.new("TextLabel")
            t.Size = UDim2.new(1, -26, 1, 0)
            t.Position = UDim2.new(0, 7, 0, 0)
            t.BackgroundTransparency = 1
            t.Font = Enum.Font.GothamMedium
            t.TextSize = 9
            t.TextXAlignment = Enum.TextXAlignment.Left
            t.TextColor3 = TH.text
            t.Text = pretty(k) .. " (" .. RARITY[k]:lower() .. ")"
            t.Parent = r
            add("text", t)

            local box = Instance.new("TextButton")
            box.Size = UDim2.fromOffset(13, 13)
            box.Position = UDim2.new(1, -18, 0.5, -6.5)
            box.BackgroundColor3 = TH.plate2
            box.AutoButtonColor = false
            box.Text = ""
            box.Parent = r
            Instance.new("UICorner", box).CornerRadius = UDim.new(0, 3)

            speciesBoxes[k] = box
            table.insert(repainters, function()
                box.BackgroundColor3 = state.species[k] and TH.accent or TH.plate2
            end)

            box.MouseButton1Click:Connect(function()
                setSpecies(k, not state.species[k])
                paintZone(zone)
            end)
        end
    end

    return list
end

local themeRow

local function applyTheme(i, silent)
    TH = THEMES[i]
    state.theme = TH.name

    card.BackgroundColor3 = TH.card
    for _, o in ipairs(reg.plate) do o.BackgroundColor3 = TH.plate end
    for _, o in ipairs(reg.plate2) do o.BackgroundColor3 = TH.plate2 end
    for _, o in ipairs(reg.border) do o.Color = TH.border end
    for _, o in ipairs(reg.accentStroke) do o.Color = TH.accent end
    for _, o in ipairs(reg.accentText) do o.TextColor3 = TH.accent end
    for _, o in ipairs(reg.accentBg) do
        if o:IsA("ScrollingFrame") then o.ScrollBarImageColor3 = TH.accent end
    end
    for _, o in ipairs(reg.text) do o.TextColor3 = TH.text end
    for _, o in ipairs(reg.muted) do o.TextColor3 = TH.muted end
    for _, g in ipairs(reg.grads) do
        g.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0.00, TH.gdark),
            ColorSequenceKeypoint.new(0.40, TH.accent),
            ColorSequenceKeypoint.new(0.50, TH.hi),
            ColorSequenceKeypoint.new(0.60, TH.accent),
            ColorSequenceKeypoint.new(1.00, TH.gdark),
        })
    end
    for _, fn in ipairs(repainters) do fn(false) end
    for name, p in pairs(pages) do
        if p.Visible then paintTabs(name) end
    end
    if themeRow then themeRow.setIdx(i, true) end
    if not silent then
        pcall(function() writefile(TFILE, tostring(i)) end)
        toast("Theme → " .. TH.name)
    end
end

tab("Aim", nil, 1, "autoAim")
tab("Shoot", nil, 2, "autoShoot")
tab("Auto", nil, 3, "autoTrain")
tab("Config", nil, 4, "theme")

local pAim = page("Aim", nil, "autoAim")
local autoAimRow = toggleRow(pAim, nil, "Auto Aim", "autoAim", 2, function(v)
    aimCircle.Visible = v
    if v then
        local picked = 0
        for _, on in pairs(state.species) do
            if on then picked = picked + 1 end
        end
        if picked == 0 then toast("Select at least one animal in the target list below.") end
    else
        state.target = nil
    end
end)
toggleRow(pAim, 1, "Prediction", "prediction", 3)
cycleRow(pAim, 2, "Smoothing", "smoothing", { "Off", "Low", "Med", "High" }, 4)
cycleRow(pAim, 3, "FOV", "fov", { "60", "90", "140", "200" }, 5, function()
    setCircle()
end)
cycleRow(pAim, 4, "Aim Part", "aimPart", { "Head", "Torso" }, 6)
toggleRow(pAim, 5, "Visible Only", "visibleOnly", 7)
toggleRow(pAim, 6, "Wall Check", "wallCheck", 8)

buildTargetList(pAim, 9)

local pShoot = page("Shoot", nil, "autoShoot")
local autoShootRow = toggleRow(pShoot, nil, "Auto Shoot", "autoShoot", 1, function(v)
    if v and not heldTool() then
        toast("Equip a weapon before enabling auto shoot.")
    end
end)
cycleRow(pShoot, 8, "Fire Rate", "fireRate", { "Fast", "Med", "Slow" }, 2)
toggleRow(pShoot, 9, "Instant Reload", "instantReload", 3)
toggleRow(pShoot, 10, "Infinite Ammo", "infiniteAmmo", 4)
toggleRow(pShoot, 7, "No Spread", "noSpread", 5)
toggleRow(pShoot, nil, "Auto Clicker", "autoClicker", 6)
cycleRow(pShoot, nil, "Click Rate", "clickRate", { "0.1", "0.25", "0.5" }, 7)

local pAuto = page("Auto", nil, "autoTrain")
toggleRow(pAuto, nil, "Auto Farm", "autoFarm", 2, function(v)
    if v then
        patrolIdx = 1
        legAt = os.clock()
        autoAimRow.set(true, true, true)
        autoShootRow.set(true, true, true)
        toast("Auto Farm engaged. Choose your targets in the Aim tab — the hub handles the rest.")
    else
        autoAimRow.set(false, true, true)
        autoShootRow.set(false, true, true)
        state.target = nil
        status.Text = "auto farm off"
        local char = plr.Character
        local hum = char and char:FindFirstChildWhichIsA("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if hum and root then hum:MoveTo(root.Position) end
    end
end)
toggleRow(pAuto, 16, "Auto Sell", "autoSell", 3, function(v)
    toast(v and "Selling caught animals." or "Skipping the sell screen.")
end)

sellDbg = Instance.new("TextLabel")
sellDbg.Size = UDim2.new(1, 0, 0, 14)
sellDbg.BackgroundTransparency = 1
sellDbg.Font = Enum.Font.Code
sellDbg.TextSize = 7
sellDbg.TextXAlignment = Enum.TextXAlignment.Left
sellDbg.TextColor3 = TH.muted
sellDbg.LayoutOrder = 4
sellDbg.Text = "clicker: off"
sellDbg.Parent = pAuto
add("muted", sellDbg)

toggleRow(pAuto, 14, "Auto Upgrade Dummy", "autoUpDummy", 5, function(v)
    upTries = 0
    upLastPos = nil
    if v then
        toast("Auto Upgrade Dummy on — the hub walks to the nearest pad and taps it.")
    else
        state.dummyPad = nil
    end
end)
toggleRow(pAuto, 13, "Auto Upgrade Guns", "autoUpGuns", 6)
toggleRow(pAuto, 15, "Anti AFK", "antiAfk", 7)

local pCfg = page("Config", nil, "theme")
actionRow(pCfg, 16, "Copy Discord", function()
    pcall(setclipboard, DISCORD)
    toast("Invite copied.")
end, 2)

themeRow = cycleRow(pCfg, nil, "Theme", "theme", {
    "Gold", "Gold+", "Void", "Mint", "Bloodrave", "Hacker",
}, 3, function(_, i) applyTheme(i) end)

local hudToggle = toggleRow(pCfg, 17, "HUD Overlay", "hud", 4, function(v)
    hud.Visible = v
end)

hudHide.MouseButton1Click:Connect(function()
    hudToggle.set(false, true, true)
end)

actionRow(pCfg, 18, "Rejoin", rejoin, 5)
actionRow(pCfg, 19, "Unload", function()
    if hub and hub.unload then pcall(hub.unload) end
    gui:Destroy()
end, 6)

for name, t in pairs(tabs) do
    t.btn.MouseButton1Click:Connect(function() showPage(name) end)
end

closeBtn.MouseButton1Click:Connect(function()
    card.Visible = false
    bubble.Visible = true
end)
bubble.MouseButton1Click:Connect(function()
    card.Visible = true
    bubble.Visible = false
end)

local pressing, pressFrom, moved, wasDrag, grabOff, activeTouch = false, nil, 0, false, Vector2.zero, nil

head.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        pressing = true
        pressFrom = input.Position
        moved = 0
        wasDrag = false
        activeTouch = input.UserInputType == Enum.UserInputType.Touch and input or nil
        grabOff = Vector2.new(input.Position.X - card.AbsolutePosition.X, input.Position.Y - card.AbsolutePosition.Y)
    end
end)

UIS.InputChanged:Connect(function(input)
    if not pressing then return end
    local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
    local isTouch = input.UserInputType == Enum.UserInputType.Touch and activeTouch ~= nil and input == activeTouch
    if not isMouse and not isTouch then return end

    moved = (input.Position - pressFrom).Magnitude
    if not wasDrag and moved > 22 then
        wasDrag = true
        grabOff = Vector2.new(input.Position.X - card.AbsolutePosition.X, input.Position.Y - card.AbsolutePosition.Y)
    end
    if wasDrag then
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        local sz = card.AbsoluteSize
        card.Position = UDim2.fromOffset(
            math.clamp(input.Position.X - grabOff.X, 0, math.max(vp.X - sz.X, 0)),
            math.clamp(input.Position.Y - grabOff.Y, 0, math.max(vp.Y - sz.Y, 0))
        )
    end
end)

UIS.InputEnded:Connect(function(input)
    if not pressing then return end
    local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
    local isTouch = input.UserInputType == Enum.UserInputType.Touch and activeTouch ~= nil and input == activeTouch
    if not isMouse and not isTouch then return end
    pressing = false
    activeTouch = nil
end)

showPage("Aim")

pcall(function()
    if isfile(TFILE) then
        local saved = tonumber(readfile(TFILE))
        if saved and THEMES[saved] then
            applyTheme(saved, true)
        end
    end
end)

toast("Snipe For Animals · v" .. VERSION)
print("[EgoHub/sfa] loaded, place " .. tostring(game.PlaceId))

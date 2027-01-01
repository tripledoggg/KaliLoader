local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Extra/uilibrary2.lua"))();

if (getgenv().execute) then
    return;
end;

getgenv().execute = true;

local SCRIPT_URL = "https://raw.githubusercontent.com/tripledoggg/KaliLoader/refs/heads/main/Scripts/ScarySpelling.lua";

-- variables
local marketplace_service = game:GetService("MarketplaceService");
local replicated_storage = game:GetService("ReplicatedStorage");
local run_service = game:GetService("RunService");
local players = game:GetService("Players");
local TeleportService = game:GetService("TeleportService");
local HttpService = game:GetService("HttpService");
local local_player = players.LocalPlayer;
local MarketplaceService = game:GetService("MarketplaceService")

local gamename = "Scary Spelling";
pcall(function()
	gamename = MarketplaceService:GetProductInfo(game.PlaceId).Name
end)

-- default settings
local DEFAULTS = {
    auto_type = true;
    auto_enter = true;
    typo_chance = 0; -- percent, 0-100
    smart_delay = {
        enabled = true;
        delay = {0.04, 0.16};
    };
    type_delay = {1.4, 2};
    enter_delay = 0.1;
    typo_fix_delay = {0.1, 0.3};
};

getgenv().settings = {
    auto_type = DEFAULTS.auto_type;
    auto_enter = DEFAULTS.auto_enter;
    typo_chance = DEFAULTS.typo_chance;
    smart_delay = {
        enabled = DEFAULTS.smart_delay.enabled;
        delay = { DEFAULTS.smart_delay.delay[1], DEFAULTS.smart_delay.delay[2] };
    };
    type_delay = { DEFAULTS.type_delay[1], DEFAULTS.type_delay[2] };
    enter_delay = DEFAULTS.enter_delay;
    typo_fix_delay = { DEFAULTS.typo_fix_delay[1], DEFAULTS.typo_fix_delay[2] };
};

-- typing spot
local SPOT_X = -1;
local SPOT_Z = -0.3249998092651367;
local SPOT_EPSILON = 0.001;

-- script variables
local backspace_code = 0x08;

local vk_codes = {
    a = 0x41, b = 0x42, c = 0x43, d = 0x44, e = 0x45, f = 0x46, g = 0x47, h = 0x48, i = 0x49,
    j = 0x4A, k = 0x4B, l = 0x4C, m = 0x4D, n = 0x4E, o = 0x4F, p = 0x50, q = 0x51, r = 0x52,
    s = 0x53, t = 0x54, u = 0x55, v = 0x56, w = 0x57, x = 0x58, y = 0x59, z = 0x5A,
    [" "] = 0x20,
    ["0"] = 0x30, ["1"] = 0x31, ["2"] = 0x32, ["3"] = 0x33, ["4"] = 0x34,
    ["5"] = 0x35, ["6"] = 0x36, ["7"] = 0x37, ["8"] = 0x38, ["9"] = 0x39,
    [";"] = 0xBA,
    [","] = 0xBC,
    ["."] = 0xBE,
    ["/"] = 0xBF,
    ["["] = 0xDB,
    ["]"] = 0xDD,
};

-- qwerty rows, left to right, for horizontal neighbours only
local keyboard_rows = {
    {"q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]"},
    {"a", "s", "d", "f", "g", "h", "j", "k", "l", ";"},
    {"z", "x", "c", "v", "b", "n", "m", ",", ".", "/"},
};

local typo_neighbors = {};
for _, row in ipairs(keyboard_rows) do
    for i, key in ipairs(row) do
        local list = {};
        if (row[i - 1]) then table.insert(list, row[i - 1]) end;
        if (row[i + 1]) then table.insert(list, row[i + 1]) end;
        typo_neighbors[key] = list;
    end;
end;

local main_remote = replicated_storage.Events.GameEvent;
local current_word;
local type_token = 0;

-- functions
local remove_number = function(word)
    return word:gsub("%s?%(%d+%)", ""); -- remove the number shit (yes I stole this)
end;

-- known wrong spellings in the sound names -> the word that should actually be typed
local word_corrections = {
    ["genuis"] = "genius";
	["hydroeletric"] = "hydroelectric";
	["yt"] = "youtube";
	["uncostutional"] = "unconstitutional";
	["golfish"] = "goldfish";
};

local fix_word = function(word)
    word = remove_number(word);
    local corrected = word_corrections[word:lower()];
    if (corrected) then
        return corrected;
    end;
    return word;
end;

local random_delay = function(min, max)
    return min + math.random() * (max - min);
end;

local get_smart_delay = function()
    local delay = getgenv().settings.smart_delay.delay;
    return random_delay(delay[1], delay[2]);
end;

local key_tap = function(key_code)
    keypress(key_code);
    keyrelease(key_code);
end;

local key_pause = function()
    if (getgenv().settings.smart_delay.enabled) then
        task.wait(get_smart_delay());
    end;
end;

local get_player_position = function()
    local character = local_player.Character;
    if (not character) then return nil end;
    local root = character:FindFirstChild("HumanoidRootPart");
    if (root) then
        return root.Position;
    end;
    local ok, pivot = pcall(function()
        return character:GetPivot().Position;
    end);
    if (ok) then return pivot end;
    return nil;
end;

local is_at_typing_spot = function()
    local pos = get_player_position();
    if (not pos) then return false end;
    return math.abs(pos.X - SPOT_X) <= SPOT_EPSILON
        and math.abs(pos.Z - SPOT_Z) <= SPOT_EPSILON;
end;

local get_typo_char = function(char)
    local neighbors = typo_neighbors[char];
    if (not neighbors or #neighbors == 0) then return nil end;

    -- only keep neighbours we actually have a key code for
    local possible = {};
    for _, n in ipairs(neighbors) do
        if (vk_codes[n]) then
            table.insert(possible, n);
        end;
    end;
    if (#possible == 0) then return nil end;

    return possible[math.random(1, #possible)];
end;

local cancel_typing = function()
    type_token = type_token + 1;
end;

local input_word = function(word, force)
    if (not word or word == "") then return end;
    if ((not force) and (not getgenv().settings.auto_type)) then return end;
    if (not is_at_typing_spot()) then
        print("not at typing spot, skipping");
        return;
    end;

    type_token = type_token + 1;
    local token = type_token;

    -- delay before typing
    local type_delay = getgenv().settings.type_delay;
    task.wait(random_delay(type_delay[1], type_delay[2]));

    if (token ~= type_token) then return end;
    if ((not force) and (not getgenv().settings.auto_type)) then return end;
    if (not is_at_typing_spot()) then return end;

    print("word inputted", word);
    for i = 1, #word do
        if (token ~= type_token) then return end;
        if ((not force) and (not getgenv().settings.auto_type)) then return end;
        if (not is_at_typing_spot()) then return end;

        local char = word:sub(i, i);
        local lower = char:lower();
        local key_code = vk_codes[lower];
        if (key_code) then
            local typo_chance = getgenv().settings.typo_chance or 0;
            local typo_char = nil;
            if (typo_chance > 0 and math.random() * 100 < typo_chance) then
                typo_char = get_typo_char(lower);
            end;

            if (typo_char) then
                -- wrong neighbouring key, wait, backspace, then the correct key
                key_tap(vk_codes[typo_char]);

                local fix_delay = getgenv().settings.typo_fix_delay;
                task.wait(random_delay(fix_delay[1], fix_delay[2]));

                if (token ~= type_token) then return end;
                if ((not force) and (not getgenv().settings.auto_type)) then return end;
                if (not is_at_typing_spot()) then return end;

                key_tap(backspace_code);
                key_pause();
            end;

            key_tap(key_code);
        end;
        key_pause();
    end;

    -- delay before pressing enter
    local enter_delay = getgenv().settings.enter_delay;
    if (enter_delay and enter_delay > 0) then
        task.wait(enter_delay);
    end;

    if (token ~= type_token) then return end;
    if ((not force) and (not getgenv().settings.auto_type)) then return end;
    if (not is_at_typing_spot()) then return end;

    if (getgenv().settings.auto_enter) then
        key_tap(0x0D);
    end;
end;

-- config system
local CONFIG_FOLDER = "EgosHub_AutoTyper";
local AUTOLOAD_FILE = CONFIG_FOLDER .. "/autoload.json";

local function ensure_folder()
    if isfolder and not isfolder(CONFIG_FOLDER) then
        pcall(makefolder, CONFIG_FOLDER);
    end;
end;

local function config_path(name)
    return CONFIG_FOLDER .. "/" .. name .. ".json";
end;

local function list_configs()
    ensure_folder();
    local names = {};
    if listfiles then
        local ok, files = pcall(listfiles, CONFIG_FOLDER);
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local base = string.match(f, "([^/\\]+)%.json$");
                if base and base ~= "autoload" then
                    table.insert(names, base);
                end;
            end;
        end;
    end;
    table.sort(names);
    return names;
end;

local function snapshot_config()
    local s = getgenv().settings;
    return {
        auto_type = s.auto_type,
        auto_enter = s.auto_enter,
        typo_chance = s.typo_chance,
        smart_delay_enabled = s.smart_delay.enabled,
        smart_delay = { s.smart_delay.delay[1], s.smart_delay.delay[2] },
        type_delay = { s.type_delay[1], s.type_delay[2] },
        enter_delay = s.enter_delay,
        typo_fix_delay = { s.typo_fix_delay[1], s.typo_fix_delay[2] },
    };
end;

local function apply_config(cfg, ui)
    if type(cfg) ~= "table" then return end;
    local s = getgenv().settings;

    if cfg.auto_type ~= nil then s.auto_type = cfg.auto_type == true end;
    if cfg.auto_enter ~= nil then s.auto_enter = cfg.auto_enter == true end;
    if cfg.typo_chance ~= nil then s.typo_chance = tonumber(cfg.typo_chance) or s.typo_chance end;
    if cfg.smart_delay_enabled ~= nil then s.smart_delay.enabled = cfg.smart_delay_enabled == true end;
    if type(cfg.smart_delay) == "table" then
        s.smart_delay.delay = {
            tonumber(cfg.smart_delay[1]) or s.smart_delay.delay[1],
            tonumber(cfg.smart_delay[2]) or s.smart_delay.delay[2],
        };
    end;
    if type(cfg.type_delay) == "table" then
        s.type_delay = {
            tonumber(cfg.type_delay[1]) or s.type_delay[1],
            tonumber(cfg.type_delay[2]) or s.type_delay[2],
        };
    end;
    if cfg.enter_delay ~= nil then s.enter_delay = tonumber(cfg.enter_delay) or s.enter_delay end;
    if type(cfg.typo_fix_delay) == "table" then
        s.typo_fix_delay = {
            tonumber(cfg.typo_fix_delay[1]) or s.typo_fix_delay[1],
            tonumber(cfg.typo_fix_delay[2]) or s.typo_fix_delay[2],
        };
    end;

    if ui then
        local F = ui.Flags;
        if F.AutoType then F.AutoType:Set(s.auto_type, true) end;
        if F.AutoEnter then F.AutoEnter:Set(s.auto_enter, true) end;
        if F.SmartDelay then F.SmartDelay:Set(s.smart_delay.enabled, true) end;
        if F.TypingSpeed then F.TypingSpeed:Set(s.smart_delay.delay, true) end;
        if F.DelayBeforeTyping then F.DelayBeforeTyping:Set(s.type_delay, true) end;
        if F.DelayBeforeEnter then F.DelayBeforeEnter:Set(s.enter_delay, true) end;
        if F.TypoChance then F.TypoChance:Set(s.typo_chance, true) end;
        if F.TypoFixDelay then F.TypoFixDelay:Set(s.typo_fix_delay, true) end;
    end;
end;

local function save_config(name)
    if not name or name == "" then return false, "Empty name" end;
    name = string.gsub(name, "[^%w%-%_ ]", "");
    if name == "" then return false, "Invalid name" end;
    ensure_folder();
    local data = HttpService:JSONEncode(snapshot_config());
    if writefile then
        local ok, err = pcall(writefile, config_path(name), data);
        return ok, err;
    end;
    return false, "writefile unavailable";
end;

local function load_config(name)
    if not name or name == "" then return nil, "Empty name" end;
    if not readfile then return nil, "readfile unavailable" end;
    local path = config_path(name);
    if isfile and not isfile(path) then return nil, "Not found" end;
    local ok, raw = pcall(readfile, path);
    if not ok then return nil, tostring(raw) end;
    local ok2, cfg = pcall(function() return HttpService:JSONDecode(raw) end);
    if not ok2 then return nil, "Invalid JSON" end;
    return cfg;
end;

local function delete_config(name)
    if not name or name == "" then return false end;
    if delfile then return pcall(delfile, config_path(name)) end;
    return false;
end;

local function read_autoload()
    ensure_folder();
    if not readfile then return { enabled = false, name = "" } end;
    if isfile and not isfile(AUTOLOAD_FILE) then return { enabled = false, name = "" } end;
    local ok, raw = pcall(readfile, AUTOLOAD_FILE);
    if not ok then return { enabled = false, name = "" } end;
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end);
    if not ok2 or type(data) ~= "table" then return { enabled = false, name = "" } end;
    return { enabled = data.enabled == true, name = tostring(data.name or "") };
end;

local function write_autoload(enabled, name)
    ensure_folder();
    if not writefile then return false end;
    local payload = HttpService:JSONEncode({ enabled = enabled == true, name = tostring(name or "") });
    return pcall(writefile, AUTOLOAD_FILE, payload);
end;

local function queue_script_rerun()
    local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport);
    if not q then return false end;
    local source = getgenv().AutoTyperScriptSource;
    local url = getgenv().AutoTyperScriptURL or SCRIPT_URL;
    if type(source) == "string" and #source > 80 then
        return pcall(q, source);
    end;
    if type(url) == "string" and url ~= "" then
        return pcall(q, string.format('loadstring(game:HttpGet(%q))()', url));
    end;
    return false;
end;

local function server_hop()
    queue_script_rerun();
    local placeId, jobId = game.PlaceId, game.JobId;
    local cursor, servers = "", {};
    for _ = 1, 5 do
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
            placeId, cursor ~= "" and ("&cursor=" .. cursor) or ""
        );
        local ok, body = pcall(function() return game:HttpGet(url) end);
        if not ok or not body then break end;
        local ok2, data = pcall(function() return HttpService:JSONDecode(body) end);
        if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then break end;
        for _, s in ipairs(data.data) do
            if s.id and s.id ~= jobId and (s.playing or 0) < (s.maxPlayers or 1) then
                table.insert(servers, s.id);
            end;
        end;
        if data.nextPageCursor then cursor = data.nextPageCursor else break end;
        if #servers >= 5 then break end;
    end;
    if #servers == 0 then
        pcall(function() TeleportService:Teleport(placeId, local_player) end);
        return false, "No other servers found";
    end;
    local target = servers[math.random(1, #servers)];
    return pcall(function()
        TeleportService:TeleportToPlaceInstance(placeId, target, local_player);
    end);
end;

-- ui stuff
local Window = Lumen:CreateWindow({
    Title = "Ego Hub",
    SubTitle = gamename,
    Keybind = Enum.KeyCode.LeftControl,
});

local Main = Window:AddTab("Auto Typer", "rbxassetid://7733960981");
local MiscTab = Window:AddTab("Misc", "rbxassetid://7734055921");

local Auto = Main:AddSection("Auto Type");
local Timing = Main:AddSection("Timing");
local Typos = Main:AddSection("Typos");
local Manual = Main:AddSection("Manual");

Auto:AddToggle("AutoType", {
    Name = "Auto Type",
    Description = "Automatically type the detected word",
    Default = DEFAULTS.auto_type,
    Callback = function(on)
        getgenv().settings.auto_type = on;
        if (not on) then
            cancel_typing();
        end;
    end,
});

Auto:AddToggle("AutoEnter", {
    Name = "Auto Enter",
    Description = "Press Enter after typing the word",
    Default = DEFAULTS.auto_enter,
    Callback = function(on)
        getgenv().settings.auto_enter = on;
    end,
});

local word_label = Auto:AddLabel("Current word: —");

Timing:AddToggle("SmartDelay", {
    Name = "Smart Delay",
    Description = "Delay between each key press",
    Default = DEFAULTS.smart_delay.enabled,
    Callback = function(on)
        getgenv().settings.smart_delay.enabled = on;
    end,
});

Timing:AddRangeSlider("TypingSpeed", {
    Name = "Typing Speed",
    Description = "Min / max delay between each key (lower = faster)",
    Min = 0,
    Max = 1,
    Default = { DEFAULTS.smart_delay.delay[1], DEFAULTS.smart_delay.delay[2] },
    Increment = 0.01,
    MinGap = 0,
    Suffix = "s",
    Callback = function(low, high)
        getgenv().settings.smart_delay.delay = {low, high};
    end,
});

Timing:AddRangeSlider("DelayBeforeTyping", {
    Name = "Delay Before Typing",
    Description = "Min / max wait before typing starts",
    Min = 0,
    Max = 5,
    Default = { DEFAULTS.type_delay[1], DEFAULTS.type_delay[2] },
    Increment = 0.05,
    MinGap = 0,
    Suffix = "s",
    Callback = function(low, high)
        getgenv().settings.type_delay = {low, high};
    end,
});

Timing:AddSlider("DelayBeforeEnter", {
    Name = "Delay Before Enter",
    Description = "Wait after the last key before pressing Enter",
    Min = 0,
    Max = 3,
    Default = DEFAULTS.enter_delay,
    Increment = 0.05,
    Suffix = "s",
    Callback = function(v)
        getgenv().settings.enter_delay = v;
    end,
});

Typos:AddSlider("TypoChance", {
    Name = "Typo Chance",
    Description = "Chance per letter to mistype a neighboring key (auto-fixed)",
    Min = 0,
    Max = 100,
    Default = DEFAULTS.typo_chance,
    Increment = 1,
    Suffix = "%",
    Callback = function(v)
        getgenv().settings.typo_chance = v;
    end,
});

Typos:AddRangeSlider("TypoFixDelay", {
    Name = "Typo Fix Delay",
    Description = "Min / max wait after a typo before Backspace + correct key",
    Min = 0,
    Max = 2,
    Default = { DEFAULTS.typo_fix_delay[1], DEFAULTS.typo_fix_delay[2] },
    Increment = 0.01,
    MinGap = 0,
    Suffix = "s",
    Callback = function(low, high)
        getgenv().settings.typo_fix_delay = {low, high};
    end,
});

Manual:AddButton({
    Name = "Type Current Word",
    Description = "Type the last detected word again",
    ButtonText = "Type",
    Callback = function()
        if (current_word and current_word ~= "") then
            task.spawn(function()
                input_word(current_word, true);
            end);
        end;
    end,
});

-- misc tab
local cfgSec = MiscTab:AddSection("Configs");
local savedAutoload = read_autoload();
local configNameInput = cfgSec:AddInput("ConfigName", {
    Name = "Config Name", Placeholder = "my config…", Default = "",
});

local function current_config_name()
    local fromList = Window.Flags.ConfigList and Window.Flags.ConfigList.Value;
    if type(fromList) == "string" and fromList ~= "" then return fromList end;
    if type(savedAutoload.name) == "string" and savedAutoload.name ~= "" then return savedAutoload.name end;
    local typed = configNameInput and configNameInput:Get();
    if type(typed) == "string" then
        typed = string.gsub(typed, "^%s+", ""):gsub("%s+$", "");
        if typed ~= "" then return typed end;
    end;
    return "";
end;

local function persist_autoload(enabled, name)
    if name == nil or name == "" then name = current_config_name() end;
    if (name == nil or name == "") and type(savedAutoload.name) == "string" then name = savedAutoload.name end;
    enabled = enabled == true;
    name = tostring(name or "");
    write_autoload(enabled, name);
    savedAutoload.enabled = enabled;
    savedAutoload.name = name;
    return enabled, name;
end;

local configDropdown;
local function refresh_config_list(selectName)
    local names = list_configs();
    if configDropdown and configDropdown.Refresh then
        configDropdown:Refresh(names);
        if selectName and selectName ~= "" then configDropdown:Set(selectName, true) end;
    end;
end;

configDropdown = cfgSec:AddDropdown("ConfigList", {
    Name = "Saved Configs",
    Items = list_configs(),
    Default = (savedAutoload.name ~= "" and savedAutoload.name) or nil,
    AllowNone = true,
    Callback = function(value)
        if savedAutoload.enabled and type(value) == "string" and value ~= "" then
            persist_autoload(true, value);
        end;
    end,
});

cfgSec:AddToggle("AutoloadEnabled", {
    Name = "Autoload Config",
    Description = "Load the selected config automatically when the script starts",
    Default = savedAutoload.enabled == true,
    Callback = function(on)
        local _, savedName = persist_autoload(on, current_config_name());
        if on then
            if savedName == "" then
                Window:Notify({ Title = "Configs", Message = "Autoload on, but no config selected — pick one and press Set", Type = "Warning", Duration = 4 });
            else
                Window:Notify({ Title = "Configs", Message = "Will autoload \"" .. savedName .. "\"", Type = "Info", Duration = 2 });
            end;
        end;
    end,
});

cfgSec:AddButton({
    Name = "Set Autoload Config", Description = "Use the currently selected config for autoload",
    ButtonText = "Set",
    Callback = function()
        local name = current_config_name();
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Select or type a config name first", Type = "Warning" });
            return;
        end;
        if Window.Flags.AutoloadEnabled then Window.Flags.AutoloadEnabled:Set(true, true) end;
        persist_autoload(true, name);
        Window:Notify({ Title = "Configs", Message = "Autoload set to \"" .. name .. "\"", Type = "Success" });
    end,
});

cfgSec:AddButton({
    Name = "Save Config", ButtonText = "Save",
    Callback = function()
        local name = (configNameInput and configNameInput:Get()) or "";
        name = string.gsub(tostring(name), "^%s+", ""):gsub("%s+$", "");
        if name == "" then name = current_config_name() end;
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Enter a config name first", Type = "Warning" });
            return;
        end;
        local ok, err = save_config(name);
        if ok then
            refresh_config_list(name);
            if savedAutoload.enabled then persist_autoload(true, name) end;
            Window:Notify({ Title = "Configs", Message = "Saved \"" .. name .. "\"", Type = "Success" });
        else
            Window:Notify({ Title = "Configs", Message = "Save failed: " .. tostring(err), Type = "Error" });
        end;
    end,
});

cfgSec:AddButton({
    Name = "Load Config", ButtonText = "Load",
    Callback = function()
        local name = current_config_name();
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Select a config first", Type = "Warning" });
            return;
        end;
        local cfg, err = load_config(name);
        if not cfg then
            Window:Notify({ Title = "Configs", Message = "Load failed: " .. tostring(err), Type = "Error" });
            return;
        end;
        apply_config(cfg, Window);
        Window:Notify({ Title = "Configs", Message = "Loaded \"" .. name .. "\"", Type = "Success" });
    end,
});

cfgSec:AddButton({
    Name = "Delete Config", ButtonText = "Delete",
    Callback = function()
        local name = current_config_name();
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Select a config first", Type = "Warning" });
            return;
        end;
        if delete_config(name) then
            if savedAutoload.name == name then
                persist_autoload(false, "");
                if Window.Flags.AutoloadEnabled then Window.Flags.AutoloadEnabled:Set(false, true) end;
            end;
            refresh_config_list();
            Window:Notify({ Title = "Configs", Message = "Deleted \"" .. name .. "\"", Type = "Success" });
        else
            Window:Notify({ Title = "Configs", Message = "Delete failed", Type = "Error" });
        end;
    end,
});

cfgSec:AddButton({
    Name = "Reset to Defaults", ButtonText = "Reset",
    Callback = function()
        apply_config({
            auto_type = DEFAULTS.auto_type,
            auto_enter = DEFAULTS.auto_enter,
            typo_chance = DEFAULTS.typo_chance,
            smart_delay_enabled = DEFAULTS.smart_delay.enabled,
            smart_delay = { DEFAULTS.smart_delay.delay[1], DEFAULTS.smart_delay.delay[2] },
            type_delay = { DEFAULTS.type_delay[1], DEFAULTS.type_delay[2] },
            enter_delay = DEFAULTS.enter_delay,
            typo_fix_delay = { DEFAULTS.typo_fix_delay[1], DEFAULTS.typo_fix_delay[2] },
        }, Window);
        Window:Notify({ Title = "Configs", Message = "Reset to defaults", Type = "Success" });
    end,
});

local srvSec = MiscTab:AddSection("Server");
srvSec:AddButton({
    Name = "Rejoin Server", ButtonText = "Rejoin",
    Callback = function()
        local queued = queue_script_rerun();
        Window:Notify({ Title = "Server", Message = queued and "Rejoining (script queued)…" or "Rejoining…", Type = "Info", Duration = 2 });
        task.defer(function()
            local ok, err = pcall(function()
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, local_player);
            end);
            if not ok then
                Window:Notify({ Title = "Server", Message = "Rejoin failed: " .. tostring(err), Type = "Error" });
            end;
        end);
    end,
});
srvSec:AddButton({
    Name = "Server Hop", ButtonText = "Hop",
    Callback = function()
        Window:Notify({ Title = "Server", Message = "Finding a server (script queued)…", Type = "Info", Duration = 2 });
        task.spawn(function()
            local ok, err = server_hop();
            if not ok then
                Window:Notify({ Title = "Server", Message = tostring(err or "Hop failed"), Type = "Warning" });
            end;
        end);
    end,
});

local scriptSec = MiscTab:AddSection("Script");
scriptSec:AddButton({
    Name = "Unload Script", ButtonText = "Unload",
    Callback = function()
        Window:Destroy();
    end,
});

-- autoload config on start
task.defer(function()
    local al = read_autoload();
    if al.enabled then
        if al.name == "" then
            Window:Notify({ Title = "Configs", Message = "Autoload is on but no config name is set", Type = "Warning", Duration = 4 });
        else
            local cfg, err = load_config(al.name);
            if cfg then
                apply_config(cfg, Window);
                Window:Notify({ Title = "Configs", Message = "Autoloaded \"" .. al.name .. "\"", Type = "Success", Duration = 3 });
            else
                Window:Notify({ Title = "Configs", Message = "Autoload failed for \"" .. al.name .. "\": " .. tostring(err), Type = "Error", Duration = 5 });
            end;
        end;
    end;
end);

-- connection (get word)
local sound_connection = game.DescendantAdded:Connect(function(v)
    if (v:IsA("Sound")) then
        local id = string.match(v.SoundId, "%d+");
        if (id and not v.Parent) then
            -- variables
            local sound_info = marketplace_service:GetProductInfo(id);
            local correct_one, _ = pcall(function()
                v.Parent = workspace;
            end);

            -- check
            if (correct_one) then
                local sound_length = v.TimeLength;
                v.Volume = 0;
                v:Destroy();
                current_word = fix_word(sound_info.Name);
                word_label:Set("Current word: " .. current_word);
                if (not getgenv().settings.auto_type) then return end;
                task.wait(sound_length);
                if (not getgenv().settings.auto_type) then return end;
                if (not is_at_typing_spot()) then return end;
                input_word(current_word);
            end;
        end;
    end;
end);

-- clean up when the window is closed so the script can be executed again
local destroy_window = Window.Destroy;
function Window:Destroy()
    getgenv().execute = false;
    cancel_typing();
    if (sound_connection) then
        sound_connection:Disconnect();
        sound_connection = nil;
    end;
    destroy_window(self);
end;

Window:Notify({
    Title = "Ego Hub",
    Message = "Loaded · " .. tostring(gamename) .. " · LeftControl to hide",
    Type = "Success",
    Duration = 4,
});

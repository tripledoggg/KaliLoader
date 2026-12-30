-- Cracked by discord.gg/3rxn8MKdHw
-- may have issues you need to fix yourself
local Games = {
	[10773025436] = { Free = "c041bf50cbd06e8a", Premium = "11db5ca6d4d7663d" }, -- Link Start
	[10770730129] = { Free = "b2cbe3cd87b8def8", Premium = "9bc286809629b226" }, -- Ragdoll Soccer
	[5750914919] = { Free = "ec23ea177f147c0d", Premium = "baecca3ebdb12179" }, -- Fisch
	[10769832216] = { Free = "748f9b849bba4156", Premium = "c480b7c62079f9c8" }, -- Slap Volleyball!
	[4127666953] = { Free = "01f5b933c856e651", Premium = "ad7a6ef05dcbc23e" }, -- Demon Hunter
	[10779272649] = { Free = "3d064e9e2e47a70c", Premium = "a8e9b9b5ee655f5c" }, -- Ninja Civilization
	[10771959469] = { Free = "9ee629898471504b", Premium = "4eeefb0af032c53f" }, -- CALAMITY
	[10766075166] = { Free = "6e87df79fa1756f8", Premium = "a5a976c0ae10150a" }, -- Ascendia Online
	[10773435967] = { Free = "7ad6393c1b0f3cb5", Premium = "dd94a19def770593" }, -- Shinobi Origins
	[9936837729] = { Free = "feb9222f7d3537a7", Premium = "603f987f1a67b0b8" }, -- Animon
	[1663370770] = { Free = "09e0f4ba341f59a9", Premium = "e21bfa7c7bd8f2a7" }, -- Mighty Omega
	[2655311011] = { Free = "c0c6d8344a8c545f", Premium = "651d579447916c9d" }, -- Anime Dimensions
	[10712893823] = { Free = "fc3671df91e99e47", Premium = "c1c557c8b678c450" }, -- RENPŌ
	[9926275858] = { Free = "f57352cea86fa27d", Premium = "50a396b7657513e8" }, -- Grimwilds
	[10792666023] = { Free = "51e1ee175beca3b5", Premium = "cef4454b40117116" }, -- Kaiju Impact: Godzilla x Kong Titan Brawler
	[10772791089] = { Free = "e3d636adbbd54aea", Premium = "8c5aa04c311a6d01" }, -- Anime Power 2
	[10787169938] = { Free = "cbf981ab8ee4af88", Premium = "d26ee4410b7c142b" }, -- Jujutsu Civilization
	[10772052800] = { Free = "e45ca479a047e82f", Premium = "80f2a054bec75082" }, -- Lift for Loot
	[10774769300] = { Free = "86b59ea4a1849643", Premium = "c2d142b39f42356b" }, -- River Hunter
	[10772623146] = { Free = "1637c7f87fd8591b", Premium = "1a8df7f52b94c03b" }, -- Heaven Incremental
	[8570876289] = { Free = "9a001307528424b1", Premium = "87652c13f0b58e88" }, -- UNTITLED RPG
}

local Rejected = {
	invalid_key = "doesn't exist",
	key_expired = "has expired",
	key_blacklisted = "is blocked",
	invalid_fingerprint = "is linked to another PC",
}

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Player = game:GetService("Players").LocalPlayer
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local Scripts = Games[game.GameId]
local Key, Problem
-- Cracked  by discord.gg/3rxn8MKdHw
local function Report()
	task.spawn(pcall, function()
		(request or http_request)({
			Url = "https://xenohub.dev/api/run",
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({
				game = game.GameId,
				user = Player.UserId,
				key = Key or nil,
				problem = Problem,
				executor = identifyexecutor and identifyexecutor() or nil,
			}),
		})
	end)
end
-- Cracked by discord.gg/3rxn8MKdHw
if not Scripts then
	Report()
	return Player:Kick("Xeno Hub doesn't support this game. See xenohub.dev/games")
end

local AnswerFile = "xenohub/stop-discord-join.txt"
local Answer = isfile and isfile(AnswerFile) and readfile(AnswerFile)

local function AskDiscord()
	local Callback = Instance.new("BindableFunction")

	Callback.OnInvoke = function(Button)
		if not isfolder("xenohub") then
			makefolder("xenohub")
		end

		writefile(AnswerFile, Button)
	end

	StarterGui:SetCore("SendNotification", {
		Title = "Xeno Hub",
		Text = "Would you like the script to stop auto joining Discord?",
		Duration = 120,
		Button1 = "Yes",
		Button2 = "No",
		Callback = Callback,
	})
end
-- Cracked by discord.gg/3rxn8MKdHw
local function JoinDiscord()
	local Success, Response = pcall(request or http_request, {
		Url = "http://127.0.0.1:6463/rpc?v=1",
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json", Origin = "https://discord.com" },
		Body = HttpService:JSONEncode({
			cmd = "INVITE_BROWSER",
			args = { code = "3rxn8MKdHw" },
			nonce = HttpService:GenerateGUID(false),
		}),
	})

	if not Success or Response.StatusCode ~= 200 then
		setclipboard("https://discord.gg/3rxn8MKdHw")
	end
end

if not Answer then
	task.spawn(pcall, AskDiscord)
end

if Answer ~= "Yes" then
	task.spawn(pcall, JoinDiscord)
end

Key = getgenv().script_key
-- Cracked by  discord.gg/3rxn8MKdHw
if not Key or Key == "" or Key == "trail" or Key == "trial" then
	local Read, Saved = pcall(function()
		return HttpService:JSONDecode(readfile("xenohub/key.json")).key
	end)

	Key = Read and Saved
end
-- Cracked      .      by discord.gg/3rxn8MKdHw
if Key then
	local Checked, Status
-- Cracked by discord.gg/3rxn8MKdHw
	-- right after a rejoin the internet may be away for a moment; any clear answer about the key ends this
	for Try = 1, 5 do
		Checked, Status = pcall(function()
			local Response = (request or http_request)({
				Url = "https://api.polsec.net/sdk/check",
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = HttpService:JSONEncode({ script_id = Scripts.Free, key = Key }),
			})

			return HttpService:JSONDecode(Response.Body).status
		end)

		if Checked and (Status == "key_valid" or Rejected[Status or ""]) or Try == 5 then
			break
		end

		task.wait(3)
	end

	if not Checked or Status ~= "key_valid" then
		local Reason = Checked and Rejected[Status or ""] or "couldn't be checked"

		Problem = Checked and Rejected[Status or ""] and Status or "key_check_failed"
		Key = nil
		task.spawn(pcall, StarterGui.SetCore, StarterGui, "SendNotification", {
			Title = "Xeno Hub",
			Text = "Your key " .. Reason .. ". Starting the free version.",
			Duration = 15,
		})
	end
end
-- Cracked by discord.gg/3rxn8MKdHw
script_key = Key or "trail"
getgenv().script_key = script_key

local Id = Key and Scripts.Premium or Scripts.Free
local Success, Source = pcall(game.HttpGet, game, "https://api.polsec.net/loader/a5db25e959814cb6/" .. Id)
local Script = Success and loadstring(Source)

if not Script then
	Problem = "load_failed"
	Report()
	return Player:Kick("Xeno Hub couldn't load. Try again in a minute.")
end

Report()
Script()

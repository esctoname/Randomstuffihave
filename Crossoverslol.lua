-- Place in StarterPlayer > StarterPlayerScripts as a LocalScript

local Players = game:GetService("Players")

local speaker = Players.LocalPlayer

-- Default configuration
local DEFAULT_TARGET = "all" -- "all", player username/display name, partial match, or ""
local DEFAULT_DISTANCE = 3
local DEFAULT_DELAY = 0

local bringT = {}
local allMode = false
local isBringingActive = false
local playerAddedConn = nil
local isInitializing = true

-- Runtime state controlled by UI
local dropdownTarget = DEFAULT_TARGET ~= "" and DEFAULT_TARGET or "all"
local customTarget = ""
local currentDistance = DEFAULT_DISTANCE
local currentDelay = DEFAULT_DELAY
local autoAddJoiners = true

local function safeNotify(title, content, duration)
	pcall(function()
		if Rayfield and Rayfield.Notify then
			Rayfield:Notify({
				Title = tostring(title or "Notice"),
				Content = tostring(content or ""),
				Duration = tonumber(duration) or 2.5,
			})
		end
	end)
end

local function getActiveTargetInput()
	if type(customTarget) == "string" and customTarget ~= "" then
		return customTarget
	end
	if type(dropdownTarget) == "string" and dropdownTarget ~= "" then
		return dropdownTarget
	end
	return "all"
end

local function getRoot(char)
	if not char then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("UpperTorso")
end

local function isInBringList(name)
	for _, v in ipairs(bringT) do
		if v == name then
			return true
		end
	end
	return false
end

local function removeFromBringList(name)
	for i = #bringT, 1, -1 do
		if bringT[i] == name then
			table.remove(bringT, i)
		end
	end
end

local function findMatchingPlayers(query)
	if type(query) ~= "string" or query == "" then
		return {}
	end

	local lowerQuery = string.lower(query)
	local matches = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= speaker then
			if string.lower(plr.Name) == lowerQuery or string.lower(plr.DisplayName) == lowerQuery then
				table.insert(matches, plr)
			end
		end
	end

	if #matches > 0 then
		return matches
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= speaker then
			if string.find(string.lower(plr.Name), lowerQuery, 1, true)
				or string.find(string.lower(plr.DisplayName), lowerQuery, 1, true)
			then
				table.insert(matches, plr)
			end
		end
	end

	return matches
end

local function getTargets(rawArg)
	if type(rawArg) ~= "string" or rawArg == "" then
		return {}
	end

	if string.lower(rawArg) == "all" then
		local allTargets = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= speaker then
				table.insert(allTargets, plr)
			end
		end
		return allTargets
	end

	return findMatchingPlayers(rawArg)
end

local function startBringForPlayer(plrName, distanceOverride, delayOverride)
	if type(plrName) ~= "string" or plrName == "" or (speaker and plrName == speaker.Name) then
		return
	end

	if isInBringList(plrName) then
		return
	end

	table.insert(bringT, plrName)

	task.spawn(function()
		while isInBringList(plrName) do
			local plr = Players:FindFirstChild(plrName)
			if plr then
				local targetRoot = getRoot(plr.Character)
				local speakerRoot = speaker and getRoot(speaker.Character)

				local dist = tonumber(distanceOverride) or currentDistance
				local del = math.max(0, tonumber(delayOverride) or currentDelay)

				if targetRoot and speakerRoot then
					pcall(function()
						targetRoot.CFrame = speakerRoot.CFrame * CFrame.new(0, 1, -dist)
					end)
				end

				task.wait(del)
			else
				removeFromBringList(plrName)
				break
			end
		end
	end)
end

local function ensurePlayerAddedListener()
	if playerAddedConn then
		return
	end

	playerAddedConn = Players.PlayerAdded:Connect(function(newPlr)
		if not allMode or not autoAddJoiners or newPlr == speaker then
			return
		end

		if not newPlr.Character then
			newPlr.CharacterAdded:Wait()
		end

		local startTime = os.clock()
		while allMode and autoAddJoiners and newPlr.Parent and not getRoot(newPlr.Character) and (os.clock() - startTime) < 10 do
			task.wait(0.1)
		end

		if allMode and autoAddJoiners and newPlr.Parent then
			startBringForPlayer(newPlr.Name)
		end
	end)
end

local function runOrbitBring(targetArg, distanceArg, delayArg)
	if type(targetArg) ~= "string" or targetArg == "" then
		return
	end

	local isAllWildcard = string.lower(targetArg) == "all"
	local targets = getTargets(targetArg)
	if not isAllWildcard and #targets == 0 then
		return
	end

	if distanceArg ~= nil and tonumber(distanceArg) then
		currentDistance = tonumber(distanceArg)
	end
	if delayArg ~= nil and tonumber(delayArg) then
		currentDelay = math.max(0, tonumber(delayArg))
	end

	isBringingActive = true

	if isAllWildcard then
		allMode = autoAddJoiners
		if autoAddJoiners then
			ensurePlayerAddedListener()
		end
	end

	for _, plr in ipairs(targets) do
		startBringForPlayer(plr.Name, distanceArg, delayArg)
	end
end

local function runUnorbitBring(targetArg)
	if not targetArg or targetArg == "" or (type(targetArg) == "string" and string.lower(targetArg) == "all") then
		allMode = false
		isBringingActive = false
		table.clear(bringT)
		return
	end

	local targets = getTargets(targetArg)
	for _, plr in ipairs(targets) do
		removeFromBringList(plr.Name)
	end

	if #bringT == 0 then
		isBringingActive = false
	end
end

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "OrbitBring Controller",
	Icon = 0,
	LoadingTitle = "OrbitBring UI",
	LoadingSubtitle = "StarterPlayerScripts Standalone",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = false,
		FolderName = "OrbitBringConfig",
		FileName = "Settings",
	},
	KeySystem = false,
})

local MainTab = Window:CreateTab("Main", 4483362458)
local SettingsTab = Window:CreateTab("Settings", 4483362458)

local function getPlayerChoices()
	local choices = { "all" }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= speaker then
			table.insert(choices, plr.Name)
		end
	end
	return choices
end

local PlayerDropdown = MainTab:CreateDropdown({
	Name = "Target Player / Mode",
	Options = getPlayerChoices(),
	CurrentOption = { "all" },
	MultipleOptions = false,
	Flag = "OrbitBringTargetDropdown",
	Callback = function(Options)
		pcall(function()
			if type(Options) == "table" and type(Options[1]) == "string" then
				dropdownTarget = Options[1]
			elseif type(Options) == "string" then
				dropdownTarget = Options
			end
		end)
	end,
})

local function refreshDropdownSafe()
	if not PlayerDropdown then
		return
	end
	pcall(function()
		PlayerDropdown:Refresh(getPlayerChoices())
	end)
end

MainTab:CreateInput({
	Name = "Custom Target Override (Username, DisplayName, Partial, or 'all')",
	CurrentValue = "",
	PlaceholderText = "Leave blank to use dropdown",
	RemoveTextAfterFocusLost = false,
	Flag = "OrbitBringCustomTarget",
	Callback = function(Text)
		pcall(function()
			customTarget = type(Text) == "string" and Text or ""
		end)
	end,
})

MainTab:CreateButton({
	Name = "Refresh Player List",
	Callback = function()
		pcall(function()
			refreshDropdownSafe()
			safeNotify("Player List Updated", "Refreshed available target players.", 2.5)
		end)
	end,
})

MainTab:CreateButton({
	Name = "Start OrbitBring",
	Callback = function()
		pcall(function()
			local targetToUse = getActiveTargetInput()
			runOrbitBring(targetToUse, currentDistance, currentDelay)
			safeNotify(
				"OrbitBring Started",
				"Target: " .. targetToUse .. " | Dist: " .. tostring(currentDistance) .. " | Delay: " .. tostring(currentDelay),
				3
			)
		end)
	end,
})

MainTab:CreateButton({
	Name = "Stop Selected Target",
	Callback = function()
		pcall(function()
			local targetToStop = getActiveTargetInput()
			runUnorbitBring(targetToStop)
			safeNotify("OrbitBring Stopped", "Stopped target: " .. targetToStop, 2.5)
		end)
	end,
})

MainTab:CreateButton({
	Name = "Stop All Targets",
	Callback = function()
		pcall(function()
			runUnorbitBring("all")
			safeNotify("All Targets Stopped", "Cleared active bring list and auto-add.", 2.5)
		end)
	end,
})

-- Settings Tab
SettingsTab:CreateSlider({
	Name = "Bring Distance (Studs)",
	Range = { 0, 50 },
	Increment = 0.5,
	Suffix = "studs",
	CurrentValue = DEFAULT_DISTANCE,
	Flag = "OrbitBringDistance",
	Callback = function(Value)
		pcall(function()
			local num = tonumber(Value)
			if num then
				currentDistance = num
			end
		end)
	end,
})

SettingsTab:CreateSlider({
	Name = "Loop Delay (Seconds)",
	Range = { 0, 5 },
	Increment = 0.05,
	Suffix = "s",
	CurrentValue = DEFAULT_DELAY,
	Flag = "OrbitBringDelay",
	Callback = function(Value)
		pcall(function()
			local num = tonumber(Value)
			if num then
				currentDelay = math.max(0, num)
			end
		end)
	end,
})

SettingsTab:CreateToggle({
	Name = "Auto-Add New Joiners ('all' mode)",
	CurrentValue = true,
	Flag = "OrbitBringAutoAdd",
	Callback = function(Value)
		pcall(function()
			autoAddJoiners = Value == true
			if allMode then
				allMode = autoAddJoiners
				if autoAddJoiners then
					ensurePlayerAddedListener()
				end
			end
		end)
	end,
})

SettingsTab:CreateInput({
	Name = "Startup Default Target",
	CurrentValue = DEFAULT_TARGET,
	PlaceholderText = "'all', name, or blank for none",
	RemoveTextAfterFocusLost = false,
	Flag = "OrbitBringDefaultTarget",
	Callback = function(Text)
		pcall(function()
			DEFAULT_TARGET = type(Text) == "string" and Text or ""
		end)
	end,
})

Players.PlayerAdded:Connect(function()
	refreshDropdownSafe()
end)

Players.PlayerRemoving:Connect(function()
	refreshDropdownSafe()
end)

isInitializing = false

if DEFAULT_TARGET ~= "" then
	runOrbitBring(DEFAULT_TARGET, currentDistance, currentDelay)
end

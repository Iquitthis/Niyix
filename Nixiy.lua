-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Module table.
local Nixiy = { detached = false }

-- Services.
local playersService = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
local tweenService = game:GetService("TweenService")
local httpService = game:GetService("HttpService")
local coreGui = game:GetService("CoreGui")

-- Player.
local localPlayer = playersService.LocalPlayer

-- Constants.
local VERSION = "0.4.1"
local FOLDER = "Nixiy"
local CONFIG_PATH = FOLDER .. "/config.json"
local WINDOW_WIDTH = 700
local WINDOW_HEIGHT = 420
local SIDEBAR_WIDTH = 132

-- The game's own protocol: the block key, the M1 gap, how long a click is held and how long block waits after one.
local BLOCK_KEY = Enum.KeyCode.F
local PRESS = { Goal = "KeyPress", Key = BLOCK_KEY }
local RELEASE = { Goal = "KeyRelease", Key = BLOCK_KEY }
local M1_GAP = 0.12
local M1_HOLD = 0.06
local M1_RESUME = 0.26

-- Shove M1: the shove animation, how much the enemy must face us (the
-- cosine of the angle), how long before the same enemy is answered again, how long a shove is followed, and how
-- often the fighters in the folder are matched against the ones listened to.
local SHOVE_ID = 10471336737
local SHOVE_AIM = 0
local SHOVE_COOLDOWN = 0.6
local SHOVE_LIFE = 1.5
local SHOVE_SYNC = 1

-- A shove lunges. Seconds from our M1 going out to its hit being judged (the wind-up, read off the logs) and the
-- farthest a lunge is counted as covering.
local SHOVE_LAND = 0.185
local SHOVE_LUNGE = 12

-- A shove that has only just started has not picked up speed, so measured speed says nothing yet. For this long it
-- counts as closing this many studs by the time our M1 is judged (read off the logs: 4 studs in the first 190ms).
local SHOVE_YOUNG = 0.25
local SHOVE_STEP = 4

-- Consecutive Block: the animation and the marker of a set of consecutive punches, how much the enemy must face us, how
-- far past the zone it may go before block is let go of, the longest a block is held, and how far ahead the enemy and
-- we are looked at (a lunge covers the zone's edge before block, which takes half our ping to arrive, can).
local CONSEC_ID = 10466974800
local CONSEC_MARKER = "Consecutive Punches"
local CONSEC_AIM = 0
local CONSEC_LEAVE = 6
local CONSEC_MAX = 6
local CONSEC_LEAD = 0.15
local CONSEC_SCAN = 20

-- Auto Block: the marker of an M1, the animations of the M1 uppercut, the markers of every move that is not an M1
-- (Saitama's Uppercut is one of them), the animations that are never an M1, how long an uppercut waits to see
-- whether it is the move, how far ahead an enemy is judged, and how soon one swing is counted again.
local M1_MARKER = "M1ing"
local UPPERCUT_IDS = { "10503381238", "13379003796" }
local MOVE_MARKERS = {
	"Shove", "Normal Punch", "Uppercut", "Consecutive Punches", "Machine Gun Blows", "Bullet Barrage", "Flowing Water",
	"Lethal Whirlwind Stream", "Hunter's Grasp", "Doom Dive", "Crowd Buster", "Hammer Heel", "Binding Cloth", "Jet Dive",
	"Blitz Shot", "Ignition Burst", "Flash Strike", "Scatter", "Explosive Shuriken", "Homerun", "Beatdown", "Four Ball",
	"Quick Slice", "Atmos Cleave", "Pinpoint Cut", "Crushing Pull", "Windstorm Fury", "Stone Coffin", "Expulsive Push",
	"GoPush", "Vanishing Kick", "Whirlwind Drop", "Head First", "Weboom", "Plasma Cannon", "Trinity Tear", "Twin Burst",
	"TornadoBind",
}
local NEVER_M1_IDS = { "10480793962", "10480796021", "10479335397", "10491993682", "10471336737", "10471478869" }
local UPPERCUT_CONFIRM = 0.05

-- Auto Block keeps watching a swing that began out of reach for this long, counts an enemy as in reach this many
-- studs past the edge of the range (a swing lunges), and blocks an animation nothing has learned yet when it looks
-- like an M1: an action animation that only just began, that is not a loop, and that is turned at us.
local FLAT3 = Vector3.new(1, 0, 1)
local SWING_WATCH = 0.45
local REACH_MARGIN = 1.5
local GUESS_AIM = -0.35
local GUESS_LENGTH = 1.5
local GUESS_AGE = 0.2

-- BDC M1: a move, then a back dash out of it. The back dash is its animation, or a burst of speed away from us against
-- the way the enemy faces when the animation was cut. It counts when it starts while the move is going or within
-- BDC_WINDOW after it, and the other order counts too: a back dash first and the move right after it. The M1 goes out on
-- the frame it is recognised once the enemy is inside Reach counting the ground the back dash covers before the click
-- lands: a whole ping ahead (the animation is half a ping old, the click needs half a ping), at the speed back dashes
-- were measured at, and no further than what is left of the dash. Each player's misses teach it to lead them further,
-- and their hits to relax. One cancel is answered once, and an M1 the gap turned down is retried for BDC_LIFE.
local BACK_ID = "10491993682"
local BDC_WINDOW = 0.4
local BDC_LIFE = 0.5
local BDC_COOLDOWN = 0.6
local BDC_LEAD = 0.05
local BDC_AWAY = 20
local BDC_BURST = 34
local BDC_SLOW = 20
local BDC_SLOW_WINDOW = 0.3
local BDC_RETRY = 0.25
local BDC_AIM = 0.2
local BDC_MOVE = 0.5
local BDC_NEAR = 45
local BDC_SPEED = 60
local BDC_DASH = 0.45
local BDC_PEAK_WINDOW = 0.6
local BDC_LEARN_AFTER = 0.55
local BDC_BONUS_STEP = 0.015
local BDC_BONUS_RELAX = 0.004
local BDC_BONUS_MAX = 0.12
local BLOCK_ID = "10471478869"

-- The markers the game puts on a character that is dashing.
local PREDICT_MARKERS = { InDash = true, dodgevelocity = true, SideDash = true }
local BLOCK_AHEAD = 0.12
local SWING_GAP = 0.15
local LEARN_WINDOW = 0.6

-- Colors.
local COLORS = {
	bg = Color3.fromRGB(10, 10, 10),
	bar = Color3.fromRGB(34, 34, 34),
	card = Color3.fromRGB(30, 30, 30),
	field = Color3.fromRGB(52, 52, 52),
	line = Color3.fromRGB(255, 255, 255),
	ink = Color3.fromRGB(240, 240, 240),
	text = Color3.fromRGB(228, 228, 228),
	dim = Color3.fromRGB(144, 144, 144),
	accent = Color3.fromRGB(215, 215, 215),
	dark = Color3.fromRGB(16, 16, 16),
}

-- Settings: the defaults, and the range of each slider.
local DEFAULTS = {
	shoveM1 = false,
	keyShoveM1 = "None",
	shoveDelay = 0,
	shoveRange = 8,
	shoveZone = false,
	consecBlock = false,
	keyConsecBlock = "None",
	consecChance = 100,
	consecRange = 6,
	consecZone = false,
	sideM1 = false,
	keySideM1 = "None",
	closeMode = true,
	closeRange = 12,
	closeDelay = 0,
	farMode = true,
	farRange = 30,
	farDelay = 0,
	bdcM1 = false,
	keyBdcM1 = "None",
	bdcReach = 15,
	bdcLearn = true,
	autoBlock = false,
	keyAutoBlock = "None",
	autoM1 = true,
	dashPredict = true,
	predictRange = 28,
	blockRange = 12,
	blockHold = 250,
	learnedM1 = "",
	timingLog = false,
	whitelistFriends = false,
	whitelist = "",
	keyMenu = "RightShift",
}

local RANGES = {
	shoveDelay = { 0, 100 },
	shoveRange = { 0, 12 },
	consecChance = { 0, 100 },
	consecRange = { 0, 12 },
	closeRange = { 3, 40 },
	closeDelay = { 0, 300 },
	farRange = { 10, 60 },
	farDelay = { 0, 300 },
	blockRange = { 5, 20 },
	blockHold = { 100, 500 },
	predictRange = { 8, 40 },
	bdcReach = { 4, 30 },
}

local Settings = {}
for key, value in pairs(DEFAULTS) do
	Settings[key] = value
end

-- State.
local connections = {}
local Config = { loaded = false, closed = false, dirty = false }
local Log = { lines = {} }
local Gui = { tabs = {}, refreshers = {}, orders = {} }

-- Previous run: let go of it first.
if shared.Nixiy then
	pcall(shared.Nixiy.detach)
end

---Keep a connection so detach can let go of it.
---@param signal RBXScriptSignal
---@param callback function
---@return RBXScriptConnection
local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

---The key a name stands for, or nil.
---@param name string
---@return Enum.KeyCode?
local function keyOf(name)
	if name == "None" then
		return nil
	end

	local ok, code = pcall(function()
		return Enum.KeyCode[name]
	end)

	return ok and code or nil
end

-- Config.

---Whether a value fits what a setting expects.
---@param key string
---@param value any
---@return boolean
local function fits(key, value)
	if type(value) ~= type(DEFAULTS[key]) then
		return false
	end

	if type(value) == "number" then
		local range = RANGES[key]
		return value == value and (not range or (value >= range[1] and value <= range[2]))
	end

	if string.sub(key, 1, 3) == "key" then
		return value == "None" or keyOf(value) ~= nil
	end

	return true
end

---Load the saved settings over the defaults. A value that does not fit keeps its default.
function Config.load()
	if not (isfile and readfile) or not isfile(CONFIG_PATH) then
		Config.loaded = true
		return
	end

	local ok, data = pcall(function()
		return httpService:JSONDecode(readfile(CONFIG_PATH))
	end)

	if ok and type(data) == "table" then
		for key in pairs(DEFAULTS) do
			if fits(key, data[key]) then
				Settings[key] = data[key]
			end
		end

		-- The whitelist is user ids and commas; anything else in it is dropped, the ids stay.
		Settings.whitelist = string.sub((string.gsub(Settings.whitelist, "[^%d,]", "")), 1, 4000)
	end

	Config.loaded = true
end

---Write the settings.
function Config.save()
	if not (writefile and isfolder and makefolder) or not Config.loaded or Config.closed then
		return
	end

	Config.dirty = false
	pcall(function()
		if not isfolder(FOLDER) then
			makefolder(FOLDER)
		end

		writefile(CONFIG_PATH, httpService:JSONEncode(Settings))
	end)
end

---Save a moment from now, so dragging a slider writes once.
function Config.queueSave()
	if Config.dirty then
		return
	end

	Config.dirty = true
	task.delay(0.6, Config.save)
end

-- Log.

---Add a line to the timing log.
---@param line string
function Log.add(line)
	table.insert(Log.lines, line)
	if #Log.lines > 300 then
		table.remove(Log.lines, 1)
	end

	if Log.onChange then
		Log.onChange()
	end
end

-- Game.

---The remote the game listens to, on our own character.
---@return RemoteEvent?
local function getCommunicate()
	local character = localPlayer.Character
	return character and character:FindFirstChild("Communicate")
end

---Fire the remote.
---@param payload table
---@return boolean
local function send(payload)
	local communicate = getCommunicate()
	if not communicate then
		return false
	end

	communicate:FireServer(payload)
	return true
end

---Where we stand, or nil while there is no character.
---@return Vector3?
local function getSelf()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

---@param names table
---@return table
local function setOf(names)
	local set = {}
	for _, name in ipairs(names) do
		set[name] = true
	end

	return set
end

-- What the game puts into a character while it does something. Nothing is answered while we are in one of the first
-- states or the enemy is in one of the second, and no M1 goes out at an enemy in one of the last.
local IGNORE_LOCAL = setOf({ "Counter", "HunterCounter", "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Ragdoll", "Freeze", "BarrageBind" })
local IGNORE_ENEMY = setOf({ "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Freeze" })
local IGNORE_M1 = setOf({ "Counter", "AbsoluteImmortal", "AtomicCounter", "HunterCounter", "UpFrames", "Ragdoll", "ForceField", "CanBringUp" })

local DOWN_STATES = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Dead] = true,
}

---Whether we are knocked down or dead, and so cannot act.
---@return boolean
local function selfDown()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end

	local ok, state = pcall(humanoid.GetState, humanoid)
	return ok and DOWN_STATES[state] == true
end

---Whether a model has a child with one of these names.
---@param model Instance
---@param set table
---@return boolean
local function hasChild(model, set)
	for _, child in ipairs(model:GetChildren()) do
		if set[child.Name] then
			return true
		end
	end

	return false
end

---Whether we can answer this enemy at all right now: neither of us is in a state that makes it pointless.
---@param record table
---@return boolean
local function answerable(record)
	local character = localPlayer.Character
	if not character or selfDown() or hasChild(character, IGNORE_LOCAL) then
		return false
	end

	return record.root.Parent ~= nil and record.humanoid.Health > 0 and not hasChild(record.model, IGNORE_ENEMY)
end

---Whether an M1 can land on this enemy.
---@param record table
---@return boolean
local function canM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then
		return false
	end

	return not hasChild(record.model, IGNORE_M1)
end

-- M1.
local M1 = { nextAt = 0 }

---Send an M1. The game ignores one while block is up, so block is let go of first whenever the player may be holding
---it (the key is down, or this is a touch screen), and picked up again after the swing if the key is still down.
---@param hold number
---@return boolean sent False when the gap after the last M1 has not passed, or we cannot act.
local function sendM1(hold)
	local now = os.clock()
	if now < M1.nextAt or not getCommunicate() or selfDown() then
		return false
	end

	M1.nextAt = now + math.max(M1_GAP, hold + 0.02)
	local blocking = userInputService:IsKeyDown(BLOCK_KEY)
	if blocking or userInputService.TouchEnabled then
		send(RELEASE)
	end

	send({ Goal = "LeftClick", Mobile = true })
	task.delay(hold, function()
		send({ Goal = "LeftClickRelease", Mobile = true })
	end)

	if blocking then
		task.delay(M1_RESUME, function()
			if userInputService:IsKeyDown(BLOCK_KEY) and not userInputService:GetFocusedTextBox() then
				send(PRESS)
			end
		end)
	end

	return true
end

---The round trip to the server in seconds, or 0 when it cannot be read.
---@return number
local function pingSeconds()
	local ok, ms = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)

	return ok and type(ms) == "number" and math.clamp(ms, 0, 400) / 1000 or 0
end

-- Shove M1 keeps its state here, so the enemy listeners below can reach it.
local Shove = { list = {}, traces = {} }
local Consec = { list = {} }
local SideDash = { pending = {}, traces = {} }
shared.NixiyBdc = shared.NixiyBdc or { speed = BDC_SPEED, players = {} }
local BdcM1 = { pending = {}, memory = shared.NixiyBdc, pingDeviation = 0 }
local AutoBlock = { token = 0, holding = false, releaseAt = 0, watching = setmetatable({}, { __mode = "k" }) }

-- Enemies: every fighter in the Live folder except us.
local Enemies = { byModel = {} }

-- Whitelist.

-- Players the features ignore. The manual choices are kept in the settings as a list of user ids; friends are ignored
-- on top of that while the friend check is on. An ignored player is simply not listened to, so no feature reacts to
-- them, and listening starts again the moment they are taken off.
local Whitelist = { friends = {}, asked = {}, redraw = nil }

---The player behind a fighter model, when there is one.
---@param model Instance
---@return Player?
function Whitelist.playerOf(model)
	local player = playersService:GetPlayerFromCharacter(model)
	if player then
		return player
	end

	local named = playersService:FindFirstChild(model.Name)
	return named and named:IsA("Player") and named or nil
end

---Whether this player is on the manual list.
---@param player Player
---@return boolean
function Whitelist.manual(player)
	return string.find("," .. Settings.whitelist .. ",", "," .. player.UserId .. ",", 1, true) ~= nil
end

---Whether the features ignore this player.
---@param player Player
---@return boolean
function Whitelist.has(player)
	return Whitelist.manual(player) or (Settings.whitelistFriends and Whitelist.friends[player.UserId] == true)
end

---Whether the features ignore the player behind this model.
---@param model Instance
---@return boolean
function Whitelist.hasModel(model)
	local player = Whitelist.playerOf(model)
	return player ~= nil and player ~= localPlayer and Whitelist.has(player)
end

---The manual list with a player put on or taken off, as the text the setting keeps.
---@param player Player
---@param on boolean
---@return string
function Whitelist.listFor(player, on)
	local ids = {}
	for id in string.gmatch(Settings.whitelist, "%d+") do
		ids[tonumber(id)] = true
	end

	ids[player.UserId] = on or nil

	local list = {}
	for id in pairs(ids) do
		table.insert(list, string.format("%d", id))
	end

	table.sort(list)
	return table.concat(list, ",")
end

---Redraw the list after the ignored players change.
function Whitelist.apply()
	-- A friend check can answer after detach.
	if Nixiy.detached then
		return
	end

	local live = Enemies.live
	if live then
		for _, child in ipairs(live:GetChildren()) do
			if child:IsA("Model") then
				if Whitelist.hasModel(child) then
					Enemies.remove(child)
				else
					Enemies.add(child)
				end
			end
		end
	end

	if Whitelist.redraw then
		Whitelist.redraw()
	end
end

---Ask once whether a player is a friend, without holding anything up. The answer is applied when it is in.
---@param player Player
function Whitelist.checkFriend(player)
	local id = player.UserId
	if player == localPlayer or Whitelist.asked[id] then
		return
	end

	Whitelist.asked[id] = true
	task.spawn(function()
		local ok, friend = pcall(function()
			return localPlayer:IsFriendsWith(id)
		end)

		if not ok then
			Whitelist.asked[id] = nil
		elseif friend then
			Whitelist.friends[id] = true
			Whitelist.apply()
		end
	end)
end

---Start following who is in the server.
function Whitelist.start()
	for _, player in ipairs(playersService:GetPlayers()) do
		Whitelist.checkFriend(player)
	end

	connect(playersService.PlayerAdded, function(player)
		Whitelist.checkFriend(player)
		if Whitelist.redraw then
			Whitelist.redraw()
		end
	end)

	-- The player is still counted while this fires, so the list is drawn a moment later.
	connect(playersService.PlayerRemoving, function()
		task.defer(function()
			if Whitelist.redraw then
				Whitelist.redraw()
			end
		end)
	end)
end


---Listen to a fighter's animations through one source: the animator when it has one, else the humanoid, which repeats
---the animator's events, so listening to both would answer twice. A listener on another source is let go of.
---@param record table
---@param source Instance
function Enemies.listen(record, source)
	if record.listener then
		record.listener:Disconnect()
	end

	record.source = source
	record.listener = source.AnimationPlayed:Connect(function(track)
		Nixiy.guard("animation", Shove.onTrack, record, track)
		Nixiy.guard("animation", Consec.onTrack, record, track)
		Nixiy.guard("animation", SideDash.onTrack, record, track)
		Nixiy.guard("animation", AutoBlock.onTrack, record, track)
		Nixiy.guard("animation", AutoBlock.onDashTrack, record, track)
		Nixiy.guard("animation", BdcM1.onTrack, record, track)
	end)
	table.insert(record.connections, record.listener)
end

---Make sure a fighter is listened to through the source it has now: its animator can appear or be replaced after
---it was added.
---@param record table
function Enemies.refresh(record)
	if not record.ready or not record.humanoid.Parent then
		return
	end

	local source = record.humanoid:FindFirstChildOfClass("Animator") or record.humanoid
	if source ~= record.source then
		Enemies.listen(record, source)
	end
end

---Connect one fighter's listeners. Yields while its parts arrive.
---@param model Instance
---@param record table
function Enemies.setup(model, record)
	local humanoid = model:WaitForChild("Humanoid", 5)
	local root = model:WaitForChild("HumanoidRootPart", 5)

	-- Removed, or removed and added again, while waiting: this record no longer owns the model.
	if Enemies.byModel[model] ~= record then
		return
	end

	if not humanoid or not root then
		Enemies.remove(model)
		return
	end

	record.humanoid = humanoid
	record.root = root

	Enemies.listen(record, humanoid:FindFirstChildOfClass("Animator") or humanoid)

	-- The marker comes after the animation, so it only catches a shove the animation did not announce.
	table.insert(record.connections, model.DescendantAdded:Connect(function(instance)
		Nixiy.guard("marker", BdcM1.onMarker, record, instance)
		if instance.Name == "Shove" then
			Nixiy.guard("marker", Shove.onMarker, record, instance)
		elseif instance.Name == "SideDash" then
			Nixiy.guard("marker", SideDash.onMarker, record, instance)
			Nixiy.guard("marker", AutoBlock.predict, record, "marker", 0)
		elseif instance.Name == CONSEC_MARKER then
			Nixiy.guard("marker", Consec.see, record, nil, instance, "marker")
		elseif instance.Name == M1_MARKER then
			Nixiy.guard("marker", AutoBlock.onMarker, record, instance)
		elseif AutoBlock.predictMarker(instance.Name) then
			Nixiy.guard("marker", AutoBlock.predict, record, "marker", 0)
		end
	end))

	table.insert(record.connections, humanoid.Died:Connect(function()
		record.alive = false
	end))
	record.ready = true
	record.alive = humanoid.Health > 0
end

---Match the fighters in the folder against the ones listened to: one missed, or one whose model was replaced, is
---picked up here.
---@param now number
function Enemies.sync(now)
	local live = Enemies.live
	if not live or now - (Enemies.syncAt or 0) < SHOVE_SYNC then
		return
	end

	Enemies.syncAt = now
	for _, model in ipairs(live:GetChildren()) do
		if not Enemies.byModel[model] then
			Enemies.add(model)
		end
	end

	for model, record in pairs(Enemies.byModel) do
		if model.Parent ~= live then
			Enemies.remove(model)
		else
			Enemies.refresh(record)
		end
	end
end

---Start listening to a fighter.
---@param model Instance
function Enemies.add(model)
	if Nixiy.detached or Enemies.byModel[model] or not model:IsA("Model") or model == localPlayer.Character or Whitelist.hasModel(model) then
		return
	end

	local record = { model = model, alive = true, ready = false, connections = {}, shoveDone = setmetatable({}, { __mode = "k" }) }
	Enemies.byModel[model] = record
	task.spawn(function()
		local ok, message = pcall(Enemies.setup, model, record)
		if not ok then
			warn("Nixiy: enemy setup failed: " .. tostring(message))
			Enemies.remove(model)
		end
	end)
end

---Stop listening to a fighter.
---@param model Instance
function Enemies.remove(model)
	local record = Enemies.byModel[model]
	if not record then
		return
	end

	record.alive = false
	Enemies.byModel[model] = nil
	for _, connection in ipairs(record.connections) do
		connection:Disconnect()
	end

	table.clear(record.connections)
end

---Watch the folder the fighters stand in.
function Enemies.start()
	task.spawn(function()
		local live = workspace:WaitForChild("Live", 15)
		if not live or Nixiy.detached then
			return
		end

		Enemies.live = live
		for _, model in ipairs(live:GetChildren()) do
			Enemies.add(model)
		end

		connect(live.ChildAdded, Enemies.add)
		connect(live.ChildRemoved, Enemies.remove)
	end)
end

---Run a callback, and say so when it fails instead of stopping the script.
---@param name string
---@param callback function
function Nixiy.guard(name, callback, ...)
	local ok, message = pcall(callback, ...)
	if not ok then
		warn("Nixiy: " .. name .. " failed: " .. tostring(message))
	end

	return ok
end

-- Shove M1. An enemy's shove is answered with an M1 that cuts it off. Detection does not rest on an event: each
-- frame the animations and the marker of every enemy in reach are read as they are, and the events (the animation
-- played, the marker added) only make the first look come sooner. The enemy has to be inside
-- the shove zone (the circle around us, as wide as the Zone range) and facing us, both judged again when the delay is up, and the click goes out through our own block.

---Whether a shove can be answered now: close enough, aimed our way, and neither of us in a state that makes it
---pointless. When it cannot, the second value says which of those it is, for the log.
---@param record table
---@param myPos Vector3
---@param age number How long the shove has been going.
---@return boolean, string?
local function shoveReady(record, myPos, age)
	local toMe = (myPos - record.root.Position) * Vector3.new(1, 0, 1)
	local reach = toMe.Magnitude

	-- Not inside the zone yet: a shove lunges at us, so it counts if it will be inside by the time our M1 is judged,
	-- which is the wind-up and the ping away. Waiting until it is inside is what made the answer late. A shove that has
	-- only just begun has no speed to measure, so it is given the step the logs show.
	if reach > Settings.shoveRange and toMe.Magnitude > 0.01 then
		local ahead = SHOVE_LAND + pingSeconds()
		local velocity = record.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local travel = math.clamp(velocity:Dot(toMe.Unit) * ahead, 0, SHOVE_LUNGE)
		if age < SHOVE_YOUNG then
			travel = math.max(travel, SHOVE_STEP)
		end

		reach = toMe.Magnitude - travel
	end

	if reach > Settings.shoveRange then
		return false, "range"
	end

	if toMe.Magnitude > 0.01 then
		local look = record.root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.01 and look.Unit:Dot(toMe.Unit) < SHOVE_AIM then
			return false, "aim"
		end
	end

	if not answerable(record) then
		return false, "state"
	end

	return true, nil
end

---An enemy played an animation. A shove is queued, once, whether or not it is in range yet.
---@param record table
---@param track AnimationTrack
function Shove.onTrack(record, track)
	if not Settings.shoveM1 or not record.ready or not record.alive then
		return
	end

	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if id ~= SHOVE_ID or record.shoveDone[track] then
		return
	end

	for _, item in ipairs(Shove.list) do
		if item.track == track then
			return
		end
	end

	local now = os.clock()
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then
		record.shoveDone[track] = true
		return
	end

	local item = { record = record, track = track, seenAt = now, via = "animation", dueAt = now + Settings.shoveDelay / 1000 }
	local myPos = getSelf()
	item.seenDistance = myPos and (record.root.Position - myPos).Magnitude or 0
	table.insert(Shove.list, item)
	if myPos and Settings.shoveDelay <= 0 then
		Shove.answer(now, myPos)
	end
end

---A shove marker is in the enemy: it appeared just now, or it is found there by the scan. It is followed for as long
---as it is there. If the animation already queued this shove, or this marker was answered, nothing happens.
---@param record table
---@param marker Instance
function Shove.onMarker(record, marker)
	if not Settings.shoveM1 or not record.ready or not record.alive or record.shoveDone[marker] then
		return
	end

	local now = os.clock()
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then
		record.shoveDone[marker] = true
		return
	end

	for _, item in ipairs(Shove.list) do
		if item.record == record then
			return
		end
	end

	local item = { record = record, marker = marker, seenAt = now, via = "marker", dueAt = now + Settings.shoveDelay / 1000 }
	local myPos = getSelf()
	item.seenDistance = myPos and (record.root.Position - myPos).Magnitude or 0
	table.insert(Shove.list, item)
	if myPos and Settings.shoveDelay <= 0 then
		Shove.answer(now, myPos)
	end
end

---Write what became of a shove M1: where the enemy was when the shove was seen and when we answered, when it first
---counted as ready (in range, aimed at us), when the M1 went out, and whether the shove was cut off.
---@param trace table
---@param result string
local function finishTrace(trace, result)
	local ok, ping = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)

	Log.add(string.format(
		"%s  shove/%s  d%.1f>d%.1f | ready +%.0fms%s | sent +%.0fms | %s | ping %.0fms",
		os.date("%H:%M:%S"),
		trace.via,
		trace.seenDistance,
		trace.distance,
		(trace.readyAt - trace.seenAt) * 1000,
		trace.why and (" (waited on " .. trace.why .. ")") or "",
		(trace.sentAt - trace.seenAt) * 1000,
		result,
		ok and type(ping) == "number" and ping or 0
	))
end

---Follow the shoves we answered until their animation ends: was the enemy's shove cut off, and did a hit land?
---@param now number
local function stepTraces(now)
	for index = #Shove.traces, 1, -1 do
		local trace = Shove.traces[index]
		local record, track = trace.record, trace.track
		if track and track.IsPlaying then
			trace.lastPosition = track.TimePosition
		end

		if record.alive and record.humanoid.Health < trace.health then
			trace.hit = true
			trace.health = record.humanoid.Health
		end

		local ended = (track and not track.IsPlaying) or now - trace.sentAt > 1
		if ended then
			local cut
			if not track then
				cut = "shove unknown"
			elseif trace.lastPosition and trace.lastPosition < track.Length - 0.06 then
				cut = string.format("cut at %.0f of %.0fms", trace.lastPosition * 1000, track.Length * 1000)
			else
				cut = "not cut"
			end

			table.remove(Shove.traces, index)
			finishTrace(trace, (trace.hit and "hit, " or "no hit, ") .. cut)
		end
	end
end

---Send the answers whose delay is up, look for shoves nothing announced, and follow the traces.
---@param now number
---@param myPos Vector3?
function Shove.step(now, myPos)
	if #Shove.traces > 0 then
		stepTraces(now)
	end

	if not Settings.shoveM1 then
		if #Shove.list > 0 then
			table.clear(Shove.list)
		end

		return
	end

	if not myPos then
		return
	end

	-- Persistent detection: nothing depends on an event arriving. Every frame, each enemy near enough has its playing
	-- animations listed and its character searched for the shove marker, so a shove is found whether its event fired
	-- or not, whether its marker came before we listened or after, and whichever of the two shows first.
	Enemies.sync(now)
	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and ((record.root.Position - myPos) * Vector3.new(1, 0, 1)).Magnitude <= Settings.shoveRange + SHOVE_LUNGE then
			for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
				Shove.onTrack(record, track)
			end

			local marker = record.model:FindFirstChild("Shove", true)
			if marker then
				Shove.onMarker(record, marker)
			end
		end
	end

	Shove.answer(now, myPos)
end

---Answer the shoves being followed whose delay is up and whose enemy is inside the zone.
---@param now number
---@param myPos Vector3
function Shove.answer(now, myPos)
	for index = #Shove.list, 1, -1 do
		local item = Shove.list[index]
		local record, track = item.record, item.track
		local gone = not record.alive or not record.root.Parent
		if track and not track.IsPlaying then
			gone = true
		elseif not track and not (item.marker and item.marker.Parent) then
			gone = true
		elseif now - item.seenAt > SHOVE_LIFE then
			gone = true
		elseif record.shoveAt and record.shoveAt >= item.seenAt then
			-- Another signal already answered this shove.
			gone = true
		end

		if gone then
			table.remove(Shove.list, index)
		else
			-- The delay counts from the moment the shove is seen, so a shove that only comes into range later is answered
			-- as soon as it does, with nothing added on top.
			local age = track and track.IsPlaying and track.TimePosition or now - item.seenAt
			local ready, why = shoveReady(record, myPos, age)
			if ready and not item.readyAt then
				item.readyAt = now
			elseif not ready and not item.readyAt and not item.why then
				item.why = why
			end

			if ready and now >= item.dueAt and canM1(record) then
				if sendM1(M1_HOLD) then
					record.shoveAt = now
					if track then
						record.shoveDone[track] = true
					end

					if item.marker then
						record.shoveDone[item.marker] = true
					end

					table.remove(Shove.list, index)
					if Settings.timingLog then
						table.insert(Shove.traces, {
							record = record,
							track = track,
							via = item.via,
							seenAt = item.seenAt,
							readyAt = item.readyAt or now,
							why = item.why,
							seenDistance = item.seenDistance,
							sentAt = os.clock(),
							distance = (record.root.Position - myPos).Magnitude,
							health = record.humanoid.Health,
						})
					end
				end
			end
		end
	end
end

---Forget everything a shove was about to do.
function Shove.reset()
	table.clear(Shove.list)
	table.clear(Shove.traces)
end

-- Consecutive Block. A set of consecutive punches is answered with block while it lasts: the chance is rolled once for the
-- whole set, block goes up the frame the enemy is inside the consecutive zone (the circle around us, as wide as its Zone
-- range) and facing us, and it is let go of on the very event that ends the set, so the next M1 is ours to throw. The
-- script never clicks for it.

---Whether an enemy is inside the consecutive zone, or will be within CONSEC_LEAD at the speeds we and it move, and
---facing us.
---@param record table
---@param myPos Vector3
---@return boolean
local function consecReady(record, myPos)
	local flat = Vector3.new(1, 0, 1)
	local character = localPlayer.Character
	local mine = character and character:FindFirstChild("HumanoidRootPart")
	local mySpeed = mine and mine.AssemblyLinearVelocity * flat or Vector3.zero
	local toMe = (myPos - record.root.Position) * flat
	local lead = math.clamp(pingSeconds() + 0.05, CONSEC_LEAD, 0.4)
	local ahead = (myPos + mySpeed * lead) - (record.root.Position + record.root.AssemblyLinearVelocity * flat * lead)
	if math.min(toMe.Magnitude, (ahead * flat).Magnitude) > Settings.consecRange then
		return false
	end

	if toMe.Magnitude > 0.01 then
		local look = record.root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.01 and look.Unit:Dot(toMe.Unit) < CONSEC_AIM then
			return false
		end
	end

	return answerable(record)
end

---Let go of block for a set that is over, and write what became of it.
---@param entry table
function Consec.finish(entry)
	if entry.finished then
		return
	end

	entry.finished = true
	local now = os.clock()
	local record = entry.record
	local held = entry.holding
	if held then
		entry.holding = false
		send(RELEASE)
	end

	if not Settings.timingLog then
		return
	end

	local ok, ping = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)

	ping = ok and type(ping) == "number" and ping or 0
	if not held then
		Log.add(string.format(
			"%s  consec/%s  d%.1f | never inside the zone (%d studs) or facing us | ping %.0fms",
			os.date("%H:%M:%S"),
			entry.via,
			entry.seenDistance,
			Settings.consecRange,
			ping
		))
		return
	end

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hurt = humanoid and humanoid.Health < entry.health
	Log.add(string.format(
		"%s  consec/%s  d%.1f>d%.1f | up +%.0fms | held %.0fms%s | %s | ping %.0fms",
		os.date("%H:%M:%S"),
		entry.via,
		entry.seenDistance,
		entry.pressDistance,
		(entry.pressedAt - entry.seenAt) * 1000,
		(now - entry.pressedAt) * 1000,
		(entry.track and string.format(" of %.0fms", entry.track.Length * 1000) or "")
			.. (entry.markerGoneAt and string.format(", marker gone +%.0fms", (entry.markerGoneAt - entry.seenAt) * 1000) or ""),
		hurt and "HURT while up" or "not hurt",
		ping
	))
end

---Listen for the animation of a set stopping, so block comes down on that very event.
---@param entry table
---@param track AnimationTrack
local function listenStop(entry, track)
	pcall(function()
		local connection
		connection = track.Stopped:Connect(function()
			connection:Disconnect()
			entry.over = true
			Consec.finish(entry)
			-- A track that has just stopped is still listed for a moment, so it is forgotten only after that.
			task.delay(0.5, function()
				entry.record.consecDone[track] = nil
			end)
		end)
	end)
end

---Judge a set for this frame. Returns true when it is over and block should be let go of.
---@param entry table
---@param now number
---@param myPos Vector3
---@return boolean
local function consecUpdate(entry, now, myPos)
	local record, track, marker = entry.record, entry.track, entry.marker
	if entry.over or not record.alive or not record.root.Parent or not Settings.consecBlock or now - entry.seenAt > CONSEC_MAX then
		return true
	end

	-- The animation stopped or began again, or with no animation the marker is gone: the punches are over.
	if track then
		local position = track.TimePosition
		if not track.IsPlaying or position + 0.03 < entry.lastPos then
			return true
		end

		entry.lastPos = position
	elseif not (marker and marker.Parent) then
		return true
	end

	local distance = ((record.root.Position - myPos) * Vector3.new(1, 0, 1)).Magnitude
	if entry.holding then
		return distance > Settings.consecRange + CONSEC_LEAVE
	end

	if consecReady(record, myPos) then
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		entry.holding = true
		entry.pressedAt = now
		entry.pressDistance = distance
		entry.health = humanoid and humanoid.Health or 0
		send(PRESS)
	end

	return false
end

---A set of consecutive punches is in progress: its animation is playing or its marker has appeared. The chance is
---rolled once for the set, and block goes up on this very call when the enemy is already inside the zone.
---@param record table
---@param track AnimationTrack?
---@param marker Instance?
---@param via string
function Consec.see(record, track, marker, via)
	if not Settings.consecBlock or not record.ready or not record.alive then
		return
	end

	record.consecDone = record.consecDone or setmetatable({}, { __mode = "k" })
	local key = track or marker
	if record.consecDone[key] or (track and not track.IsPlaying) then
		return
	end

	record.consecDone[key] = true
	for _, entry in ipairs(Consec.list) do
		if entry.record == record and not entry.finished then
			-- The marker came first: the animation now says when the set ends.
			if track and not entry.track then
				entry.track = track
				entry.lastPos = track.TimePosition
				listenStop(entry, track)
			end

			if marker and not entry.markerSeen then
				entry.markerSeen = true
				pcall(function()
					marker.AncestryChanged:Connect(function()
						if not marker.Parent then
							entry.markerGoneAt = os.clock()
						end
					end)
				end)
			end

			return
		end
	end

	if math.random(100) > math.clamp(Settings.consecChance, 0, 100) then
		return
	end

	local myPos = getSelf()
	local now = os.clock()
	local entry = {
		record = record,
		track = track,
		marker = marker,
		via = via,
		seenAt = now,
		lastPos = track and track.TimePosition or 0,
		seenDistance = myPos and ((record.root.Position - myPos) * Vector3.new(1, 0, 1)).Magnitude or 0,
		holding = false,
	}

	table.insert(Consec.list, entry)
	if track then
		listenStop(entry, track)
	end

	if marker then
		pcall(function()
			marker.AncestryChanged:Connect(function()
				if not marker.Parent then
					entry.markerGoneAt = os.clock()
				end
			end)
		end)
	end

	if myPos and consecUpdate(entry, now, myPos) then
		Consec.finish(entry)
	end
end

---An enemy played an animation.
---@param record table
---@param track AnimationTrack
function Consec.onTrack(record, track)
	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if id == CONSEC_ID then
		Consec.see(record, track, nil, "animation")
	end
end

---One frame: judge the sets being followed, and look for a set no event announced.
---@param now number
---@param myPos Vector3?
function Consec.step(now, myPos)
	local list = Consec.list
	for index = #list, 1, -1 do
		local entry = list[index]
		if entry.finished or not myPos or consecUpdate(entry, now, myPos) then
			table.remove(list, index)
			Consec.finish(entry)
		end
	end

	if not Settings.consecBlock or not myPos then
		return
	end

	local reach = Settings.consecRange + CONSEC_SCAN
	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and ((record.root.Position - myPos) * Vector3.new(1, 0, 1)).Magnitude <= reach then
			for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
				Consec.onTrack(record, track)
			end
		end
	end
end

---Let go of everything.
function Consec.reset()
	for index = #Consec.list, 1, -1 do
		Consec.finish(Consec.list[index])
		table.remove(Consec.list, index)
	end
end

-- Auto Block. It blocks an M1, and the uppercut that comes off an M1, and nothing else: not Saitama's Uppercut, not
-- a shove, not a dash. An M1 is found by what the swing is, never by how the enemy moves: the swing's animation the
-- frame it starts, or its M1ing marker, whichever comes first. Every swing that comes with the marker teaches the
-- script its animation, so from then on the animation alone is enough, and the marker is only the backup.

---The number in an animation's id.
---@param track AnimationTrack
---@return string?
local function trackId(track)
	local animation = track.Animation
	return animation and string.match(tostring(animation.AnimationId), "%d+") or nil
end

---Whether an id is in a list.
---@param list table
---@param id string
---@return boolean
local function listed(list, id)
	for _, entry in ipairs(list) do
		if entry == id then
			return true
		end
	end

	return false
end

---Whether a character carries the marker of any move, or of this one move.
---@param model Model
---@param only string?
---@return boolean
local function carriesMove(model, only)
	if only then
		return model:FindFirstChild(only, true) ~= nil
	end

	for _, name in ipairs(MOVE_MARKERS) do
		if model:FindFirstChild(name, true) then
			return true
		end
	end

	return false
end

---The animations learned as M1 swings, as a set.
AutoBlock.learned = {}

---Read the saved ids.
function AutoBlock.loadLearned()
	table.clear(AutoBlock.learned)
	for id in string.gmatch(Settings.learnedM1, "%d+") do
		AutoBlock.learned[id] = true
	end
end

---Save the learned ids.
function AutoBlock.saveLearned()
	local ids = {}
	for id in pairs(AutoBlock.learned) do
		table.insert(ids, id)
	end

	table.sort(ids)
	Settings.learnedM1 = string.sub(table.concat(ids, ","), 1, 2000)
	Config.queueSave()
end

---Forget everything learned.
function AutoBlock.forget()
	table.clear(AutoBlock.learned)
	AutoBlock.saveLearned()
end

---Whether Consecutive Block has block up, so it is not let go of from under it.
---@return boolean
local function consecHolding()
	for _, entry in ipairs(Consec.list) do
		if entry.holding and not entry.finished then
			return true
		end
	end

	return false
end

---Let go of block and throw the M1 that waited for it. A hold that a later one replaced does nothing.
---@param token number
function AutoBlock.release(token)
	if token ~= AutoBlock.token or not AutoBlock.holding then
		return
	end

	AutoBlock.holding = false
	if not userInputService:IsKeyDown(BLOCK_KEY) and not consecHolding() then
		send(RELEASE)
	end

	local target = AutoBlock.target
	AutoBlock.target = nil
	local myPos = getSelf()
	if target and myPos and target.alive and target.root.Parent and (myPos - target.root.Position).Magnitude <= Settings.blockRange and canM1(target) then
		sendM1(M1_HOLD)
	end
end

---Put block up for this long. A hold already running for longer is left alone.
---@param seconds number
---@param target table? The enemy to M1 once block is down.
function AutoBlock.hold(seconds, target)
	local character = localPlayer.Character
	if not character or character:FindFirstChild("Counter") then
		return
	end

	local releaseAt = os.clock() + seconds
	if target then
		AutoBlock.target = target
	end

	if AutoBlock.holding and releaseAt <= AutoBlock.releaseAt then
		return
	end

	AutoBlock.token += 1
	AutoBlock.releaseAt = releaseAt
	if not AutoBlock.holding then
		AutoBlock.holding = true
		send(PRESS)
	end

	task.delay(seconds, AutoBlock.release, AutoBlock.token)
end

---Our own velocity along the ground.
---@return Vector3
local function selfVelocity()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.AssemblyLinearVelocity * FLAT3 or Vector3.zero
end

---An enemy's velocity along the ground: the faster of what the game reports and what was measured from where it
---was seen, because a fresh dash shows in the positions before it shows in the reported velocity.
---@param record table
---@return Vector3
function AutoBlock.velocityOf(record)
	local reported = record.root.AssemblyLinearVelocity * FLAT3
	local measured = record.measured
	if measured and measured.Magnitude > reported.Magnitude then
		return measured
	end

	return reported
end

---Measure an enemy's velocity from where it is seen, smoothed. Called every frame.
---@param record table
---@param now number
function AutoBlock.measure(record, now)
	local position = record.root.Position * FLAT3
	local last, lastAt = record.measuredPos, record.measuredAt
	if last and now - lastAt >= 0.004 then
		if now - lastAt <= 0.2 then
			local raw = (position - last) / (now - lastAt)

			-- A jump of position is a snap or a teleport, not speed.
			if raw.Magnitude <= 160 then
				record.measured = record.measured and record.measured:Lerp(raw, 0.7) or raw
			end
		end

		record.measuredPos, record.measuredAt = position, now
	elseif not last then
		record.measuredPos, record.measuredAt = position, now
	end
end

---The first time, within `horizon` seconds, an enemy is inside `radius` of us along a straight path, or nil. An
---enemy already inside counts unless it is moving away faster than `awayLimit`.
---@param offset Vector3 The enemy minus us, along the ground.
---@param relative Vector3 Its velocity minus ours.
---@param radius number
---@param horizon number
---@param awayLimit number
---@return number?
local function reachTime(offset, relative, radius, horizon, awayLimit)
	local c = offset:Dot(offset) - radius * radius
	if c <= 0 then
		local away = offset.Magnitude > 0.1 and relative:Dot(offset.Unit) or 0
		return away < awayLimit and 0 or nil
	end

	local a = relative:Dot(relative)
	if a < 1e-4 then
		return nil
	end

	local b = 2 * offset:Dot(relative)
	local disc = b * b - 4 * a * c
	if disc < 0 then
		return nil
	end

	local t = (-b - math.sqrt(disc)) / (2 * a)
	return t >= 0 and t <= horizon and t or nil
end

---How close an enemy is to us now or will be by the time a swing that has begun lands: the nearer of where it
---stands and where its path takes it over the ping-adjusted lead.
---@param record table
---@param myPos Vector3
---@return number
function AutoBlock.reach(record, myPos)
	local offset = (record.root.Position - myPos) * FLAT3
	local relative = AutoBlock.velocityOf(record) - selfVelocity()
	local lead = BLOCK_AHEAD + pingSeconds() * 0.5
	local nearest = offset.Magnitude

	local speed2 = relative:Dot(relative)
	if speed2 > 1e-4 then
		local t = math.clamp(-offset:Dot(relative) / speed2, 0, lead)
		nearest = math.min(nearest, (offset + relative * t).Magnitude)
	end

	return nearest
end

---Put block up for a swing that is in reach and note it. A swing seen twice (the marker and the animation) is one.
---@param record table
---@param via string
---@param age number
---@param distance number
---@param noFollowUp boolean? Do not M1 off this one: it was only guessed to be an M1.
function AutoBlock.engage(record, via, age, distance, noFollowUp)
	local now = os.clock()
	local fresh = not (record.swungAt and now - record.swungAt < SWING_GAP)
	record.swungAt = now
	AutoBlock.watching[record] = nil
	AutoBlock.hold(Settings.blockHold / 1000, Settings.autoM1 and not noFollowUp and record or nil)

	if fresh and Settings.timingLog then
		Log.add(string.format(
			"%s  autoblock/%s  d%.1f | swing +%.0fms | block %.0fms",
			os.date("%H:%M:%S"),
			via,
			distance,
			age * 1000,
			Settings.blockHold
		))
	end
end

---An M1 swing was seen. It is blocked when the enemy is in reach now or will be by the time the hit lands, and a swing
---that began out of reach is watched while it can still land, so it is blocked the moment it comes in.
---@param record table
---@param via string
---@param age number How long the swing has been going.
---@param noFollowUp boolean? Do not M1 off this one.
function AutoBlock.react(record, via, age, noFollowUp)
	if not Settings.autoBlock or not record.ready or not record.alive then
		return
	end

	local myPos = getSelf()
	if not myPos or not answerable(record) then
		return
	end

	local distance = AutoBlock.reach(record, myPos)
	if distance <= Settings.blockRange + REACH_MARGIN then
		AutoBlock.engage(record, via, age, distance, noFollowUp)
		return
	end

	local now = os.clock()
	local watch = AutoBlock.watching[record]
	if not watch or now > watch.expires then
		AutoBlock.watching[record] = {
			expires = now + SWING_WATCH - math.min(age, SWING_WATCH),
			via = via,
			started = now - age,
			noFollowUp = noFollowUp,
		}
	end
end

---One frame of watching: a swing that began out of reach is blocked the moment its enemy comes in reach.
---@param now number
---@param myPos Vector3?
function AutoBlock.watchStep(now, myPos)
	if not myPos then
		return
	end

	for record, watch in pairs(AutoBlock.watching) do
		if now > watch.expires or not record.alive or not record.root.Parent or not Settings.autoBlock then
			AutoBlock.watching[record] = nil
		else
			local distance = AutoBlock.reach(record, myPos)
			if distance <= Settings.blockRange + REACH_MARGIN and answerable(record) then
				AutoBlock.engage(record, watch.via .. " (came in)", now - watch.started, distance, watch.noFollowUp)
			end
		end
	end
end

---Whether an animation nothing has learned looks like an M1 swing: an action animation that only just began, that
---is not a loop, a dash, an uppercut or a move, and that is turned at us.
---@param record table
---@param track AnimationTrack
---@param id string
---@return boolean
local function looksLikeM1(record, track, id)
	if not track.IsPlaying or track.Looped or track.TimePosition >= GUESS_AGE or track.Length > GUESS_LENGTH then
		return false
	end

	if track.Priority.Value < Enum.AnimationPriority.Action.Value or listed(NEVER_M1_IDS, id) or listed(UPPERCUT_IDS, id) then
		return false
	end

	if carriesMove(record.model) then
		return false
	end

	for name in pairs(PREDICT_MARKERS) do
		if record.model:FindFirstChild(name, true) then
			return false
		end
	end

	local myPos = getSelf()
	if not myPos then
		return false
	end

	local toUs = (myPos - record.root.Position) * FLAT3
	local look = record.root.CFrame.LookVector * FLAT3
	if toUs.Magnitude < 0.1 or look.Magnitude < 0.1 then
		return true
	end

	return look.Unit:Dot(toUs.Unit) >= GUESS_AIM
end

---An enemy played an animation: a swing it is known by, an uppercut off an M1, or one that looks like an M1.
---@param record table
---@param track AnimationTrack
function AutoBlock.onTrack(record, track)
	if not Settings.autoBlock or not record.ready or not record.alive then
		return
	end

	local id = trackId(track)
	if not id then
		return
	end

	if AutoBlock.learned[id] then
		AutoBlock.react(record, "animation", track.TimePosition)
	elseif listed(UPPERCUT_IDS, id) then
		-- Saitama's Uppercut plays an animation of its own and carries its marker; it is not blocked.
		if carriesMove(record.model, "Uppercut") then
			return
		end

		task.delay(UPPERCUT_CONFIRM, function()
			if record.alive and not carriesMove(record.model, "Uppercut") then
				AutoBlock.react(record, "uppercut", UPPERCUT_CONFIRM)
			end
		end)
	elseif looksLikeM1(record, track, id) then
		-- Not learned yet, so block it anyway, and do not M1 off a guess.
		AutoBlock.react(record, "swing guess", track.TimePosition, true)
	end
end

---The M1ing marker appeared on an enemy. It is an M1 swing, answered now, and the animation playing with it is learned.
---@param record table
---@param marker Instance
function AutoBlock.onMarker(record, marker)
	if not record.ready or not record.alive then
		return
	end

	AutoBlock.react(record, "marker", 0)

	-- Learn the swing: an action animation that only just started, that is not a loop, a dash or a move. When none
	-- qualifies, the log says why for each animation playing, so the filter can be set from what the game does.
	if carriesMove(record.model) then
		if Settings.timingLog then
			Log.add(string.format("%s  autoblock/not learned: a move marker is on the enemy", os.date("%H:%M:%S")))
		end

		return
	end

	local ok, tracks = pcall(record.source.GetPlayingAnimationTracks, record.source)
	if not ok then
		return
	end

	local known, learnedNow, notes = false, false, {}
	for _, track in ipairs(tracks) do
		local id = trackId(track)
		if id then
			local reason
			if AutoBlock.learned[id] then
				known = true
			elseif not track.IsPlaying then
				reason = "not playing"
			elseif track.Looped then
				reason = "looped"
			elseif track.TimePosition >= LEARN_WINDOW then
				reason = string.format("started %.0fms ago", track.TimePosition * 1000)
			elseif track.Priority.Value < Enum.AnimationPriority.Action.Value then
				reason = "priority " .. track.Priority.Name
			elseif listed(NEVER_M1_IDS, id) or listed(UPPERCUT_IDS, id) then
				reason = "a dash, shove, block or uppercut"
			else
				AutoBlock.learned[id] = true
				AutoBlock.saveLearned()
				learnedNow = true
				if Settings.timingLog then
					Log.add(string.format("%s  autoblock/learned M1 animation %s", os.date("%H:%M:%S"), id))
				end
			end

			if reason and #notes < 6 then
				table.insert(notes, id .. " (" .. reason .. ")")
			end
		end
	end

	if Settings.timingLog and not known and not learnedNow then
		Log.add(string.format("%s  autoblock/no M1 animation found: %s", os.date("%H:%M:%S"), #notes > 0 and table.concat(notes, ", ") or "nothing playing"))
	end
end

---Let go of everything.
function AutoBlock.reset()
	AutoBlock.token += 1
	AutoBlock.target = nil
	table.clear(AutoBlock.watching)
	if AutoBlock.holding then
		AutoBlock.holding = false
		if not userInputService:IsKeyDown(BLOCK_KEY) and not consecHolding() then
			send(RELEASE)
		end
	end
end

-- Side Dash M1, ported from Sil comp and kept in one piece so it can be taken out again: delete this section, the
-- SideDash line beside Consec near the top, and its calls in Enemies.listen, Enemies.setup, step, the character
-- removal and detach. A side dash is answered with an M1 the moment its animation is seen, from the close or the far
-- range, each with its own delay. Nothing turns to face the enemy.

-- A side dash is two animations.
local SIDE_IDS = { [10480793962] = true, [10480796021] = true }

-- A dash is answered while its animation is this young (wider close up), the same enemy once per dash, and a far dash
-- only counts when the enemy faces us and is not already carrying itself away.
local SIDE_START_WINDOW = 0.2
local SIDE_CLOSE_WINDOW = 0.4
local SIDE_COOLDOWN = 0.5
local SIDE_AIM_DOT = 0.2
local SIDE_AWAY_SPEED = 8
local SIDE_AWAY_MIN = 30

-- A dash is judged where it will be this far ahead, enemies this far past the ranges are still watched, close enemies
-- have their animations listed every frame, an M1 the gap turned down is tried again this long (longer close up), a dash
-- seen by animation but not yet answerable is kept in sight this long, and a click is held this long.
local SIDE_LOOKAHEAD = 0.1
local SIDE_REACH_SLACK = 10
local SIDE_RETRY = 0.25
local SIDE_CLOSE_RETRY = 0.4
local SIDE_TRACK_LIFE = 0.6
local SIDE_HOLD = 0.04
local SIDE_FLAT = Vector3.new(1, 0, 1)

---The id of an animation track, or nil.
---@param track AnimationTrack
---@return number?
local function sideAnimationId(track)
	return tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
end

---Give a record what side dash keeps on it.
---@param record table
local function sideState(record)
	if not record.sideTracks then
		record.sideTracks = {}
		record.sideMarkers = setmetatable({}, { __mode = "k" })
		record.sideDone = setmetatable({}, { __mode = "k" })
	end
end

---A dash is answered once, whatever shows it. The track of an animation the game plays again is the same object, so it
---is forgotten a moment after it stops, and the next dash is seen as a new one.
---@param record table
---@param track AnimationTrack
local function sideDone(record, track)
	record.sideDone[track] = true
	record.sideTracks[track] = nil
	pcall(function()
		local connection
		connection = track.Stopped:Connect(function()
			connection:Disconnect()
			task.delay(0.3, function()
				record.sideDone[track] = nil
			end)
		end)
	end)
end

---How far an enemy is, or will be a moment from now when that is nearer.
---@param root BasePart
---@param myPos Vector3
---@return number
local function dashDistance(root, myPos)
	local distance = (root.Position - myPos).Magnitude
	local ahead = (root.Position + root.AssemblyLinearVelocity * SIDE_FLAT * SIDE_LOOKAHEAD - myPos).Magnitude
	return math.min(distance, ahead)
end

---The delay and the name of the zone a distance falls in, or nil.
---@param distance number
---@return number?, string?
local function pickZone(distance)
	if Settings.closeMode and distance <= Settings.closeRange then
		return Settings.closeDelay / 1000, "close"
	end

	if Settings.farMode and distance <= Settings.farRange then
		return Settings.farDelay / 1000, "far"
	end

	return nil, nil
end

---How squarely an enemy faces us, from -1 to 1.
---@param root BasePart
---@param myPos Vector3
---@return number
local function sideAim(root, myPos)
	local toMe = (myPos - root.Position) * SIDE_FLAT
	local look = root.CFrame.LookVector * SIDE_FLAT
	if toMe.Magnitude < 0.01 or look.Magnitude < 0.01 then
		return 1
	end

	return math.clamp(look.Unit:Dot(toMe.Unit), -1, 1)
end

---Whether an enemy is already moving away from us fast.
---@param root BasePart
---@param myPos Vector3
---@return boolean
local function movingAway(root, myPos)
	local flat = root.AssemblyLinearVelocity * SIDE_FLAT
	local offset = (myPos - root.Position) * SIDE_FLAT
	if flat.Magnitude < SIDE_AWAY_MIN or offset.Magnitude < 0.1 then
		return false
	end

	return flat:Dot(offset.Unit) < -SIDE_AWAY_SPEED
end

---Start a trace for a dash that is about to be answered.
---@param record table
---@param now number
---@param seenAt number
---@param zone string
---@param via string
---@param distance number
---@param age number?
local function sideBegin(record, now, seenAt, zone, via, distance, age)
	if not Settings.timingLog then
		record.sideTrace = nil
		return
	end

	record.sideTrace = { startAt = now, seenAt = seenAt, zone = zone, via = via, distance = distance, age = age }
end

---The M1 for a traced dash has gone out.
---@param record table
---@param now number
local function sideSent(record, now)
	local trace = record.sideTrace
	if not trace or trace.sentAt then
		return
	end

	trace.sentAt = now
	trace.health = record.humanoid.Health
	table.insert(SideDash.traces, record)
end

---Write a finished trace.
---@param record table
---@param landed number? Seconds from the send to the hit, nil when it never showed.
local function sideFinish(record, landed)
	local trace = record.sideTrace
	record.sideTrace = nil
	local ok, ping = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)

	Log.add(string.format(
		"%s  side dash  %s/%s  d%.1f  age %s | decide %.0fms | send %.0fms | hit %s | ping %.0fms",
		os.date("%H:%M:%S"),
		trace.zone,
		trace.via,
		trace.distance,
		trace.age and string.format("%.0fms", trace.age * 1000) or "n/a",
		(trace.startAt - trace.seenAt) * 1000,
		(trace.sentAt - trace.startAt) * 1000,
		landed and string.format("%.0fms", landed * 1000) or "none",
		ok and type(ping) == "number" and ping or 0
	))
end

---Watch the traced enemies for the hit: their health dropping or a ragdoll showing.
---@param now number
local function sideTraces(now)
	for index = #SideDash.traces, 1, -1 do
		local record = SideDash.traces[index]
		local trace = record.sideTrace
		if not trace then
			table.remove(SideDash.traces, index)
		elseif not record.alive or record.humanoid.Health < trace.health or record.model:FindFirstChild("Ragdoll") then
			table.remove(SideDash.traces, index)
			sideFinish(record, now - trace.sentAt)
		elseif now - trace.sentAt > 1 then
			table.remove(SideDash.traces, index)
			sideFinish(record, nil)
		end
	end
end

---Click at the dasher on the same frame. sendM1 lets go of block first when we are blocking.
---@param record table
---@return boolean done False when only the M1 gap turned it down, so it is worth another try.
---@return boolean sent
local function answerSide(record)
	if not Settings.sideM1 or not record.alive or not answerable(record) or not canM1(record) then
		return true, false
	end

	if sendM1(SIDE_HOLD) then
		record.sideAnsweredAt = os.clock()
		return true, true
	end

	return not (M1.nextAt > os.clock()), false
end

---A side dash has just begun. Answered on this very frame, or when its delay is up. Returns whether the dash is dealt
---with: answered, queued, already answered by another signal, or too old to be answered.
---@param record table
---@param myPos Vector3
---@param now number
---@param age number? How far into its animation the dash was when seen.
---@param track AnimationTrack? The animation it was seen by: the answer is dropped once it stops.
---@param via string Which signal saw it, for the log.
---@return boolean
local function startSide(record, myPos, now, age, track, via)
	if record.sideAt and now - record.sideAt < SIDE_COOLDOWN then
		return true
	end

	if isrbxactive and not isrbxactive() then
		return false
	end

	local distance = dashDistance(record.root, myPos)
	local delay, zone = pickZone(distance)
	if not zone then
		return false
	end

	-- Close up the window is wider, and the dash is taken from any side, aimed or not.
	if age and age > (zone == "close" and SIDE_CLOSE_WINDOW or SIDE_START_WINDOW) then
		return true
	end

	if zone == "far" and (sideAim(record.root, myPos) < SIDE_AIM_DOT or movingAway(record.root, myPos)) then
		return false
	end

	if not answerable(record) then
		return false
	end

	record.sideAt = now
	sideBegin(record, now, (track and record.sideTracks[track]) or now, zone, via, distance, age)
	local retry = zone == "close" and SIDE_CLOSE_RETRY or SIDE_RETRY
	if delay <= 0 then
		local done, sent = answerSide(record)
		if sent then
			sideSent(record, os.clock())
		end

		if not done then
			-- The gap after an earlier M1 turned it down: try again every frame while the dash is young.
			table.insert(SideDash.pending, { record = record, track = track, dueAt = now, expiresAt = now + retry })
		end
	else
		table.insert(SideDash.pending, { record = record, track = track, dueAt = now + delay, expiresAt = now + delay + retry })
	end

	return true
end

---Send the answers whose delay is up, and drop the ones that took too long, whose dash is over, or that no longer
---make sense.
---@param now number
local function stepPending(now)
	local pending = SideDash.pending
	for index = #pending, 1, -1 do
		local item = pending[index]
		if now > item.expiresAt or not item.record.alive or not Settings.sideM1 or (item.track and not item.track.IsPlaying) then
			table.remove(pending, index)
		elseif now >= item.dueAt then
			local done, sent = answerSide(item.record)
			if sent then
				sideSent(item.record, os.clock())
			end

			if done then
				table.remove(pending, index)
			end
		end
	end
end

---An enemy played an animation: a side dash is answered the moment it is seen, and kept in sight until it is.
---@param record table
---@param track AnimationTrack
function SideDash.onTrack(record, track)
	if not Settings.sideM1 or not record.ready or not record.alive then
		return
	end

	local id = sideAnimationId(track)
	sideState(record)
	if not id or not SIDE_IDS[id] or record.sideDone[track] or not track.IsPlaying then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	-- Not in range yet or not answerable yet: step looks again every frame while the dash is young.
	if startSide(record, myPos, os.clock(), track.TimePosition, track, "animation") then
		sideDone(record, track)
	else
		record.sideTracks[track] = os.clock()
	end
end

---A SideDash marker is in an enemy's character: it appeared just now, or the scan found it there. It comes after the
---animation, so it only answers a dash nothing else saw, once per marker, and it is judged by how long it has been
---seen, so a marker that stays does not answer a dash that is long over.
---@param record table
---@param marker Instance
function SideDash.onMarker(record, marker)
	if not Settings.sideM1 or not record.ready or not record.alive then
		return
	end

	sideState(record)
	if record.sideDone[marker] then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	local now = os.clock()
	record.sideMarkers[marker] = record.sideMarkers[marker] or now
	if startSide(record, myPos, now, now - record.sideMarkers[marker], nil, "marker") then
		record.sideDone[marker] = true
	end
end

---One frame of side dash M1: the dashes seen so far are kept in sight until they are answered, and close enemies are
---checked for a track the event missed.
---@param now number
---@param myPos Vector3?
function SideDash.step(now, myPos)
	if #SideDash.traces > 0 then
		sideTraces(now)
	end

	if not Settings.sideM1 then
		if #SideDash.pending > 0 then
			table.clear(SideDash.pending)
		end

		return
	end

	if not myPos then
		return
	end

	-- Persistent detection: nothing depends on an event arriving. Every frame, each enemy near enough has its playing
	-- animations listed and its character searched for the marker, so a dash is found whether its event fired or not.
	Enemies.sync(now)
	stepPending(now)

	local reach = SIDE_REACH_SLACK + math.max(Settings.closeMode and Settings.closeRange or 0, Settings.farMode and Settings.farRange or 0)
	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and record.humanoid.Health > 0 then
			sideState(record)
			local distance = (record.root.Position - myPos).Magnitude
			if distance <= reach then
				for track, seenAt in pairs(record.sideTracks) do
					if not track.IsPlaying or now - seenAt > SIDE_TRACK_LIFE or record.sideDone[track] then
						record.sideTracks[track] = nil
					elseif startSide(record, myPos, now, track.TimePosition, track, "animation") then
						sideDone(record, track)
					end
				end

				for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
					local id = sideAnimationId(track)
					if id and SIDE_IDS[id] and not record.sideDone[track] and not record.sideTracks[track] then
						SideDash.onTrack(record, track)
					end
				end

				local marker = record.model:FindFirstChild("SideDash", true)
				if marker then
					SideDash.onMarker(record, marker)
				end
			end
		end
	end
end

---Forget everything a side dash was about to do.
function SideDash.reset()
	table.clear(SideDash.pending)
	table.clear(SideDash.traces)
	for _, record in pairs(Enemies.byModel) do
		if record.sideTracks then
			table.clear(record.sideTracks)
		end

		record.sideAt = nil
		record.sideTrace = nil
	end
end

-- Dash predict. A dash is an enemy crossing the gap to swing, so block goes up the moment it starts, before the swing
-- exists to be seen. A dash shows as its animation (front, or either side) or as the marker the game puts on the
-- character (InDash, dodgevelocity, SideDash), whichever is seen first; the marker also fires from the event, so
-- nothing waits for a frame. It counts when the enemy is inside the Predict range and is closing on us or already in
-- block range, so a back dash is never answered. Block is held until the dasher will have arrived plus the Hold time,
-- once per dash, and nothing is M1ed off it.
local PREDICT_IDS = { [10479335397] = true, [10480793962] = true, [10480796021] = true }
local PREDICT_LIFE = 0.6
local PREDICT_LEAD = 0.05
local PREDICT_AWAY = 8
local PREDICT_SPEED = 90
local PREDICT_SLOW = 30
local PREDICT_HORIZON = 0.55
local PREDICT_MARGIN = 3
local PREDICT_LOG = 0.6
local PREDICT_POLL = 0.05

---Half the ping in seconds, or 0 when it cannot be read.
---@return number
local function halfPing()
	return pingSeconds() * 0.5
end

---A dash was seen on an enemy. Block goes up when its path takes it into reach within the next moment, and is kept
---up and extended for as long as the dash lasts, so one that turns toward us half way is still caught.
---@param record table
---@param via string
---@param age number How long the dash has been going.
---@return boolean seen False when the dash was not judged yet and is worth looking at again.
function AutoBlock.predict(record, via, age)
	local now = os.clock()
	if not Settings.autoBlock or not Settings.dashPredict or not record.ready or not record.alive then
		return true
	end

	-- One dash has one start, however many times it is reported.
	if via ~= "tracking" and (not record.dashStart or now - record.dashStart > PREDICT_LIFE) then
		record.dashStart = now - age
	end

	local dashAge = now - (record.dashStart or now)
	if dashAge > PREDICT_LIFE then
		record.dashStart = nil
		return true
	end

	local myPos = getSelf()
	if not myPos then
		return true
	end

	local root = record.root
	local offset = (root.Position - myPos) * FLAT3
	if offset.Magnitude > Settings.predictRange or not answerable(record) then
		return false
	end

	local mine = selfVelocity()
	local velocity = AutoBlock.velocityOf(record)

	-- The first frames of a dash are slow, so a dash that has not picked up speed is also taken along every way it
	-- can start (straight ahead or either side) at a dash's usual speed.
	local paths = { velocity }
	if velocity.Magnitude < PREDICT_SLOW then
		local look = root.CFrame.LookVector * FLAT3
		local right = root.CFrame.RightVector * FLAT3
		if look.Magnitude > 0.1 then
			table.insert(paths, look.Unit * PREDICT_SPEED)
		end

		if right.Magnitude > 0.1 then
			table.insert(paths, right.Unit * PREDICT_SPEED)
			table.insert(paths, -right.Unit * PREDICT_SPEED)
		end
	end

	local radius = Settings.blockRange + PREDICT_MARGIN
	local lead = halfPing() + PREDICT_LEAD
	local eta
	for _, path in ipairs(paths) do
		local arrive = reachTime(offset, path - mine, radius, PREDICT_HORIZON + lead, PREDICT_AWAY)
		if arrive and (not eta or arrive < eta) then
			eta = arrive
		end
	end

	if not eta then
		return false
	end

	AutoBlock.hold(eta + Settings.blockHold / 1000, nil)

	if Settings.timingLog and (not record.predictLogAt or now - record.predictLogAt > PREDICT_LOG) then
		record.predictLogAt = now
		Log.add(string.format(
			"%s  autoblock/dash predict %s d%.1f | speed %.0f | dash +%.0fms | arrives %.0fms | block %.0fms",
			os.date("%H:%M:%S"),
			via,
			offset.Magnitude,
			velocity.Magnitude,
			dashAge * 1000,
			eta * 1000,
			(eta * 1000) + Settings.blockHold
		))
	end

	return true
end

---One frame of dash predict: every enemy near is measured, a dash that is going is followed, and one the events
---missed is found from the animations and the markers.
---@param now number
---@param myPos Vector3?
function AutoBlock.predictStep(now, myPos)
	if not Settings.autoBlock or not Settings.dashPredict or not myPos then
		return
	end

	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and (record.root.Position - myPos).Magnitude <= Settings.predictRange + 10 then
			AutoBlock.measure(record, now)

			if record.dashStart and now - record.dashStart <= PREDICT_LIFE then
				-- A dash that is going is judged again every frame: it may turn toward us.
				AutoBlock.predict(record, "tracking", now - record.dashStart)
			elseif now - (record.predictPollAt or 0) >= PREDICT_POLL then
				record.predictPollAt = now
				record.predictSeen = record.predictSeen or setmetatable({}, { __mode = "k" })
				local found = false
				for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
					local id = sideAnimationId(track)
					if id and PREDICT_IDS[id] and track.IsPlaying then
						found = true
						AutoBlock.predict(record, "animation", track.TimePosition)
						break
					end
				end

				if not found then
					for name in pairs(PREDICT_MARKERS) do
						local marker = record.model:FindFirstChild(name, true)
						if marker then
							record.predictSeen[marker] = record.predictSeen[marker] or now
							AutoBlock.predict(record, "marker", now - record.predictSeen[marker])
							break
						end
					end
				end
			end
		end
	end
end

---A dash animation began: judged on the event itself, with no wait for the next frame.
---@param record table
---@param track AnimationTrack
function AutoBlock.onDashTrack(record, track)
	local id = sideAnimationId(track)
	if id and PREDICT_IDS[id] then
		AutoBlock.predict(record, "animation", track.TimePosition)
	end
end

---Whether a name is a dash marker.
---@param name string
---@return boolean
function AutoBlock.predictMarker(name)
	return PREDICT_MARKERS[name] == true
end

-- BDC M1. A move, then a back dash while still turned at us, is a backdash cancel: the M1 goes out the frame it is
-- seen. It is read from animations, markers and movement together, so a back dash whose animation was cut is still
-- caught, and each cancel is answered once.

---The markers that are a move of any kind.
local MOVE_SET = { [M1_MARKER] = true, [CONSEC_MARKER] = true }
for _, name in ipairs(MOVE_MARKERS) do
	MOVE_SET[name] = true
end

---Note that an enemy has just started a move.
---@param record table
---@param length number How long the move lasts.
---@param trusted boolean? A marker is a move for certain; an animation might be a hit reaction.
local function noteMove(record, length, trusted)
	local now = os.clock()
	if not trusted and (record.model:FindFirstChild("Ragdoll") or (record.hurtAt and now - record.hurtAt < 0.3)) then
		return
	end

	record.moveAt = now
	record.moveLength = math.clamp(length, 0.2, 1.5)

	-- A back dash that came first is a cancel now.
	BdcM1.moveAfter(record)
end

---A marker appeared on an enemy: a move marker is a move begun.
---@param record table
---@param marker Instance
function BdcM1.onMarker(record, marker)
	if MOVE_SET[marker.Name] then
		noteMove(record, BDC_MOVE, true)
	end
end

---Whether an enemy's animation is one of the moves.
---@param record table
---@param track AnimationTrack
---@param id string
---@return boolean
local function isMoveTrack(record, track, id)
	return AutoBlock.learned[id] == true
		or id == tostring(SHOVE_ID)
		or id == tostring(CONSEC_ID)
		or listed(UPPERCUT_IDS, id)
		or looksLikeM1(record, track, id)
end

---An enemy played an animation: a move is noted, a back dash is checked as a backdash cancel.
---@param record table
---@param track AnimationTrack
function BdcM1.onTrack(record, track)
	if not Settings.bdcM1 or not record.ready or not record.alive then
		return
	end

	local id = trackId(track)
	if not id then
		return
	end

	if id == BACK_ID then
		if track.IsPlaying then
			BdcM1.begin(record, "animation", track.TimePosition, track.Length)
		end
	elseif isMoveTrack(record, track, id) then
		noteMove(record, track.Length)
	end
end

---The enemy's name is what a player's cancels are remembered by.
---@param record table
---@return table?
function BdcM1.memoryOf(record)
	return BdcM1.memory.players[record.model.Name]
end

---Extra lookahead learned for this player, zero until they have been seen.
---@param record table
---@return number
function BdcM1.bonus(record)
	local memory = Settings.bdcLearn and BdcM1.memoryOf(record)
	return memory and memory.bonus or 0
end

---Seconds to look ahead for an M1 sent now: a whole ping, its jitter, a moment for the M1's own startup, and what
---this player has taught us.
---@param record table
---@return number
function BdcM1.lead(record)
	local ping = BdcM1.pingAverage or pingSeconds()
	return math.clamp(ping + BdcM1.pingDeviation + BDC_LEAD + BdcM1.bonus(record), 0, 0.5)
end

---Whether an enemy looks to be blocking: the M1 would have been eaten, so it says nothing about the timing.
---@param record table
---@return boolean
function BdcM1.blocked(record)
	local model = record.model
	if model:GetAttribute("Blocking") or model:FindFirstChild("Blocking") then
		return true
	end

	local ok, tracks = pcall(record.source.GetPlayingAnimationTracks, record.source)
	if ok then
		for _, track in ipairs(tracks) do
			if track.IsPlaying and trackId(track) == BLOCK_ID then
				return true
			end
		end
	end

	return false
end

---Learn from a cancel M1 once it has had time to land: a miss leads this player further, hits relax it.
---@param record table
---@param firedAt number
function BdcM1.learn(record, firedAt)
	if not Settings.bdcLearn or not record.model.Parent then
		return
	end

	-- Getting hit mid swing interrupts our M1, so that says nothing about the timing.
	if (BdcM1.ownHurtAt or 0) >= firedAt then
		return
	end

	local hit = not record.alive or (record.hurtAt ~= nil and record.hurtAt >= firedAt)
	if not hit and (BdcM1.blocked(record) or hasChild(record.model, IGNORE_M1)) then
		return
	end

	local name = record.model.Name
	local memory = BdcM1.memory.players[name]
	if not memory then
		memory = { bonus = 0, hits = 0, whiffs = 0, clean = 0 }
		BdcM1.memory.players[name] = memory
	end

	if hit then
		memory.hits += 1
		memory.clean += 1
		if memory.clean >= 4 then
			memory.clean = 0
			memory.bonus = math.max(memory.bonus - BDC_BONUS_RELAX, 0)
		end
	else
		memory.whiffs += 1
		memory.clean = 0
		memory.bonus = math.min(memory.bonus + BDC_BONUS_STEP, BDC_BONUS_MAX)
	end

	if Settings.timingLog then
		Log.add(string.format(
			"%s  bdc m1/%s  %s | %d hits, %d misses | leads %.0fms further",
			os.date("%H:%M:%S"),
			hit and "hit" or "miss",
			name,
			memory.hits,
			memory.whiffs,
			memory.bonus * 1000
		))
	end
end

---Forget what has been learned about every player and the back dash speed.
function BdcM1.forget()
	table.clear(BdcM1.memory.players)
	BdcM1.memory.speed = BDC_SPEED
end

---Try the M1 for a cancel: it goes out when the enemy is in reach as the click lands. False when it did not.
---@param entry table
---@param now number
---@param myPos Vector3
---@return boolean sent
local function bdcTry(entry, now, myPos)
	local record = entry.record
	if not record.alive or not record.root.Parent or not answerable(record) or not canM1(record) then
		return false
	end

	local offset = (record.root.Position - myPos) * FLAT3
	local distance = offset.Magnitude
	local away = 0
	if distance > 0.1 then
		away = (AutoBlock.velocityOf(record) - selfVelocity()):Dot(offset.Unit)
	end

	-- Where they will be as the click lands: a back dash carries them away at the speed they were measured at, but only
	-- for what is left of the dash.
	local lead = BdcM1.lead(record)
	local remaining = math.max(entry.length - (now - entry.began), 0)
	local speed = math.max(away, BdcM1.memory.speed)
	if distance + speed * math.min(lead, remaining) > Settings.bdcReach then
		return false
	end

	if now < M1.nextAt or selfDown() then
		return false
	end

	-- Block the script holds would eat the M1, and the M1 that waited for it is this one.
	if AutoBlock.holding then
		AutoBlock.target = nil
		AutoBlock.release(AutoBlock.token)
	end

	if not sendM1(M1_HOLD) then
		return false
	end

	task.delay(BDC_LEARN_AFTER, BdcM1.learn, record, now)

	if Settings.timingLog then
		Log.add(string.format(
			"%s  bdc m1/%s  d%.1f | lead %.0fms at %.0f/s | sent +%.0fms into the back dash",
			os.date("%H:%M:%S"),
			entry.via,
			distance,
			lead * 1000,
			speed,
			(now - entry.began) * 1000
		))
	end

	return true
end

---A cancel is confirmed: answer it, now if the enemy is in reach, otherwise for a short while as it comes in.
---@param record table
---@param via string
---@param began number When the back dash started.
---@param length number? How long the back dash lasts.
function BdcM1.launch(record, via, began, length)
	local now = os.clock()
	if record.bdcAt and now - record.bdcAt < BDC_COOLDOWN then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	-- Backing away from us, they face us.
	local look = record.root.CFrame.LookVector * FLAT3
	local toUs = (myPos - record.root.Position) * FLAT3
	if look.Magnitude > 0.1 and toUs.Magnitude > 0.1 and look.Unit:Dot(toUs.Unit) < BDC_AIM then
		return
	end

	record.bdcAt = now
	record.bdcPeak = 0
	record.backAt = nil

	local entry = { record = record, via = via, startedAt = now, began = began, length = length and length > 0.1 and length or BDC_DASH }
	if not bdcTry(entry, now, myPos) then
		table.insert(BdcM1.pending, entry)
	end
end

---A back dash began. After a move, still going or just ended, it is a cancel. Otherwise it waits: a move right after
---it is a cancel too.
---@param record table
---@param via string
---@param age number How long the back dash has been going.
---@param length number? How long the back dash lasts.
function BdcM1.begin(record, via, age, length)
	if not Settings.bdcM1 or not record.ready or not record.alive then
		return
	end

	local began = os.clock() - age
	if record.moveAt then
		local since = began - record.moveAt
		if since >= -0.1 and since <= (record.moveLength or BDC_MOVE) + BDC_WINDOW then
			BdcM1.launch(record, via, began, length)
			return
		end
	end

	record.backAt, record.backVia, record.backLength = began, via, length
end

---A move was noted. A back dash that began just before it makes this a cancel.
---@param record table
function BdcM1.moveAfter(record)
	local began = record.backAt
	if not began then
		return
	end

	record.backAt = nil
	if not Settings.bdcM1 or not record.ready or not record.alive or os.clock() - began > BDC_WINDOW then
		return
	end

	BdcM1.launch(record, (record.backVia or "animation") .. ", move after", began, record.backLength)
end

---One frame: cancels waiting for the enemy to come in reach are tried again, and a back dash whose animation was cut
---is found from the way the enemy moves.
---@param now number
---@param myPos Vector3?
function BdcM1.step(now, myPos)
	if not Settings.bdcM1 or not myPos then
		if #BdcM1.pending > 0 then
			table.clear(BdcM1.pending)
		end

		return
	end

	-- Ping, smoothed with its jitter, and when we were last hurt.
	local ping = pingSeconds()
	BdcM1.pingDeviation = BdcM1.pingDeviation * 0.9 + math.abs(ping - (BdcM1.pingAverage or ping)) * 0.1
	BdcM1.pingAverage = (BdcM1.pingAverage or ping) * 0.9 + ping * 0.1

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if BdcM1.ownHealth and humanoid.Health < BdcM1.ownHealth then
			BdcM1.ownHurtAt = now
		end

		BdcM1.ownHealth = humanoid.Health
	end

	for index = #BdcM1.pending, 1, -1 do
		local entry = BdcM1.pending[index]
		if now - entry.startedAt > math.max(BDC_LIFE, BDC_RETRY) or not entry.record.alive then
			table.remove(BdcM1.pending, index)
		elseif bdcTry(entry, now, myPos) then
			table.remove(BdcM1.pending, index)
		end
	end

	for _, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent then
			-- A hit's knockback is speed too: remember when this enemy was last hurt.
			local health = record.humanoid.Health
			if record.bdcHealth and health < record.bdcHealth then
				record.hurtAt = now
			end

			record.bdcHealth = health

			local offset = (record.root.Position - myPos) * FLAT3

			-- How fast the back dash really was: the peak over the first moments after a cancel, folded in.
			if record.bdcPeak then
				if now - record.bdcAt <= BDC_PEAK_WINDOW then
					AutoBlock.measure(record, now)
					if not (record.hurtAt and now - record.hurtAt < BDC_PEAK_WINDOW) then
						record.bdcPeak = math.max(record.bdcPeak, AutoBlock.velocityOf(record).Magnitude)
					end
				else
					local peak = record.bdcPeak
					record.bdcPeak = nil
					if peak > 25 and peak < 120 then
						BdcM1.memory.speed = math.clamp(BdcM1.memory.speed * 0.7 + peak * 0.3, 40, 100)
					end
				end
			end

			if record.moveAt and now - record.moveAt <= (record.moveLength or BDC_MOVE) + BDC_WINDOW + 0.3 and offset.Magnitude <= BDC_NEAR then
				AutoBlock.measure(record, now)
				local velocity = AutoBlock.velocityOf(record)
				local speed = velocity.Magnitude

				if speed < BDC_SLOW then
					record.bdcSlowAt = now
					record.bdcBurst = 0
				elseif speed >= BDC_BURST then
					record.bdcBurst = (record.bdcBurst or 0) + 1

					-- Two frames of speed from a near standstill, against the way they face and away from us, with no
					-- hit or M1 of ours to have thrown them.
					if record.bdcBurst == 2 and record.bdcSlowAt and now - record.bdcSlowAt <= BDC_SLOW_WINDOW then
						local look = record.root.CFrame.LookVector * FLAT3
						local against = look.Magnitude > 0.1 and look.Unit:Dot(velocity.Unit) < -0.5
						local awayFromUs = offset.Magnitude > 0.1 and velocity:Dot(offset.Unit) > 8
						local thrown = (record.hurtAt and now - record.hurtAt < 0.6) or now - (M1.nextAt - M1_GAP) < 0.5
						if against and awayFromUs and not thrown then
							BdcM1.begin(record, "movement", 0.06, nil)
						end
					end
				end
			end
		end
	end
end

---Let go of everything.
function BdcM1.reset()
	table.clear(BdcM1.pending)
	BdcM1.ownHealth = nil
end

-- The zone: a disc on the ground around us, as wide as the Zone range, so the range can be seen.
local Zone = { parts = {}, params = RaycastParams.new() }
Zone.params.FilterType = Enum.RaycastFilterType.Exclude
Zone.specs = {
	{ name = "shove", show = function() return Settings.shoveZone end, radius = function() return Settings.shoveRange end, color = COLORS.accent, lift = 0.12 },
	{ name = "consec", show = function() return Settings.consecZone end, radius = function() return Settings.consecRange end, color = Color3.fromRGB(150, 175, 255), lift = 0.17 },
}

---Draw each zone that is on, or hide it.
function Zone.step()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	for _, spec in ipairs(Zone.specs) do
		local part = Zone.parts[spec.name]
		local radius = spec.radius()
		if not (spec.show() and root and radius > 0) then
			if part and part.Parent then
				part.Parent = nil
			end
		else
			if not part then
				part = Instance.new("Part")
				part.Name = "Zone"
				part.Shape = Enum.PartType.Cylinder
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.CastShadow = false
				part.Material = Enum.Material.Neon
				part.Color = spec.color
				part.Transparency = 0.8
				Zone.parts[spec.name] = part
			end

			local size = Vector3.new(0.2, radius * 2, radius * 2)
			if part.Size ~= size then
				part.Size = size
			end

			-- The ground under us, so the disc lies on it; the feet are used when nothing is found.
			Zone.params.FilterDescendantsInstances = { character, part }
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), Zone.params)
			local y = hit and hit.Position.Y + spec.lift or root.Position.Y - 3 + spec.lift
			part.CFrame = CFrame.new(root.Position.X, y, root.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
			if part.Parent ~= workspace.CurrentCamera then
				part.Parent = workspace.CurrentCamera
			end
		end
	end
end

---Take the zones away.
function Zone.destroy()
	for name, part in pairs(Zone.parts) do
		part:Destroy()
		Zone.parts[name] = nil
	end
end

-- Backgrounds.

-- GUI helpers.

---Make an instance with properties and a parent.
---@param class string
---@param props table
---@param parent Instance?
---@return Instance
local function create(class, props, parent)
	local instance = Instance.new(class)
	for name, value in pairs(props) do
		instance[name] = value
	end

	instance.Parent = parent
	return instance
end

---@param instance Instance
---@param radius number
local function corner(instance, radius)
	create("UICorner", { CornerRadius = UDim.new(0, radius) }, instance)
end

---@param instance Instance
---@param transparency number
---@return UIStroke
local function stroke(instance, transparency)
	return create("UIStroke", {
		Color = COLORS.line,
		Transparency = transparency,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, instance)
end

---A text label with the look every label here shares.
---@param parent Instance
---@param props table
---@return TextLabel
local function label(parent, props)
	local base = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}

	for name, value in pairs(props) do
		base[name] = value
	end

	return create("TextLabel", base, parent)
end

---Whether an input is a mouse press or a touch.
---@param input InputObject
---@return boolean
local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

---The next layout order inside a parent.
---@param parent Instance
---@return number
function Gui.nextOrder(parent)
	Gui.orders[parent] = (Gui.orders[parent] or 0) + 1
	return Gui.orders[parent]
end

---Change a setting, redraw what shows it and save.
---@param key string
---@param value any
function Gui.set(key, value)
	if Settings[key] == value then
		return
	end

	Settings[key] = value
	for _, refresh in ipairs(Gui.refreshers[key] or {}) do
		refresh()
	end

	-- Who is ignored changed: listen to the right fighters.
	if key == "whitelist" or key == "whitelistFriends" then
		Whitelist.apply()
	end

	Config.queueSave()
end

---Redraw a control whenever its setting changes.
---@param key string
---@param refresh function
function Gui.bindRefresh(key, refresh)
	Gui.refreshers[key] = Gui.refreshers[key] or {}
	table.insert(Gui.refreshers[key], refresh)
end

---A short message at the bottom of the window.
---@param text string
function Gui.notify(text)
	if not Gui.toast then
		return
	end

	Gui.toastId = (Gui.toastId or 0) + 1
	local id = Gui.toastId
	Gui.toast.Text = text
	Gui.toast.Visible = true
	task.delay(2, function()
		if Gui.toastId == id and Gui.toast then
			Gui.toast.Visible = false
		end
	end)
end

---Follow the pointer until it is let go, handing each position to a callback.
---@param input InputObject
---@param callback function
function Gui.beginDrag(input, callback)
	Gui.dragging = callback
	callback(input.Position)
end

-- Widgets.

---A card in one of the two columns of a page.
---@param page table
---@param title string
---@param column number
---@return Frame
function Gui.card(page, title, column)
	local parent = page.columns[column]
	local body = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLORS.card,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		LayoutOrder = Gui.nextOrder(parent),
	}, parent)
	corner(body, 10)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, body)
	create("UIPadding", { PaddingBottom = UDim.new(0, 10) }, body)

	local header = create("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	label(header, {
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(1, -28, 1, -4),
		Text = title,
		TextColor3 = COLORS.ink,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
	})

	return body
end

---A key that is being picked, or nil.
Gui.capture = nil

---A small box that shows a key and picks a new one when pressed.
---@param row Frame
---@param key string
local function keyPill(row, key)
	local button = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(60, 22),
		BackgroundColor3 = COLORS.field,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		TextColor3 = COLORS.dim,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		AutoButtonColor = false,
		Text = "",
	}, row)
	corner(button, 5)
	stroke(button, 0.85)

	local function refresh()
		button.Text = Settings[key]
	end

	Gui.bindRefresh(key, refresh)
	refresh()
	connect(button.MouseButton1Click, function()
		button.Text = "..."
		Gui.capture = function(code)
			Gui.capture = nil
			if code == Enum.KeyCode.Escape then
				refresh()
			elseif code == Enum.KeyCode.Backspace then
				Gui.set(key, "None")
				refresh()
			else
				for other, value in pairs(Settings) do
					if other ~= key and string.sub(other, 1, 3) == "key" and value == code.Name then
						Gui.notify(code.Name .. " is already used")
						refresh()
						return
					end
				end

				Gui.set(key, code.Name)
			end
		end
	end)
end

---A checkbox row bound to a setting, with a key box when it has a key setting.
---@param body Frame
---@param title string
---@param key string
---@param keyKey string?
function Gui.toggle(body, title, key, keyKey)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	local box = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(13, 13),
		BackgroundColor3 = COLORS.field,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}, row)
	corner(box, 2)
	local edge = stroke(box, 0.6)

	-- The tick: two short bars.
	local tick = {}
	for index, spec in ipairs({
		{ Vector2.new(4, 7.5), Vector2.new(1.5, 4), -45 },
		{ Vector2.new(7, 6.5), Vector2.new(1.5, 7), 45 },
	}) do
		tick[index] = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(spec[1].X, spec[1].Y),
			Size = UDim2.fromOffset(spec[2].X, spec[2].Y),
			Rotation = spec[3],
			BackgroundColor3 = COLORS.dark,
			BorderSizePixel = 0,
			Visible = false,
		}, box)
	end

	label(row, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, keyKey and -114 or -52, 1, 0), Text = title, TextTruncate = Enum.TextTruncate.AtEnd })
	local hit = create("TextButton", { Size = UDim2.new(1, keyKey and -84 or 0, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)

	local function refresh()
		local on = Settings[key] == true
		box.BackgroundColor3 = on and COLORS.accent or COLORS.field
		box.BackgroundTransparency = on and 0 or 0.2
		edge.Transparency = on and 1 or 0.6
		for _, bar in ipairs(tick) do
			bar.Visible = on
		end
	end

	Gui.bindRefresh(key, refresh)
	refresh()
	connect(hit.MouseButton1Click, function()
		Gui.set(key, not Settings[key])
	end)

	if keyKey then
		keyPill(row, keyKey)
	end
end

---A checkbox row that is not tied to a setting: `read` says whether it is ticked, `write` runs when it is pressed.
---The detail sits at the right. Returns the function that redraws the tick.
---@param body Frame
---@param title string
---@param detail string?
---@param read function
---@param write function
---@return function
function Gui.check(body, title, detail, read, write)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	local box = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(13, 13),
		BackgroundColor3 = COLORS.field,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}, row)
	corner(box, 2)
	local edge = stroke(box, 0.6)

	-- The tick: two short bars.
	local tick = {}
	for index, spec in ipairs({
		{ Vector2.new(4, 7.5), Vector2.new(1.5, 4), -45 },
		{ Vector2.new(7, 6.5), Vector2.new(1.5, 7), 45 },
	}) do
		tick[index] = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(spec[1].X, spec[1].Y),
			Size = UDim2.fromOffset(spec[2].X, spec[2].Y),
			Rotation = spec[3],
			BackgroundColor3 = COLORS.dark,
			BorderSizePixel = 0,
			Visible = false,
		}, box)
	end

	label(row, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(0.55, -38, 1, 0), Text = title, TextTruncate = Enum.TextTruncate.AtEnd })
	if detail then
		label(row, {
			Position = UDim2.new(0.55, 0, 0, 0),
			Size = UDim2.new(0.45, -14, 1, 0),
			Text = detail,
			TextColor3 = COLORS.dim,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end

	local hit = create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
	local function refresh()
		local on = read() == true
		box.BackgroundColor3 = on and COLORS.accent or COLORS.field
		box.BackgroundTransparency = on and 0 or 0.2
		edge.Transparency = on and 1 or 0.6
		for _, bar in ipairs(tick) do
			bar.Visible = on
		end
	end

	refresh()
	connect(hit.MouseButton1Click, write)
	return refresh
end

---A slider bound to a setting.
---@param body Frame
---@param title string
---@param key string
---@param step number
---@param format function Takes the value, gives the text on the right.
function Gui.slider(body, title, key, step, format)
	local minimum, maximum = RANGES[key][1], RANGES[key][2]
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	label(row, { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -94, 0, 16), Text = title, TextColor3 = COLORS.dim, TextSize = 12 })
	local value = label(row, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 4),
		Size = UDim2.fromOffset(70, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = COLORS.ink,
		TextSize = 12,
	})

	local hit = create("TextButton", { Position = UDim2.fromOffset(14, 24), Size = UDim2.new(1, -28, 0, 16), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
	local track = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = COLORS.line,
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
	}, hit)
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0 }, track)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = COLORS.ink,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, track)
	corner(knob, 4)
	stroke(knob, 0.55)

	local function refresh()
		local alpha = math.clamp((Settings[key] - minimum) / (maximum - minimum), 0, 1)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, 0.5)
		value.Text = format(Settings[key])
	end

	Gui.bindRefresh(key, refresh)
	refresh()
	connect(hit.InputBegan, function(input)
		if isPointer(input) then
			Gui.beginDrag(input, function(position)
				local alpha = math.clamp((position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				local picked = minimum + math.floor((maximum - minimum) * alpha / step + 0.5) * step
				Gui.set(key, math.clamp(picked, minimum, maximum))
			end)
		end
	end)
end

---A row of buttons side by side, each { text, callback }.
---@param body Frame
---@param specs table
function Gui.buttons(body, specs)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	create("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 4) }, row)
	create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)

	for index, spec in ipairs(specs) do
		local button = create("TextButton", {
			Size = UDim2.new(1 / #specs, -6 * (#specs - 1) / #specs, 1, 0),
			BackgroundColor3 = COLORS.field,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			Text = spec[1],
			TextColor3 = COLORS.text,
			Font = Enum.Font.GothamMedium,
			TextSize = 11,
			AutoButtonColor = false,
			LayoutOrder = index,
		}, row)
		corner(button, 6)
		stroke(button, 0.85)
		connect(button.MouseButton1Click, spec[2])
	end
end

---Add a tab to the sidebar and return its page of two columns.
---@param name string
---@return table
function Gui.addTab(name)
	local button = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = COLORS.field,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = name,
		TextColor3 = COLORS.dim,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		LayoutOrder = #Gui.tabs + 1,
	}, Gui.tabBar)
	create("UIPadding", { PaddingLeft = UDim.new(0, 10) }, button)
	corner(button, 6)

	local scroller = create("ScrollingFrame", {
		Position = UDim2.fromOffset(SIDEBAR_WIDTH, 0),
		Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = COLORS.dim,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 3,
	}, Gui.window)
	create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 12) }, scroller)

	local columns = {}
	for index = 1, 2 do
		local column = create("Frame", {
			Position = UDim2.new((index - 1) * 0.5, index == 2 and 6 or 0, 0, 0),
			Size = UDim2.new(0.5, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, scroller)
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12) }, column)
		columns[index] = column
	end

	local page = { name = name, button = button, scroller = scroller, columns = columns }
	table.insert(Gui.tabs, page)
	connect(button.MouseButton1Click, function()
		Gui.select(name)
	end)

	return page
end

---Show one tab.
---@param name string
function Gui.select(name)
	for _, page in ipairs(Gui.tabs) do
		local selected = page.name == name
		page.scroller.Visible = selected
		page.button.BackgroundTransparency = selected and 0 or 1
		page.button.TextColor3 = selected and COLORS.ink or COLORS.dim
		page.button.Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium
	end
end

---Show or hide the window.
---@param open boolean
function Gui.setOpen(open)
	Gui.window.Visible = open
	if Gui.opener then
		Gui.opener.Visible = not open
	end
end

-- Window.

---Build the window and everything in it.
function Gui.build()
	Gui.gui = create("ScreenGui", { Name = "Nixiy", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100 })
	Gui.gui.Parent = (gethui and gethui()) or coreGui

	Gui.window = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT),
		BackgroundColor3 = COLORS.bg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
	}, Gui.gui)
	corner(Gui.window, 10)
	stroke(Gui.window, 0.7)

	-- The sidebar holds the name and the tabs, and drags the window.
	local sidebar = create("Frame", {
		Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
		BackgroundColor3 = COLORS.card,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 3,
	}, Gui.window)
	create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 12) }, sidebar)
	label(sidebar, { Size = UDim2.new(1, 0, 0, 30), Text = "Nixiy", TextColor3 = COLORS.ink, Font = Enum.Font.GothamBold, TextSize = 16, ZIndex = 4 })
	label(sidebar, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -8),
		Size = UDim2.new(1, 0, 0, 14),
		Text = "v" .. VERSION,
		TextColor3 = COLORS.dim,
		TextSize = 10,
		ZIndex = 4,
	})

	Gui.tabBar = create("Frame", { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 4 }, sidebar)
	create("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, Gui.tabBar)

	local closeButton = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
		Text = "x",
		TextColor3 = COLORS.dim,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = false,
		ZIndex = 5,
	}, Gui.window)
	connect(closeButton.MouseButton1Click, function()
		Gui.setOpen(false)
	end)

	connect(sidebar.InputBegan, function(input)
		if isPointer(input) then
			local start = input.Position
			local origin = Gui.window.Position
			Gui.beginDrag(input, function(position)
				local moved = position - start
				Gui.window.Position = UDim2.new(origin.X.Scale, origin.X.Offset + moved.X, origin.Y.Scale, origin.Y.Offset + moved.Y)
			end)
		end
	end)

	Gui.toast = label(Gui.window, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.2,
		BackgroundColor3 = COLORS.field,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 6,
	})
	corner(Gui.toast, 3)
	create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, Gui.toast)

	-- A small button that opens the window again once it is closed. It can be dragged; a press that did not move opens.
	Gui.opener = create("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = COLORS.bar,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Text = "N",
		TextColor3 = COLORS.ink,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		AutoButtonColor = false,
		Visible = false,
	}, Gui.gui)
	corner(Gui.opener, 6)
	stroke(Gui.opener, 0.75)
	connect(Gui.opener.InputBegan, function(input)
		if not isPointer(input) then
			return
		end

		local start = input.Position
		local origin = Gui.opener.Position
		local moved = false
		Gui.beginDrag(input, function(position)
			local offset = position - start
			if offset.Magnitude > 4 then
				moved = true
			end

			Gui.opener.Position = UDim2.new(origin.X.Scale, origin.X.Offset + offset.X, origin.Y.Scale, origin.Y.Offset + offset.Y)
		end)
		Gui.openerMoved = function()
			return moved
		end
	end)
	connect(Gui.opener.InputEnded, function(input)
		if isPointer(input) and Gui.openerMoved and not Gui.openerMoved() then
			Gui.setOpen(true)
		end

		Gui.openerMoved = nil
	end)

	local studs = function(value)
		return value .. " studs"
	end
	local milliseconds = function(value)
		return value .. " ms"
	end

	-- Combat: shove and side dash on the left, consecutive block and auto block on the right.
	local combat = Gui.addTab("Combat")

	local shove = Gui.card(combat, "Shove M1", 1)
	Gui.toggle(shove, "Shove M1", "shoveM1", "keyShoveM1")
	Gui.slider(shove, "Delay", "shoveDelay", 10, milliseconds)
	Gui.slider(shove, "Zone range", "shoveRange", 1, studs)
	Gui.toggle(shove, "Show zone", "shoveZone")

	local side = Gui.card(combat, "Side Dash M1", 1)
	Gui.toggle(side, "Side Dash M1", "sideM1", "keySideM1")
	Gui.toggle(side, "Close mode", "closeMode")
	Gui.slider(side, "Close range", "closeRange", 1, studs)
	Gui.slider(side, "Close delay", "closeDelay", 10, milliseconds)
	Gui.toggle(side, "Far mode", "farMode")
	Gui.slider(side, "Far range", "farRange", 1, studs)
	Gui.slider(side, "Far delay", "farDelay", 10, milliseconds)

	local bdc = Gui.card(combat, "Backdash Cancel M1", 1)
	Gui.toggle(bdc, "Backdash Cancel M1", "bdcM1", "keyBdcM1")
	Gui.slider(bdc, "Reach", "bdcReach", 1, studs)
	Gui.toggle(bdc, "Learn per player", "bdcLearn")
	Gui.buttons(bdc, {
		{ "Forget learned players", function()
			BdcM1.forget()
			Gui.notify("Learned players cleared")
		end },
	})

	local consec = Gui.card(combat, "Consecutive Block", 2)
	Gui.toggle(consec, "Consecutive Block", "consecBlock", "keyConsecBlock")
	Gui.slider(consec, "Block chance", "consecChance", 5, function(value)
		return value .. "%"
	end)
	Gui.slider(consec, "Zone range", "consecRange", 1, studs)
	Gui.toggle(consec, "Show zone", "consecZone")

	local block = Gui.card(combat, "Auto Block", 2)
	Gui.toggle(block, "Auto Block", "autoBlock", "keyAutoBlock")
	Gui.toggle(block, "M1 after block", "autoM1")
	Gui.slider(block, "Block range", "blockRange", 1, studs)
	Gui.slider(block, "Hold", "blockHold", 10, milliseconds)
	Gui.toggle(block, "Dash predict", "dashPredict")
	Gui.slider(block, "Predict range", "predictRange", 1, studs)
	Gui.buttons(block, {
		{ "Forget learned M1s", function()
			AutoBlock.forget()
			Gui.notify("Learned M1s cleared")
		end },
	})

	-- Timings: the log, with Copy and Clear.
	local timings = Gui.addTab("Timings")
	local logBody = Gui.card(timings, "Log", 1)
	Gui.toggle(logBody, "Log timings", "timingLog")

	local redrawLog = function() end
	Gui.buttons(logBody, {
		{ "Copy", function()
			if #Log.lines == 0 then
				Gui.notify("Nothing to copy")
			elseif setclipboard then
				setclipboard(table.concat(Log.lines, "\n"))
				Gui.notify("Copied " .. #Log.lines .. " lines")
			else
				Gui.notify("No clipboard here")
			end
		end },
		{ "Clear", function()
			table.clear(Log.lines)
			redrawLog()
			Gui.notify("Log cleared")
		end },
	})

	local viewCard = Gui.card(timings, "Lines", 2)
	local viewRow = create("Frame", { Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(viewCard) }, viewCard)
	create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 2) }, viewRow)
	local logBox = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLORS.field,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = COLORS.dim,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, viewRow)
	corner(logBox, 3)
	local logText = label(logBox, {
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Code,
		TextSize = 10,
	})

	redrawLog = function()
		if #Log.lines == 0 then
			logText.Text = "No lines yet."
			logText.TextColor3 = COLORS.dim
			return
		end

		logText.Text = table.concat(Log.lines, "\n")
		logText.TextColor3 = COLORS.text
		task.defer(function()
			logBox.CanvasPosition = Vector2.new(0, logBox.AbsoluteCanvasSize.Y)
		end)
	end

	Log.onChange = redrawLog
	redrawLog()

	-- Whitelist: players the features ignore.
	local whitelist = Gui.addTab("Whitelist")

	local friendBody = Gui.card(whitelist, "Friends", 1)
	Gui.toggle(friendBody, "Friend check", "whitelistFriends")

	-- How many of the players here are ignored now.
	local ignoredRow = create("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(friendBody) }, friendBody)
	label(ignoredRow, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -90, 1, 0), Text = "Ignored now" })
	local ignoredCount = label(ignoredRow, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(70, 18),
		Text = "0",
		TextColor3 = COLORS.dim,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local listBody = Gui.card(whitelist, "Players in server", 2)
	local emptyNote = label(listBody, {
		Size = UDim2.new(1, 0, 0, 26),
		Text = "No other players",
		TextColor3 = COLORS.dim,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 2,
	})

	local playerRows = {}
	local shownSignature = nil

	---Redraw every tick from the list: ticked when the player is ignored.
	local function paintRows()
		for _, refresh in ipairs(playerRows) do
			refresh()
		end

		local count = 0
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer and Whitelist.has(player) then
				count += 1
			end
		end

		ignoredCount.Text = tostring(count)
	end

	---One row per other player: the display name, the username beside it, and a tick.
	local function rebuildPlayers()
		for _, child in ipairs(listBody:GetChildren()) do
			if child:IsA("Frame") and child.LayoutOrder > 1 then
				child:Destroy()
			end
		end

		table.clear(playerRows)

		local players = {}
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer then
				table.insert(players, player)
			end
		end

		table.sort(players, function(a, b)
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)

		emptyNote.Visible = #players == 0
		emptyNote.LayoutOrder = 2
		Gui.orders[listBody] = 2
		for _, player in ipairs(players) do
			local friend = Whitelist.friends[player.UserId] == true
			local refresh = Gui.check(listBody, player.DisplayName, "@" .. player.Name .. (friend and "  -  friend" or ""), function()
				return Whitelist.has(player)
			end, function()
				Gui.set("whitelist", Whitelist.listFor(player, not Whitelist.manual(player)))
			end)

			table.insert(playerRows, refresh)
		end

		paintRows()
	end

	---Rebuild the list when someone joins, leaves or turns out to be a friend; otherwise only redraw the ticks.
	function Whitelist.redraw()
		local parts = {}
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer then
				table.insert(parts, player.UserId .. (Whitelist.friends[player.UserId] and "f" or ""))
			end
		end

		table.sort(parts)
		local signature = table.concat(parts, ",")
		if signature ~= shownSignature then
			shownSignature = signature
			rebuildPlayers()
		else
			paintRows()
		end
	end

	Gui.bindRefresh("whitelist", paintRows)
	Gui.bindRefresh("whitelistFriends", paintRows)
	Whitelist.redraw()

	-- Settings: the menu key.
	local settings = Gui.addTab("Settings")
	local window = Gui.card(settings, "Window", 1)
	local menuRow = create("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(window) }, window)
	label(menuRow, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -90, 1, 0), Text = "Menu key" })
	keyPill(menuRow, "keyMenu")

	Gui.select("Combat")
end

-- Keys.

---Toggle a feature by its key, or hide the window.
---@param input InputObject
---@param processed boolean
local function onInput(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end

	if Gui.capture then
		Gui.capture(input.KeyCode)
		return
	end

	if processed or userInputService:GetFocusedTextBox() then
		return
	end

	if input.KeyCode == keyOf(Settings.keyMenu) then
		Gui.setOpen(not Gui.window.Visible)
		return
	end

	for _, spec in ipairs({
		{ "keyShoveM1", "shoveM1", "Shove M1" },
		{ "keyConsecBlock", "consecBlock", "Consecutive Block" },
		{ "keySideM1", "sideM1", "Side Dash M1" },
		{ "keyAutoBlock", "autoBlock", "Auto Block" },
		{ "keyBdcM1", "bdcM1", "Backdash Cancel M1" },
	}) do
		if input.KeyCode == keyOf(Settings[spec[1]]) then
			Gui.set(spec[2], not Settings[spec[2]])
			Gui.notify(spec[3] .. (Settings[spec[2]] and " on" or " off"))
		end
	end
end

-- Lifecycle.

---Let go of everything and remove the window.
function Nixiy.detach()
	if Nixiy.detached then
		return
	end

	Nixiy.detached = true
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end

	table.clear(connections)
	for model in pairs(Enemies.byModel) do
		Enemies.remove(model)
	end

	Shove.reset()
	Consec.reset()
	SideDash.reset()
	AutoBlock.reset()
	Zone.destroy()
	Config.save()
	Config.closed = true
	if Gui.gui then
		Gui.gui:Destroy()
	end

	if shared.Nixiy == Nixiy then
		shared.Nixiy = nil
	end
end

---Start everything.
local function initialize()
	Config.load()
	AutoBlock.loadLearned()
	Gui.build()

	connect(userInputService.InputChanged, function(input)
		if Gui.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			Gui.dragging(input.Position)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		if isPointer(input) then
			Gui.dragging = nil
		end
	end)
	connect(userInputService.InputBegan, onInput)

	-- Before the physics step as well as after it, so nothing waits a frame longer than it has to.
	local function step()
		Nixiy.guard("shove", Shove.step, os.clock(), getSelf())
		Nixiy.guard("consec", Consec.step, os.clock(), getSelf())
		Nixiy.guard("side dash", SideDash.step, os.clock(), getSelf())
		Nixiy.guard("dash predict", AutoBlock.predictStep, os.clock(), getSelf())
		Nixiy.guard("swing watch", AutoBlock.watchStep, os.clock(), getSelf())
		Nixiy.guard("bdc m1", BdcM1.step, os.clock(), getSelf())
	end

	connect(runService.PreSimulation, step)
	connect(runService.Heartbeat, step)
	connect(runService.Heartbeat, function()
		Nixiy.guard("zone", Zone.step)
	end)
	connect(localPlayer.CharacterRemoving, function()
		Shove.reset()
		Consec.reset()
		SideDash.reset()
		BdcM1.reset()
		AutoBlock.reset()
	end)
	Enemies.start()
	Whitelist.start()

	shared.Nixiy = Nixiy
	Gui.notify("Nixiy " .. VERSION .. " loaded")
end

---@param error string
local function onInitializeError(error)
	warn("Nixiy failed to start.")
	warn(error)
	warn(debug.traceback())
	Nixiy.detach()
end

xpcall(initialize, onInitializeError)

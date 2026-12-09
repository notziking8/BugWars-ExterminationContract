--!nocheck
-- Headless Roblox emulation for Lune. Loads the Rojo-built place, emulates the engine
-- services the game uses (signals, remotes, players, characters, a simulated clock and
-- task scheduler) and runs the real game scripts. Instance properties are validated by
-- Lune's reflection database, so a misspelled property name fails here like in Studio.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local H = {}
H.errors = {}
H.simT = 1000
H.log = {}

---------------------------------------------------------------- scheduler (simulated time)
local queue = {}
local function schedule(at, thread, args)
	table.insert(queue, { at = at, thread = thread, args = args })
end

local function report(err, thread)
	local tb = debug.traceback(thread or coroutine.running(), tostring(err))
	table.insert(H.errors, tb)
	print("[ERROR] " .. tb)
end

local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		report(err, thread)
	end
end

local task = {}
function task.spawn(f, ...)
	local th = if type(f) == "thread" then f else coroutine.create(f)
	resume(th, ...)
	return th
end
function task.defer(f, ...)
	local th = if type(f) == "thread" then f else coroutine.create(f)
	schedule(H.simT, th, table.pack(...))
	return th
end
function task.delay(t, f, ...)
	local th = if type(f) == "thread" then f else coroutine.create(f)
	schedule(H.simT + (t or 0), th, table.pack(...))
	return th
end
function task.wait(t)
	local th = coroutine.running()
	schedule(H.simT + (t or 0.03), th, table.pack())
	coroutine.yield()
	return t or 0.03
end
function task.cancel() end
H.task = task

function H.runDue()
	local i = 1
	while i <= #queue do
		local q = queue[i]
		if q.at <= H.simT then
			table.remove(queue, i)
			if coroutine.status(q.thread) == "suspended" then
				resume(q.thread, table.unpack(q.args, 1, q.args.n or #q.args))
			end
		else
			i += 1
		end
	end
end

---------------------------------------------------------------- signals
local Signal = {}
Signal.__index = Signal
function Signal.new(name)
	return setmetatable({ name = name, conns = {} }, Signal)
end
function Signal:Connect(fn)
	local c = { fn = fn, connected = true }
	table.insert(self.conns, c)
	c.Disconnect = function()
		c.connected = false
	end
	return c
end
function Signal:Once(fn)
	local c
	c = self:Connect(function(...)
		c.Disconnect()
		fn(...)
	end)
	return c
end
function Signal:Fire(...)
	for _, c in table.clone(self.conns) do
		if c.connected then
			task.spawn(c.fn, ...)
		end
	end
end
function Signal:Wait()
	local th = coroutine.running()
	self:Once(function(...)
		resume(th, ...)
	end)
	return coroutine.yield()
end
H.Signal = Signal

local signals = {}
local function sig(inst, name)
	local key = inst:GetDebugId() .. "/" .. name
	if not signals[key] then
		signals[key] = Signal.new(name)
	end
	return signals[key]
end
H.sig = sig

---------------------------------------------------------------- engine stubs
local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function prop(class, name, getter, setter)
	roblox.implementProperty(class, name, getter, setter)
end
local function method(class, name, fn)
	roblox.implementMethod(class, name, fn)
end

-- events used by the game
for _, spec in {
	{ "RemoteEvent", "OnServerEvent" }, { "RemoteEvent", "OnClientEvent" },
	{ "UnreliableRemoteEvent", "OnServerEvent" }, { "UnreliableRemoteEvent", "OnClientEvent" },
	{ "RunService", "Heartbeat" }, { "RunService", "RenderStepped" }, { "RunService", "PreSimulation" }, { "RunService", "Stepped" },
	{ "Players", "PlayerAdded" }, { "Players", "PlayerRemoving" },
	{ "Player", "CharacterAdded" }, { "Humanoid", "Died" },
	{ "Instance", "Destroying" }, { "Instance", "ChildAdded" },
	{ "Sound", "Ended" },
	{ "GuiButton", "MouseButton1Click" },
	{ "UserInputService", "InputBegan" }, { "UserInputService", "InputEnded" }, { "UserInputService", "InputChanged" },
	{ "ProximityPromptService", "PromptTriggered" },
} do
	prop(spec[1], spec[2], function(self)
		return sig(self, spec[2])
	end)
end
method("Instance", "GetAttributeChangedSignal", function(self, name)
	return sig(self, "attr:" .. name)
end)
method("Instance", "GetPropertyChangedSignal", function(self, name)
	return sig(self, "prop:" .. name)
end)

method("Instance", "WaitForChild", function(self, name, timeout)
	local c = self:FindFirstChild(name)
	if c == nil and timeout == nil then
		error("WaitForChild: " .. self:GetFullName() .. "." .. name .. " does not exist (would hang forever)")
	end
	return c
end)

-- remotes: record traffic, let the harness inspect it
H.traffic = {}
local function record(remote, target, ...)
	local name = remote.Name
	H.traffic[name] = (H.traffic[name] or 0) + 1
	if H.onRemote then
		H.onRemote(name, target, ...)
	end
end
for _, cls in { "RemoteEvent", "UnreliableRemoteEvent" } do
	method(cls, "FireAllClients", function(self, ...)
		record(self, "all", ...)
	end)
	method(cls, "FireClient", function(self, pl, ...)
		assert(pl ~= nil and pl.ClassName == "Player", "FireClient needs a Player")
		record(self, pl, ...)
	end)
	method(cls, "FireServer", function(self, ...)
		record(self, "server", ...)
	end)
end

method("RunService", "IsServer", function()
	return H.isServer
end)
method("RunService", "IsClient", function()
	return not H.isServer
end)
method("RunService", "IsStudio", function()
	return true
end)
method("RunService", "BindToRenderStep", function(self, _name, _prio, fn)
	sig(self, "RenderStepped"):Connect(fn)
end)

method("DataModel", "BindToClose", function() end)
method("DataStoreService", "GetDataStore", function()
	error("DataStore unavailable in harness")
end)
method("CollectionService", "AddTag", function(_, inst, tag)
	inst:AddTag(tag)
end)
method("Workspace", "GetServerTimeNow", function()
	return H.simT
end)

-- BasePart conveniences the engine computes
for _, cls in { "BasePart", "Part", "WedgePart", "SpawnLocation", "MeshPart", "TrussPart", "CornerWedgePart" } do
	prop(cls, "Position", function(self)
		return self.CFrame.Position
	end, function(self, v)
		self.CFrame = CFrame.new(v) * (self.CFrame - self.CFrame.Position)
	end)
	prop(cls, "AssemblyLinearVelocity", function()
		return Vector3.zero
	end, function() end)
end

-- terrain
for _, m in { "FillBlock", "FillBall", "FillWedge", "Clear", "SetMaterialColor", "WriteVoxels" } do
	method("Terrain", m, function() end)
end

-- model helpers
local function parts(model)
	local out = {}
	if model:IsA("BasePart") then
		table.insert(out, model)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end
method("Model", "GetPivot", function(self)
	local pp = self.PrimaryPart
	if pp then
		return pp.CFrame
	end
	local p = parts(self)[1]
	return if p then p.CFrame else CFrame.new()
end)
method("Model", "PivotTo", function(self, cf)
	local pivot = self:GetPivot()
	for _, p in parts(self) do
		p.CFrame = cf * pivot:ToObjectSpace(p.CFrame)
	end
end)
method("Model", "ScaleTo", function(self, s)
	assert(type(s) == "number" and s > 0, "ScaleTo needs a positive number")
end)
method("Model", "GetScale", function()
	return 1
end)
method("Model", "GetBoundingBox", function(self)
	return self:GetPivot(), Vector3.new(4, 4, 4)
end)
method("Model", "GetExtentsSize", function()
	return Vector3.new(4, 4, 4)
end)

-- players
H.players = {}
method("Players", "GetPlayers", function()
	return table.clone(H.players)
end)

local function newCharacter(name)
	local char = Instance.new("Model")
	char.Name = name
	local function p(n, size, y)
		local part = Instance.new("Part")
		part.Name = n
		part.Size = size
		part.CFrame = CFrame.new(0, y, 0)
		part.Parent = char
		return part
	end
	local hrp = p("HumanoidRootPart", Vector3.new(2, 2, 1), 3)
	p("Head", Vector3.new(1.2, 1.2, 1.2), 5.2)
	local ut = p("UpperTorso", Vector3.new(2, 1.6, 1), 3.6)
	p("LowerTorso", Vector3.new(2, 0.4, 1), 2.6)
	for _, side in { "Left", "Right" } do
		local ua = p(side .. "UpperArm", Vector3.new(1, 1.2, 1), 3.8)
		p(side .. "LowerArm", Vector3.new(1, 1.1, 1), 2.8)
		p(side .. "Hand", Vector3.new(1, 0.3, 1), 2.1)
		p(side .. "UpperLeg", Vector3.new(1, 1.2, 1), 1.9)
		p(side .. "LowerLeg", Vector3.new(1, 1.1, 1), 0.9)
		p(side .. "Foot", Vector3.new(1, 0.3, 1), 0.2)
		local m = Instance.new("Motor6D")
		m.Name = side .. "Shoulder"
		m.Parent = ua
	end
	local waist = Instance.new("Motor6D")
	waist.Name = "Waist"
	waist.Parent = ut
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Parent = char:FindFirstChild("Head")
	local hum = Instance.new("Humanoid")
	for k, v in { Health = 100, MaxHealth = 100, WalkSpeed = 16, AutoRotate = true, CameraOffset = Vector3.zero, MoveDirection = Vector3.zero } do
		pcall(function()
			hum[k] = v
		end)
	end
	hum.Parent = char
	char.PrimaryPart = hrp
	return char
end

function H.addPlayer(Players, name, userId)
	local pl = Instance.new("Player")
	pl.Name = name
	pl.DisplayName = name
	pl.UserId = userId
	pl.Parent = Players
	table.insert(H.players, pl)
	sig(Players, "PlayerAdded"):Fire(pl)
	return pl
end

method("Player", "LoadCharacter", function(self)
	local old = self.Character
	if old then
		old:Destroy()
	end
	local char = newCharacter(self.Name)
	local spawn = nil
	for _, d in H.game.Workspace:GetDescendants() do
		if d.ClassName == "SpawnLocation" then
			spawn = d
		end
	end
	if spawn then
		char:PivotTo(spawn.CFrame + Vector3.new(0, 3, 0))
	end
	char.Parent = H.game.Workspace
	self.Character = char
	sig(self, "CharacterAdded"):Fire(char)
end)

---------------------------------------------------------------- module loader
local cache = {}
local env

local function load(scriptInst)
	local src = scriptInst.Source
	local fn = luau.load(src, {
		debugName = scriptInst:GetFullName(),
		environment = (function()
			local e = table.clone(env)
			e.script = scriptInst
			return e
		end)(),
	})
	return fn
end

local function requireInst(m)
	if type(m) ~= "userdata" then
		error("require expects a ModuleScript, got " .. typeof(m))
	end
	local key = m:GetFullName()
	if cache[key] ~= nil then
		return cache[key].value
	end
	local fn = load(m)
	local result = fn()
	cache[key] = { value = result }
	return result
end
H.require = requireInst

-- Random shim
local RandomMt = {}
RandomMt.__index = RandomMt
function RandomMt:NextNumber(a, b)
	a, b = a or 0, b or 1
	return a + math.random() * (b - a)
end
function RandomMt:NextInteger(a, b)
	return math.random(a, b)
end
local Random = {
	new = function()
		return setmetatable({}, RandomMt)
	end,
}

function H.boot(placePath, isServer)
	H.isServer = isServer
	local game = roblox.deserializePlace(fs.readFile(placePath))
	H.game = game
	local ws = game:GetService("Workspace")
	if not ws:FindFirstChildOfClass("Terrain") then
		local t = Instance.new("Terrain")
		t.Parent = ws
	end
	prop("Workspace", "Terrain", function(self)
		return self:FindFirstChildOfClass("Terrain")
	end)
	local fakeOs = setmetatable({
		clock = function()
			return H.simT
		end,
	}, { __index = os })
	env = {
		game = game,
		workspace = ws,
		Instance = Instance,
		Vector3 = Vector3,
		Vector2 = roblox.Vector2,
		Region3 = roblox.Region3,
		CFrame = CFrame,
		Color3 = roblox.Color3,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		NumberRange = roblox.NumberRange,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Rect = roblox.Rect,
		Font = roblox.Font,
		Enum = roblox.Enum,
		BrickColor = roblox.BrickColor,
		PhysicalProperties = roblox.PhysicalProperties,
		Random = Random,
		TweenInfo = { new = function(...)
			return { ... }
		end },
		RaycastParams = { new = function()
			return {}
		end },
		task = task,
		require = requireInst,
		warn = function(...)
			print("[warn]", ...)
		end,
		os = fakeOs,
		tick = function()
			return H.simT
		end,
		time = function()
			return H.simT
		end,
		typeof = typeof,
	}
	H.game = game
	H.env = env
	return game
end

function H.runScript(scriptInst)
	task.spawn(function()
		load(scriptInst)()
	end)
end

function H.step(dt)
	H.simT += dt
	H.runDue()
	local RunService = H.game:GetService("RunService")
	sig(RunService, "Heartbeat"):Fire(dt)
end

return H

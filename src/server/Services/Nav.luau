-- Bug navigation around and through walk-in buildings.
-- The bug simulation is flat (2D, with Colliders for walls), so buildings tell it where
-- their doors and stairwells are and how high each floor is. A bug chasing someone into
-- a building heads for the nearest door; one chasing them upstairs goes to the
-- stairwell and climbs it a floor at a time. Bugs that wander out of a building while
-- up a floor drop to the ground. The main facility's basement is its own walking layer
-- (Colliders layer "basement"): bugs go down its ramp after a player hiding there.
local Nav = {}

export type Door = { pos: Vector3, out: Vector3 }
export type Bld = {
	name: string,
	cx: number,
	cz: number,
	hw: number,
	hd: number,
	enterable: boolean,
	doors: { Door },
	stair: Vector3,
	levels: { number }, -- walkable heights: ground floor, upper floors..., roof
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ground = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ground"))
local Colliders = require(script.Parent.Colliders)

local list: { Bld } = {}

---------------------------------------------------------------- rooms: flow fields
-- Inside a building the bugs follow a flow field over a 2-stud grid of the floor plan
-- (built lazily from the bug colliders, so partitions and their doorways are honoured).
-- One field per goal cell, a few cached per building.
local CELL = 2
local MAX_FIELDS = 10

type Grid = { x0: number, z0: number, nx: number, nz: number, free: { boolean }, fields: { [number]: { number } }, order: { number } }

local function gridFor(b: any): Grid
	if b.grid then
		return b.grid
	end
	local nx, nz = math.ceil(b.hw * 2 / CELL), math.ceil(b.hd * 2 / CELL)
	local x0, z0 = b.cx - b.hw, b.cz - b.hd
	local free = table.create(nx * nz, false)
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			free[j * nx + i + 1] = not Colliders.blocked(x0 + (i + 0.5) * CELL, z0 + (j + 0.5) * CELL, 1.0, b.layer)
		end
	end
	local g: Grid = { x0 = x0, z0 = z0, nx = nx, nz = nz, free = free, fields = {}, order = {} }
	b.grid = g
	return g
end

local function cellOf(g: Grid, x: number, z: number): (number, number)
	return math.clamp(math.floor((x - g.x0) / CELL), 0, g.nx - 1), math.clamp(math.floor((z - g.z0) / CELL), 0, g.nz - 1)
end

-- nearest free cell (walls swallow a cell or two around a bug's centre)
local function freeNear(g: Grid, i: number, j: number): number?
	for r = 0, 3 do
		for dj = -r, r do
			for di = -r, r do
				local ii, jj = i + di, j + dj
				if ii >= 0 and jj >= 0 and ii < g.nx and jj < g.nz and g.free[jj * g.nx + ii + 1] then
					return jj * g.nx + ii + 1
				end
			end
		end
	end
	return nil
end

local function field(g: Grid, goal: number): { number }
	local f = g.fields[goal]
	if f then
		return f
	end
	f = table.create(g.nx * g.nz, math.huge)
	f[goal] = 0
	local queue, head = { goal }, 1
	while head <= #queue do
		local k = queue[head]
		head += 1
		local i, j = (k - 1) % g.nx, (k - 1) // g.nx
		local d = f[k] + 1
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ii, jj = i + o[1], j + o[2]
			if ii >= 0 and jj >= 0 and ii < g.nx and jj < g.nz then
				local kk = jj * g.nx + ii + 1
				if g.free[kk] and f[kk] > d then
					f[kk] = d
					table.insert(queue, kk)
				end
			end
		end
	end
	g.fields[goal] = f
	table.insert(g.order, goal)
	if #g.order > MAX_FIELDS then
		g.fields[table.remove(g.order, 1)] = nil
	end
	return f
end

local function centre(g: Grid, k: number, y: number): Vector3
	local i, j = (k - 1) % g.nx, (k - 1) // g.nx
	return Vector3.new(g.x0 + (i + 0.5) * CELL, y, g.z0 + (j + 0.5) * CELL)
end

-- straight line from a to b crosses only open cells (cells off the grid count as open)
local function seen(g: Grid, a: Vector3, b: Vector3): boolean
	local dx, dz = b.X - a.X, b.Z - a.Z
	local n = math.ceil(math.sqrt(dx * dx + dz * dz) / (CELL * 0.25))
	for s = 1, n do
		local t = s / n
		local i = math.floor((a.X + dx * t - g.x0) / CELL)
		local j = math.floor((a.Z + dz * t - g.z0) / CELL)
		if i >= 0 and j >= 0 and i < g.nx and j < g.nz and not g.free[j * g.nx + i + 1] then
			return false
		end
	end
	return true
end

-- a point a few cells along the shortest path from `from` to `to` inside building b
local function stepToward(b: any, from: Vector3, to: Vector3): Vector3
	local g = gridFor(b)
	local gi, gj = cellOf(g, to.X, to.Z)
	local goal = freeNear(g, gi, gj)
	local fi, fj = cellOf(g, from.X, from.Z)
	local start = freeNear(g, fi, fj)
	if not goal or not start then
		return to
	end
	local f = field(g, goal)
	if f[start] == math.huge then
		return to -- unreachable on this plan: let the walls sort it out
	end
	-- walk a few cells down the field, then aim at the furthest one in plain sight:
	-- aiming past a corner would push the bug into it
	local path = {}
	local k = start
	for _ = 1, 4 do
		if f[k] == 0 then
			break
		end
		local i, j = (k - 1) % g.nx, (k - 1) // g.nx
		local best = k
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local ii, jj = i + o[1], j + o[2]
			if ii >= 0 and jj >= 0 and ii < g.nx and jj < g.nz then
				local kk = jj * g.nx + ii + 1
				-- diagonals only when both sides are open (no corner cutting)
				local ok = o[1] == 0 or o[2] == 0 or (g.free[j * g.nx + ii + 1] and g.free[jj * g.nx + i + 1])
				if ok and f[kk] < f[best] then
					best = kk
				end
			end
		end
		if best == k then
			break
		end
		k = best
		table.insert(path, k)
	end
	if #path == 0 then
		return to
	end
	for n = #path, 1, -1 do
		local kk = path[n]
		local p = if f[kk] == 0 then to else centre(g, kk, to.Y)
		if n == 1 or seen(g, from, p) then
			return p
		end
	end
	return to
end

-- a bug that stops making progress (wedged against props, or in a pocket of wall and
-- junk) gets a flow field over a small window around it and its goal, kept for the detour
function Nav.detour(state: any, bugPos: Vector3, goal: Vector3): (Vector3, boolean)
	local w = state.win
	if not w then
		local half = math.clamp(math.max(math.abs(goal.X - bugPos.X), math.abs(goal.Z - bugPos.Z)) / 2 + 12, 16, 40)
		local mx, mz = (bugPos.X + goal.X) / 2, (bugPos.Z + goal.Z) / 2
		-- keep the bug well inside the window even when the goal is far away
		mx = math.clamp(mx, bugPos.X - half + 8, bugPos.X + half - 8)
		mz = math.clamp(mz, bugPos.Z - half + 8, bugPos.Z + half - 8)
		w = { cx = mx, cz = mz, hw = half, hd = half }
		state.win = w
	end
	local p = stepToward(w, bugPos, goal)
	return p, p ~= goal
end

function Nav.clear()
	table.clear(list)
	Nav.setBasement(nil)
end

function Nav.addBuilding(b: Bld)
	table.insert(list, b)
end

function Nav.buildings(): { Bld }
	return list
end

-- the building whose footprint (shrunk by pad) contains x, z
function Nav.at(x: number, z: number, pad: number?): Bld?
	local p = pad or 0
	for _, b in list do
		if math.abs(x - b.cx) < b.hw - p and math.abs(z - b.cz) < b.hd - p then
			return b
		end
	end
	return nil
end

-- floor index (0 = ground) for something standing with its feet at y
function Nav.level(b: Bld, feetY: number): number
	local k = 0
	for i, h in b.levels do
		if feetY >= h - 1.5 then
			k = i - 1
		end
	end
	return k
end

local function nearestDoor(b: Bld, from: Vector3): Door?
	local best, bd = nil, math.huge
	for _, d in b.doors do
		local dist = (Vector3.new(d.pos.X, 0, d.pos.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
		if dist < bd then
			best, bd = d, dist
		end
	end
	return best
end

local function flatDist(a: Vector3, b: Vector3): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- through the doorway: aim at the near side first, then the far side
local function viaDoor(bug: Vector3, d: Door, goingIn: boolean): Vector3
	local inside = d.pos - d.out * 5
	local outside = d.pos + d.out * 5
	local first, second = if goingIn then outside else inside, if goingIn then inside else outside
	if flatDist(bug, first) > 3 and flatDist(bug, second) > flatDist(first, second) then
		return first
	end
	return second
end

-- Where a chasing bug should walk this tick, and whether that's a waypoint (door,
-- stairwell) rather than the target itself.
-- state: per-bug table { bld = Bld?, level = number, climbTo = number? }
local function inside(b: Bld, p: Vector3): boolean
	return math.abs(p.X - b.cx) < b.hw and math.abs(p.Z - b.cz) < b.hd
end

---------------------------------------------------------------- outside: go around
-- first building footprint (grown by pad) that the segment a -> b passes through
local function blocking(a: Vector3, b: Vector3, pad: number, skip: Bld?): (Bld?, number)
	local best, bt = nil, math.huge
	local dx, dz = b.X - a.X, b.Z - a.Z
	for _, bl in list do
		if bl ~= skip then
			local t0, t1 = 0, 1
			local ok = true
			for axis = 1, 2 do
				local p, d, lo, hi
				if axis == 1 then
					p, d, lo, hi = a.X, dx, bl.cx - bl.hw - pad, bl.cx + bl.hw + pad
				else
					p, d, lo, hi = a.Z, dz, bl.cz - bl.hd - pad, bl.cz + bl.hd + pad
				end
				if math.abs(d) < 1e-6 then
					if p < lo or p > hi then
						ok = false
					end
				else
					local u0, u1 = (lo - p) / d, (hi - p) / d
					if u0 > u1 then
						u0, u1 = u1, u0
					end
					t0, t1 = math.max(t0, u0), math.min(t1, u1)
					if t0 > t1 then
						ok = false
					end
				end
			end
			if ok and t0 < bt then
				best, bt = bl, t0
			end
		end
	end
	return best, bt
end

-- the corner of bl (grown by a margin) to head for so the path wraps around it
local function around(bl: Bld, from: Vector3, goal: Vector3): Vector3
	local m = 6
	local best, bd = nil, math.huge
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local c = Vector3.new(bl.cx + sx * (bl.hw + m), from.Y, bl.cz + sz * (bl.hd + m))
			if flatDist(from, c) > 2 then
				local hit = blocking(from, c, -0.5, nil) -- strict: a bug hugging the wall can still leave it
				if hit ~= bl then
					local d = flatDist(from, c) + flatDist(c, goal)
					if d < bd then
						best, bd = c, d
					end
				end
			end
		end
	end
	return best or goal
end

local route

local function routeAbove(state: any, bugPos: Vector3, targetPos: Vector3, targetFeetY: number): (Vector3, boolean)
	if #list == 0 then
		return targetPos, false
	end
	local goal, isWaypoint = route(state, bugPos, targetPos, targetFeetY)
	-- inside a building, walk the floor plan rather than straight at the goal
	local b = state.bld
	if b and b.enterable and inside(b, goal) then
		local step = stepToward(b, bugPos, goal)
		if step ~= goal then
			return step, true
		end
	end
	-- outside: wrap around buildings in the way instead of pushing into their walls
	if not b then
		local goalIn = Nav.at(goal.X, goal.Z, 0)
		local hit = blocking(bugPos, goal, 1, goalIn)
		if hit and not inside(hit, bugPos) then
			-- hugging its wall (or standing in a doorway): step straight out first, so
			-- the way round doesn't clip a door jamb
			local dx = math.abs(bugPos.X - hit.cx) - hit.hw
			local dz = math.abs(bugPos.Z - hit.cz) - hit.hd
			if math.max(dx, dz) < 3 then
				if dx > dz then
					return Vector3.new(hit.cx + math.sign(bugPos.X - hit.cx) * (hit.hw + 6), bugPos.Y, bugPos.Z), true
				end
				return Vector3.new(bugPos.X, bugPos.Y, hit.cz + math.sign(bugPos.Z - hit.cz) * (hit.hd + 6)), true
			end
			return around(hit, bugPos, goal), true
		end
	end
	return goal, isWaypoint
end

---------------------------------------------------------------- the facility basement
-- base: { area = {cx, cz, hw, hd, layer}, entry = hall floor just short of the ramp,
-- down = halfway down the ramp, top = just inside the top of the ramp }
local base: any = nil

function Nav.setBasement(bm: any?)
	base = bm
end

-- is someone with feet at feetY down in the basement (or on its ramp)?
local function underAt(p: Vector3, feetY: number): boolean
	local kind, fy = Ground.basementAt(p.X, p.Z)
	if kind == "room" then
		return feetY < fy + 6
	end
	return kind == "ramp" and feetY < fy + 4
end
Nav.underAt = underAt

-- where a bug heads next to reach targetPos. state.under: the bug is in the basement
-- layer (the Bugs service sets it as the bug walks onto or off the ramp).
function Nav.route(state: any, bugPos: Vector3, targetPos: Vector3, targetFeetY: number): (Vector3, boolean)
	if base then
		local targetDown = underAt(targetPos, targetFeetY)
		if state.under then
			if targetDown then
				local p = stepToward(base.area, bugPos, targetPos)
				return p, p ~= targetPos
			end
			-- back up: to the foot of the ramp, then straight up and out
			if Ground.basementAt(bugPos.X, bugPos.Z) == "ramp" then
				return base.entry, true
			end
			return stepToward(base.area, bugPos, base.top), true
		elseif targetDown then
			-- in front of the ramp (between the entry point and its top): straight down it
			local e = base.entry
			if math.abs(bugPos.X - e.X) < 4 and bugPos.Z < e.Z + 2.5 and bugPos.Z > base.top.Z then
				return base.down, true
			end
			local p = routeAbove(state, bugPos, base.entry, base.entry.Y)
			return p, true
		end
	end
	return routeAbove(state, bugPos, targetPos, targetFeetY)
end

function route(state: any, bugPos: Vector3, targetPos: Vector3, targetFeetY: number): (Vector3, boolean)
	local here = Nav.at(bugPos.X, bugPos.Z, 0)
	if state.level > 0 and here ~= state.bld then
		-- walked out of the building up a floor: it drops (handled by the caller)
		state.level, state.climbTo, state.bld = 0, nil, nil
	end
	if state.level == 0 and here then
		state.bld = here
	elseif state.level == 0 then
		state.bld = nil
	end
	local there = Nav.at(targetPos.X, targetPos.Z, 0)
	local want = if there and there.enterable then Nav.level(there, targetFeetY) else 0

	-- already in the right building: sort out the floor, then go straight for them
	if there and there == state.bld and there.enterable then
		if state.level == want and not state.climbTo then
			return targetPos, false
		end
		state.climbTo = if flatDist(bugPos, there.stair) < 7 then want else state.climbTo
		return there.stair, true
	end
	-- in a different building (or none): come down, then get out
	local b = state.bld
	if b then
		if state.level > 0 then
			if flatDist(bugPos, b.stair) < 7 then
				state.climbTo = 0
			end
			return b.stair, true
		end
		local d = nearestDoor(b, targetPos)
		if d then
			return viaDoor(bugPos, d, false), true
		end
		return targetPos, false
	end
	-- outside, and they're in a building: find a way in
	if there and there.enterable then
		local d = nearestDoor(there, bugPos)
		if d then
			return viaDoor(bugPos, d, true), true
		end
	end
	return targetPos, false
end

return Nav

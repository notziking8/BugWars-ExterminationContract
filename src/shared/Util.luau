-- Small shared helpers.
local Util = {}

local rng = Random.new()
Util.rng = rng

function Util.rand(a: number, b: number): number
	return a + rng:NextNumber() * (b - a)
end

function Util.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Util.dist2D(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- random point in a ring around the origin (XZ plane)
function Util.ring(center: Vector3, minR: number, maxR: number): Vector3
	local a = rng:NextNumber() * math.pi * 2
	local r = minR + rng:NextNumber() * (maxR - minR)
	return Vector3.new(center.X + math.cos(a) * r, center.Y, center.Z + math.sin(a) * r)
end

function Util.pickWeighted(tbl: { [string]: any }): string
	local total = 0
	local keys = {}
	for k, v in tbl do
		total += v.weight
		table.insert(keys, k)
	end
	table.sort(keys)
	local r = rng:NextNumber() * total
	for _, k in keys do
		r -= tbl[k].weight
		if r <= 0 then
			return k
		end
	end
	return keys[1]
end

function Util.pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

function Util.fmtTime(t: number): string
	t = math.max(0, math.ceil(t))
	return string.format("%d:%02d", t // 60, t % 60)
end

function Util.commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

-- rotate a flat direction around Y
function Util.rotY(v: Vector3, a: number): Vector3
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c - v.Z * s, v.Y, v.X * s + v.Z * c)
end

-- ray (origin, unit dir) vs sphere; returns distance along ray or nil
function Util.raySphere(o: Vector3, d: Vector3, c: Vector3, r: number): number?
	local oc = o - c
	local b = oc:Dot(d)
	local cc = oc:Dot(oc) - r * r
	local h = b * b - cc
	if h < 0 then
		return nil
	end
	local t = -b - math.sqrt(h)
	if t < 0 then
		t = -b + math.sqrt(h)
		if t < 0 then
			return nil
		end
	end
	return t
end

return Util

-- Field hardware dropped in crates: auto-turrets, chem drones, electric bug traps,
-- incendiary units, shield generators (timed) and the instant ammo pack / cryo canister.
-- Ported from the prototype's deployGear()/updateDeployed().
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local State = require(script.Parent.State)

local Gear = {}
local S = Config.S
local FxRE = Net.get("Fx")
local deployed = {}
local folder: Folder

local function PS()
	return State.S.Players
end
local function Bugs()
	return State.S.Bugs
end
local function container(): Folder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "Deployed"
		folder.Parent = workspace
	end
	return folder
end

function Gear.clearAll()
	for _, g in deployed do
		g.model:Destroy()
	end
	table.clear(deployed)
end

function Gear.deploy(P: any, id: string, pos: Vector3)
	local d = Config.Gear[id]
	if d.instant then
		if id == "ammopack" then
			for i, w in Config.Weapons do
				local a = P.ammo[i]
				if a then
					if a.reserve ~= math.huge then
						a.reserve += 140
					end
					a.mag = w.magSize
				end
			end
			local Wi = Config.WeaponIndex
			P.counts[Wi.grenade] = (P.counts[Wi.grenade] or 0) + 2
			P.counts[Wi.glue] = (P.counts[Wi.glue] or 0) + 1
			PS().sendInventory(P)
			PS().toast(P, "EMERGENCY AMMO PACK — RESTOCKED", Color3.fromRGB(214, 220, 196))
			PS().feed(P, "Ammo pack cracked open — magazines topped up")
		elseif id == "cryo" then
			State.freezeT = math.max(State.freezeT, 6)
			State.set("FreezeT", State.freezeT)
			FxRE:FireAllClients("freeze", 6)
			PS().toastAll("CRYO CANISTER — SWARM FROZEN 6s", Color3.fromRGB(159, 232, 255))
			PS().feedAll("Cryogenic canister vented — everything on the block is frozen solid")
		end
		return
	end
	local m = Models.gear(id, pos)
	m.Parent = container()
	table.insert(deployed, { id = id, model = m, pos = pos, ttl = d.dur, t = 0, fireT = 0, owner = P })
	PS().toast(P, d.name .. " DEPLOYED — " .. d.dur .. "s", d.color)
	PS().feed(P, d.name .. " online — " .. (d.blurb or ""))
end

local function head(g: any): BasePart?
	return g.model:FindFirstChild("Head") :: BasePart?
end

function Gear.tick(dt: number)
	for i = #deployed, 1, -1 do
		local g = deployed[i]
		g.ttl -= dt
		g.t += dt
		g.fireT -= dt
		local owner = g.owner
		local mult = if owner then owner.dmgMult else 1
		local p = g.pos
		if g.id == "drone" then
			-- orbits its owner and gasses whatever gets close
			local op = owner and PS().pos(owner)
			local a = g.t * 1.7
			local centre = if op then Vector3.new(op.X, op.Y - 3, op.Z) else p
			local want = centre + Vector3.new(math.cos(a) * 2.6 * S, 2.3 * S + 3, math.sin(a) * 2.6 * S)
			g.pos = g.pos:Lerp(want, math.min(1, 3.2 * dt))
			g.model:PivotTo(CFrame.new(g.pos) * CFrame.Angles(0, -a, 0))
			if g.fireT <= 0 then
				local tgt = Bugs().nearest(g.pos, 13 * S)
				if tgt then
					g.fireT = 0.5
					Bugs().damage(tgt, 22 * mult, g.pos, owner)
					FxRE:FireAllClients("gas", g.pos, tgt.pos + Vector3.new(0, tgt.y + 1, 0))
				end
			end
		elseif g.id == "turret" then
			local muzzle = p + Vector3.new(0, 2.6, 0)
			local tgt = Bugs().nearest(muzzle, 28 * S)
			if tgt then
				local hp = head(g)
				local look = tgt.pos + Vector3.new(0, tgt.y + 1, 0)
				if hp then
					local cf = CFrame.lookAt(muzzle, Vector3.new(look.X, muzzle.Y, look.Z))
					hp.CFrame = cf
					local barrel = g.model:FindFirstChild("Barrel") :: BasePart?
					if barrel then
						barrel.CFrame = cf * CFrame.new(0, 0, -1.6)
					end
				end
				if g.fireT <= 0 then
					g.fireT = 0.32
					Bugs().damage(tgt, 30 * mult, p, owner)
					FxRE:FireAllClients("tracer", muzzle, look, "turret")
				end
			end
		elseif g.id == "zapper" then
			if g.fireT <= 0 then
				g.fireT = 0.55
				local pts = {}
				for _, b in table.clone(State.bugs) do
					if (b.pos - p).Magnitude < 7.5 * S then
						table.insert(pts, b.pos + Vector3.new(0, b.y + 1, 0))
						Bugs().damage(b, 38 * mult, p, owner)
						b.stunT = math.max(b.stunT, 0.35)
					end
				end
				if #pts > 0 then
					FxRE:FireAllClients("arcs", p + Vector3.new(0, 2, 0), pts)
				end
			end
		elseif g.id == "incend" then
			if g.fireT <= 0 then
				g.fireT = 0.45
				for _, b in table.clone(State.bugs) do
					if (b.pos - p).Magnitude < 8.5 * S then
						Bugs().damage(b, 26 * mult, p, owner)
						b.burnT = math.max(b.burnT, 2)
						b.burnOwner = owner
					end
				end
			end
		elseif g.id == "shieldgen" then
			for _, P in PS().alive() do
				local pp = PS().pos(P)
				if pp and Util.dist2D(pp, p) < 8 * S and math.abs(pp.Y - p.Y) < 12 then
					P.genShield = true
				end
			end
		end
		if g.ttl <= 0 then
			FxRE:FireAllClients("burst", g.pos, Config.Gear[g.id].color)
			g.model:Destroy()
			table.remove(deployed, i)
		elseif g.ttl < 2 then
			g.model:SetAttribute("Expiring", true)
		end
	end
end

return Gear

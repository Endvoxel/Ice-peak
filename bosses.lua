
local SET = minetest.settings
local MESH_UNIT = tonumber(SET:get("ice_peak_mesh_unit")) or 10
local WARDEN_CHANCE = math.max(1, tonumber(SET:get("ice_peak_warden_spawn_chance")) or 12)
local atan2 = math.atan2 or math.atan

local TEX_SNOW   = "ice_peak_snowflake.png"
local TEX_STRIKE = "ice_peak_strike.png"
local TEX_DIRT   = "ice_peak_snow_shine_dirt.png"
local TEX_ICE    = "ice_peak_ice_hood_ice.png"

local CLOCK = 0

local function hdist(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local function sfx(name, pos, gain)
	pcall(minetest.sound_play, name, {pos = pos, gain = gain or 1, max_hear_distance = 60})
end

local function alive_players(pos, r)
	local out = {}
	for _, p in ipairs(minetest.get_connected_players()) do
		if p:get_hp() > 0 and vector.distance(p:get_pos(), pos) <= r then
			out[#out + 1] = p
		end
	end
	return out
end

local function hurt(player, dmg)
	local hp = player:get_hp()
	if hp <= 0 then return end
	player:set_hp(math.max(0, hp - dmg), {type = "set_hp", from = "mod", mod = "ice_peak"})
end

local function push(player, dir, strength, up)
	local v = {x = dir.x * strength, y = up, z = dir.z * strength}
	if player.add_velocity then
		player:add_velocity(v)
	elseif player.add_player_velocity then
		player:add_player_velocity(v)
	end
end

local function burst(pos, tex, amount, o)
	o = o or {}
	local s = o.spread or 0.3
	minetest.add_particlespawner({
		amount = amount, time = o.time or 0.1,
		minpos = {x = pos.x - s, y = pos.y - s, z = pos.z - s},
		maxpos = {x = pos.x + s, y = pos.y + s, z = pos.z + s},
		minvel = o.minvel or {x = -2, y = 1, z = -2},
		maxvel = o.maxvel or {x = 2, y = 4, z = 2},
		minacc = o.acc or {x = 0, y = -6, z = 0},
		maxacc = o.acc or {x = 0, y = -6, z = 0},
		minexptime = o.minexp or 0.6, maxexptime = o.maxexp or 1.4,
		minsize = o.minsize or 1, maxsize = o.maxsize or 2.5,
		texture = tex, glow = o.glow or 12,
		collisiondetection = o.collide or false,
	})
end

local function ground_y(x, z, ref)
	for y = ref + 14, ref - 20, -1 do
		local n = minetest.get_node_or_nil({x = x, y = y, z = z})
		if not n then return nil end
		local def = minetest.registered_nodes[n.name]
		if n.name ~= "air" and def and def.walkable then return y end
	end
end

local function in_cone(bpos, yaw, ppos, range, half)
	local dx, dz = ppos.x - bpos.x, ppos.z - bpos.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > range then return false end
	if d < 0.5 then return true end
	local fx_, fz_ = -math.sin(yaw), math.cos(yaw)
	local dot = (dx * fx_ + dz * fz_) / d
	return dot >= math.cos(half)
end

local fx = {}

local function fx_get(player)
	local n = player:get_player_name()
	local e = fx[n]
	if not e then
		e = {base = player:get_physics_override(), locked = 0, frozen = 0, stun = 0,
			slow = 0, slow_f = 1, dot_until = 0, dot_next = 0}
		fx[n] = e
	end
	return e
end

local function phys_apply(player, e)
	local speed, jump = e.base.speed or 1, e.base.jump or 1
	if e.locked > 0 or e.frozen > CLOCK or e.stun > CLOCK then
		speed, jump = 0, 0
	elseif e.slow > CLOCK then
		speed, jump = speed * e.slow_f, jump * 0.7
	end
	player:set_physics_override({speed = speed, jump = jump})
end

local function hud_add(player, def)
	def.type = def.hud_elem_type
	return player:hud_add(def)
end

local function overlay(player, e, tex)
	if tex then
		if e.ov then
			if e.ov_tex ~= tex then
				player:hud_change(e.ov, "text", tex)
				e.ov_tex = tex
			end
		else
			e.ov = hud_add(player, {hud_elem_type = "image", position = {x = 0.5, y = 0.5},
				alignment = {x = 0, y = 0}, scale = {x = -100, y = -100},
				text = tex, z_index = 900})
			e.ov_tex = tex
		end
	elseif e.ov then
		player:hud_remove(e.ov)
		e.ov, e.ov_tex = nil, nil
	end
end

local function fx_freeze(player, secs)
	local e = fx_get(player)
	e.frozen = math.max(e.frozen, CLOCK + secs)
	phys_apply(player, e)
end

local function fx_stun(player, secs)
	local e = fx_get(player)
	e.stun = math.max(e.stun, CLOCK + secs)
	phys_apply(player, e)
end

local function fx_frostbite(player, secs)
	local e = fx_get(player)
	e.slow = math.max(e.slow, CLOCK + secs)
	e.slow_f = 0.5
	if e.dot_until < CLOCK then e.dot_next = CLOCK + 1 end
	e.dot_until = math.max(e.dot_until, CLOCK + secs)
	phys_apply(player, e)
end

local function fx_step()
	for name, e in pairs(fx) do
		local p = minetest.get_player_by_name(name)
		if not p then
			fx[name] = nil
		else
			if e.dot_until > CLOCK and CLOCK >= e.dot_next then
				e.dot_next = CLOCK + 1
				hurt(p, 1)
				burst(vector.add(p:get_pos(), {x = 0, y = 1, z = 0}), TEX_SNOW, 8,
					{spread = 0.4, glow = 8})
			end
			if e.frozen > CLOCK then
				overlay(p, e, "ice_peak_frost_3.png")
			elseif e.slow > CLOCK then
				overlay(p, e, "ice_peak_frost_1.png")
			else
				overlay(p, e, nil)
			end
			if e.locked == 0 and e.frozen <= CLOCK and e.stun <= CLOCK
					and e.slow <= CLOCK and e.dot_until <= CLOCK then
				p:set_physics_override(e.base)
				fx[name] = nil
			else
				phys_apply(p, e)
			end
		end
	end
end

function ice_peak.flash(player)
	local id = hud_add(player, {hud_elem_type = "image", position = {x = 0.5, y = 0.5},
		alignment = {x = 0, y = 0}, scale = {x = -100, y = -100},
		text = "ice_peak_flash_4.png", z_index = 1100})
	local name = player:get_player_name()
	for i, tx in ipairs({"ice_peak_flash_3.png", "ice_peak_flash_2.png", "ice_peak_flash_1.png"}) do
		minetest.after(0.07 * i, function()
			local p = minetest.get_player_by_name(name)
			if p then p:hud_change(id, "text", tx) end
		end)
	end
	minetest.after(0.3, function()
		local p = minetest.get_player_by_name(name)
		if p then p:hud_remove(id) end
	end)
end

function ice_peak.shake(player, dur, amp)
	local name = player:get_player_name()
	local yaw, pitch = player:get_look_horizontal(), player:get_look_vertical()
	local t = 0
	local function tick()
		local p = minetest.get_player_by_name(name)
		if not p then return end
		t = t + 0.05
		if t >= dur then return end
		local k = 1 - t / dur
		p:set_look_horizontal(yaw + (math.random() - 0.5) * 2 * amp * k)
		p:set_look_vertical(pitch + (math.random() - 0.5) * 2 * amp * k)
		minetest.after(0.05, tick)
	end
	tick()
end

local function look_at(player, target)
	local pp = player:get_pos()
	local dx, dy, dz = target.x - pp.x, target.y - (pp.y + 1.6), target.z - pp.z
	player:set_look_horizontal(atan2(-dx, dz))
	player:set_look_vertical(-atan2(dy, math.sqrt(dx * dx + dz * dz)))
end

local cut = {}

local function cs_finish(name)
	local c = cut[name]
	if not c then return end
	cut[name] = nil
	local p = minetest.get_player_by_name(name)
	if not p then return end
	for _, id in ipairs(c.huds) do p:hud_remove(id) end
	pcall(p.hud_set_flags, p, c.flags)
	local e = fx[name]
	if e then
		e.locked = math.max(0, e.locked - 1)
		phys_apply(p, e)
	end
end

function ice_peak.cutscene(player, o)
	local name = player:get_player_name()
	if cut[name] then return false end
	local D = o.duration or 2.4
	local c = {huds = {}, flags = player:hud_get_flags()}
	cut[name] = c
	pcall(player.hud_set_flags, player, {hotbar = false, healthbar = false,
		crosshair = false, wielditem = false, breathbar = false,
		minimap = false, minimap_radar = false})
	local e = fx_get(player)
	e.locked = e.locked + 1
	phys_apply(player, e)

	local function add(def)
		local id = hud_add(player, def)
		c.huds[#c.huds + 1] = id
		return id
	end
	local top = add({hud_elem_type = "image", position = {x = 0.5, y = 0},
		alignment = {x = 0, y = 1}, scale = {x = -100, y = -0.1},
		text = "ice_peak_black.png", z_index = 1000, offset = {x = 0, y = 0}})
	local bot = add({hud_elem_type = "image", position = {x = 0.5, y = 1},
		alignment = {x = 0, y = -1}, scale = {x = -100, y = -0.1},
		text = "ice_peak_black.png", z_index = 1000, offset = {x = 0, y = 0}})
	local ov, ov_i, title_added
	local timeline = {}
	for _, ev in ipairs(o.timeline or {}) do
		timeline[#timeline + 1] = {t = ev[1], fn = ev[2], done = false}
	end
	local t = 0

	local function tick()
		local p = minetest.get_player_by_name(name)
		if not p or cut[name] ~= c then return end
		t = t + 0.05
		local h = 12
		if t < 0.35 then
			h = 12 * t / 0.35
		elseif t > D - 0.4 then
			h = 12 * math.max(0, D - t) / 0.4
		end
		h = math.max(h, 0.1)
		p:hud_change(top, "scale", {x = -100, y = -h})
		p:hud_change(bot, "scale", {x = -100, y = -h})
		if t >= 0.4 and not title_added then
			title_added = true
			add({hud_elem_type = "text", position = {x = 0.5, y = 0.84},
				alignment = {x = 0, y = 0}, text = o.title or "", number = 0xBFEFFF,
				size = {x = 3, y = 3}, z_index = 1001})
			if o.sub then
				add({hud_elem_type = "text", position = {x = 0.5, y = 0.94},
					alignment = {x = 0, y = 0}, text = o.sub, number = 0x9ED8FF,
					size = {x = 1, y = 1}, z_index = 1001})
			end
		end
		if o.tint then
			local idx = math.min(3, 1 + math.floor(t / D * 3.2))
			if idx ~= ov_i then
				ov_i = idx
				local tx = "ice_peak_frost_" .. idx .. ".png"
				if ov then
					p:hud_change(ov, "text", tx)
				else
					ov = add({hud_elem_type = "image", position = {x = 0.5, y = 0.5},
						alignment = {x = 0, y = 0}, scale = {x = -100, y = -100},
						text = tx, z_index = 990})
				end
			end
		end
		if o.look and t < D - 0.45 then
			local tp = o.look()
			if tp then look_at(p, tp) end
		end
		for _, ev in ipairs(timeline) do
			if not ev.done and t >= ev.t then
				ev.done = true
				ev.fn(p)
			end
		end
		if t >= D then
			cs_finish(name)
			if o.on_end then o.on_end(p) end
			return
		end
		minetest.after(0.05, tick)
	end
	tick()
	return true
end

minetest.register_on_dieplayer(function(player)
	local name = player:get_player_name()
	cs_finish(name)
	local e = fx[name]
	if e then
		e.frozen, e.stun, e.slow, e.dot_until = 0, 0, 0, 0
	end
end)
minetest.register_on_leaveplayer(function(player)
	cut[player:get_player_name()] = nil
	fx[player:get_player_name()] = nil
end)

minetest.register_entity("ice_peak:needle", {
	initial_properties = {
		physical = false,
		collisionbox = {0, 0, 0, 0, 0, 0},
		visual = "cube",
		visual_size = {x = 0.22, y = 1.8, z = 0.22},
		textures = {TEX_ICE, TEX_ICE, TEX_ICE, TEX_ICE, TEX_ICE, TEX_ICE},
		pointable = false,
		glow = 12,
		static_save = false,
	},
	on_activate = function(self)
		self.object:set_velocity({x = 0, y = -16, z = 0})
		self.object:set_acceleration({x = 0, y = -14, z = 0})
		self.prev = self.object:get_pos()
		self.age = 0
	end,
	on_step = function(self, dt)
		self.age = (self.age or 0) + dt
		local pos = self.object:get_pos()
		if not pos or self.age > 6 then
			self.object:remove()
			return
		end
		local prev = self.prev or pos
		self.prev = pos
		for _, p in ipairs(alive_players(pos, 4)) do
			local pp = p:get_pos()
			if hdist(pp, pos) < 0.9 and pos.y - 0.9 < pp.y + 1.8 and prev.y + 0.9 > pp.y then
				hurt(p, 3)
				push(p, {x = 0, z = 0}, 0, 3)
				burst(pos, TEX_ICE, 14, {minvel = {x = -2, y = 1, z = -2}, maxvel = {x = 2, y = 4, z = 2}})
				self.object:remove()
				return
			end
		end
		local clear, hit = minetest.line_of_sight(prev, {x = pos.x, y = pos.y - 1, z = pos.z})
		if not clear then
			local at = hit or pos
			burst({x = at.x, y = at.y + 0.6, z = at.z}, TEX_ICE, 16,
				{minvel = {x = -2.5, y = 1, z = -2.5}, maxvel = {x = 2.5, y = 4, z = 2.5}})
			burst({x = at.x, y = at.y + 0.6, z = at.z}, TEX_SNOW, 8, {glow = 14})
			sfx("default_break_glass", at, 0.35)
			self.object:remove()
		end
	end,
})

local function needle_rain(origin, target_name, count, dur, aim_after)
	for _ = 1, count do
		local t = math.random() * dur
		minetest.after(t, function()
			local tp = minetest.get_player_by_name(target_name)
			local x, z, ref
			if tp and t >= aim_after and math.random() < 0.5 then
				local pp = tp:get_pos()
				x = pp.x + (math.random() - 0.5) * 3
				z = pp.z + (math.random() - 0.5) * 3
				ref = pp.y
			else
				local a, r = math.random() * 2 * math.pi, math.random() * 11
				x, z, ref = origin.x + math.cos(a) * r, origin.z + math.sin(a) * r, origin.y
				if tp and hdist(tp:get_pos(), {x = x, z = z}) < 3.5 and t < aim_after then
					return
				end
			end
			local gy = ground_y(math.floor(x), math.floor(z), math.floor(ref))
			if not gy then return end
			burst({x = x, y = gy + 1.1, z = z}, TEX_STRIKE, 4,
				{spread = 0.35, minvel = {x = 0, y = 0, z = 0}, maxvel = {x = 0, y = 0.1, z = 0},
				acc = {x = 0, y = 0, z = 0}, minexp = 0.9, maxexp = 1.0, minsize = 3, maxsize = 4, glow = 14})
			minetest.add_entity({x = x, y = gy + 18, z = z}, "ice_peak:needle")
		end)
	end
end

local function bar(frac)
	local n = 10
	local f = math.max(0, math.ceil(frac * n))
	return "[" .. string.rep("|", f) .. string.rep(".", n - f) .. "]"
end

local function after(self, secs, fn)
	self.queue[#self.queue + 1] = {t = self.clock + secs, fn = fn}
end

local function walk_to(self, tpos, speed)
	local pos = self.object:get_pos()
	local dx, dz = tpos.x - pos.x, tpos.z - pos.z
	local d = math.sqrt(dx * dx + dz * dz)
	local v = self.object:get_velocity()
	if d < 0.2 then
		self.object:set_velocity({x = 0, y = v.y, z = 0})
		return
	end
	local ux, uz = dx / d, dz / d
	self.object:set_velocity({x = ux * speed, y = v.y, z = uz * speed})
	self.object:set_yaw(atan2(-dx, dz) + (self.def.yaw_offset or 0))
	local under = minetest.get_node({x = pos.x, y = pos.y - 0.2, z = pos.z})
	local udef = minetest.registered_nodes[under.name]
	if udef and udef.walkable and v.y == 0 then
		local r = self.def.reach
		local ahead = {x = pos.x + ux * r, y = pos.y + 0.5, z = pos.z + uz * r}
		local adef = minetest.registered_nodes[minetest.get_node(ahead).name]
		if adef and adef.walkable then
			self.object:set_velocity({x = ux * speed, y = self.def.jump, z = uz * speed})
		end
	end
end

local function halt(self)
	local v = self.object:get_velocity()
	self.object:set_velocity({x = 0, y = v.y, z = 0})
end

local function face(self, tpos)
	local pos = self.object:get_pos()
	self.object:set_yaw(atan2(-(tpos.x - pos.x), tpos.z - pos.z) + (self.def.yaw_offset or 0))
end

local function real_yaw(self)
	return self.object:get_yaw() - (self.def.yaw_offset or 0)
end

local function update_tag(self)
	pcall(self.object.set_nametag_attributes, self.object,
		{text = self.def.title .. " " .. bar(self.hp / self.def.hp), color = "#bfeaff"})
end

local function boss_die(self)
	self.dead = true
	local pos = self.object:get_pos()
	if pos then
		burst(pos, TEX_SNOW, 80, {spread = 1.2, minvel = {x = -4, y = 2, z = -4},
			maxvel = {x = 4, y = 8, z = 4}, maxsize = 4, minexp = 1, maxexp = 2.5})
		burst(pos, TEX_ICE, 40, {spread = 1.0, minvel = {x = -4, y = 2, z = -4},
			maxvel = {x = 4, y = 8, z = 4}, maxsize = 3})
		sfx("default_break_glass", pos, 1.5)
		for _, item in ipairs(self.def.drops) do
			minetest.add_item(pos, item)
		end
		for _, p in ipairs(alive_players(pos, 60)) do
			minetest.chat_send_player(p:get_player_name(),
				"[ice_peak] " .. self.def.title .. " has been defeated!")
		end
		if self.def.on_death then self.def.on_death(self, pos) end
	end
	self.object:remove()
end

local function register_boss(id, def)
	local u = MESH_UNIT * (def.scale or 1)
	minetest.register_entity("ice_peak:" .. id, {
		initial_properties = {
			physical = true,
			collide_with_objects = true,
			collisionbox = def.cbox,
			selectionbox = def.cbox,
			visual = "mesh",
			mesh = def.mesh,
			textures = {def.texture},
			visual_size = {x = u, y = u, z = u},
			stepheight = 1.1,
			makes_footstep_sound = true,
			nametag = def.title,
			show_on_minimap = true,
		},
		def = def,

		on_activate = function(self, staticdata)
			self.clock, self.queue = 0, {}
			self.busy, self.cd_melee, self.cd_skill = 0, 0, def.skill_cd * 0.5
			self.tt, self.heal_t = 0, 0
			self.hp = def.hp
			if def.dummy then
				self.object:set_armor_groups({immortal = 1})
			end
			self.home = self.object:get_pos()
			if staticdata and staticdata ~= "" and not def.dummy then
				local d = minetest.deserialize(staticdata)
				if d then
					self.hp = d.hp or self.hp
					self.home = d.home or self.home
				end
			end
			self.object:set_acceleration({x = 0, y = -12, z = 0})
			update_tag(self)
		end,

		get_staticdata = function(self)
			if def.dummy then return "" end
			return minetest.serialize({hp = self.hp, home = self.home})
		end,

		on_punch = function(self, puncher, tflp, caps, dir, damage)
			if self.dead then return true end
			if def.dummy then
				local pos = self.object:get_pos()
				if pos then
					burst(vector.add(pos, {x = 0, y = def.cbox[5] * 0.6, z = 0}), TEX_SNOW, 10, {glow = 14})
				end
				return true
			end

			local dmg = damage
			if not dmg or dmg <= 0 then
				dmg = (caps and caps.damage_groups and caps.damage_groups.fleshy) or 1
				if caps and caps.full_punch_interval and tflp then
					dmg = dmg * math.min(1, tflp / caps.full_punch_interval)
				end
			end
			dmg = math.max(1, math.floor(dmg + 0.5))
			self.hp = self.hp - dmg
			local pos = self.object:get_pos()
			burst(vector.add(pos, {x = 0, y = def.cbox[5] * 0.6, z = 0}), TEX_SNOW, 10, {glow = 14})
			if self.hp <= 0 then
				boss_die(self)
			else
				if self.hp < def.hp * 0.4 and not self.enraged then
					self.enraged = true
					sfx("default_dig_cracky", pos, 1.5)
					burst(pos, TEX_STRIKE, 30, {spread = 1, maxsize = 4})
				end
				update_tag(self)
			end
			return true
		end,

		on_step = function(self, dt)
			if self.dead then return end
			self.clock = self.clock + dt
			local pos = self.object:get_pos()
			if not pos then return end

			for i = #self.queue, 1, -1 do
				local q = self.queue[i]
				if self.clock >= q.t then
					table.remove(self.queue, i)
					q.fn(self)
					if self.dead then return end
				end
			end

			if def.dummy then
				halt(self)
				local near = alive_players(pos, 25)[1]
				if near then face(self, near:get_pos()) end
				return
			end

			self.tt = self.tt - dt
			if self.tt <= 0 then
				self.tt = 0.4
				self.target = nil
				local best = def.aggro
				for _, p in ipairs(alive_players(pos, def.aggro)) do
					local pp = p:get_pos()
					local dh = hdist(pos, pp)
					if dh < best and hdist(self.home, pp) <= def.leash then
						best = dh
						self.target = p:get_player_name()
					end
				end
			end
			local target = self.target and minetest.get_player_by_name(self.target)
			if target and target:get_hp() <= 0 then target = nil end

			if self.busy > self.clock then
				if target then face(self, target:get_pos()) end
				halt(self)
				return
			end

			if not target then
				if hdist(pos, self.home) > 2.5 then
					walk_to(self, self.home, def.speed)
				else
					halt(self)
				end
				self.heal_t = self.heal_t + dt
				if self.heal_t > 2 and self.hp < def.hp then
					self.heal_t = 0
					self.hp = math.min(def.hp, self.hp + def.hp * 0.02)
					update_tag(self)
				end
				return
			end

			local tpos = target:get_pos()
			local dist = hdist(pos, tpos)
			face(self, tpos)

			if dist <= def.melee_range and self.clock >= self.cd_melee then
				self.cd_melee = self.clock + def.melee_cd
				def.melee(self, target)
				return
			end
			if dist <= def.skill_range and self.clock >= self.cd_skill then
				self.cd_skill = self.clock + def.skill_cd * (self.enraged and 0.65 or 1)
				def.skills[math.random(#def.skills)](self, target)
				return
			end
			if dist > def.melee_range * 0.85 then
				walk_to(self, tpos, def.speed * (self.enraged and 1.25 or 1))
			else
				halt(self)
			end
		end,
	})
end

local function queen_eye(self)
	local o = self.object
	local p = o and o:get_pos()
	if p then return {x = p.x, y = p.y + 2.2, z = p.z} end
end

local function queen_strike(self, target, force_cut)
	self.busy = self.clock + 3.4
	local name = target:get_player_name()
	local function bolt(p)
		local pp = p:get_pos()
		local bx, bz = pp.x, pp.z
		for h = 0, 40 do
			bx = bx + (math.random() - 0.5) * 0.8
			bz = bz + (math.random() - 0.5) * 0.8
			minetest.add_particle({
				pos = {x = bx, y = pp.y + h, z = bz},
				velocity = {x = 0, y = 0, z = 0}, acceleration = {x = 0, y = 0, z = 0},
				expirationtime = 0.4 + math.random() * 0.2, size = 6 + math.random() * 2,
				texture = TEX_STRIKE, glow = 14,
			})
		end
		ice_peak.flash(p)
		sfx("default_break_glass", pp, 1.5)
	end
	local function impact(p)
		hurt(p, 6)
		fx_freeze(p, 3.5)
		local pp = p:get_pos()
		burst({x = pp.x, y = pp.y + 1, z = pp.z}, TEX_ICE, 50,
			{spread = 0.5, minvel = {x = -2, y = 0, z = -2}, maxvel = {x = 2, y = 3, z = 2}, maxsize = 3})
	end
	local function charge(p)
		local pos = self.object:get_pos()
		if pos then
			burst({x = pos.x, y = pos.y + 2.2, z = pos.z}, TEX_STRIKE, 40,
				{time = 1, spread = 0.6, minvel = {x = -1, y = 2, z = -1}, maxvel = {x = 1, y = 5, z = 1},
				acc = {x = 0, y = 0, z = 0}, maxsize = 3.5, glow = 14})
		end
	end
	
	local ok = false
	if force_cut or math.random() < 0.2 then
		ok = ice_peak.cutscene(target, {
			title = "ICY STRIKE", sub = "The queen calls down the frozen sky",
			duration = 2.7, tint = true, look = function() return queen_eye(self) end,
			timeline = {{0.5, charge}, {1.7, bolt}, {1.95, impact}},
		})
	end
	
	if not ok then
		charge(target)
		after(self, 0.8, function()
			local p = minetest.get_player_by_name(name)
			if p then bolt(p) impact(p) end
		end)
	end
end

local function queen_peak(self, target, force_cut)
	self.busy = self.clock + 3.2
	local name = target:get_player_name()
	local origin = self.object:get_pos()
	local function rain()
		needle_rain(origin, name, 40, 4.2, 1.6)
	end
	
	local ok = false
	if force_cut or math.random() < 0.2 then
		ok = ice_peak.cutscene(target, {
			title = "ICY PEAK", sub = "Needles of ice descend",
			duration = 2.2, tint = true,
			look = function()
				local p = self.object and self.object:get_pos()
				if p then return {x = p.x, y = p.y + 30, z = p.z} end
			end,
			timeline = {{0.9, rain}},
		})
	end
	
	if not ok then rain() end
	
	burst({x = origin.x, y = origin.y + 2.5, z = origin.z}, TEX_STRIKE, 40,
		{time = 1.5, spread = 0.8, minvel = {x = -1, y = 3, z = -1}, maxvel = {x = 1, y = 8, z = 1},
		acc = {x = 0, y = 0, z = 0}, maxsize = 3, glow = 14})
end

local function queen_knock(self, target)
	self.busy = self.clock + 0.9
	after(self, 0.35, function(s)
		local pos = s.object:get_pos()
		if not pos then return end
		local yaw = real_yaw(s)
		local fx_, fz_ = -math.sin(yaw), math.cos(yaw)
		for k = -6, 6 do
			local a = yaw + k * 0.19
			local dx, dz = -math.sin(a), math.cos(a)
			minetest.add_particle({
				pos = {x = pos.x + dx * 2.2, y = pos.y + 1.2 + (6 - math.abs(k)) * 0.05, z = pos.z + dz * 2.2},
				velocity = {x = dx * 3, y = 0, z = dz * 3}, acceleration = {x = 0, y = 0, z = 0},
				expirationtime = 0.35, size = 3.5, texture = TEX_STRIKE, glow = 14,
			})
		end
		burst({x = pos.x + fx_ * 2, y = pos.y + 1.2, z = pos.z + fz_ * 2}, TEX_SNOW, 20, {glow = 14})
		sfx("default_dig_cracky", pos, 1)
		for _, p in ipairs(alive_players(pos, 4.5)) do
			if in_cone(pos, yaw, p:get_pos(), 3.8, 1.3) then
				hurt(p, 4)
				push(p, {x = fx_, z = fz_}, 8, 4)
			end
		end
	end)
end

local queen_def = {
	title = "Ice Hood Queen", hp = 260, mesh = "ice_peak_queen.obj",
	texture = "ice_peak_ice_hood_queen.png",
	cbox = {-0.45, 0, -0.45, 0.45, 2.9, 0.45},
	speed = 3.4, jump = 7, reach = 0.9,
	aggro = 28, leash = 20,
	melee_range = 3.3, melee_cd = 1.8, melee = queen_knock,
	skill_range = 24, skill_cd = 8,
	skills = {queen_strike, queen_peak},
	cast = {strike = queen_strike, peak = queen_peak, knock = queen_knock},
	drops = {"ice_peak:ice_heart", "ice_peak:ice_hood_crystal 8", "ice_peak:ice_hood_ice_bricks 12"},
	on_death = function(self, pos)
		local altar = minetest.find_node_near(self.home or pos, 16, "ice_peak:queen_altar")
		if altar then
			minetest.get_meta(altar):set_int("cooldown_until", os.time() + 1800)
		end
	end,
}
register_boss("ice_hood_queen", queen_def)

local function warden_slam(self, target)
	self.busy = self.clock + 2.6
	local pos = self.object:get_pos()
	burst({x = pos.x, y = pos.y + 0.3, z = pos.z}, TEX_DIRT, 40,
		{time = 0.8, spread = 2.5, minvel = {x = -1, y = 0.5, z = -1}, maxvel = {x = 1, y = 2, z = 1}})
	sfx("default_dig_cracky", pos, 1.5)
	after(self, 0.9, function(s)
		local c = s.object:get_pos()
		if not c then return end
		for _, p in ipairs(alive_players(c, 32)) do
			ice_peak.shake(p, 1.6, 0.05)
		end
		burst({x = c.x, y = c.y + 0.5, z = c.z}, TEX_DIRT, 60,
			{spread = 1.5, minvel = {x = -5, y = 4, z = -5}, maxvel = {x = 5, y = 10, z = 5}, maxsize = 3})
		sfx("default_break_glass", c, 1.5)
		local hit = {}
		for i = 1, 8 do
			after(s, 0.1 * i, function(s2)
				local r = i * 2
				local bc = s2.object and s2.object:get_pos() or c
				for k = 1, math.floor(r * 6) do
					local a = (k / (r * 6)) * 2 * math.pi
					minetest.add_particle({
						pos = {x = c.x + math.cos(a) * r, y = c.y + 0.3, z = c.z + math.sin(a) * r},
						velocity = {x = 0, y = 3 + math.random() * 2, z = 0},
						acceleration = {x = 0, y = -9, z = 0}, expirationtime = 0.7,
						size = 2 + math.random() * 1.5,
						texture = (k % 3 == 0) and TEX_SNOW or TEX_DIRT, glow = 6,
					})
				end
				for _, p in ipairs(alive_players(c, r + 3)) do
					local pn = p:get_player_name()
					local pp = p:get_pos()
					local d = hdist(pp, c)
					if not hit[pn] and math.abs(d - r) <= 1.5 then
						local v = p:get_velocity()
						if math.abs(v.y) < 0.8 and pp.y - c.y < 1.3 then
							hit[pn] = true
							hurt(p, 6)
							fx_stun(p, 1.2)
							push(p, {x = 0, z = 0}, 0, 6)
							burst({x = pp.x, y = pp.y + 1, z = pp.z}, TEX_STRIKE, 25,
								{spread = 0.5, maxsize = 2.5, glow = 14})
						end
					end
				end
			end)
		end
	end)
end

local function warden_bite(self, target)
	self.busy = self.clock + 2.5
	local pos = self.object:get_pos()
	burst({x = pos.x, y = pos.y + 3, z = pos.z}, TEX_SNOW, 25,
		{time = 0.6, spread = 1.5, minvel = {x = -1, y = 0, z = -1}, maxvel = {x = 1, y = 1, z = 1},
		acc = {x = 0, y = 0, z = 0}, glow = 12})
	local last = {}
	for k = 0, 11 do
		after(self, 0.6 + 0.1 * k, function(s)
			local b = s.object:get_pos()
			if not b then return end
			local yaw = real_yaw(s)
			local fx_, fz_ = -math.sin(yaw), math.cos(yaw)
			local mouth = {x = b.x + fx_ * 1.1, y = b.y + 3.0, z = b.z + fz_ * 1.1}
			for _ = 1, 16 do
				local a = yaw + (math.random() - 0.5) * 0.9
				local sp = 9 + math.random() * 4
				minetest.add_particle({
					pos = mouth,
					velocity = {x = -math.sin(a) * sp, y = (math.random() - 0.55) * 1.4, z = math.cos(a) * sp},
					acceleration = {x = 0, y = 0, z = 0}, expirationtime = 0.9,
					size = 2 + math.random() * 2.5, texture = TEX_SNOW, glow = 10,
					collisiondetection = true,
				})
			end
			for _, p in ipairs(alive_players(b, 14)) do
				local pn = p:get_player_name()
				local pp = vector.add(p:get_pos(), {x = 0, y = 1, z = 0})
				if in_cone(b, yaw, pp, 13, 0.5) and (not last[pn] or CLOCK - last[pn] >= 0.4) then
					last[pn] = CLOCK
					hurt(p, 1)
					fx_frostbite(p, 4)
				end
			end
		end)
	end
end

local function warden_smash(self, target)
	self.busy = self.clock + 1.3
	after(self, 0.55, function(s)
		local pos = s.object:get_pos()
		if not pos then return end
		local yaw = real_yaw(s)
		local fx_, fz_ = -math.sin(yaw), math.cos(yaw)
		for step = 1, 5 do
			local d = step * 1.1
			burst({x = pos.x + fx_ * (d + 1), y = pos.y + 0.4, z = pos.z + fz_ * (d + 1)}, TEX_DIRT, 10,
				{spread = 0.6, minvel = {x = -1.5, y = 2, z = -1.5}, maxvel = {x = 1.5, y = 6, z = 1.5}, maxsize = 3})
		end
		burst({x = pos.x + fx_ * 2.5, y = pos.y + 0.5, z = pos.z + fz_ * 2.5}, TEX_SNOW, 40,
			{spread = 1.5, maxsize = 3.5, glow = 12})
		sfx("default_dig_cracky", pos, 1.5)
		for _, p in ipairs(alive_players(pos, 7)) do
			if in_cone(pos, yaw, p:get_pos(), 5.6, 1.15) then
				hurt(p, 9)
				push(p, {x = fx_, z = fz_}, 11, 7)
				ice_peak.shake(p, 0.8, 0.03)
			end
		end
	end)
end

local warden_def = {
	title = "Snowy Warden", hp = 520, mesh = "ice_peak_warden.obj",
	texture = "ice_peak_snowy_warden.png",
	cbox = {-1.0, 0, -1.0, 1.0, 3.9, 1.0},
	speed = 2.6, jump = 8, reach = 1.5,
	aggro = 36, leash = 60,
	melee_range = 4.6, melee_cd = 2.4, melee = warden_smash,
	skill_range = 22, skill_cd = 9,
	skills = {warden_slam, warden_bite},
	cast = {slam = warden_slam, bite = warden_bite, smash = warden_smash},
	drops = {"ice_peak:warden_fur 4", "ice_peak:snow_shine_packed_snow 16"},
}
register_boss("snowy_warden", warden_def)

local queen_dummy_def = table.copy(queen_def)
queen_dummy_def.dummy = true
queen_dummy_def.title = queen_def.title .. " (Dummy)"
queen_dummy_def.hp = 9999
queen_dummy_def.drops = {}
queen_dummy_def.on_death = nil
register_boss("ice_hood_queen_dummy", queen_dummy_def)

local warden_dummy_def = table.copy(warden_def)
warden_dummy_def.dummy = true
warden_dummy_def.title = warden_def.title .. " (Dummy)"
warden_dummy_def.hp = 9999
warden_dummy_def.drops = {}
register_boss("snowy_warden_dummy", warden_dummy_def)

minetest.register_craftitem("ice_peak:ice_heart", {
	description = "Frozen Heart of the Ice Hood Queen",
	inventory_image = "ice_peak_ice_heart.png",
})
minetest.register_craftitem("ice_peak:warden_fur", {
	description = "Snowy Warden Fur",
	inventory_image = "ice_peak_warden_fur.png",
})

function ice_peak.spawn_boss(kind, pos)
	return minetest.add_entity(pos, "ice_peak:" .. kind)
end

local function count_boss(pos, r, name)
	for _, o in ipairs(minetest.get_objects_inside_radius(pos, r)) do
		local e = o:get_luaentity()
		if e and e.name == name then return true end
	end
	return false
end
ice_peak.boss_nearby = count_boss

function ice_peak.clear_bosses()
	local n = 0
	for _, e in pairs(minetest.luaentities) do
		if e.name == "ice_peak:ice_hood_queen" or e.name == "ice_peak:snowy_warden"
				or e.name == "ice_peak:needle" or e.name == "ice_peak:ice_hood_queen_dummy"
				or e.name == "ice_peak:snowy_warden_dummy" then
			e.object:remove()
			n = n + 1
		end
	end
	return n
end

minetest.register_chatcommand("icepeak_dummy", {
	params = "<queen|warden>",
	description = "Spawn a boss training dummy (infinite HP, stationary)",
	privs = {server = true},
	func = function(name, param)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		local kind
		if param == "queen" then kind = "ice_hood_queen_dummy"
		elseif param == "warden" then kind = "snowy_warden_dummy"
		else return false, "Usage: /icepeak_dummy <queen|warden>" end

		local pos = player:get_pos()
		local yaw = player:get_look_horizontal()
		local spawn_pos = {x = pos.x - math.sin(yaw) * 8, y = pos.y + 0.5, z = pos.z + math.cos(yaw) * 8}

		minetest.add_entity(spawn_pos, "ice_peak:" .. kind)
		return true, "Dummy spawned. Use /icepeak_cast <ability> to trigger attacks."
	end,
})

minetest.register_chatcommand("icepeak_cast", {
	params = "<ability> [cut]",
	description = "Force nearest dummy to cast an ability (e.g., strike, peak, knock, slam, bite, smash)",
	privs = {server = true},
	func = function(name, param)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		local ability, extra = param:match("^(%S+)%s*(%S*)$")
		if not ability then return false, "Usage: /icepeak_cast <ability> [cut]" end
		local force_cut = (extra == "cut" or extra == "true")

		local best_d, dummy = 20, nil
		for _, obj in ipairs(minetest.get_objects_inside_radius(player:get_pos(), 20)) do
			local ent = obj:get_luaentity()
			if ent and ent.def and ent.def.dummy then
				local d = vector.distance(player:get_pos(), obj:get_pos())
				if d < best_d then
					best_d = d
					dummy = ent
				end
			end
		end
		if not dummy then return false, "No dummy nearby (within 20 nodes)." end

		local ab = dummy.def.cast and dummy.def.cast[ability]
		if not ab then 
			local keys = {}
			for k, _ in pairs(dummy.def.cast) do keys[#keys+1] = k end
			return false, "Invalid ability. Available: " .. table.concat(keys, ", ")
		end

		local bpos = dummy.object:get_pos()
		local ppos = player:get_pos()
		dummy.object:set_yaw(atan2(-(ppos.x - bpos.x), ppos.z - bpos.z) + (dummy.def.yaw_offset or 0))

		dummy.busy = dummy.clock + 4
		ab(dummy, player, force_cut)

		return true, "Casting " .. ability .. (force_cut and " with cutscene!" or "!")
	end,
})

local warden_t = 0
minetest.register_globalstep(function(dt)
	CLOCK = CLOCK + dt
	fx_step()

	warden_t = warden_t + dt
	if warden_t >= 60 then
		warden_t = 0
		for _, p in ipairs(minetest.get_connected_players()) do
			if ice_peak.get_zone and ice_peak.get_zone(p:get_player_name()) == "snow_shine"
					and math.random(WARDEN_CHANCE) == 1 then
				local pp = p:get_pos()
				if not count_boss(pp, 90, "ice_peak:snowy_warden") then
					local a, d = math.random() * 2 * math.pi, math.random(28, 40)
					local x, z = math.floor(pp.x + math.cos(a) * d), math.floor(pp.z + math.sin(a) * d)
					local gy = ground_y(x, z, math.floor(pp.y))
					if gy then
						local n = minetest.get_node({x = x, y = gy, z = z}).name
						if n:sub(1, 20) == "ice_peak:snow_shine_" then
							ice_peak.spawn_boss("snowy_warden", {x = x, y = gy + 2, z = z})
						end
					end
				end
			end
		end
	end
end)

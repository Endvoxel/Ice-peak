local states = {}
local manage_sky = minetest.settings:get_bool("ice_peak_sky", true)

local DEFAULT_SKY = {
	type = "regular", clouds = true,
	sky_color = {
		day_sky = "#61b5f5", day_horizon = "#90d3f6",
		dawn_sky = "#b4bafa", dawn_horizon = "#bac1f0",
		night_sky = "#006aff", night_horizon = "#4090ff",
		indoors = "#646464",
		fog_sun_tint = "#f47d1d", fog_moon_tint = "#7f99cc",
		fog_tint_type = "default",
	},
}

local ZONE_SKY = {
	ice_hood = {
		type = "regular", clouds = true,
		sky_color = {
			day_sky = "#7cc4ff", day_horizon = "#d4f1ff",
			dawn_sky = "#c9a8ff", dawn_horizon = "#ffd0f0",
			night_sky = "#000000", night_horizon = "#02040a",
			indoors = "#3c4650",
			fog_sun_tint = "#bfe9ff", fog_moon_tint = "#4f7fb0",
			fog_tint_type = "custom",
		},
	},
	snow_shine = {
		type = "regular", clouds = true,
		sky_color = {
			day_sky = "#9fd4ff", day_horizon = "#f0fbff",
			dawn_sky = "#a9c4ff", dawn_horizon = "#ffe6d6",
			night_sky = "#040b2a", night_horizon = "#163a7a",
			indoors = "#505a6e",
			fog_sun_tint = "#ffffff", fog_moon_tint = "#9fc4ff",
			fog_tint_type = "custom",
		},
	},
}

local STARS_DEFAULT = {visible = true, count = 1000, star_color = "#ebebff69", scale = 1}

local function try(player, method, ...)
	local f = player[method]
	if not f then return false end
	return pcall(f, player, ...)
end

local function set_sky(player, def)
	if not manage_sky then return end
	if not try(player, "set_sky", def) then
		try(player, "set_sky", (def.sky_color and def.sky_color.night_sky) or "#000000", "plain", {})
	end
end

local function is_night()
	local t = minetest.get_timeofday()
	return t < 0.2 or t > 0.8
end

local function detect_zone(player)
	local pos = player:get_pos()
	local rx, ry, rz = math.floor(pos.x + 0.5), math.floor(pos.y + 0.5), math.floor(pos.z + 0.5)
	for dy = 1, 4 do
		local n = minetest.get_node_or_nil({x = rx, y = ry - dy, z = rz})
		if n then
			if n.name:sub(1, 18) == "ice_peak:ice_hood_" then return "ice_hood" end
			if n.name:sub(1, 20) == "ice_peak:snow_shine_" then return "snow_shine" end
		end
	end
	local ok, data = pcall(minetest.get_biome_data, pos)
	if ok and data and data.biome then
		local name = minetest.get_biome_name(data.biome)
		if name == "ice_hood" or name == "snow_shine" then return name end
	end
	return nil
end

local function add_spawner(st, def)
	local ok, id = pcall(minetest.add_particlespawner, def)
	if ok and id then st.spawners[#st.spawners + 1] = id end
	return ok
end

local function stop_night(player, st)
	for _, id in ipairs(st.spawners) do
		minetest.delete_particlespawner(id)
	end
	st.spawners = {}
	if st.fx_on then
		try(player, "override_day_night_ratio", nil)
		try(player, "set_stars", STARS_DEFAULT)
		try(player, "set_moon", {visible = true})
		st.fx_on = false
	end
end

local function start_night(player, st)
	st.fx_on = true
	if st.zone == "ice_hood" then
		try(player, "override_day_night_ratio", 0)
		try(player, "set_stars", {visible = false})
		try(player, "set_moon", {visible = false})
	elseif st.zone == "snow_shine" then
		try(player, "set_stars", {visible = true, count = 4500,
			star_color = "#ffffffee", scale = 1.9})

		add_spawner(st, {
			amount = 220, time = 0,
			minpos = {x = -18, y = 12, z = -18}, maxpos = {x = 18, y = 16, z = 18},
			minvel = {x = -0.6, y = -6, z = -0.6}, maxvel = {x = 0.6, y = -8, z = 0.6},
			minacc = {x = 0, y = 0, z = 0}, maxacc = {x = 0, y = 0, z = 0},
			minexptime = 2.0, maxexptime = 2.8,
			minsize = 0.5, maxsize = 1.0,
			collisiondetection = true, collision_removal = true,
			vertical = true, attached = player,
			texture = "ice_peak_snowflake.png", glow = 6,
		})
		add_spawner(st, {
			amount = 110, time = 0,
			minpos = {x = -16, y = 9, z = -16}, maxpos = {x = 16, y = 14, z = 16},
			minvel = {x = -0.4, y = -1.4, z = -0.4}, maxvel = {x = 0.4, y = -2.2, z = 0.4},
			minacc = {x = -0.15, y = 0, z = -0.15}, maxacc = {x = 0.15, y = 0, z = 0.15},
			minexptime = 6, maxexptime = 9,
			minsize = 1.0, maxsize = 1.9,
			collisiondetection = true, collision_removal = true,
			attached = player,
			texture = "ice_peak_snowflake.png", glow = 10,
		})
	end
end

local function ground_below(x, z, y0)
	for y = y0 + 30, y0 - 30, -1 do
		local n = minetest.get_node_or_nil({x = x, y = y, z = z})
		if not n then return nil end
		local def = minetest.registered_nodes[n.name]
		if n.name ~= "air" and def and (def.walkable or (def.liquidtype and def.liquidtype ~= "none")) then
			return y
		end
	end
end

function ice_peak.strike(player)
	local pos = player:get_pos()
	local ang = math.random() * 2 * math.pi
	local dist = math.random(14, 32)
	local x = math.floor(pos.x + math.cos(ang) * dist)
	local z = math.floor(pos.z + math.sin(ang) * dist)
	local gy = ground_below(x, z, math.floor(pos.y))
	if not gy then return end

	local bx = x
	local bz = z
	for h = 0, 44 do
		bx = bx + (math.random() - 0.5) * 0.9
		bz = bz + (math.random() - 0.5) * 0.9
		minetest.add_particle({
			pos = {x = bx, y = gy + 1 + h, z = bz},
			velocity = {x = 0, y = 0, z = 0},
			acceleration = {x = 0, y = 0, z = 0},
			expirationtime = 0.35 + math.random() * 0.2,
			size = 5 + math.random() * 2,
			texture = "ice_peak_strike.png",
			glow = 14,
		})
	end
	local top = {x = x, y = gy + 1, z = z}
	minetest.add_particlespawner({
		amount = 50, time = 0.2,
		minpos = {x = x - 0.5, y = gy + 1, z = z - 0.5},
		maxpos = {x = x + 0.5, y = gy + 1.5, z = z + 0.5},
		minvel = {x = -3, y = 2, z = -3}, maxvel = {x = 3, y = 6, z = 3},
		minacc = {x = 0, y = -8, z = 0}, maxacc = {x = 0, y = -8, z = 0},
		minexptime = 0.6, maxexptime = 1.4,
		minsize = 1, maxsize = 2.5,
		texture = "ice_peak_snowflake.png", glow = 14,
	})
	pcall(minetest.sound_play, "default_break_glass",
		{pos = top, gain = 1.0, max_hear_distance = 70})

	local here = minetest.get_node(top)
	local hdef = minetest.registered_nodes[here.name]
	if (here.name == "air" or (hdef and hdef.buildable_to)) and math.random() < 0.6 then
		for i = 0, math.random(0, 2) do
			local p = {x = x, y = gy + 1 + i, z = z}
			if minetest.get_node(p).name == "air" or i == 0 then
				minetest.set_node(p, {name = "ice_peak:ice_hood_crystal"})
			end
		end
	end
	for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
		local p = {x = x + d[1], y = gy, z = z + d[2]}
		if minetest.get_node(p).name == "ice_peak:ice_hood_grass" and math.random() < 0.6 then
			minetest.set_node(p, {name = "ice_peak:ice_hood_ice"})
		end
	end

	local st = states[player:get_player_name()]
	try(player, "override_day_night_ratio", 1)
	local pname = player:get_player_name()
	minetest.after(0.14, function()
		local p = minetest.get_player_by_name(pname)
		if not p then return end
		local s = states[pname]
		if s and s.zone == "ice_hood" and s.fx_on then
			try(p, "override_day_night_ratio", 0)
		else
			try(p, "override_day_night_ratio", nil)
		end
	end)
end

local function fireflies(player)
	local pos = player:get_pos()
	local r = 14
	local nodes = minetest.find_nodes_in_area(
		{x = pos.x - r, y = pos.y - 6, z = pos.z - r},
		{x = pos.x + r, y = pos.y + 10, z = pos.z + r},
		{"group:ice_peak_glow"})
	local n = #nodes
	if n == 0 then return end
	local pname = player:get_player_name()
	for _ = 1, math.min(4, n) do
		local p = nodes[math.random(n)]
		minetest.add_particle({
			pos = {x = p.x + (math.random() - 0.5) * 1.6,
				y = p.y + (math.random() - 0.3) * 1.2,
				z = p.z + (math.random() - 0.5) * 1.6},
			velocity = {x = (math.random() - 0.5) * 0.5, y = (math.random() - 0.3) * 0.3,
				z = (math.random() - 0.5) * 0.5},
			acceleration = {x = (math.random() - 0.5) * 0.2, y = (math.random() - 0.5) * 0.1,
				z = (math.random() - 0.5) * 0.2},
			expirationtime = 3 + math.random() * 3,
			size = 1.4 + math.random() * 1.0,
			texture = "ice_peak_firefly.png",
			glow = 14,
			playername = pname,
		})
	end
end

local function new_state()
	return {zone = nil, fx_on = false, night = false, spawners = {},
		mismatch = 0, strike_t = math.random(15, 40), ff_t = 0}
end

local function apply(player, st, zone, night)
	if st.zone ~= zone then
		stop_night(player, st)
		st.night = false
		if zone then
			set_sky(player, ZONE_SKY[zone])
		elseif st.zone then
			set_sky(player, DEFAULT_SKY)
		end
		st.zone = zone
		st.strike_t = math.random(15, 40)
	end
	local want = (zone ~= nil) and night
	if want ~= st.night then
		stop_night(player, st)
		st.night = want
		if want then start_night(player, st) end
	end
end

local function check_zone(player, st)
	local zone = detect_zone(player)
	if zone ~= st.zone then
		st.mismatch = st.mismatch + 1
		if zone ~= nil or st.mismatch >= 3 then
			st.mismatch = 0
			apply(player, st, zone, is_night())
		end
	else
		st.mismatch = 0
		apply(player, st, st.zone, is_night())
	end
end

local acc = 0
minetest.register_globalstep(function(dt)
	acc = acc + dt
	local tick = acc >= 1
	if tick then acc = 0 end
	for _, player in ipairs(minetest.get_connected_players()) do
		local name = player:get_player_name()
		local st = states[name]
		if not st then
			st = new_state()
			states[name] = st
		end
		if tick then check_zone(player, st) end
		if st.zone == "ice_hood" then
			st.strike_t = st.strike_t - dt
			if st.strike_t <= 0 then
				st.strike_t = math.random(18, 45)
				ice_peak.strike(player)
			end
			if st.fx_on then
				st.ff_t = st.ff_t - dt
				if st.ff_t <= 0 then
					st.ff_t = 0.5
					fireflies(player)
				end
			end
		end
	end
end)

minetest.register_on_joinplayer(function(player)
	states[player:get_player_name()] = new_state()
end)

minetest.register_on_leaveplayer(function(player)
	states[player:get_player_name()] = nil
end)

minetest.register_on_respawnplayer(function(player)
	local st = states[player:get_player_name()]
	if st then
		stop_night(player, st)
		st.zone, st.night = nil, false
	end
end)

function ice_peak.get_zone(name)
	local st = states[name]
	return st and st.zone
end

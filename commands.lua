local SCH = ice_peak.modpath .. "/schematics/"
local USAGE = "<ice_hood|snow_shine>"

local function normalize(arg)
	arg = (arg or ""):lower()
	if arg:find("ice") or arg:find("hood") then return "ice_hood" end
	if arg:find("snow") or arg:find("shine") then return "snow_shine" end
end

local function tell(name, msg)
	minetest.chat_send_player(name, "[ice_peak] " .. msg)
end

local function ring_points(r)
	local pts = {}
	if r == 0 then pts[1] = {0, 0} return pts end
	for i = -r, r do
		pts[#pts + 1] = {i, -r}
		pts[#pts + 1] = {i, r}
	end
	for i = -r + 1, r - 1 do
		pts[#pts + 1] = {-r, i}
		pts[#pts + 1] = {r, i}
	end
	return pts
end

function ice_peak.find_biome(biome, origin, callback)
	local id = minetest.get_biome_id and minetest.get_biome_id(biome)
	if not id or not minetest.get_biome_data then
		callback(nil, "this engine cannot look up biomes - use /icepeak_spawn instead")
		return
	end
	local step, maxr = 96, 12000
	local r = 0
	local function work()
		local checks = 0
		while checks < 1500 and r * step <= maxr do
			for _, p in ipairs(ring_points(r)) do
				local pos = {x = origin.x + p[1] * step, y = 40, z = origin.z + p[2] * step}
				local ok, data = pcall(minetest.get_biome_data, pos)
				if ok and data and data.biome == id then
					callback(pos)
					return
				end
			end
			checks = checks + 8 * r + 1
			r = r + 1
		end
		if r * step > maxr then
			callback(nil, "none found within " .. maxr .. " nodes")
		else
			minetest.after(0.05, work)
		end
	end
	work()
end

local function surface_y(x, z, top, bottom)
	for y = top, bottom, -1 do
		local n = minetest.get_node({x = x, y = y, z = z})
		local def = minetest.registered_nodes[n.name]
		if n.name ~= "air" and n.name ~= "ignore" and def and def.walkable
				and (def.groups.leaves or 0) == 0 and (def.groups.tree or 0) == 0 then
			return y
		end
	end
end

local function go_to(pname, pos)
	local minp = {x = pos.x - 8, y = -20, z = pos.z - 8}
	local maxp = {x = pos.x + 8, y = 120, z = pos.z + 8}
	minetest.emerge_area(minp, maxp, function(_, _, remaining)
		if remaining > 0 then return end
		local player = minetest.get_player_by_name(pname)
		if not player then return end
		local y = surface_y(pos.x, pos.z, 120, -20)
		if not y then
			tell(pname, "found the biome but no ground there - try again")
			return
		end
		player:set_pos({x = pos.x, y = y + 1.5, z = pos.z})
		tell(pname, string.format("arrived at %d, %d, %d", pos.x, y + 1, pos.z))
	end)
end

minetest.register_chatcommand("icepeak_find", {
	params = USAGE,
	description = "Find the nearest natural Ice Hood / Snow Shine biome",
	func = function(name, param)
		local biome = normalize(param)
		if not biome then return false, "Usage: /icepeak_find " .. USAGE end
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		tell(name, "searching for " .. biome .. " ...")
		ice_peak.find_biome(biome, player:get_pos(), function(pos, err)
			if pos then
				tell(name, string.format("%s found near %d, %d", biome, pos.x, pos.z))
			else
				tell(name, (err or "not found") .. " (try /icepeak_spawn " .. biome .. ")")
			end
		end)
		return true
	end,
})

minetest.register_chatcommand("icepeak_tp", {
	params = USAGE,
	description = "Teleport to the nearest natural Ice Hood / Snow Shine biome",
	privs = {teleport = true},
	func = function(name, param)
		local biome = normalize(param)
		if not biome then return false, "Usage: /icepeak_tp " .. USAGE end
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		tell(name, "searching for " .. biome .. " ...")
		ice_peak.find_biome(biome, player:get_pos(), function(pos, err)
			if pos then
				tell(name, "found, loading terrain ...")
				go_to(name, pos)
			else
				tell(name, (err or "not found") .. " (try /icepeak_spawn " .. biome .. ")")
			end
		end)
		return true
	end,
})

local function build_patch(biome, center, radius)
	local ice = biome == "ice_hood"
	local grass = ice and "ice_peak:ice_hood_grass" or "ice_peak:snow_shine_grass"
	local dirt = ice and "ice_peak:ice_hood_dirt" or "ice_peak:snow_shine_dirt"
	local flora = ice
		and {"ice_peak:ice_grass_1", "ice_peak:ice_grass_2", "ice_peak:ice_grass_3",
			"ice_peak:ice_grass_1", "ice_peak:ice_flower_blue",
			"ice_peak:ice_flower_white", "ice_peak:ice_flower_pink"}
		or {"ice_peak:frozen_bush", "ice_peak:snow_fern", "ice_peak:snow_tuft",
			"ice_peak:snow_tuft"}

	local cx, cy, cz = math.floor(center.x), math.floor(center.y), math.floor(center.z)
	local spots = {}

	for dx = -radius, radius do
		for dz = -radius, radius do
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= radius - math.random() * 3 then
				local x, z = cx + dx, cz + dz
				local gy
				for y = cy + 12, cy - 12, -1 do
					local n = minetest.get_node({x = x, y = y, z = z})
					local def = minetest.registered_nodes[n.name]
					if n.name == "ignore" then break end
					if def and (def.liquidtype or "none") ~= "none" then break end
					if n.name ~= "air" and def and def.walkable
							and (def.groups.leaves or 0) == 0 and (def.groups.tree or 0) == 0 then
						gy = y
						break
					end
				end
				if gy then
					local top = grass
					local roll = math.random()
					if ice and roll < 0.05 then
						top = "ice_peak:ice_hood_ice"
					elseif not ice and roll < 0.18 then
						top = "ice_peak:snow_shine_snow_block"
					elseif not ice and roll < 0.24 then
						top = "ice_peak:snow_shine_packed_snow"
					end
					local above = {x = x, y = gy + 1, z = z}
					local adef = minetest.registered_nodes[minetest.get_node(above).name]
					if adef and not adef.walkable and minetest.get_node(above).name ~= "air" then
						minetest.remove_node(above)
					end
					minetest.set_node({x = x, y = gy, z = z}, {name = top})
					for i = 1, 2 do
						local p = {x = x, y = gy - i, z = z}
						if minetest.get_node(p).name ~= "air" then
							minetest.set_node(p, {name = dirt})
						end
					end
					if top == grass then
						spots[#spots + 1] = {x = x, y = gy, z = z}
					end
				end
			end
		end
	end

	for _, s in ipairs(spots) do
		if math.random() < (ice and 0.14 or 0.10) then
			local p = {x = s.x, y = s.y + 1, z = s.z}
			if minetest.get_node(p).name == "air" then
				minetest.set_node(p, {name = flora[math.random(#flora)]})
			end
		end
	end

	local placed = {}
	local want = math.max(2, math.floor(radius * radius / 80))
	local tries = 0
	while #placed < want and tries < 80 and #spots > 0 do
		tries = tries + 1
		local s = spots[math.random(#spots)]
		local ok = true
		for _, q in ipairs(placed) do
			if (q.x - s.x) ^ 2 + (q.z - s.z) ^ 2 < 36 then ok = false break end
		end
		if ok then
			placed[#placed + 1] = s
			local file
			if ice then
				file = (#placed % 4 == 0) and "ice_spire.mts" or "ice_hood_tree.mts"
			else
				file = (#placed % 4 == 0) and "snow_drift.mts" or "snow_shine_tree.mts"
			end
			minetest.place_schematic({x = s.x, y = s.y + 1, z = s.z}, SCH .. file,
				"random", nil, false, "place_center_x, place_center_z")
		end
	end
	return #spots, #placed
end

minetest.register_chatcommand("icepeak_spawn", {
	params = USAGE .. " [radius 6-30]",
	description = "Instantly spawn an Ice Hood / Snow Shine patch around you (prototype testing)",
	privs = {server = true},
	func = function(name, param)
		local a, b = param:match("^(%S+)%s*(%d*)$")
		local biome = normalize(a)
		if not biome then return false, "Usage: /icepeak_spawn " .. USAGE .. " [radius]" end
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		local radius = math.max(6, math.min(30, tonumber(b) or 16))
		local pos = player:get_pos()
		local n, t = build_patch(biome, pos, radius)
		return true, string.format("%s patch built: %d ground nodes, %d structures", biome, n, t)
	end,
})

minetest.register_chatcommand("icepeak_strike", {
	description = "Trigger an Ice Hood ice strike near you now",
	privs = {server = true},
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		ice_peak.strike(player)
		return true, "strike!"
	end,
})

minetest.register_chatcommand("icepeak_time", {
	params = "<day|night>",
	description = "Set the time of day to test the night environments",
	privs = {settime = true},
	func = function(_, param)
		if param == "night" then
			minetest.set_timeofday(0.0)
		elseif param == "day" then
			minetest.set_timeofday(0.5)
		else
			return false, "Usage: /icepeak_time <day|night>"
		end
		return true, "time set to " .. param
	end,
})

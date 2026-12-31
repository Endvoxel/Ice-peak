local SET = minetest.settings
local ARENA_CHANCE = tonumber(SET:get("ice_peak_arena_chance")) or 0.15
local QUEEN_CHANCE = math.max(1, tonumber(SET:get("ice_peak_queen_spawn_chance")) or 10)
local ARENA_FILE = ice_peak.modpath .. "/schematics/ice_hood_arena.mts"

minetest.register_node("ice_peak:queen_altar", {
	description = "Ice Hood Queen Altar",
	tiles = {"ice_peak_queen_altar_top.png", "ice_peak_queen_altar_side.png"},
	light_source = 10,
	groups = {cracky = 1},
	sounds = ice_peak.sound.ice,
})

function ice_peak.place_arena(x, floor_y, z, done)
	local minp = {x = x - 28, y = floor_y, z = z - 28}
	local maxp = {x = x + 28, y = floor_y + 17, z = z + 28}
	local placed = false
	minetest.emerge_area(minp, maxp, function(_, _, remaining)
		if remaining > 0 or placed then return end
		placed = true
		minetest.place_schematic(minp, ARENA_FILE, "0", nil, true)
		if done then done() end
	end)
end

local c_grass = minetest.get_content_id("ice_peak:ice_hood_grass")

minetest.register_on_generated(function(minp, maxp)
	if math.random() > ARENA_CHANCE then return end
	if maxp.y < 1 or minp.y > 300 then return end
	local vm, emin, emax = minetest.get_mapgen_object("voxelmanip")
	if not vm then return end
	local data = vm:get_data()
	local area = VoxelArea:new({MinEdge = emin, MaxEdge = emax})

	local function top(x, z)
		for y = math.min(maxp.y, 250), math.max(minp.y, 0), -1 do
			if data[area:index(x, y, z)] == c_grass then return y end
		end
	end

	local cx = math.floor((minp.x + maxp.x) / 2)
	local cz = math.floor((minp.z + maxp.z) / 2)
	local gy = top(cx, cz)
	if not gy then return end
	for _, o in ipairs({{25, 0}, {-25, 0}, {0, 25}, {0, -25}}) do
		local y2 = top(cx + o[1], cz + o[2])
		if not y2 or math.abs(y2 - gy) > 4 then return end
	end
	minetest.after(4, function()
		ice_peak.place_arena(cx, gy, cz)
		minetest.log("action", string.format("[ice_peak] arena placed at %d,%d,%d", cx, gy, cz))
	end)
end)

minetest.register_abm({
	label = "Ice Hood Queen altar",
	nodenames = {"ice_peak:queen_altar"},
	interval = 60,
	chance = QUEEN_CHANCE,
	action = function(pos)
		local meta = minetest.get_meta(pos)
		if meta:get_int("cooldown_until") > os.time() then return end
		local near = false
		for _, p in ipairs(minetest.get_connected_players()) do
			if vector.distance(p:get_pos(), pos) <= 32 then near = true break end
		end
		if not near then return end
		if ice_peak.boss_nearby(pos, 40, "ice_peak:ice_hood_queen") then return end
		ice_peak.spawn_boss("ice_hood_queen", {x = pos.x, y = pos.y + 1.5, z = pos.z})
	end,
})

local function forward_pos(player, dist)
	local pos = player:get_pos()
	local yaw = player:get_look_horizontal()
	return {x = pos.x - math.sin(yaw) * dist, y = pos.y + 0.5, z = pos.z + math.cos(yaw) * dist}
end

minetest.register_chatcommand("icepeak_arena", {
	description = "Build the Ice Hood arena (with queen altar) around you; floor = the block under your feet",
	privs = {server = true},
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		local pos = player:get_pos()
		local x, z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
		local fy = math.floor(pos.y + 0.5) - 1
		ice_peak.place_arena(x, fy, z, function()
			minetest.chat_send_player(name, "[ice_peak] arena built - the queen may appear at the altar (or /icepeak_queen)")
		end)
		return true, "building arena ..."
	end,
})

minetest.register_chatcommand("icepeak_queen", {
	description = "Spawn the Ice Hood Queen in front of you",
	privs = {server = true},
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		ice_peak.spawn_boss("ice_hood_queen", forward_pos(player, 8))
		return true, "The Ice Hood Queen awakens."
	end,
})

minetest.register_chatcommand("icepeak_warden", {
	description = "Spawn the Snowy Warden in front of you",
	privs = {server = true},
	func = function(name)
		local player = minetest.get_player_by_name(name)
		if not player then return false, "Player not found" end
		ice_peak.spawn_boss("snowy_warden", forward_pos(player, 12))
		return true, "The Snowy Warden stirs."
	end,
})

minetest.register_chatcommand("icepeak_boss_clear", {
	description = "Remove all Ice_peak bosses and needles",
	privs = {server = true},
	func = function()
		return true, ice_peak.clear_bosses() .. " object(s) removed"
	end,
})

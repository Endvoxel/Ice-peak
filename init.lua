
ice_peak = {
	modpath = minetest.get_modpath("ice_peak"),
	biomes = {"ice_hood", "snow_shine"},
}

local function snd(fn)
	if rawget(_G, "default") and default[fn] then
		return default[fn]()
	end
	return nil
end

ice_peak.sound = {
	dirt   = snd("node_sound_dirt_defaults"),
	grass  = snd("node_sound_grass_defaults"),
	ice    = snd("node_sound_glass_defaults"),
	wood   = snd("node_sound_wood_defaults"),
	leaves = snd("node_sound_leaves_defaults"),
	snow   = snd("node_sound_snow_defaults"),
}

local mp = ice_peak.modpath
dofile(mp .. "/nodes.lua")
dofile(mp .. "/biomes.lua")
dofile(mp .. "/environment.lua")
dofile(mp .. "/bosses.lua")
dofile(mp .. "/arena.lua")
dofile(mp .. "/commands.lua")

minetest.log("action", "[ice_peak] loaded")

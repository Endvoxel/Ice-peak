local mp = ice_peak.modpath
local SCH = mp .. "/schematics/"
local CENTER = "place_center_x, place_center_z"

minetest.register_biome({
	name = "ice_hood",
	node_top = "ice_peak:ice_hood_grass",
	depth_top = 1,
	node_filler = "ice_peak:ice_hood_dirt",
	depth_filler = 3,
	y_min = 1,
	y_max = 31000,
	heat_point = 4,
	humidity_point = 58,
})

minetest.register_biome({
	name = "snow_shine",
	node_top = "ice_peak:snow_shine_grass",
	depth_top = 1,
	node_filler = "ice_peak:snow_shine_dirt",
	depth_filler = 3,
	y_min = 1,
	y_max = 31000,
	heat_point = 4,
	humidity_point = 24,
})

local function noise(offset, scale, spread, seed)
	return {
		offset = offset, scale = scale,
		spread = {x = spread, y = spread, z = spread},
		seed = seed, octaves = 3, persist = 0.6,
	}
end

minetest.register_decoration({
	deco_type = "schematic",
	place_on = {"ice_peak:ice_hood_grass"},
	sidelen = 16,
	noise_params = noise(0.006, 0.006, 250, 7721),
	biomes = {"ice_hood"},
	y_min = 1, y_max = 31000,
	schematic = SCH .. "ice_hood_tree.mts",
	flags = CENTER,
	rotation = "random",
})

minetest.register_decoration({
	deco_type = "schematic",
	place_on = {"ice_peak:ice_hood_grass"},
	sidelen = 16,
	noise_params = noise(0.0006, 0.0008, 180, 8101),
	biomes = {"ice_hood"},
	y_min = 1, y_max = 31000,
	schematic = SCH .. "ice_spire.mts",
	flags = CENTER,
	rotation = "random",
})

minetest.register_decoration({
	deco_type = "simple",
	place_on = {"ice_peak:ice_hood_grass"},
	sidelen = 16,
	noise_params = noise(0.04, 0.06, 200, 1201),
	biomes = {"ice_hood"},
	y_min = 1, y_max = 31000,
	decoration = {"ice_peak:ice_grass_1", "ice_peak:ice_grass_2", "ice_peak:ice_grass_3"},
})

minetest.register_decoration({
	deco_type = "simple",
	place_on = {"ice_peak:ice_hood_grass"},
	sidelen = 16,
	noise_params = noise(-0.005, 0.03, 200, 1301),
	biomes = {"ice_hood"},
	y_min = 1, y_max = 31000,
	decoration = {"ice_peak:ice_flower_blue", "ice_peak:ice_flower_white", "ice_peak:ice_flower_pink"},
})

minetest.register_decoration({
	deco_type = "schematic",
	place_on = {"ice_peak:snow_shine_grass"},
	sidelen = 16,
	noise_params = noise(0.005, 0.005, 250, 9921),
	biomes = {"snow_shine"},
	y_min = 1, y_max = 31000,
	schematic = SCH .. "snow_shine_tree.mts",
	flags = CENTER,
	rotation = "random",
})

minetest.register_decoration({
	deco_type = "schematic",
	place_on = {"ice_peak:snow_shine_grass"},
	sidelen = 16,
	noise_params = noise(0.002, 0.003, 200, 9955),
	biomes = {"snow_shine"},
	y_min = 1, y_max = 31000,
	schematic = SCH .. "snow_drift.mts",
	flags = CENTER,
	rotation = "random",
})

minetest.register_decoration({
	deco_type = "simple",
	place_on = {"ice_peak:snow_shine_grass"},
	sidelen = 16,
	noise_params = noise(0.01, 0.03, 200, 2201),
	biomes = {"snow_shine"},
	y_min = 1, y_max = 31000,
	decoration = {"ice_peak:frozen_bush"},
})

minetest.register_decoration({
	deco_type = "simple",
	place_on = {"ice_peak:snow_shine_grass"},
	sidelen = 16,
	noise_params = noise(0.02, 0.04, 200, 2301),
	biomes = {"snow_shine"},
	y_min = 1, y_max = 31000,
	decoration = {"ice_peak:snow_fern", "ice_peak:snow_tuft"},
})

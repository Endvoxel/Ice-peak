local S = ice_peak.sound
local P = "ice_peak_"

local function reg(name, def)
	minetest.register_node("ice_peak:" .. name, def)
end

reg("ice_hood_dirt", {
	description = "Ice Hood Dirt",
	tiles = {P .. "ice_hood_dirt.png"},
	groups = {crumbly = 3, soil = 1},
	sounds = S.dirt,
})

reg("ice_hood_grass", {
	description = "Ice Hood Grass Block",
	tiles = {P .. "ice_hood_grass_top.png", P .. "ice_hood_dirt.png",
		P .. "ice_hood_grass_side.png"},
	groups = {crumbly = 3, soil = 1},
	drop = "ice_peak:ice_hood_dirt",
	sounds = S.grass,
})

reg("ice_hood_ice", {
	description = "Ice Hood Ice",
	tiles = {P .. "ice_hood_ice.png"},
	paramtype = "light",
	groups = {cracky = 3, cools_lava = 1, slippery = 3},
	sounds = S.ice,
})

reg("ice_hood_ice_bricks", {
	description = "Ice Hood Ice Bricks",
	tiles = {P .. "ice_hood_ice_bricks.png"},
	paramtype = "light",
	groups = {cracky = 3, slippery = 2},
	sounds = S.ice,
})

reg("ice_hood_crystal", {
	description = "Ice Hood Crystal",
	drawtype = "glasslike",
	tiles = {P .. "ice_hood_crystal.png"},
	paramtype = "light",
	sunlight_propagates = true,
	light_source = 9,
	use_texture_alpha = "blend",
	groups = {cracky = 3},
	sounds = S.ice,
})

reg("snow_shine_dirt", {
	description = "Snow Shine Dirt",
	tiles = {P .. "snow_shine_dirt.png"},
	groups = {crumbly = 3, soil = 1},
	sounds = S.dirt,
})

reg("snow_shine_grass", {
	description = "Snow Shine Snowy Grass Block",
	tiles = {P .. "snow_shine_grass_top.png", P .. "snow_shine_dirt.png",
		P .. "snow_shine_grass_side.png"},
	groups = {crumbly = 3, soil = 1},
	drop = "ice_peak:snow_shine_dirt",
	sounds = S.snow or S.dirt,
})

reg("snow_shine_snow_block", {
	description = "Snow Shine Snow Block",
	tiles = {P .. "snow_shine_snow_block.png"},
	light_source = 2,
	groups = {crumbly = 3, cools_lava = 1, snowy = 1},
	sounds = S.snow or S.dirt,
})

reg("snow_shine_packed_snow", {
	description = "Snow Shine Packed Snow",
	tiles = {P .. "snow_shine_packed_snow.png"},
	groups = {crumbly = 2, cools_lava = 1, snowy = 1},
	sounds = S.snow or S.dirt,
})

function ice_peak.grow_tree(pos, kind)
	local under = minetest.get_node({x = pos.x, y = pos.y - 1, z = pos.z})
	if minetest.get_item_group(under.name, "soil") == 0 then
		return true
	end
	minetest.remove_node(pos)
	minetest.place_schematic(pos,
		ice_peak.modpath .. "/schematics/" .. kind .. "_tree.mts",
		"random", nil, false, "place_center_x, place_center_z")
end

local function tree_set(k, o)
	reg(k .. "_tree", {
		description = o.desc .. " Tree",
		tiles = {P .. k .. "_tree_top.png", P .. k .. "_tree_top.png", P .. k .. "_tree.png"},
		paramtype2 = "facedir",
		is_ground_content = false,
		groups = {tree = 1, choppy = 2, oddly_breakable_by_hand = 1, flammable = 2},
		sounds = S.wood,
		on_place = minetest.rotate_node,
	})

	reg(k .. "_wood", {
		description = o.desc .. " Wood Planks",
		tiles = {P .. k .. "_wood.png"},
		is_ground_content = false,
		groups = {choppy = 2, oddly_breakable_by_hand = 2, flammable = 2, wood = 1},
		sounds = S.wood,
	})

	local function leaf(name, desc, tex, light)
		reg(name, {
			description = desc,
			drawtype = "allfaces_optional",
			waving = 1,
			tiles = {tex},
			paramtype = "light",
			light_source = light,
			is_ground_content = false,
			groups = {snappy = 3, leafdecay = 3, leaves = 1, flammable = 2,
				ice_peak_glow = o.glow and 1 or nil},
			drop = {
				max_items = 1,
				items = {
					{items = {"ice_peak:" .. k .. "_sapling"}, rarity = 20},
					{items = {"ice_peak:" .. name}},
				},
			},
			sounds = S.leaves,
			after_place_node = function(pos)
				local n = minetest.get_node(pos)
				n.param2 = 1
				minetest.set_node(pos, n)
			end,
		})
	end
	leaf(k .. "_leaves", o.desc .. " Leaves", P .. k .. "_leaves.png", o.leaf_light)
	if o.blossom then
		leaf(k .. "_leaves_blossom", o.desc .. " Blossom Leaves",
			P .. k .. "_leaves_blossom.png", o.leaf_light + 1)
	end

	reg(k .. "_sapling", {
		description = o.desc .. " Sapling",
		drawtype = "plantlike",
		tiles = {P .. k .. "_sapling.png"},
		inventory_image = P .. k .. "_sapling.png",
		wield_image = P .. k .. "_sapling.png",
		paramtype = "light",
		sunlight_propagates = true,
		walkable = false,
		selection_box = {type = "fixed", fixed = {-4/16, -0.5, -4/16, 4/16, 7/16, 4/16}},
		groups = {snappy = 2, dig_immediate = 3, attached_node = 1, sapling = 1},
		sounds = S.leaves,
		on_construct = function(pos)
			minetest.get_node_timer(pos):start(math.random(120, 300))
		end,
		on_timer = function(pos)
			return ice_peak.grow_tree(pos, k)
		end,
	})

	if rawget(_G, "default") and default.register_leafdecay then
		local leaves = {"ice_peak:" .. k .. "_leaves"}
		if o.blossom then leaves[2] = "ice_peak:" .. k .. "_leaves_blossom" end
		default.register_leafdecay({
			trunks = {"ice_peak:" .. k .. "_tree"},
			leaves = leaves,
			radius = 3,
		})
	end
end

tree_set("ice_hood", {desc = "Ice Hood", leaf_light = 7, glow = true, blossom = true})
tree_set("snow_shine", {desc = "Frozen", leaf_light = 0, glow = false, blossom = false})

minetest.register_craft({
	output = "ice_peak:ice_hood_wood 4",
	recipe = {{"ice_peak:ice_hood_tree"}},
})
minetest.register_craft({
	output = "ice_peak:snow_shine_wood 4",
	recipe = {{"ice_peak:snow_shine_tree"}},
})

local function plant(name, desc, o)
	reg(name, {
		description = desc,
		drawtype = "plantlike",
		waving = 1,
		tiles = {P .. name .. ".png"},
		inventory_image = P .. name .. ".png",
		wield_image = P .. name .. ".png",
		paramtype = "light",
		sunlight_propagates = true,
		walkable = false,
		buildable_to = true,
		light_source = o.light,
		groups = {snappy = 3, flora = 1, attached_node = 1, flammable = 1,
			ice_peak_glow = o.glow and 1 or nil},
		sounds = S.leaves,
		selection_box = {type = "fixed", fixed = o.box or {-5/16, -0.5, -5/16, 5/16, 3/16, 5/16}},
	})
end

plant("ice_grass_1", "Icy Grass", {light = 3, glow = true})
plant("ice_grass_2", "Icy Grass", {light = 3, glow = true})
plant("ice_grass_3", "Icy Grass", {light = 4, glow = true})
plant("ice_flower_blue", "Icy Blue Flower", {light = 6, glow = true, box = {-3/16, -0.5, -3/16, 3/16, 4/16, 3/16}})
plant("ice_flower_white", "Icy White Flower", {light = 6, glow = true, box = {-3/16, -0.5, -3/16, 3/16, 4/16, 3/16}})
plant("ice_flower_pink", "Icy Pink Flower", {light = 6, glow = true, box = {-3/16, -0.5, -3/16, 3/16, 4/16, 3/16}})

plant("frozen_bush", "Frozen Bush", {})
plant("snow_fern", "Snow Fern", {})
plant("snow_tuft", "Snow Tuft", {})

minetest.register_abm({
	label = "Ice Peak grass to dirt",
	nodenames = {"ice_peak:ice_hood_grass", "ice_peak:snow_shine_grass"},
	interval = 10,
	chance = 20,
	action = function(pos, node)
		local above = minetest.get_node({x = pos.x, y = pos.y + 1, z = pos.z})
		local def = minetest.registered_nodes[above.name]
		if def and def.walkable and def.drawtype == "normal" then
			local dirt = node.name == "ice_peak:ice_hood_grass"
				and "ice_peak:ice_hood_dirt" or "ice_peak:snow_shine_dirt"
			minetest.set_node(pos, {name = dirt})
		end
	end,
})

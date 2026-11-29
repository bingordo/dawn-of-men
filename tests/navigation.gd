extends SceneTree

const World = preload("res://world_map.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var world := World.new()
	world.setup()
	var start := World.WORLD_START
	var origin := world.tile_center(start.x, start.y)
	for y in range(-1, World.WORLD_HEIGHT + 1):
		for x in range(-1, World.WORLD_WIDTH + 1):
			var tile := Vector2i(x, y)
			var inside := x >= 0 and y >= 0 and x < World.WORLD_WIDTH and y < World.WORLD_HEIGHT
			var point := world.tile_center(x, y)
			if inside:
				check(world.tile_from_world(point) == tile, "Coordinate round trip: %s" % tile)
			else:
				check(not world.land_position(point), "Outside position accepted: %s" % tile)
				check(not world.has_land_route_point(tile), "Outside route point accepted: %s" % tile)
				check(not world.find_route(origin, tile)["ok"], "Outside destination accepted: %s" % tile)
	for tile in world.tiles_in_radius(start, 2):
		if tile == start or not world.has_land_route_point(tile):
			continue
		var direct: Dictionary = world.find_route(origin, tile, true)
		world.set_tile_blocked(tile, true)
		check(not world.has_land_route_point(tile), "Blocked tile still enabled")
		check(not world.find_route(origin, tile, true)["ok"], "Blocked direct destination")
		check(not world.find_route(origin, tile)["ok"], "Blocked routed destination")
		world.set_tile_blocked(tile, false)
		check(world.has_land_route_point(tile), "Unblock failed")
		check(world.find_route(origin, tile, true)["ok"] == direct["ok"], "Direct route changed after unblock")
	print("Navigation failures: ", failures)
	quit(0 if failures == 0 else 1)

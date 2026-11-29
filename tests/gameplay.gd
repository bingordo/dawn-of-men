extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var world = game.world
	var start: Vector2i = world.WORLD_START
	var origin: Vector2 = world.tile_center(start.x, start.y)
	var neighbor := start
	for tile in world.tiles_in_radius(start, 2):
		if tile != start and world.find_route(origin, tile, true)["ok"]:
			neighbor = tile
			break
	check(neighbor != start, "Test requires a reachable adjacent tile")
	if neighbor == start:
		game.free()
		quit(1)
		return

	# A rejected movement command must leave an ongoing paid task intact.
	game._start_task("practice", "learning", 3.0, {"food_paid": 8.0})
	var task: Dictionary = game.active_task.duplicate(true)
	var food: float = game.food_f
	game._set_player_destination(Vector2i(-1, -1), false)
	check(game.active_task == task, "Rejected destination canceled the task")
	check(is_equal_approx(game.food_f, food), "Rejected destination refunded food")
	world.set_tile_blocked(neighbor, true)
	game._set_player_destination(neighbor, false, true)
	check(game.active_task == task, "Blocked destination canceled the task")
	world.set_tile_blocked(neighbor, false)
	game._set_player_destination(neighbor, false, true)
	check(game.active_task.is_empty(), "Accepted movement did not cancel task")
	check(is_equal_approx(game.food_f, minf(100.0, food + 8.0)), "Accepted movement did not refund task")

	# Existing routes may become blocked after planning.
	var actor: Dictionary = game._make_actor(start)
	check(game._route_actor_to(actor, neighbor, true), "Unable to plan test route")
	world.set_tile_blocked(neighbor, true)
	game._update_actor(actor, 1.0, game.PLAYER_SPEED)
	check(actor["position"] == origin, "Actor advanced toward blocked waypoint")
	check(actor["target"] == origin and actor["route"].is_empty(), "Invalid route was retained")
	check(not actor["moving"] and actor["travel_speed"] == 0.0, "Blocked actor still moving")
	world.set_tile_blocked(neighbor, false)

	# Validate a queued waypoint as well as the immediate target.
	actor = game._make_actor(start)
	actor["route"] = [world.tile_center(neighbor.x, neighbor.y)]
	world.set_tile_blocked(neighbor, true)
	game._update_actor(actor, 0.1, game.PLAYER_SPEED)
	check(actor["target"] == origin and actor["route"].is_empty(), "Blocked queued waypoint activated")
	world.set_tile_blocked(neighbor, false)

	# Terminal state must prevent clock and task advancement.
	# Force a lethal raid inside the actual frame, with a clock boundary due.
	game.player_actor = game._make_actor(start)
	game.player_actor["is_player"] = true
	game.health = 1
	game.band_adults = 1
	game.pack["stone"] = 0
	game.learned_skills.clear()
	game.wounded_seasons = 0
	game.ai_bands.clear()
	var enemy: Dictionary = game._make_ai_band("Test raiders", start, [], Color.RED, 0.0, 4)
	enemy["attitude"] = "hostile"
	game.ai_bands.append(enemy)
	game.season_elapsed = game.SEASON_DURATION - 0.01
	var raid_turn: int = game.turn
	var raid_elapsed: float = game.season_elapsed
	game._process(0.1)
	check(game.lineage_ended and game.health == 0, "Lethal raid did not terminate lineage")
	check(game.turn == raid_turn and game.season_elapsed == raid_elapsed, "Clock advanced in lethal frame")
	if not game.lineage_ended:
		game._end_lineage_by_death("regression cleanup")
	var before_turn: int = game.turn
	var before_elapsed: float = game.season_elapsed
	var before_food: float = game.food_f
	game._process(100.0)
	check(game.lineage_ended and game.health == 0, "Terminal state changed")
	check(game.turn == before_turn and game.season_elapsed == before_elapsed, "Clock advanced after death")
	check(is_equal_approx(game.food_f, before_food), "Food changed after death")
	check(game.active_task.is_empty(), "Task remained after death")
	game.free()
	print("Gameplay regression failures: ", failures)
	quit(0 if failures == 0 else 1)

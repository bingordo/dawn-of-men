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
	var start: Vector2i = game.world.WORLD_START
	var pos: Vector2 = game.player_actor["position"]
	game.pack["stone"] = 2
	var health: int = game.health
	var food: float = game.food_f
	var knowledge: int = game.knowledge
	var cohesion: int = game.cohesion
	var ghost := {"species": "Lion", "at": pos, "is_predator": true, "opacity": 1.0}
	game._start_task("fight_predator", "fighting", 1.0, {"species": "Lion", "target": ghost})
	game._complete_active_task()
	check(game.health == health and game.pack["stone"] == 2, "Missing predator consumed health or stone")
	check(game.food_f == food and game.cohesion == cohesion, "Missing predator changed resources")
	game._start_task("hunt", "hunting", 1.0, {"species": "Zebra", "target": ghost})
	game._complete_active_task()
	check(game.food_f == food and game.hunts_completed == 0, "Missing prey granted rewards")
	var tile: Vector2i = game.world.tile_from_world(pos)
	game.learned_skills["hearth_keeping"] = true
	game.wildfire_tiles.erase(game.world.tile_id(tile))
	game._start_task("ember", "learning_at_hearth", 1.0)
	game._complete_active_task()
	check(game.knowledge == knowledge and game.cohesion == cohesion, "Missing ember granted rewards")

	game.ai_bands.clear()
	var source: Dictionary = game._make_ai_band("Source", start, [], Color.RED, 0.0, 1)
	source["position"] = pos
	game.ai_bands.append(source)
	var adults: int = game.band_adults
	game._change_food(-8.0)
	game._start_task("mate", "pairing", 1.0, {"food_paid": 8.0, "target": source})
	game._complete_active_task()
	check(game.band_adults == adults and not game.has_child, "Singleton mate source created an adult")
	check(is_equal_approx(game.food_f, food), "Canceled pairing was not refunded")
	source["size"] = 3
	game._change_food(-8.0)
	game._start_task("mate", "pairing", 1.0, {"food_paid": 8.0, "target": source})
	game._complete_active_task()
	check(game.band_adults == adults + 1 and source["size"] == 2 and game.has_child, "Valid pairing did not conserve adults")

	var other: Dictionary = game._make_ai_band("Other", start, [], Color.BLUE, 0.0, 3)
	other["position"] = pos
	game.ai_bands.append(other)
	var shares: int = game.band_shares_completed
	game._start_task("share", "meeting", 1.0, {"target": source})
	game.ai_bands.remove_at(0)
	game._complete_active_task()
	check(game.band_shares_completed == shares and other["cohesion"] == 65, "Removed social target redirected rewards")
	game._start_task("share", "meeting", 1.0, {"target": other})
	other["position"] = pos + Vector2(10000, 0)
	game._complete_active_task()
	check(game.band_shares_completed == shares, "Distant social target granted rewards")
	game.free()
	print("Task target regression failures: ", failures)
	quit(0 if failures == 0 else 1)

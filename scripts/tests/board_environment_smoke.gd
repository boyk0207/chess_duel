extends SceneTree
## Verifies stage-specific surrounding scene assets and board clearance.

var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	if ok: print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func run_checks() -> void:
	var scene: PackedScene = load("res://scenes/board_environment.tscn")
	var expected := ["FloatingTree", "MagmaCore", "Obelisk", "WildFlower", "Crystal_"]
	for stage in 5:
		var environment: Variant = scene.instantiate()
		environment.preview_stage = stage
		root.add_child(environment)
		var islands: Node3D = environment.get_node("GeneratedProps")
		check(islands.get_child_count() == 10, "stage %d has ten original surrounding islands" % stage)
		var themed := false
		var clear := true
		for island in islands.get_children():
			var nearest := Vector2(clampf(island.position.x, -4.8, 4.8), clampf(island.position.z, -4.8, 4.8))
			var clearance := Vector2(island.position.x, island.position.z).distance_to(nearest)
			if clearance < float(island.get_meta("footprint_radius")) + 0.1: clear = false
			for part in island.get_children():
				if String(part.name).begins_with(expected[stage]): themed = true
		check(clear, "stage %d props remain outside board" % stage)
		check(themed, "stage %d has its own themed assets" % stage)
		if stage == 0:
			check(environment.find_children("CapitalIsleTower", "Node3D", true, false).size() == 2, "Floating Island board has two Issum-palette town towers")
			check(environment.find_children("Nature_*", "MeshInstance3D", true, false).size() >= 20, "Floating Island board uses imported nature meshes")
			var trees: Array[Node] = environment.find_children("FloatingTree", "Node3D", true, false)
			var rooted: bool = trees.size() == 4
			for tree in trees:
				var trunk: MeshInstance3D = tree.get_node("Trunk")
				rooted = rooted and is_zero_approx(trunk.position.y - (trunk.mesh as BoxMesh).size.y * 0.5) and tree.find_children("Crown_*", "MeshInstance3D", true, false).size() == 5
			check(rooted, "Floating Island trees have connected trunks and canopies rooted on the islands")
			check(environment.find_children("WatchpostStandard", "Node3D", true, false).size() == 2, "Floating Island flags have dedicated watchposts")
			var floating_falls_ok := true
			for foam in environment.find_children("Foam", "MeshInstance3D", true, false):
				if absf(foam.position.y + 2.97) > 0.01: floating_falls_ok = false
			check(floating_falls_ok and environment.find_children("Waterfall", "MeshInstance3D", true, false).size() == 3, "Floating Island waterfalls meet island bases")
		if stage == 3:
			var shrine_count := 0
			var flower_clear := true
			var falls_align := true
			for island in islands.get_children():
				for part in island.get_children():
					if String(part.name) == "ShrineStandard": shrine_count += 1
					if String(part.name).begins_with("WildFlower_"):
						if Vector2(part.position.x, part.position.z).length() > float(island.get_meta("footprint_radius")) - 0.16: flower_clear = false
					if String(part.name) == "Foam" and absf(part.position.y + 2.97) > 0.01: falls_align = false
			check(shrine_count == 2 and environment.find_children("KingdomBanner", "MeshInstance3D", true, false).size() == 2, "Sanctuary standards have dedicated shrine islands")
			check(flower_clear, "Sanctuary flowers stay inside island edges")
			check(falls_align and environment.find_children("Waterfall", "MeshInstance3D", true, false).size() == 3, "Sanctuary waterfalls meet the rock base")
		environment.queue_free()
		await process_frame
	var game: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var found := false
	var board_surrounds: Node3D
	for child in game.scenery.get_children():
		if child.name == "BoardEnvironment":
			found = true
			board_surrounds = child
	check(found, "F5 scenery includes new environment scene")
	var distant_decorated := 0
	for child in game.scenery.get_children():
		if String(child.name).begins_with("DistantIsland_") and child.get_child_count() > 2: distant_decorated += 1
	check(distant_decorated == 7, "Floating Island distant islands have decorative props")
	root.size = Vector2i(1280, 720)
	game.mode = "board"
	game._process(1.0)
	await process_frame
	var visible_parts := 0
	if board_surrounds != null:
		for island in board_surrounds.get_node("GeneratedProps").get_children():
			for part in island.get_children():
				if game.cam.is_position_in_frustum(part.global_position): visible_parts += 1
	check(visible_parts >= 8, "surrounding asset parts enter the board camera view")
	game.queue_free()
	var sound := root.get_node("Sound")
	for player in sound.music_players.values():
		player.stop()
		player.stream = null
	await create_timer(0.2).timeout
	print("Board environment smoke: %d failure(s)" % failures)
	quit(0 if failures == 0 else 1)

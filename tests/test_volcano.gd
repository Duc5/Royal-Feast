extends SceneTree
# level 5 tests, set up the same way as duc's and vik's.
# run with: godot --headless --path . --fixed-fps 60 --script tests/test_volcano.gd
# the slab and stones get hit with real spatula swings where it matters, so
# the standing rules get checked too and not just the puzzle maths

var viewport: SubViewport
var fixture: Node2D
var level: Node2D
var chef: CharacterBody2D
var state: Node
var failed := false
var checks := 0

# the answer that leaves no scorch marks: the top stone first so the fire has
# somewhere to turn when it climbs, then the far stone, near stone last
const CLEAN := [["high_stone", Vector2i.LEFT], ["high_stone", Vector2i.LEFT],
	["far_stone", Vector2i.RIGHT], ["far_stone", Vector2i.RIGHT], ["near_stone", Vector2i.DOWN]]
# same hits but the top stone goes last, so the fire climbs into the roof first
const CARELESS := [["far_stone", Vector2i.RIGHT], ["far_stone", Vector2i.RIGHT],
	["near_stone", Vector2i.DOWN], ["high_stone", Vector2i.LEFT], ["high_stone", Vector2i.LEFT]]
# the one route through the tightened map, in 32px cells: in from the forest,
# round to the slab, over the crust, along the stone row to the forge door
const ROUTE := [Vector2i(15, 21), Vector2i(15, 16), Vector2i(10, 16), Vector2i(5, 14),
	Vector2i(5, 11), Vector2i(5, 9), Vector2i(12, 9), Vector2i(19, 9), Vector2i(22, 8)]
# bits of the old open map that are wall now
const WALLED := [Vector2i(20, 18), Vector2i(8, 20), Vector2i(12, 4), Vector2i(25, 14), Vector2i(14, 12)]


func _initialize() -> void:
	call_deferred("run_tests")


func expect(condition: bool, message: String) -> void:
	checks += 1

	if not condition:
		failed = true
		push_error("FAILED: " + message)
		print("FAILED: ", message)


func frames(count: int = 1) -> void:

	for i in range(count):
		await physics_frame
		await process_frame


# a fresh copy of the level. the stag flag is on unless a test says otherwise
# since that's the usual way into level 5
func load_level(flags: Dictionary = {"stag_killed": true}) -> void:

	if is_instance_valid(fixture):
		fixture.queue_free()
		await frames(2)

	state.reset()
	state.flags = flags.duplicate(true)
	state.controls_locked = false
	fixture = load("res://scenes/tests/volcano_test.tscn").instantiate()
	viewport.add_child(fixture)
	level = fixture.get_node("Volcano")
	chef = fixture.get_node("Chef")
	chef.get_node("Camera2D").position_smoothing_enabled = false
	await frames(4)
	state.controls_locked = false


func place_chef(board: FlipBoard, cell: Vector2i) -> void:
	chef.global_position = board.cell_to_world(cell)
	chef.velocity = Vector2.ZERO
	chef.get_node("Camera2D").reset_smoothing()
	await frames(3)


# aims the mouse and swings the spatula, same as a player would
func swing(board: FlipBoard, direction: Vector2i) -> void:
	var camera := chef.get_node("Camera2D") as Camera2D
	camera.force_update_scroll()

	var motion := InputEventMouseMotion.new()
	motion.position = viewport.get_canvas_transform() * (chef.global_position + Vector2(direction) * 64.0)
	motion.global_position = motion.position
	viewport.push_input(motion, true)

	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")

	for i in range(40):

		if not board.is_busy():
			break

		await frames()

	await frames(14)  # attack cooldown before the next swing


# stands behind a slab or stone and hits it one cell in a direction
func hit(board: FlipBoard, body: Node2D, direction: Vector2i) -> void:
	await place_chef(board, board.get_slab_cell(body) - direction)
	await swing(board, direction)


func slab() -> StaticBody2D:
	return level.board.get_node("Slab")


func slab_cell() -> Vector2i:
	return level.board.get_slab_cell(slab())


func forge_stone(id: String) -> StaticBody2D:
	return level.forge_board.get_node(id)


func forge_cell(id: String) -> Vector2i:
	return level.forge_board.get_slab_cell(forge_stone(id))


func faces() -> Array:
	var result := []

	for stone in level.stones.stones:
		result.append("sun" if stone.is_sun else "moon")

	return result


func channel_blocked() -> bool:
	return not level.lava_body.get_node("Channel").disabled


func door_open() -> bool:
	return level.door.get_node("Collision").disabled


func play_forge(sequence: Array) -> void:

	for step in sequence:
		await hit(level.forge_board, forge_stone(step[0]), step[1])


# plugs the gate and cools the stones (A then C), leaving the chef on the far bank
func cross_and_cool() -> void:
	await hit(level.board, slab(), Vector2i.UP)
	level.stones.stones[0].receive_hit(Vector2.RIGHT, false)
	level.stones.stones[2].receive_hit(Vector2.RIGHT, false)
	await frames(3)



func test_layout() -> void:
	await load_level()
	expect(level.board.dimensions == Vector2i(30, 24), "the lava board covers the whole 30x24 map")
	expect(slab_cell() == Vector2i(4, 13), "the slab starts next to the lava gate")
	expect(faces() == ["sun", "moon", "sun", "sun"], "the stones start sun, moon, sun, sun")
	expect(level.forge_board.dimensions == Vector2i(10, 7), "the forge board read its own level file")
	expect(forge_cell("near_stone") == Vector2i(2, 2) and forge_cell("far_stone") == Vector2i(3, 3)
		and forge_cell("high_stone") == Vector2i(7, 1) and forge_cell("spare_stone") == Vector2i(3, 4), "forge stones start on their groove start cells")
	var ys: Array = level.stones.stones.map(func(stone): return stone.position.y)
	var xs: Array = level.stones.stones.map(func(stone): return stone.position.x)
	expect(ys.all(func(y): return y == ys[0]) and xs == [208.0, 272.0, 336.0, 400.0], "the four stones sit in one straight row, evenly spaced")
	expect(level.lava.visible and not level.crust.visible and channel_blocked(), "the lava is flowing at the start")
	expect(not door_open(), "the forge door starts shut")
	expect(not level.fire_beam.result["lit"], "the furnace is cold at the start")
	expect(level.board.world_to_cell(chef.global_position) == Vector2i(15, 20), "the chef starts at the bottom of the map")


# every combination of hits on the four stones (16 of them), only A + C works
func test_stone_combinations() -> void:
	await load_level()
	var winners: Array = level.stones.winning_combinations()
	expect(winners.size() == 1, "exactly one set of stones solves the chain (found %d)" % winners.size())
	expect(winners.size() == 1 and winners[0] == 0b0101, "the only answer is A and C")


# every layout of the four forge stones (2 x 4 x 4 x 4 = 128), traced by the
# game's own tracer. the spare stone never matters for the furnace, so the only
# lit layouts are the level file's answer with the spare stone anywhere
func test_forge_layouts() -> void:
	await load_level()
	var board: MoonBoard = level.forge_board
	var ids := ["near_stone", "far_stone", "high_stone", "spare_stone"]
	var grooves: Array = ids.map(func(id): return board.stone_data[id]["groove"])
	var total := 0
	var lit := []

	for a in range(grooves[0].size()):

		for b in range(grooves[1].size()):

			for c in range(grooves[2].size()):

				for d in range(grooves[3].size()):
					var cells: Array[Vector2i] = [grooves[0][a], grooves[1][b], grooves[2][c], grooves[3][d]]
					var result := board.trace("ember", cells)
					total += 1

					if result["lit"]:
						lit.append([a, b, c])

	expect(total == 128, "the forge has 128 layouts")
	expect(lit.size() == 4, "four layouts light the furnace, one for each spare stone spot (found %d)" % lit.size())
	expect(lit.all(func(l): return l == [1, 2, 1]), "and they're all the level file's answer")


func test_only_move_is_into_the_gate() -> void:
	await load_level()

	# the pool is west of the slab and the gate is north, so it can't go anywhere else
	await place_chef(level.board, Vector2i(5, 13))
	await swing(level.board, Vector2i.LEFT)
	expect(slab_cell() == Vector2i(4, 13), "the slab can't be pushed into the lava pool")

	# a refused flip returns straight away, so wait out the rest of the 0.4s cooldown
	await frames(12)

	expect(level.get_node("LavaCrossing/Lava/FlowGate").is_visible_in_tree(), "ripples show the lava running east out of the spring")
	await hit(level.board, slab(), Vector2i.UP)
	expect(slab_cell() == level.LAVA_GATE, "one hit puts the slab in the lava gate")
	expect(level.crust.visible and not level.lava.visible, "the channel turns to crust")
	var spring: LavaSpring = level.get_node("LavaCrossing/LavaSpring")
	expect(spring.cold and spring.animation == &"cool" and spring.steam.emitting, "the spring slows to a drip and steams instead of pouring on")
	expect(not level.get_node("LavaCrossing/Lava/FlowGate").is_visible_in_tree() and not level.lava_smoke.emitting, "the flow ripples and smoke stop with the lava")
	await frames(150)
	expect(spring.animation == &"cold" and spring.glow.energy == 0.0, "then it sits crusted over and stops glowing")
	expect(level.lava_lights.get_children().all(func(l): return l.energy == 0.0), "the channel's glow goes out")
	expect(not channel_blocked(), "the crust can be walked on")


func test_lava_returns() -> void:
	await load_level()
	await hit(level.board, slab(), Vector2i.UP)
	await hit(level.board, slab(), Vector2i.DOWN)
	expect(slab_cell() == Vector2i(4, 13), "the slab can be knocked back out of the gate")
	expect(level.lava.visible and channel_blocked(), "without cold stones the lava comes back")
	expect(level.spring.animation == &"flow" and not level.spring.cold, "and the spring pours again")
	expect(chef.global_position.distance_to(level.chef_start.global_position) < 1.0, "the chef standing on the channel gets sent back to the start")


func test_guess_cost() -> void:
	await load_level()
	for i in range(8):
		level.stones.each_flip(1)
	expect(state.flags.get("l5_cracks", []).is_empty(), "the first 8 stone hits are free")
	level.stones.each_flip(1)
	expect(state.flags.get("l5_cracks", []) == [1], "after that the stone you hit cracks")
	expect(level.mark_count() == 1 and level.lines_for("eruption_cutscene_marks")[0].contains("one mark"), "a crack counts as a mark in the ending")
	state.flags["l2_cracks"] = [0, 3]
	expect(level.mark_count() == 3, "cracked cave stones count too")


func test_stones_keep_it_cold() -> void:
	await load_level()
	await hit(level.board, slab(), Vector2i.UP)

	level.stones.stones[0].receive_hit(Vector2.RIGHT, false)
	expect(faces() == ["moon", "sun", "sun", "sun"], "hitting A flips A and B")
	level.stones.stones[2].receive_hit(Vector2.RIGHT, false)
	expect(faces() == ["moon", "moon", "moon", "moon"], "then hitting C flips B, C and D")
	expect(state.flags.get("l5_stones_cold", false), "the solved flag is saved")

	# locked again like the cave's, now nothing in the forge can reach them
	level.stones.stones[1].receive_hit(Vector2.RIGHT, false)
	expect(faces() == ["moon", "moon", "moon", "moon"] and state.flags.get("l5_stones_cold", false), "solved stones stay locked")

	await hit(level.board, slab(), Vector2i.DOWN)
	expect(level.crust.visible and not channel_blocked(), "the crust holds without the slab now")


# one more swing south at the slab sitting against the lever
func swing_down_again() -> void:
	await place_chef(level.board, slab_cell() + Vector2i.UP)
	await swing(level.board, Vector2i.DOWN)
	await frames(30)


func test_door_notice() -> void:
	await load_level()
	var said := []
	var listen := func(message: String): said.append(message)
	state.notified.connect(listen)
	expect(level.door_notice.locked, "the forge door notice is on while the door's shut")
	await place_chef(level.board, Vector2i(22, 8))
	await frames(10)
	expect(said.any(func(m): return str(m).begins_with("Hmm")), "walking up to the shut door says it's shut")
	said.clear()
	await place_chef(level.board, Vector2i(18, 9))
	await frames(5)
	await place_chef(level.board, Vector2i(22, 8))
	await frames(10)
	expect(said.is_empty(), "it doesn't repeat straight away")
	level.set_door_open(true)
	expect(not level.door_notice.locked, "once the door is open it stays quiet")
	state.notified.disconnect(listen)


func test_plate_opens_door() -> void:
	await load_level()
	expect(not level.has_node("LavaCrossing/Lever/Marker"), "no marker telling you where the slab goes, finding the lever is part of it")
	await cross_and_cool()

	for i in range(3):
		await hit(level.board, slab(), Vector2i.DOWN)

	expect(slab_cell() == Vector2i(4, 15), "three hits south put the slab against the lever")
	expect(level.lever.pressed and door_open(), "the slab holds the forge door open")
	await frames(20)
	expect(level.lever.handle.frame == 2, "the slab knocks the lever handle over")

	# the lever's pedestal is solid, the slab can't go past it
	await frames(12)
	await swing_down_again()
	expect(slab_cell() == Vector2i(4, 15), "the slab can't be knocked through the lever")

	await hit(level.board, slab(), Vector2i.RIGHT)
	expect(not level.lever.pressed and not door_open(), "the door shuts when the slab leaves the lever")
	await frames(20)
	expect(level.lever.handle.frame == 0, "and the lever stands back up")


func test_clean_forge() -> void:
	await load_level({"stag_killed": true, "l5_stones_cold": true})
	await play_forge(CLEAN)
	expect(forge_cell("far_stone") == Vector2i(5, 3) and forge_cell("near_stone") == Vector2i(2, 3) and forge_cell("high_stone") == Vector2i(5, 1), "the stones end on their solved cells")
	expect(level.fire_beam.result["lit"] and state.flags.get("l5_furnace_lit", false), "the furnace is lit")
	expect(level.saved_scorches().is_empty(), "moving the near stone last leaves no scorch marks")
	expect(level.vault_grate.get_node("Collision").disabled, "the vault grate opens")

	await hit(level.forge_board, forge_stone("near_stone"), Vector2i.UP)
	expect(forge_cell("near_stone") == Vector2i(2, 3), "the forge stones lock once the furnace is lit")

	level.get_node("Forge/Pepper").interact(chef)
	expect("pepper" in state.inventory, "the pepper can be picked up")


func test_careless_forge() -> void:
	await load_level({"stag_killed": true, "l5_stones_cold": true})
	await play_forge(CARELESS)
	expect(state.flags.get("l5_furnace_lit", false), "the careless order still lights the furnace")
	expect(level.saved_scorches() == [Vector2i(5, 0)], "lighting it before the top stone is ready scorches the roof (found %s)" % str(level.saved_scorches()))
	expect(level.scorch_layer.get_child_count() == 1, "each scorch is drawn on the floor")
	expect(level.lines_for("eruption_cutscene_marks")[0].contains("one mark"), "the cutscene counts the scorches")


func test_scars_carry_over() -> void:
	await load_level({"stag_killed": true, "l4_scars": ["4,18", "9,5"], "l5_scorches": ["4,6"]})
	expect(level.mark_count() == 3 and level.lines_for("eruption_cutscene_marks")[0].contains("three marks"), "forest scars and forge scorches are counted together")
	expect(level.scorch_layer.get_child_count() == 1, "saved scorches come back after a reload")


func test_undo_and_reset() -> void:
	await load_level({"stag_killed": true, "l5_stones_cold": true})
	await hit(level.forge_board, forge_stone("near_stone"), Vector2i.DOWN)
	var scorched: int = level.saved_scorches().size()
	expect(scorched == 1, "rolling the near stone first scorches the forge")

	await place_chef(level.forge_board, Vector2i(5, 5))
	expect(level.undo(), "Z undoes the last roll")
	expect(forge_cell("near_stone") == Vector2i(2, 2), "undo rolls the stone back")
	expect(level.saved_scorches().size() == scorched, "undo doesn't clean the scorch")
	expect(faces() == ["moon", "moon", "moon", "moon"], "the forge fire never touches the stones outside")

	await hit(level.forge_board, forge_stone("far_stone"), Vector2i.RIGHT)
	await place_chef(level.forge_board, Vector2i(5, 5))
	level.reset_area()
	await frames(3)
	expect(forge_cell("far_stone") == Vector2i(3, 3), "R in the forge puts the forge stones back")
	expect(level.saved_scorches().size() == scorched, "R doesn't count as the fire swinging, no extra scorch")
	expect(chef.global_position.distance_to(level.forge_entry.global_position) < 1.0, "R in the forge returns the chef to the door")

	await load_level()
	await hit(level.board, slab(), Vector2i.UP)
	level.stones.stones[0].receive_hit(Vector2.RIGHT, false)
	level.reset_area()
	await frames(3)
	expect(slab_cell() == Vector2i(4, 13) and faces() == ["sun", "moon", "sun", "sun"], "R outside resets the slab and the stones")


func test_flint_hints() -> void:
	await load_level()
	expect(level.dialogue_key("flint") == "flint_volcano", "Flint starts by pointing at the vent")
	expect(level.get_node("Flint").position.distance_to(level.get_node("ChefStart").position) < 100.0, "Flint is right by the entrance, so you meet him first")
	var said := ""
	for key in ["flint_volcano", "flint_repeat", "flint_plate"]:
		said += " ".join(state.story[key])
	expect(not said.to_lower().contains("lever"), "Flint hints at the lever but never says it")
	await hit(level.board, slab(), Vector2i.UP)
	expect(level.dialogue_key("flint") == "flint_hint_2", "then he talks about the moon stones")

	for i in range(3):
		level.stones.stones[3].receive_hit(Vector2.RIGHT, false)
		level.stones.stones[3].receive_hit(Vector2.RIGHT, false)

	expect(level.dialogue_key("flint") == "flint_hint_3", "after 6 wasted hits he gives the big hint")
	level.stones.stones[0].receive_hit(Vector2.RIGHT, false)
	level.stones.stones[2].receive_hit(Vector2.RIGHT, false)
	expect(level.dialogue_key("flint") == "flint_plate", "once the stones are cold he explains the plate")


# playtest: the link lines didn't show. each hit now draws an arc from the
# stone you hit to every stone it drags along, and those flash
func test_links() -> void:
	await load_level()
	var before: int = level.stones.get_children().filter(func(n): return n is Line2D).size()
	level.stones.stones[1].receive_hit(Vector2.RIGHT, false)
	var arcs: Array = level.stones.get_children().filter(func(n): return n is Line2D)
	expect(arcs.size() - before == 2, "hitting B draws two link arcs, to A and to C")
	expect(arcs.size() > 0 and arcs[0].z_index >= 5 and arcs[0].get_point_count() == 9, "the arcs draw on top and curve over the stones")
	var top: float = arcs[0].get_point_position(4).y if arcs.size() > 0 else 0.0
	expect(top < level.stones.stones[0].position.y - 20.0, "the middle of the arc is well above the chain line")
	expect(level.stones.stones[0].modulate.b > 1.0 and level.stones.stones[2].modulate.b > 1.0, "the linked stones flash blue")
	await frames(90)
	expect(level.stones.get_children().filter(func(n): return n is Line2D).size() == before, "the arcs fade away after a second or so")


func test_route() -> void:
	await load_level({"stag_killed": true, "l5_stones_cold": true})
	await frames(3)
	var space: PhysicsDirectSpaceState2D = level.get_world_2d().direct_space_state

	for cell in ROUTE:
		expect(not walled(space, cell), "the route is open at %s" % str(cell))

	for cell in WALLED:
		expect(walled(space, cell), "the old open ground at %s is wall now" % str(cell))


func walled(space: PhysicsDirectSpaceState2D, cell: Vector2i) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = Vector2(cell) * 32.0 + Vector2(16, 16)

	for hit_result in space.intersect_point(query):

		if hit_result["collider"] == level.get_node("RegionBoundaries"):
			return true

	return false


# skips through it all with space: one press for the rumble, one for the
# eruption and one for each card
func skip_through(ended: Array) -> int:
	var presses := 0
	var skip := InputEventAction.new()
	skip.action = "jump"
	skip.pressed = true

	while not ended[0] and presses < 20:
		viewport.push_input(skip)
		presses += 1
		await frames(60)

	return presses


func test_eruption() -> void:
	await load_level({"stag_killed": true, "l5_stones_cold": true, "l5_furnace_lit": true, "l4_scars": ["4,18"]})
	var ended := [false]
	state.ending_requested.connect(func(): ended[0] = true)

	state.collect("pepper")
	await frames(10)
	expect(level.eruption.playing and state.controls_locked, "taking the pepper starts the eruption and locks the controls")
	await frames(140)

	# untyped, the test script compiles before the autoloads exist
	var cutscene = level.eruption.cutscene
	expect(cutscene != null and cutscene.layer > 10, "after the rumble the cutscene scene opens over the HUD")
	expect(cutscene != null and not cutscene.has_node("Stage"), "it's a slideshow now, no drawn eruption")

	if cutscene != null:
		expect(cutscene.lines[0] == state.story["eruption_cutscene"][0], "the story starts with the mountain waking up")
		expect(state.story["eruption_cutscene_killed"][0] in cutscene.lines, "killing the stag gets the Moon Spirit's line about it")
		expect(cutscene.lines.any(func(l): return str(l).contains("one mark")), "the scar the player left is mentioned (one from l4)")
		expect(cutscene.lines[cutscene.lines.size() - 1] == "The End", "it ends on The End")
		await frames(30)
		expect(cutscene.card.visible and cutscene.backdrop.visible and cutscene.backdrop.texture == cutscene.backdrops[0], "the first card shows over the first volcano picture")
		var start_x: float = cutscene.backdrop.position.x
		await frames(60)
		expect(cutscene.backdrop.position.x != start_x, "the picture drifts while the card is up")

	var presses: int = await skip_through(ended)
	expect(ended[0], "space gets through to the ending (%d presses)" % presses)
	expect(state.flags.get("l5_erupted", false), "the eruption is saved as done")
	expect(not state.controls_locked and level.eruption.cutscene == null, "the cutscene closes and hands back to the HUD")

	# collecting it again (a continue after the end) doesn't replay it
	level.eruption.check_trigger()
	await frames(5)
	expect(not level.eruption.playing, "it only ever plays once")


func test_spared_story() -> void:
	await load_level({"stag_spared": true, "l5_furnace_lit": true})
	var lines: Array = level.eruption.story_lines()
	expect(state.story["eruption_cutscene_spared"][0] in lines, "sparing the stag gets the kinder Moon Spirit line")
	expect(state.story["eruption_cutscene_clean"][0] in lines, "no marks at all gets the clean line")
	var pictures: Array = level.eruption.story_pictures()
	expect(pictures.size() == lines.size() and pictures[0] == 0 and pictures[pictures.size() - 1] == -1, "every card has a backdrop picked, The End is plain black")


# level 5 inside the real game, main scene, HUD, saving and loading
func test_main_game() -> void:

	if is_instance_valid(fixture):
		fixture.queue_free()
		await frames(2)

	state.reset()
	var game: Node2D = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(game)
	await frames(4)
	game.load_region("volcano")
	await frames(4)

	var hud: Control = game.get_node("HUD/Canvas")
	hud.mode = "none"
	await frames(3)

	expect(game.region.is_in_group("volcano"), "the main game loads the new volcano")
	expect(game.chef.global_position.distance_to(game.region.get_node("ChefStart").global_position) < 1.0, "the chef arrives at ChefStart")
	expect(hud.get_node("HUDOverlay/TopBar/Content/Location/Region").text == "Emberfall Forge", "the HUD names the region")

	state.save_enabled = true
	state.set_flag("l5_stones_cold")
	var path := "user://test_volcano_save.json"
	expect(state.save_game(path), "the game saves in the volcano")
	state.flags.clear()
	state.region_id = "village"
	expect(state.load_game(path) and state.region_id == "volcano" and state.flags.get("l5_stones_cold", false),
		"loading returns to the volcano with progress kept")
	state.save_enabled = false

	# continue with the pepper already in the bag, the same steps as
	# main.gd's continue_game() but on a test save so the real one is left alone
	state.save_enabled = true
	state.set_flag("l5_furnace_lit")
	state.inventory.append("pepper")
	state.save_game(path)
	state.save_enabled = false
	state.reset()
	game.load_region("village")
	await frames(3)
	var ended := [false]
	state.ending_requested.connect(func(): ended[0] = true)
	expect(state.load_game(path), "the pepper save loads")
	game.load_region(state.region_id, state.chef_position)
	state.controls_locked = false
	hud.mode = "none"
	await frames(10)
	expect(game.region.eruption.playing and state.controls_locked, "after Continue the cutscene starts and the controls stay locked")
	await frames(140)
	expect(game.region.eruption.cutscene != null, "the cutscene scene is up after Continue")
	await skip_through(ended)
	await frames(10)
	expect(ended[0] and hud.mode == "ending", "after The End the HUD shows the ending screen")
	expect(hud.get_node("EndingScreen/Content/Title").text == "THE KING GOT HIS FEAST", "with the volcano title")
	var ledger: String = hud.get_node("EndingScreen/Content/Ledger").text
	expect("The Gilded Stag:" in ledger and "Time:" in ledger and "Stones cracked" in ledger, "the ending adds up the stag, the marks and the time")
	state.flags["l4_scars"] = ["1,2"]
	state.flags["stag_spared"] = true
	expect("spared" in hud.ledger_text() and "Groves burnt: 1" in hud.ledger_text() and "Try again" in hud.ledger_text(), "a scar shows up in the tally")
	expect(state.flags.get("completed", false), "the game is marked completed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	game.queue_free()
	await frames(2)


func run_tests() -> void:
	state = root.get_node("State")
	state.save_enabled = false
	viewport = SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)
	viewport.notify_mouse_entered()

	await test_layout()
	await test_stone_combinations()
	await test_forge_layouts()
	await test_only_move_is_into_the_gate()
	await test_lava_returns()
	await test_guess_cost()
	await test_stones_keep_it_cold()
	await test_door_notice()
	await test_plate_opens_door()
	await test_clean_forge()
	await test_careless_forge()
	await test_scars_carry_over()
	await test_undo_and_reset()
	await test_flint_hints()
	await test_links()
	await test_route()
	await test_eruption()
	await test_spared_story()
	await test_main_game()

	print("Volcano tests finished: %d checks, %s." % [checks, "FAILED" if failed else "all passed"])
	quit(1 if failed else 0)

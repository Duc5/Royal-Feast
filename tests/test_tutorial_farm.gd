extends SceneTree
## Run with: godot --headless --path . --fixed-fps 60 --script tests/test_tutorial_farm.gd

var fixture: Node2D
var farm: Node2D
# Load the player script with the fixture, after project autoloads are ready.
var chef: CharacterBody2D
var board: FlipBoard
var slab_a: StaticBody2D
var slab_b: StaticBody2D
var state: Node
var failed := false
var environment_changes := 0
var pond_tiles: Dictionary
var pond_tint: Color


func _initialize() -> void:
	call_deferred("run_tests")


func expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
		quit(1)


func frames(count: int = 1) -> void:
	for i in range(count):
		await physics_frame
		await process_frame


func reset(cross_practice: bool = true) -> void:
	for action in ["left", "right", "up", "down", "attack", "jump", "dodge"]:
		Input.action_release(action)
	state.controls_locked = false
	farm.reset_puzzle()
	await frames(4)
	if cross_practice:
		await walk_to(Vector2i(18, 9))
		await start_swing(Vector2i.LEFT)
		expect(board.active_slab == board.get_node("SlabC"), "Practice flip did not start")
		await finish_flip()
		await walk_to(Vector2i(15, 9))


func place_chef(cell: Vector2i, offset := Vector2.ZERO) -> void:
	chef.global_position = board.cell_to_world(cell) + offset
	chef.velocity = Vector2.ZERO
	chef.get_node("Camera2D").reset_smoothing()
	await frames(3)


func start_swing(direction: Vector2i) -> void:
	var camera := chef.get_node("Camera2D") as Camera2D
	camera.force_update_scroll()
	var motion := InputEventMouseMotion.new()
	motion.position = fixture.get_viewport().get_canvas_transform() * (
		chef.global_position + Vector2(direction) * 64.0
	)
	motion.global_position = motion.position
	fixture.get_viewport().push_input(motion, true)
	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")


func finish_flip() -> void:
	for i in range(40):
		if not board.is_busy():
			break
		await frames()
	expect(not board.is_busy(), "Flip failed to finish")
	await frames(2)


func walk_to_point(destination: Vector2) -> void:
	for axis in range(2):
		var offset := destination - chef.global_position
		if absf(offset[axis]) <= 1.6:
			continue
		var direction := Vector2i.ZERO
		direction[axis] = 1 if offset[axis] > 0 else -1
		var action: String = {
			Vector2i.LEFT: "left", Vector2i.RIGHT: "right",
			Vector2i.UP: "up", Vector2i.DOWN: "down"
		}[direction]
		Input.action_press(action)
		for i in range(100):
			if (destination - chef.global_position).dot(Vector2(direction)) <= 1.6:
				break
			await frames()
		Input.action_release(action)
		await frames()
	expect(chef.global_position.distance_to(destination) < 3.0,
		"Chef blocked while walking to " + str(destination))


func physical_walk(destination: Vector2) -> void:
	var start := Vector2i((chef.global_position / 8.0).round())
	var goal := Vector2i(destination / 8.0)
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	query.shape = circle
	query.collision_mask = 1
	query.margin = 0
	var space := chef.get_world_2d().direct_space_state
	var previous := {start: start}
	var queue: Array[Vector2i] = [start]
	var index := 0
	while index < queue.size() and not previous.has(goal):
		var current := queue[index]
		index += 1
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = current + direction
			if next.x < 3 or next.y < 7 or next.x > 117 or next.y > 73 or previous.has(next):
				continue
			query.transform = Transform2D(0, Vector2(next * 8))
			if space.intersect_shape(query, 1).is_empty():
				previous[next] = current
				queue.append(next)
	expect(previous.has(goal), "No physical walking route to " + str(destination))
	if not previous.has(goal): return
	var route: Array[Vector2i] = []
	var point := goal
	while point != start:
		route.push_front(point)
		point = previous[point]
	for sample in route:
		await walk_to_point(Vector2(sample * 8))

func walk_to(target: Vector2i) -> void:
	await physical_walk(board.cell_to_world(target))


func test_cardinal_flips() -> void:
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		await reset()
		var source := board.get_slab_cell(slab_a)
		await place_chef(source - direction)
		await start_swing(direction)
		if board.active_slab != slab_a:
			print("Swing diagnostic: feet=", chef.global_position, " aim=", chef.aim,
				" attack=", chef.attack_time, " cooldown=", chef.attack_cooldown,
				" hit_ids=", chef.hit_ids, " hitbox=", chef.get_node("AttackHitbox").global_position)
		expect(board.active_slab == slab_a, "Spatula did not start cardinal flip " + str(direction))
		expect(board.get_slab_cell(slab_a) == source, "Occupancy changed before landing")
		await finish_flip()
		expect(board.get_slab_cell(slab_a) == source + direction, "Wrong cardinal landing")
	print("PASS: all four directions use the Chef's spatula hitbox; occupancy commits on landing.")


func test_flips_while_touching_slab() -> void:
	var actions := {
		Vector2i.LEFT: "left", Vector2i.RIGHT: "right",
		Vector2i.UP: "up", Vector2i.DOWN: "down"
	}
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		await reset()
		var source := board.get_slab_cell(slab_a)
		await walk_to(source - direction)
		# Walk into the solid slab as a player naturally does before swinging.
		Input.action_press(actions[direction])
		await frames(30)
		Input.action_release(actions[direction])
		await frames()
		expect(board.world_to_cell(chef.global_position) == source - direction,
			"Contact test left the correct standing cell")
		print("Contact check ", direction, ": offset=", chef.global_position - slab_a.global_position,
			" standing accepted=", board.valid_standing_position(chef.global_position, slab_a, direction))
		await start_swing(direction)
		expect(board.active_slab == slab_a, "Could not flip while touching the slab: " + str(direction))
		await finish_flip()
		expect(board.get_slab_cell(slab_a) == source + direction, "Contact flip landed incorrectly")
	print("PASS: walking against a slab and swinging works on all four sides.")


func test_standing_rules() -> void:
	await reset()
	var source := board.get_slab_cell(slab_a)
	for cell in [source + Vector2i.RIGHT, source + Vector2i.UP, source + Vector2i.DOWN]:
		await place_chef(cell)
		slab_a.receive_hit(Vector2.RIGHT, false)
		expect(not board.is_busy(), "Wrong-side receiver call accepted")
	# This corner position overlaps the real attack hitbox and reproduced the old bug.
	chef.global_position = board.cell_to_world(source) + Vector2(-20, -17)
	await frames(3)
	await start_swing(Vector2i.RIGHT)
	expect(chef.hit_ids.has(slab_a.get_instance_id()), "Diagonal test did not overlap the slab")
	expect(not board.is_busy(), "A diagonal cell bypassed the standing rule")
	for offset in [Vector2(-9, -9), Vector2(9, -9), Vector2(-9, 9), Vector2(9, 9)]:
		await reset()
		await place_chef(source - Vector2i.RIGHT, offset)
		await start_swing(Vector2i.RIGHT)
		expect(board.active_slab == slab_a, "Standing tolerance was too strict: " + str(offset))
		await finish_flip()
	await reset()
	await place_chef(source - Vector2i.RIGHT)
	slab_a.receive_hit(Vector2.RIGHT, true)
	chef.height = 4.0
	slab_a.receive_hit(Vector2.RIGHT, false)
	chef.height = 0.0
	chef.dodge_time = 0.1
	slab_a.receive_hit(Vector2.RIGHT, false)
	chef.dodge_time = 0.0
	expect(not board.is_busy(), "Reflected, airborne or rolling hit accepted")
	print("PASS: wrong sides and overlapping diagonal hits rejected; standing tolerance accepted.")


func arrange_slabs(a_cell: Vector2i, b_cell: Vector2i) -> void:
	await reset()
	# Arrange isolated destination cases; resets still use the scene's initial cells.
	slab_a.reset_motion(board.cell_to_world(a_cell))
	slab_b.reset_motion(board.cell_to_world(b_cell))
	var practice: StaticBody2D = board.get_node("SlabC")
	var practice_cell := board.get_slab_cell(practice)
	board.occupants.clear()
	board.occupants[a_cell] = slab_a
	board.occupants[b_cell] = slab_b
	board.occupants[practice_cell] = practice
	farm.sync_environment()
	await frames(3)


func test_destinations() -> void:
	await reset()
	for direction in [Vector2i.ZERO, Vector2i(1, 1), Vector2i(2, 0)]:
		expect(not board.request_flip(slab_a, direction, Vector2(28, 28)),
			"Board accepted a non-cardinal or multi-cell move")
	await walk_to(Vector2i(6, 4))
	await start_swing(Vector2i.UP)
	expect(not board.is_busy(), "Unsupported pond water accepted a slab")
	for data in [
		[Vector2i(5, 5), Vector2i(6, 3), Vector2i.UP], # Stone trough.
		[Vector2i(6, 5), Vector2i(6, 3), Vector2i.DOWN], # Raised planter X.
		[Vector2i(5, 5), Vector2i(6, 5), Vector2i.RIGHT], # Other slab.
		[Vector2i(3, 7), Vector2i(6, 3), Vector2i.DOWN], # Slab-only entrance restriction.
		[Vector2i(19, 11), Vector2i(6, 3), Vector2i.DOWN] # Expanded board boundary.
	]:
		await arrange_slabs(data[0], data[1])
		var direction: Vector2i = data[2]
		await place_chef(data[0] - direction)
		await start_swing(direction)
		expect(not board.is_busy(), "Invalid destination accepted: " + str(data))
		var expected_cell: Vector2i = data[0]
		expect(board.get_slab_cell(slab_a) == expected_cell, "Rejected flip moved its slab")
	await reset()
	var obstruction := StaticBody2D.new()
	obstruction.position = board.cell_to_world(Vector2i(5, 5))
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(12, 12)
	collision.shape = rectangle
	obstruction.add_child(collision)
	fixture.add_child(obstruction)
	await frames(3)
	await place_chef(Vector2i(3, 5))
	await start_swing(Vector2i.RIGHT)
	expect(not board.is_busy(), "Physical World obstacle was ignored")
	obstruction.queue_free()
	await frames(2)
	print("PASS: water, trough, X, another slab, bounds and physical obstacles reject landings.")


func test_concurrency_pause_and_reset() -> void:
	await reset()
	await place_chef(Vector2i(3, 5))
	await start_swing(Vector2i.RIGHT)
	await place_chef(Vector2i(7, 3))
	slab_b.receive_hit(Vector2.LEFT, false)
	expect(board.active_slab == slab_a and not slab_b.moving, "Two flips overlapped")
	var elapsed: float = slab_a.elapsed
	state.controls_locked = true
	await frames(8)
	expect(is_equal_approx(slab_a.elapsed, elapsed), "Flip advanced while controls were locked")
	state.controls_locked = false
	await finish_flip()
	await reset()
	await place_chef(Vector2i(3, 5))
	await start_swing(Vector2i.RIGHT)
	farm.reset_puzzle()
	await frames(30)
	expect(board.get_slab_cell(slab_a) == Vector2i(4, 5), "Reset left a stale landing")
	expect(not board.is_busy() and not slab_a.moving, "Reset left a flip active")
	expect(slab_a.get_node("Collision").shape.size == Vector2(28, 28), "Reset left swept collision")
	expect(slab_a.get_node("Collision").position == Vector2.ZERO, "Reset left collision offset")
	expect(slab_a.get_node("Visual/AnimatedSprite2D").animation == &"idle", "Reset left animation active")
	await place_chef(Vector2i(3, 5))
	await start_swing(Vector2i.RIGHT)
	await finish_flip()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	fixture.get_viewport().push_input(key, true)
	await frames(4)
	key.pressed = false
	fixture.get_viewport().push_input(key, true)
	expect(board.get_slab_cell(slab_a) == Vector2i(4, 5), "R did not reset the local puzzle")
	expect(board.world_to_cell(chef.global_position) == Vector2i(19, 8), "Reset did not restore chef spawn")
	print("PASS: serialized flips, pause, reset during animation and the R key.")


func test_eight_flip_path() -> void:
	await reset()
	var sequence := [
		[slab_b, Vector2i.LEFT], [slab_a, Vector2i.RIGHT],
		[slab_a, Vector2i.RIGHT], [slab_a, Vector2i.RIGHT],
		[slab_a, Vector2i.UP], [slab_b, Vector2i.RIGHT],
		[slab_b, Vector2i.RIGHT], [slab_b, Vector2i.UP]
	]
	for i in range(sequence.size()):
		var slab: StaticBody2D = sequence[i][0]
		var direction: Vector2i = sequence[i][1]
		var source := board.get_slab_cell(slab)
		await walk_to(source - direction)
		expect(board.valid_standing_position(chef.global_position, slab, direction), "Walking missed the standing area")
		if i == 7:
			expect(board.world_to_cell(chef.global_position) == Vector2i(7, 4), "Chef did not stand on A")
			expect(slab_a.is_platform, "A is not traversable in the chamber")
		await start_swing(direction)
		expect(board.active_slab == slab, "Solution flip failed at step " + str(i + 1))
		expect(board.get_slab_cell(slab) == source, "Solution occupancy changed before landing")
		var destination := source + direction
		if destination in board.supported_cells:
			var blocker: StaticBody2D = board.socket_blockers[destination]
			expect(not blocker.get_node("Collision").disabled, "Socket opened before landing")
		await finish_environment_flip(slab, i <= 4, i < 4)
		expect(board.get_slab_cell(slab) == destination, "Wrong solution landing at step " + str(i + 1))
		if destination in board.supported_cells:
			expect(slab.is_platform and slab.get_node("Collision").disabled, "Socket slab remained solid")
			expect(slab.get_node("DamageReceiver").monitorable, "Platform lost its spatula receiver")
		print("PASS: solution flip ", i + 1, " -> ", destination)
	expect(board.get_slab_cell(slab_a) == Vector2i(7, 4), "A is not in the chamber")
	expect(board.get_slab_cell(slab_b) == Vector2i(7, 2), "B is not in the bridge socket")
	await walk_to(Vector2i(7, 1))
	expect(state.inventory.is_empty(), "Local puzzle changed global ingredients")
	print("PASS: full eight-flip route, walking on both platforms and reaching the terrace.")


func test_water_barriers_and_platform_removal() -> void:
	for action in ["", "jump", "dodge"]:
		chef.height = 0.0
		chef.vertical_speed = 0.0
		chef.dodge_time = 0.0
		await place_chef(Vector2i(7, 1))
		Input.action_press("left")
		if action != "":
			Input.action_press(action)
		await frames()
		if action != "":
			Input.action_release(action)
		await frames(60)
		Input.action_release("left")
		expect(board.world_to_cell(chef.global_position) == Vector2i(7, 1),
			"Chef crossed unsupported water using " + action)
	await walk_to(Vector2i(7, 3))
	await start_swing(Vector2i.DOWN)
	expect(board.active_slab == slab_a, "Could not move a slab out of its socket")
	expect(not slab_a.get_node("Collision").disabled, "Moving platform failed to reserve its sweep")
	await finish_flip()
	expect(not slab_a.is_platform, "Slab stayed a platform on ordinary ground")
	expect(not farm.get_node("GardenLayout/WaterGate/WaterBlocker/Collision").disabled,
		"Empty chamber did not block walking again")
	await walk_to(Vector2i(7, 2))
	farm.reset_puzzle()
	await frames(4)
	expect(board.world_to_cell(chef.global_position) == Vector2i(19, 8), "Reset stranded chef on a socket")
	expect(not slab_b.is_platform, "Reset left B as a platform")
	print("PASS: water blocks walking/jumping/dodging; platform removal and reset restore collisions.")


func world_blocks(cell: Vector2i) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = board.cell_to_world(cell)
	query.collision_mask = 1
	return not chef.get_world_2d().direct_space_state.intersect_point(query).is_empty()


func snapshot_pond(layer: TileMapLayer) -> Dictionary:
	# Compare painted cells, not Godot's internal serialisation order.
	var result := {}
	for coordinate in layer.get_used_cells():
		result[coordinate] = [layer.get_cell_source_id(coordinate),
			layer.get_cell_atlas_coords(coordinate), layer.get_cell_alternative_tile(coordinate)]
	return result


func expect_water_flow(flowing: bool) -> void:
	expect(farm.water_flowing == flowing, "Irrigation disagrees with chamber occupancy")
	expect(farm.water_sound.playing == flowing, "Water sound disagrees with irrigation")
	expect(farm.wet_pipe.visible == flowing and farm.dry_pipe.visible == not flowing,
		"Combined pipe appearance disagrees with water flow")
	expect(farm.wet_pipe.transform == farm.dry_pipe.transform, "Wet and dry pipe layers are misaligned")
	expect(farm.water_animation.is_playing() == flowing, "Combined water animation playback disagrees with water flow")
	var water_layer: TileMapLayer = farm.wet_pipe.get_node("WaterAnimation")
	expect(water_layer.is_visible_in_tree() == flowing, "Combined water animation visibility disagrees with water flow")
	var wet_cells: Array[Vector2i] = farm.wet_pipe.get_used_cells()
	expect(wet_cells.size() > 70 and farm.dry_pipe.get_used_cells().size() == wet_cells.size(),
		"Field network lost a wet/dry branch")
	for coordinate in wet_cells:
		var source: int = farm.wet_pipe.get_cell_source_id(coordinate)
		var wet_atlas: Vector2i = farm.wet_pipe.get_cell_atlas_coords(coordinate)
		if source == 0:
			expect(farm.dry_pipe.get_cell_source_id(coordinate) == 0
				and farm.dry_pipe.get_cell_atlas_coords(coordinate) == wet_atlas + Vector2i(0, 2),
				"Field channel lost its matching dry texture")
		else:
			expect(farm.dry_pipe.get_cell_source_id(coordinate) == source + 1,
				"Short connector lost its matching dry texture")
		expect(farm.wet_pipe.get_cell_alternative_tile(coordinate) == farm.dry_pipe.get_cell_alternative_tile(coordinate),
			"Wet and dry channel rotations differ")
	expect(water_layer.get_used_cells().size() > 70, "Water animation does not cover the field network")
	var reservoir: TileMapLayer = farm.get_node("GardenLayout/Pond/PondSurface")
	expect(snapshot_pond(reservoir) == pond_tiles and reservoir.modulate == pond_tint,
		"Irrigation changed the reservoir surface")
	var vertical: TileMapLayer = farm.get_node("GardenLayout/WaterSystem/VerticalPipe")
	expect(vertical.get_used_cells().size() == 2 and vertical.is_visible_in_tree(), "Vertical pipe lost a section")
	for cell in vertical.get_used_cells():
		expect(vertical.get_cell_atlas_coords(cell) == Vector2i(7, 1), "Blocking water dried the vertical pipe")



func finish_environment_flip(slab: StaticBody2D, flowing_before: bool, flowing_after: bool) -> void:
	var source := board.get_slab_cell(slab)
	var destination := board.pending_destination
	var changes_before := environment_changes
	for i in range(40):
		if not board.is_busy():
			break
		expect(board.get_slab_cell(slab) == source and board.pending_destination == destination,
			"Occupancy or reservation changed during a flip")
		expect(environment_changes == changes_before, "Environmental landing signal fired early")
		expect_water_flow(flowing_before)
		expect(world_blocks(source) and world_blocks(destination), "Flip exposed its reserved movement strip")
		await frames()
	expect(not board.is_busy() and board.get_slab_cell(slab) == destination, "Environmental flip did not land")
	expect(environment_changes == changes_before + 1, "Landing did not publish exactly one change")
	expect_water_flow(flowing_after)
	for cell: Vector2i in board.supported_cells:
		var occupied := board.occupants.has(cell)
		expect(board.socket_blockers[cell].get_node("Collision").disabled == occupied,
			"Socket collision disagrees with landed occupancy")
		expect(world_blocks(cell) == not occupied, "Physical socket walkability disagrees with occupancy")
	for resting_slab in [slab_a, slab_b]:
		var supported := board.get_slab_cell(resting_slab) in board.supported_cells
		expect(resting_slab.is_platform == supported and resting_slab.get_node("Collision").disabled == supported,
			"Slab collision disagrees with its landed platform state")


func test_irrigation_and_socket_identities() -> void:
	expect(farm.water_sound.stream is AudioStreamWAV, "Water loop is not an imported audio asset")
	expect(farm.water_sound.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Water audio does not loop")
	expect(farm.water_sound.stream.get_length() > 2.0, "Water recording is unexpectedly short")
	for chamber_slab in [slab_a, slab_b]:
		var bridge_slab: StaticBody2D = slab_b if chamber_slab == slab_a else slab_a
		# Isolated identity cases start beside the chamber. The separate eight-flip
		# test walks the complete intended solution from the unchanged initial scene.
		if chamber_slab == slab_a:
			await arrange_slabs(Vector2i(7, 5), Vector2i(6, 3))
		else:
			await arrange_slabs(Vector2i(6, 3), Vector2i(7, 5))
		await place_chef(Vector2i(7, 6))
		expect_water_flow(true)
		await start_swing(Vector2i.UP)
		expect(board.active_slab == chamber_slab, "Either-identity chamber flip failed")
		await finish_environment_flip(chamber_slab, true, false)
		await walk_to(Vector2i(7, 4))
		await walk_to(Vector2i(5, 3))
		await start_swing(Vector2i.RIGHT)
		expect(board.active_slab == bridge_slab, "Could not approach bridge with either identity")
		await finish_environment_flip(bridge_slab, false, false)
		await walk_to(Vector2i(7, 4))
		await start_swing(Vector2i.UP)
		expect(board.active_slab == bridge_slab, "Either-identity bridge flip failed")
		await finish_environment_flip(bridge_slab, false, false)
		await walk_to(Vector2i(7, 1))
		await walk_to(Vector2i(7, 3))
		await start_swing(Vector2i.DOWN)
		expect(board.active_slab == chamber_slab, "Occupied chamber permanently locked its slab")
		await finish_environment_flip(chamber_slab, false, true)
		expect(chamber_slab.get_node("Collision").disabled == false,
			"Removed chamber slab failed to become a ground obstacle")
		# Reset from the bridge with the chamber empty, then from both occupied.
		await walk_to(Vector2i(7, 2))
		await reset()
		expect_water_flow(true)
		expect(world_blocks(Vector2i(7, 4)) and world_blocks(Vector2i(7, 2)), "Reset left a socket open")
		await arrange_slabs(Vector2i(7, 4), Vector2i(7, 2))
		await place_chef(Vector2i(7, 2))
		expect_water_flow(false)
		await reset(false)
		expect_water_flow(true)
		expect(board.world_to_cell(chef.global_position) == Vector2i(19, 8), "Reset stranded chef on water")
	print("PASS: both identities support chamber/bridge walking; landing stops flow and removal resumes it; reservoir stays full.")


func test_flow_animation() -> void:
	await reset()
	var layer: TileMapLayer = farm.wet_pipe.get_node("WaterAnimation")
	var first_frame := layer.tile_set
	await frames(15)
	expect(layer.tile_set != first_frame, "Combined water animation did not advance its imported frames")
	await arrange_slabs(Vector2i(7, 4), Vector2i(6, 3))
	var stopped_frame := layer.tile_set
	await frames(15)
	expect(not layer.is_visible_in_tree() and layer.tile_set == stopped_frame,
		"Blocked pipe kept animating")
	await reset()
	print("PASS: combined imported water animation plays while flowing and stops while blocked.")



func test_irrigation_reset_during_flight() -> void:
	for removing in [false, true]:
		await arrange_slabs(Vector2i(7, 4) if removing else Vector2i(7, 5), Vector2i(6, 3))
		await place_chef(Vector2i(7, 3) if removing else Vector2i(7, 6))
		await start_swing(Vector2i.DOWN if removing else Vector2i.UP)
		expect(board.active_slab == slab_a, "Reset test did not start a socket flip")
		expect_water_flow(not removing)
		await reset()
		await frames(30)
		expect_water_flow(true)
		expect(not board.is_busy() and board.get_slab_cell(slab_a) == Vector2i(4, 5), "Reset left a stale socket landing")
		expect(world_blocks(Vector2i(7, 4)) and world_blocks(Vector2i(7, 2)), "Cancelled flip left water traversable")
	print("PASS: resetting incoming and outgoing socket flips restores water, audio, platforms and collisions.")


func test_independent_irrigation_instances() -> void:
	await arrange_slabs(Vector2i(7, 4), Vector2i(6, 3))
	expect_water_flow(false)
	var second := load("res://scenes/regions/tutorial_farm.tscn").instantiate() as Node2D
	second.position = Vector2(1200, 0)
	fixture.add_child(second)
	await frames(3)
	expect(second.water_flowing and second.water_sound.playing, "Second garden inherited blocked flow")
	expect(second.wet_pipe.visible and not second.dry_pipe.visible,
		"Second garden inherited dry pipe visibility")
	expect(second.water_animation.is_playing(), "Second garden inherited stopped animation")
	expect_water_flow(false)
	second.queue_free()
	await frames(2)
	await reset()
	print("PASS: garden instances keep their own wet/dry pipe visibility.")


func test_village_handoff() -> void:
	var viewport := fixture.get_viewport()
	fixture.queue_free()
	await frames(2)
	var game: Node2D = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(game)
	game.hud.perform("new")
	chef = game.chef
	await frames(3)
	var village: Node2D = game.region
	expect(chef.global_position == village.get_node("HomeStart").global_position, "New game starts away from the cottage")
	expect(chef.interaction.target == village.get_node("Letter"), "Invitation is out of reach at the cottage")
	expect(not village.has_node("FlipBoard"), "The village still contains the old tutorial board")
	var gates := get_nodes_in_group("interactable").filter(func(node): return node.kind == "gate")
	expect(gates.size() == 1, "The village should have exactly one exit")

	var exit: Node2D = village.get_node("FarmExit")
	chef.global_position = exit.global_position + Vector2(0, 28)
	await frames(2)
	expect(chef.interaction.target == exit, "The farm exit is out of reach on the lane")
	chef.interaction.activate(chef)
	expect(state.region_id == "tutorial_farm", "The village exit did not load the tomato garden")
	if state.region_id == "tutorial_farm":
		var farm_start: Marker2D = game.region.get_node("GardenLayout/PlacementMarkers/ChefStart")
		expect(chef.global_position == farm_start.global_position, "The tomato garden did not use its start marker")
		var hud: Control = game.hud
		var notices: Array[String] = []
		var on_notice := func(message: String): notices.append(message)
		state.notified.connect(on_notice)
		await frames(3)
		expect(chef.interaction.target == game.region.get_node("Farmer"), "Farmer is out of reach at the new spawn")
		expect(not game.region.practice_hint_shown, "Practice hint appeared before talking to Alfie")
		await press_gather()
		expect(hud.mode == "dialogue" and hud.lines == state.story.alfie, "Initial farmer dialogue did not open")
		expect(state.controls_locked and not game.region.practice_hint_shown, "Practice hint interrupted the conversation")
		for i in range(5):
			hud.advance()
		await frames(4)
		expect(hud.mode == "none" and not state.controls_locked, "Closing farmer dialogue did not restore controls")
		expect(game.region.practice_hint_shown and notices.count("Stand beside a slab and left-click to flip it. Press R to reset.") == 1,
			"Contextual practice instruction should appear once after dialogue")
		await press_gather()
		expect(hud.mode == "dialogue" and hud.lines == state.story.alfie_repeat, "Repeat farmer dialogue did not open")
		for i in range(3):
			hud.advance()
		await frames(4)
		expect(notices.count("Stand beside a slab and left-click to flip it. Press R to reset.") == 1, "Practice instruction repeated")
		state.notified.disconnect(on_notice)
		var icons: HBoxContainer = hud.get_node("HUDOverlay/TopBar/Content/Ingredients")
		# One slot per ingredient (Level 4 added the Gilded Venison as the fifth).
		var item_count: int = state.ITEMS.size()
		expect(icons.get_child_count() == item_count and hud.get_node("TitleScreen/Panel/Content/Ingredients").get_child_count() == item_count,
			"Both HUD ingredient rows need one slot per ingredient")
		expect(hud.get_node("HUDOverlay/TopBar/Content/Count").text == "INGREDIENTS   0 / %d" % item_count, "HUD has an outdated ingredient total")
		chef.global_position = game.region.get_node("TomatoGarden/TomatoBed1/Planter0_0").global_position + Vector2(-40, 0)
		await frames(3)
		expect(hud.get_node("HUDOverlay/Prompt").visible, "Main-game gathering prompt is hidden")
		await press_gather()
		expect(icons.get_child(0).modulate == Color.WHITE, "Tomato icon did not illuminate")
		expect(hud.get_node("HUDOverlay/TopBar/Content/Count").text == "INGREDIENTS   1 / %d" % item_count, "HUD did not update after gathering")
		expect(hud.toast == "Obtained · Tomatoes", "Main-game collection notification is missing")
		expect(icons.get_child(0).texture.resource_path == "res://assets/custom/tomato.svg", "HUD displays the wrong first ingredient")
	game.queue_free()
	await frames(2)


func test_farm_layout() -> void:
	# Atlas sources belong to one TileSet; sharing them can silently erase a bank.
	for bank: TileMapLayer in farm.get_node("GardenLayout/Pond/StoneBanks").get_children():
		for cell: Vector2i in bank.get_used_cells():
			expect(bank.tile_set.has_source(bank.get_cell_source_id(cell)), "Coast bank lost its atlas source: " + str(bank.name))
	var fields := farm.get_node("VegetableFields")
	for row in range(3):
		for column in range(5):
			var bed: Node2D = fields.get_node("Bed_%d_%d" % [column + 1, row + 1])
			expect(bed.global_position == Vector2(80 + column * 72, 384 + row * 80),
				"Vegetable beds are not a uniform five-by-three grid")
	expect(farm.get_meta("room_size") == Vector2i(960, 608), "Field network needs its bottom margin")
	expect(chef.get_node("Camera2D").limit_bottom == 608, "Tutorial camera does not match the room")
	expect(farm.get_node_or_null("Perimeter") == null and farm.get_node_or_null("Surroundings/EasternOrchard") == null,
		"Old fenced scenery or bottom-right orchard remained")
	expect(farm.get_node("TomatoGarden").find_children("Vine*", "Sprite2D", true, false).size() == 24,
		"Expanded tomato artwork was lost while grouping its beds")
	expect(farm.get_node("GardenLayout/WaterSystem/HorizontalPipe/TrenchCollisions").get_child_count() == 4,
		"Irrigation trench collisions are detached from the pipe")
	expect(farm.get_node("GardenLayout/Pond/Body").get_child_count() == 13,
		"Expanded pond lost part of its physical barrier")
	expect(not world_blocks(Vector2i(3, 5)), "Covered feed blocks the first standing cell")
	print("PASS: uniform five-by-three beds, field margin and local camera configuration.")


func test_outer_barriers() -> void:
	await reset()
	await walk_to(Vector2i(3, 7))
	# Walk out through the southern opening, then around the outside of the sheds.
	for y in [496, 528, 560, 584]:
		await walk_to_point(Vector2(416, y))
	for x in range(448, 793, 32):
		await walk_to_point(Vector2(x, 584))
	await walk_to_point(Vector2(792, 584))
	for y in [552, 520, 488, 456, 424, 392, 360, 328]:
		await walk_to_point(Vector2(792, y))
	for action in ["", "jump", "dodge"]:
		chef.global_position = Vector2(704, 328)
		chef.velocity = Vector2.ZERO
		chef.height = 0
		chef.vertical_speed = 0
		chef.dodge_time = 0
		await frames(3)
		Input.action_press("left")
		if action != "":
			Input.action_press(action)
		await frames()
		if action != "":
			Input.action_release(action)
		await frames(100)
		Input.action_release("left")
		expect(chef.global_position.x >= 660.9, "Outside route entered the puzzle through the sheds using " + action)
	chef.global_position = Vector2(704, 344)
	await frames(3)
	Input.action_press("up")
	await frames(60)
	Input.action_release("up")
	expect(chef.global_position.y >= 324.9, "Outside route crossed the eastern pond bank")
	await reset()
	print("PASS: outside farm access cannot bypass the sheds or the pond, including jump/dodge attempts.")


func test_expanded_destination() -> void:
	# Continue from the completed eight flips into all three tomato rows.
	for y in [240, 208, 176, 144, 112, 80, 72]:
		await walk_to_point(Vector2(544, y))
	for x in range(576, 897, 32):
		await walk_to_point(Vector2(x, 72))
	await walk_to_point(Vector2(904, 72))
	expect(chef.global_position.x > 896, "Expanded tomato garden has no usable access path")
	await place_chef(Vector2i(7, 1))
	print("PASS: the solved bridge leads to the full tomato garden through a clear walking path.")


func press_gather() -> void:
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	await frames(2)


func test_tomato_collection() -> void:
	var overlays := farm.get_node("TomatoGarden").find_children("TomatoCollectable", "Node2D", true, false)
	expect(overlays.size() == 9, "Each tomato planter needs one collectable overlay")
	var notices: Array[String] = []
	var on_notice := func(message: String): notices.append(message)
	state.notified.connect(on_notice)
	var sounds: Array[Node] = []
	var on_sound := func(node: Node):
		if node is AudioStreamPlayer and node.stream != null and node.stream.resource_path.ends_with("/collect.wav"):
			sounds.append(node)
	root.get_node("Sound").child_entered_tree.connect(on_sound)

	# Start at the solved bridge. Walk through the terrace lanes to every bed,
	# testing each as the first collection point in a fresh ingredient state.
	for column in range(3):
		if column == 0:
			await walk_to_point(Vector2(544, 272))
			for y in [240, 208, 176, 144, 112, 80, 72]:
				await walk_to_point(Vector2(544, y))
		var standing_x := 600 + column * 112
		while chef.global_position.x < standing_x - 2:
			await walk_to_point(Vector2(minf(standing_x, chef.global_position.x + 32), 72))
		for row in range(3):
			state.reset()
			state.region_id = "tutorial_farm"
			var target := overlays[column * 3 + row] as Node2D
			var standing_y := 112 + row * 64
			while chef.global_position.y < standing_y - 2:
				await walk_to_point(Vector2(standing_x, minf(standing_y, chef.global_position.y + 32)))
			await frames(3)
			expect(chef.interaction.target == target, "Bed is not reachable for gathering: " + str(target.get_path()))
			expect(target.prompt() == "E  Gather · Tomatoes", "Wrong tomato gathering prompt")
			var sound_count := sounds.size()
			var notice_count := notices.size()
			await press_gather()
			expect(state.inventory == ["tomato"], "E did not collect exactly one tomato ingredient")
			expect(notices.size() == notice_count + 1 and notices.back() == "Obtained · Tomatoes", "Wrong collection notification")
			if DisplayServer.get_name() != "headless":
				expect(sounds.size() == sound_count + 1, "Collection should play one collect sound")
			for overlay in overlays:
				expect(not overlay.visible, "Another bed still offers tomatoes after collection")
				expect(overlay.get_parent().get_node("Vegetables").visible, "Collection hid original planter artwork")
				expect(not overlay.get_parent().get_node("Body/Collision").disabled, "Collection removed planter collision")
			await press_gather()
			expect(not state.collect("tomato"), "Duplicate tomato ingredient was accepted")
			expect(notices.size() == notice_count + 1, "Duplicate collection produced a notification")
			if DisplayServer.get_name() != "headless":
				expect(sounds.size() == sound_count + 1, "Duplicate collection played a sound")
		for y in [208, 176, 144, 112, 80, 72]:
			await walk_to_point(Vector2(standing_x, y))

	# Use an isolated save path; never write the player's real save during tests.
	state.save_enabled = true
	var save_path := "res://.godot/tomato_test_save.json"
	expect(state.save_game(save_path), "Could not save tomato progress")
	state.save_enabled = false
	state.reset()
	expect(overlays.all(func(node): return node.visible), "New game did not restore tomato overlays")
	expect(state.load_game(save_path), "Could not load tomato progress")
	expect("tomato" in state.inventory and overlays.all(func(node): return not node.visible), "Loaded tomato progress was not restored")
	DirAccess.remove_absolute(save_path)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	fixture.get_viewport().push_input(key, true)
	await frames(4)
	key.pressed = false
	fixture.get_viewport().push_input(key, true)
	expect("tomato" in state.inventory and overlays.all(func(node): return not node.visible), "R reset removed collected tomatoes")
	state.notified.disconnect(on_notice)
	root.get_node("Sound").child_entered_tree.disconnect(on_sound)
	state.reset()
	state.region_id = "tutorial_farm"
	print("PASS: all nine tomato beds reached on foot and gathered with E; overlays, duplicates, reset and isolated save/load.")


func test_tomatoes_before_bridge() -> void:
	# The closest dry bank is still farther than the 42-pixel interaction reach.
	for column in range(3):
		chef.global_position = Vector2(640 + column * 112, 328)
		await frames(3)
		expect(chef.interaction.target == null, "Tomatoes can be gathered across the pond")
		await press_gather()
		expect(state.inventory.is_empty(), "Tomatoes collected before crossing the bridge")
	await reset()


func test_practice_slab() -> void:
	var practice: StaticBody2D = board.get_node("SlabC")
	var gap := Vector2i(16, 9)
	expect(board.initial_cells.size() == 3 and board.initial_cells[practice] == Vector2i(17, 9), "Practice slab did not register")
	expect(farm.chef_start.global_position == Vector2(912, 504), "Wrong farmyard spawn")
	expect(farm.get_node("Farmer").global_position == Vector2(912, 472), "Farmer obstructs the practice approach")
	for y in range(3, 12):
		var cell := Vector2i(16, y)
		expect(cell in board.water_cells, "Stream cell is missing its water restriction")
		expect(board.accepts_slab(cell) == (cell == gap), "Unsupported stream water accepts a slab")
	# Try the crossing and both ends of the stream, with every movement ability.
	for y in [328, 440, 528, 584]:
		for action in ["", "jump", "dodge"]:
			await reset(false)
			chef.global_position = Vector2(896, y)
			chef.velocity = Vector2.ZERO
			await frames(3)
			Input.action_press("left")
			if action != "": Input.action_press(action)
			await frames()
			if action != "": Input.action_release(action)
			await frames(60)
			Input.action_release("left")
			expect(chef.global_position.x >= 852.9, "Stream bypass using " + action + " at y=" + str(y) + " position=" + str(chef.global_position))
	await reset(false)
	await walk_to(Vector2i(18, 9))
	await start_swing(Vector2i.LEFT)
	expect(board.active_slab == practice and board.get_slab_cell(practice) == Vector2i(17, 9), "Practice occupancy changed before landing")
	expect(world_blocks(gap), "Practice gap opened before the slab landed")
	await finish_flip()
	expect(board.get_slab_cell(practice) == gap and practice.is_platform, "Practice slab did not become a platform")
	expect(not world_blocks(gap), "Filled practice gap remains blocked")
	await walk_to(Vector2i(15, 9))
	expect(chef.global_position.x < 816, "Chef could not walk over C into the farm")
	expect_water_flow(true)
	# Removing C legitimately closes the crossing again.
	await place_chef(Vector2i(17, 9))
	await start_swing(Vector2i.LEFT)
	expect(board.active_slab == practice, "Practice platform cannot be removed")
	await finish_flip()
	expect(board.get_slab_cell(practice) == Vector2i(15, 9) and world_blocks(gap), "Removing C did not close the gap")
	await reset(false)
	await walk_to(Vector2i(18, 9))
	await start_swing(Vector2i.LEFT)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	fixture.get_viewport().push_input(key, true)
	await frames(4)
	key.pressed = false
	fixture.get_viewport().push_input(key, true)
	await frames(30)
	for slab: StaticBody2D in board.initial_cells:
		expect(board.get_slab_cell(slab) == board.initial_cells[slab] and not slab.moving, "R did not reset every slab")
	expect(chef.global_position == farm.chef_start.global_position and world_blocks(gap), "R did not restore the enclosed start and empty gap")
	expect_water_flow(true)
	await reset()
	await physical_walk(Vector2(416, 528))
	await walk_to(Vector2i(3, 7))
	expect(chef.global_position.y < 480, "Chef cannot reach the original puzzle after crossing C")
	print("PASS: stream blocks walking, jumping and dodging; C opens on landing, closes on removal, and resets safely.")


func run_tests() -> void:
	state = root.get_node("State")
	state.save_enabled = false
	state.reset()
	# A separate viewport accepts virtual mouse input without moving the OS cursor.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)
	viewport.notify_mouse_entered()
	fixture = load("res://scenes/tests/tutorial_farm_test.tscn").instantiate()
	viewport.add_child(fixture)
	farm = fixture.get_node("TutorialFarm")
	chef = fixture.get_node("Chef")
	board = farm.board
	slab_a = board.get_node("SlabA")
	slab_b = board.get_node("SlabB")
	board.changed.connect(func(): environment_changes += 1)
	var reservoir: TileMapLayer = farm.get_node("GardenLayout/Pond/PondSurface")
	pond_tiles = snapshot_pond(reservoir)
	pond_tint = reservoir.modulate
	chef.get_node("Camera2D").position_smoothing_enabled = false
	await frames(4)
	expect(board.dimensions == Vector2i(20, 12) and board.cell_size == 32, "Wrong board dimensions")
	expect(board.get_slab_cell(slab_a) == Vector2i(4, 5), "Wrong A start")
	expect(board.get_slab_cell(slab_b) == Vector2i(6, 3), "Wrong B start")
	expect(board.world_to_cell(chef.global_position) == Vector2i(19, 8), "Wrong chef spawn")
	expect(Vector2i(6, 6) in board.blocked_cells, "Raised planter X missing")
	expect(board.supported_cells.size() == 3 and Vector2i(7, 4) in board.supported_cells
		and Vector2i(7, 2) in board.supported_cells and Vector2i(16, 9) in board.supported_cells, "Wrong supported sockets")
	for collision in farm.find_children("*", "CollisionShape2D", true, false):
		var ancestor := collision.get_parent()
		var grouped := false
		while ancestor != farm:
			grouped = grouped or ancestor.get_meta("_edit_group_", false)
			ancestor = ancestor.get_parent()
		expect(grouped, "Collision lost its scenery group: " + str(collision.get_path()))
	test_farm_layout()
	await test_practice_slab()
	await test_cardinal_flips()
	await test_flips_while_touching_slab()
	await test_standing_rules()
	await test_destinations()
	await test_concurrency_pause_and_reset()
	await test_outer_barriers()
	await test_tomatoes_before_bridge()
	await test_eight_flip_path()
	await test_expanded_destination()
	await test_tomato_collection()
	# Collection tests exercise R; restore the solved sockets for removal tests.
	await test_eight_flip_path()
	await test_water_barriers_and_platform_removal()
	await test_irrigation_and_socket_identities()
	await test_flow_animation()
	await test_irrigation_reset_during_flight()
	await test_independent_irrigation_instances()
	await test_village_handoff()
	print("Farm tests finished.")
	quit(1 if failed else 0)

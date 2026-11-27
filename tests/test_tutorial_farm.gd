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


func reset() -> void:
	for action in ["left", "right", "up", "down", "attack", "jump", "dodge"]:
		Input.action_release(action)
	state.controls_locked = false
	farm.reset_puzzle()
	await frames(4)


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


func walkable(cell: Vector2i) -> bool:
	if not board.contains_cell(cell) or cell in board.blocked_cells:
		return false
	if cell in board.water_cells:
		return cell in board.supported_cells and board.occupants.has(cell)
	return not board.occupants.has(cell)


func route_to(target: Vector2i) -> Array[Vector2i]:
	var start := board.world_to_cell(chef.global_position)
	var queue: Array[Vector2i] = [start]
	var previous := {start: start}
	var index := 0
	while index < queue.size() and not previous.has(target):
		var cell := queue[index]
		index += 1
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + direction
			if walkable(next) and not previous.has(next):
				previous[next] = cell
				queue.append(next)
	var route: Array[Vector2i] = []
	if not previous.has(target):
		return route
	var cell := target
	while cell != start:
		route.push_front(cell)
		cell = previous[cell]
	return route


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


func walk_to(target: Vector2i) -> void:
	# Recent barrier tests may leave the chef near the edge of a cell.
	await walk_to_point(board.cell_to_world(board.world_to_cell(chef.global_position)))
	var route := route_to(target)
	expect(not route.is_empty() or board.world_to_cell(chef.global_position) == target,
		"No walking route to " + str(target))
	for cell in route:
		await walk_to_point(board.cell_to_world(cell))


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
	board.occupants.clear()
	board.occupants[a_cell] = slab_a
	board.occupants[b_cell] = slab_b
	farm.sync_platforms()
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
		[Vector2i(3, 8), Vector2i(6, 3), Vector2i.DOWN] # Board boundary.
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
	expect(board.world_to_cell(chef.global_position) == Vector2i(3, 6), "Reset did not restore chef spawn")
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
		await finish_flip()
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
	expect(not farm.get_node("GardenLayout/SluiceChamber/WaterBlocker/Collision").disabled,
		"Empty chamber did not block walking again")
	await walk_to(Vector2i(7, 2))
	farm.reset_puzzle()
	await frames(4)
	expect(board.world_to_cell(chef.global_position) == Vector2i(3, 6), "Reset stranded chef on a socket")
	expect(not slab_b.is_platform, "Reset left B as a platform")
	print("PASS: water blocks walking/jumping/dodging; platform removal and reset restore collisions.")


func model_reachable(a: Vector2i, b: Vector2i, start: Vector2i) -> Dictionary:
	var found := {start: true}
	var queue: Array[Vector2i] = [start]
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + direction
			if not board.accepts_slab(next) or found.has(next):
				continue
			var occupied := next == a or next == b
			if next in board.water_cells and not occupied:
				continue
			if occupied and next not in board.supported_cells:
				continue
			found[next] = true
			queue.append(next)
	return found


func model_key(a: Vector2i, b: Vector2i, component: Dictionary) -> String:
	var representative := Vector2i(99, 99)
	for cell: Vector2i in component:
		if cell.y * 11 + cell.x < representative.y * 11 + representative.x:
			representative = cell
	return str(a) + str(b) + str(representative)


func test_shortest_solution() -> void:
	# Read the configured board, including X, instead of maintaining a second map.
	var initial := {
		"a": board.initial_cells[slab_a], "b": board.initial_cells[slab_b],
		"chef": board.world_to_cell(farm.chef_start.global_position), "depth": 0, "ways": 1
	}
	var queue := [initial]
	var initial_component := model_reachable(initial.a, initial.b, initial.chef)
	var known := {model_key(initial.a, initial.b, initial_component): initial}
	var index := 0
	var minimum := -1
	var solutions := 0
	while index < queue.size():
		var entry: Dictionary = queue[index]
		index += 1
		var a: Vector2i = entry.a
		var b: Vector2i = entry.b
		var depth: int = entry.depth
		if minimum >= 0 and depth > minimum:
			break
		var reachable := model_reachable(a, b, entry.chef)
		if reachable.has(Vector2i(7, 1)):
			minimum = depth
			solutions += entry.ways
			continue
		for slab in range(2):
			var source := a if slab == 0 else b
			for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var destination := source + direction
				var standing := source - direction
				if not reachable.has(standing) or not board.accepts_slab(destination) or destination in [a, b]:
					continue
				var next_a := destination if slab == 0 else a
				var next_b := destination if slab == 1 else b
				var component := model_reachable(next_a, next_b, standing)
				var key := model_key(next_a, next_b, component)
				if not known.has(key):
					var next := {"a": next_a, "b": next_b, "chef": standing, "depth": depth + 1, "ways": entry.ways}
					known[key] = next
					queue.append(next)
				elif known[key].depth == depth + 1:
					known[key].ways += entry.ways
	expect(minimum == 8 and solutions == 1, "Shortest solution changed: " + str([minimum, solutions]))
	print("PASS: configured discrete board has exactly one shortest eight-flip solution.")


func test_village_regression() -> void:
	var viewport := fixture.get_viewport()
	fixture.queue_free()
	await frames(2)
	fixture = Node2D.new()
	viewport.add_child(fixture)
	state.region_id = "village"
	var village := load("res://scenes/regions/village.tscn").instantiate() as Node2D
	fixture.add_child(village)
	chef = load("res://scenes/player/player.tscn").instantiate()
	fixture.add_child(chef)
	chef.get_node("Camera2D").position_smoothing_enabled = false
	board = village.get_node("FlipBoard")
	slab_a = board.get_child(0)
	await frames(3)
	expect(board.occupants.size() == 1 and board.supported_cells.is_empty(), "Village board defaults changed")
	var source := board.get_slab_cell(slab_a)
	var exercised := false
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not board.accepts_slab(source + direction):
			continue
		await place_chef(source - direction)
		var shape := CircleShape2D.new()
		shape.radius = 5.0
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = Transform2D(0.0, chef.global_position)
		query.collision_mask = 1
		if not chef.get_world_2d().direct_space_state.intersect_shape(query).is_empty():
			continue
		if not board.is_movement_space_clear(slab_a, source, direction, Vector2(28, 28)):
			continue
		await start_swing(direction)
		expect(board.active_slab == slab_a, "Village spatula flip regressed")
		await finish_flip()
		expect(board.get_slab_cell(slab_a) == source + direction, "Village slab landed incorrectly")
		expect(not slab_a.get_node("Collision").disabled, "Village slab became traversable")
		exercised = true
		break
	expect(exercised, "No legal village regression flip found")
	print("PASS: existing village board still flips with the existing Chef and stays solid on ground.")


func run_tests() -> void:
	state = root.get_node("State")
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
	chef.get_node("Camera2D").position_smoothing_enabled = false
	await frames(4)
	expect(board.dimensions == Vector2i(11, 9) and board.cell_size == 32, "Wrong board dimensions")
	expect(board.get_slab_cell(slab_a) == Vector2i(4, 5), "Wrong A start")
	expect(board.get_slab_cell(slab_b) == Vector2i(6, 3), "Wrong B start")
	expect(board.world_to_cell(chef.global_position) == Vector2i(3, 6), "Wrong chef spawn")
	expect(Vector2i(6, 6) in board.blocked_cells, "Raised planter X missing")
	expect(board.supported_cells.size() == 2 and Vector2i(7, 4) in board.supported_cells
		and Vector2i(7, 2) in board.supported_cells, "Wrong supported sockets")
	for collision in farm.find_children("*", "CollisionShape2D", true, false):
		var ancestor := collision.get_parent()
		var grouped := false
		while ancestor != farm:
			grouped = grouped or ancestor.get_meta("_edit_group_", false)
			ancestor = ancestor.get_parent()
		expect(grouped, "Collision lost its scenery group: " + str(collision.get_path()))
	await test_cardinal_flips()
	await test_flips_while_touching_slab()
	await test_standing_rules()
	await test_destinations()
	await test_concurrency_pause_and_reset()
	await test_eight_flip_path()
	await test_water_barriers_and_platform_removal()
	test_shortest_solution()
	await test_village_regression()
	print("Farm tests finished.")
	quit(1 if failed else 0)

extends Node2D
# level 5, the forge at the top of the volcano. it borrows a puzzle from every
# level before it: duc's slab blocks the lava like the water gate in the garden,
# ari's sun/moon stones keep the crust cold, the slab then holds the forge door
# open on a plate, and vik's moon tiles + light bend the fire into the furnace.
# grabbing the pepper at the end sets off the eruption (volcano_cutscene.gd).
# everything is placed in volcano.tscn, this script just keeps the world
# matching whatever state the puzzles are in
# second playtest: the map was cut down to one route (walls in volcano.tscn),
# the stones sit in a straight row and the lava escape is gone. third: the
# lava now visibly pours out of a spring in the west wall into the gate cell,
# and the plate became a lever the slab knocks over (slab_lever.gd). the
# pepper goes straight into the eruption cutscene (scenes/cutscenes/)

# the cell the slab has to sit in to stop the lava, same idea as WATER_GATE
const LAVA_GATE := Vector2i(4, 12)
# how many hits on the stones before flint gives the bigger hint
const HINT_AFTER := 6
const NUMBER_WORDS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
const SCORCH := preload("res://assets/level4/scar.png")

@onready var board: FlipBoard = $LavaCrossing/FlipBoard
@onready var lava: TileMapLayer = $LavaCrossing/Lava
@onready var crust: TileMapLayer = $LavaCrossing/Crust
@onready var lava_glow: AnimationPlayer = $LavaCrossing/LavaGlow
@onready var lava_body: StaticBody2D = $LavaCrossing/LavaChannel
@onready var lava_sound: AudioStreamPlayer2D = $LavaCrossing/LavaGate/LavaBubbling
@onready var lever: SlabLever = $LavaCrossing/Lever
@onready var spring: LavaSpring = $LavaCrossing/LavaSpring
@onready var lava_lights: Node2D = $LavaCrossing/LavaLights
@onready var lava_smoke: CPUParticles2D = $LavaCrossing/Smoke
@onready var stones: MoonStoneChain = $FarBank/MoonStones
@onready var door: StaticBody2D = $Forge/ForgeDoor
@onready var door_notice: LockedNotice = $Forge/DoorNotice
@onready var forge_board: MoonBoard = $Forge/ForgeBoard
@onready var fire_beam: LightBeam = $Forge/FireBeam
@onready var furnace: Sprite2D = $Forge/Furnace
@onready var furnace_light: PointLight2D = $Forge/Furnace/Light
@onready var vault_grate: StaticBody2D = $Forge/VaultGrate
@onready var scorch_layer: Node2D = $Forge/Scorches
@onready var eruption: Node = $Eruption
@onready var chef_start: Marker2D = $ChefStart
@onready var forge_entry: Marker2D = $ForgeEntry

# true while _ready is still setting up, so loading a save doesn't count as
# the player doing something (no scorches or toasts on the way in)
var building: bool = true
var crusted: bool = false
var door_opened_once: bool = false
var start_landing := Vector2i.ZERO
# undo history for the forge stones, each entry is {stone, from, to}
var history: Array[Dictionary] = []
var forge_hits: int = 0
var stone_hint_shown: bool = false
var forge_hint_shown: bool = false
var controls_hint_shown: bool = false
# where the fire landed last time it was traced, so a scorch only happens when
# it swings somewhere new, not every time the beam gets redrawn
var last_landing := Vector2i(-1, -1)
# true while R is shuffling stones back so that doesn't leave scorches
var quiet: bool = false


func _ready() -> void:
	add_to_group("volcano")

	# lava crossing works exactly like the garden's water gate
	board.register_socket(LAVA_GATE, $LavaCrossing/LavaGate/LavaBlocker)
	board.changed.connect(sync_lava)

	stones.solved.connect(on_stones_solved)
	stones.flipped.connect(on_stone_flipped)
	lever.pressed_changed.connect(set_door_open)

	# the forge is vik's board, beam and stones again, just with its own level file
	furnace_light.texture = LightBeam.soft_light()
	$Forge/Lantern/Light.texture = LightBeam.soft_light()
	start_landing = forge_board.start_landing("ember")

	for stone in forge_stones():
		stone.rolled.connect(on_rolled)

	if State.flags.get("l5_furnace_lit", false):
		forge_board.frozen_beats.append("forge")

	fire_beam.traced.connect(on_traced)
	fire_beam.setup(forge_board)

	restore_progress()
	sync_lava()

	set_door_open(lever.pressed)
	building = false


func chef() -> ChefPlayer:
	return get_tree().get_first_node_in_group("player") as ChefPlayer


func forge_stones() -> Array:
	return forge_board.get_children().filter(func(n): return n.has_signal("rolled"))


# puts the level back how the player left it. only flags get saved, so the
# slab always starts back on its spot like it does in the garden
func restore_progress() -> void:
	show_scorches()

	var lit: bool = State.flags.get("l5_furnace_lit", false)
	set_furnace_lit(lit)


# runs whenever the slab lands (and on a reset), never halfway through a flip
func sync_lava() -> void:
	var was_crusted := crusted
	var gate_blocked := board.occupants.has(LAVA_GATE)

	# solved stones keep it cold on their own, which frees the slab up for the plate
	crusted = gate_blocked or stones.is_solved

	lava.visible = not crusted
	crust.visible = crusted
	# the spring dries up, the channel stops glowing and smoking. on load it
	# just snaps to the right look
	spring.set_cold(crusted, building)
	lava_smoke.emitting = not crusted
	var dim := create_tween().set_parallel()
	for light: PointLight2D in lava_lights.get_children():
		# each light keeps its own brightness from the scene in a meta
		var full: float = light.get_meta("energy", light.energy)
		light.set_meta("energy", full)
		dim.tween_property(light, "energy", 0.0 if crusted else full, 0.01 if building else 1.5)

	if crusted:
		lava_glow.stop()
		lava_sound.stop()

	else:

		if not lava_glow.is_playing():
			lava_glow.play(&"glow")

		if not lava_sound.playing:
			lava_sound.play()

	# lava blocks the chef, crust is just floor
	for shape in lava_body.get_children():
		shape.set_deferred("disabled", crusted)

	# the gate cell is walkable once it's crust or the slab is sitting in it
	var gate_collision: CollisionShape2D = $LavaCrossing/LavaGate/LavaBlocker/Collision
	gate_collision.set_deferred("disabled", crusted or gate_blocked)

	if building:
		return

	if crusted and not was_crusted:
		State.notified.emit("The lava stops. The channel cools into a black crust.")

	if was_crusted and not crusted:
		on_lava_returned()


# the slab came out of the gate before the stones were cold. anyone standing
# on the channel gets burnt and sent back to the start
func on_lava_returned() -> void:
	var player := chef()

	if player != null and board.world_to_cell(player.global_position) in board.water_cells:
		player.checkpoint = chef_start.global_position
		player.respawn()

	State.notified.emit("The lava has returned. Press R to try again.")


func on_stone_flipped(_index: int) -> void:

	if stones.hits >= HINT_AFTER and not stone_hint_shown:
		stone_hint_shown = true
		State.notified.emit(lines_for("flint_hint_3")[0])


func on_stones_solved() -> void:
	# last playtest: this used to say where the slab goes next, now working
	# that out is part of it (flint's lines hint at it if you ask him)
	State.notified.emit("All four stones show the moon. The crust will hold now.")
	sync_lava()


## hooked up to the lever's pressed_changed signal. the door only stays
## open while the slab is actually holding the lever down
func set_door_open(open: bool) -> void:
	door.get_node("Collision").set_deferred("disabled", open)
	door.get_node("Sprite").visible = not open
	door_notice.locked = not open

	if open and not building and not door_opened_once:
		State.notified.emit("Across the lava, the forge door grinds open.")

	if open:
		door_opened_once = true


func on_traced(result: Dictionary) -> void:
	var stop: Vector2i = result["stop"]
	var swung := stop != last_landing
	last_landing = stop

	if building or quiet or State.flags.get("l5_furnace_lit", false):
		return

	if result["lit"]:
		on_furnace_lit()
		return

	# fire landing where it already landed when you walked in doesn't count,
	# otherwise you'd get a scorch just for entering the room
	if stop != start_landing and swung:
		add_scorch(stop)


# stray fire burns wherever it lands. undo and reset don't clean it up, the
# forge remembers the same way the dark forest remembers its scars
func add_scorch(cell: Vector2i) -> void:
	var scorches := saved_scorches()

	if cell in scorches:
		return

	scorches.append(cell)

	var stored: Array = []

	for c in scorches:
		stored.append("%d,%d" % [c.x, c.y])

	State.set_flag("l5_scorches", stored)
	show_scorches()
	Sound.effect("fireball")

	if scorches.size() == 1:
		State.notified.emit("The fire scorched the forge where it landed.")


func saved_scorches() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []

	for entry: Variant in State.flags.get("l5_scorches", []):
		var parts := str(entry).split(",")

		if parts.size() == 2:
			cells.append(Vector2i(int(parts[0]), int(parts[1])))

	return cells


func show_scorches() -> void:

	# one sprite per scorch. they only ever get added, so just rebuild the lot
	for old in scorch_layer.get_children():
		old.queue_free()

	for cell in saved_scorches():
		var mark := Sprite2D.new()
		mark.texture = SCORCH
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mark.modulate = Color(0.35, 0.18, 0.1, 0.9)
		mark.global_position = forge_board.cell_to_world(cell)
		scorch_layer.add_child(mark)


func on_furnace_lit() -> void:
	State.set_flag("l5_furnace_lit")

	if "forge" not in forge_board.frozen_beats:
		forge_board.frozen_beats.append("forge")

	set_furnace_lit(true)
	State.notified.emit("The furnace roars. The vault grate swings open.")


func set_furnace_lit(lit: bool) -> void:
	furnace.region_rect = Rect2(192, 160, 32, 32) if lit else Rect2(192, 128, 32, 32)
	furnace_light.energy = 1.5 if lit else 0.0

	vault_grate.get_node("Collision").set_deferred("disabled", lit)
	vault_grate.get_node("Sprite").visible = not lit


func on_rolled(stone: StaticBody2D, from_cell: Vector2i, to_cell: Vector2i) -> void:
	history.append({"stone": stone, "from": from_cell, "to": to_cell})

	if State.flags.get("l5_furnace_lit", false):
		return

	forge_hits += 1

	if forge_hits >= HINT_AFTER and not forge_hint_shown:
		forge_hint_shown = true
		State.notified.emit(lines_for("flint_hint_4")[0])


# true when the chef is inside the forge room, R uses it to pick what to reset
func in_forge(position_to_check: Vector2) -> bool:
	return forge_board.contains_cell(forge_board.world_to_cell(position_to_check))


# reset and undo are input actions (R / Z, or Y / LB on a controller)
func _unhandled_input(event: InputEvent) -> void:

	if event.is_echo() or State.controls_locked:
		return

	if event.is_action_pressed("undo"):
		get_viewport().set_input_as_handled()
		undo()

	elif event.is_action_pressed("reset"):
		get_viewport().set_input_as_handled()
		reset_area.call_deferred()


# Z rolls the last forge stone back. scorches stay put
func undo() -> bool:

	while not history.is_empty():
		var last: Dictionary = history[history.size() - 1]
		var stone: StaticBody2D = last["stone"]

		# skip stones that are frozen or already got moved back by a reset
		if stone.beat in forge_board.frozen_beats or forge_board.get_slab_cell(stone) != last["to"]:
			history.pop_back()
			continue

		var player := chef()

		if player and player.global_position.distance_to(forge_board.cell_to_world(last["from"])) < 22.0:
			State.notified.emit("Step aside to undo.")
			return false

		if not forge_board.move_instant(stone, last["from"]):
			return false

		history.pop_back()
		return true

	return false


# R resets whichever puzzle the chef is standing in
func reset_area() -> void:
	var player := chef()

	if player != null and in_forge(player.global_position):
		reset_forge()
	else:
		reset_crossing()

	State.input_grace_frames = 2


func reset_crossing() -> void:
	board.reset_puzzle()
	stones.reset_faces()
	move_chef_to(chef_start.global_position)


func reset_forge() -> void:

	if "forge" in forge_board.frozen_beats:
		State.notified.emit("The furnace is already lit.")
		return

	# quiet so putting the stones back doesn't count as the fire swinging about
	quiet = true

	for stone in forge_stones():
		forge_board.move_instant(stone, forge_board.initial_cells[stone])

	quiet = false
	last_landing = fire_beam.result["stop"]
	history.clear()
	move_chef_to(forge_entry.global_position)


func move_chef_to(spot: Vector2) -> void:
	var player := chef()

	if player == null:
		return

	player.global_position = spot
	player.checkpoint = spot
	player.velocity = Vector2.ZERO
	player.get_node("Camera2D").reset_smoothing()
	State.chef_position = spot


## which story.json key flint should say right now. forest_npc.gd asks for
## this. it goes through the level in order so the hint is always about
## whatever bit you're stuck on
func dialogue_key(_role: String) -> String:

	if State.flags.get("l5_furnace_lit", false):
		return "flint_done"

	if door_opened_once:
		return "flint_hint_4" if forge_hits >= HINT_AFTER else "flint_forge"

	if stones.is_solved:
		return "flint_plate"

	if crusted:
		return "flint_hint_3" if stones.hits >= HINT_AFTER else "flint_hint_2"

	return "flint_repeat" if State.conversations.has("flint_volcano") else "flint_volcano"


## gets the lines for a story.json key with {marks} swapped for a count in
## words, every mark from mark_count(). the cutscene and
## forest_npc.gd both use it
func lines_for(key: String) -> Array:
	var lines: Array = State.story.get(key, ["..."]).duplicate()
	var count := mark_count()
	var words: String = NUMBER_WORDS[mini(count, NUMBER_WORDS.size() - 1)]
	var marks := "one mark" if count == 1 else words + " marks"

	for i in range(lines.size()):
		lines[i] = str(lines[i]).replace("{marks}", marks)

	return lines


## every mark the player left: cracked cave stones (level 2), forest scars
## (level 4), cracked moon stones and forge scorches (here). the cutscene uses it too
func mark_count() -> int:
	var cracks: int = State.flags.get("l2_cracks", []).size() + State.flags.get("l5_cracks", []).size()
	return cracks + State.flags.get("l4_scars", []).size() + saved_scorches().size()


func _process(_delta: float) -> void:

	if controls_hint_shown or State.controls_locked:
		return

	controls_hint_shown = true
	State.notified.emit("Left-click the slab to flip it.  R reset  ·  Z undo (forge)")

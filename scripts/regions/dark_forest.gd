extends Node2D
## Level 4: The Dark Forest ("The Gilded Stag"). Vikram Kumar.
##
## Three beats, about two minutes:
##   1. Lantern Path (teach)  - one hit rolls a crystal stone onto a dark tile,
##      the lantern light bends east and withers the briar gate.
##   2. The Three Trees (puzzle) - three stones on three grooves; bend the
##      lantern light into the moonwell. 18 layouts, 1 solution, 5 hits.
##   3. The Gilded Stag (choice) - the stag circles the well and waits.
##      Swing the spatula (kill) or lower it (spare).
##
## Stray light withers whatever it lands on (scars). Scars never block
## progress and never heal: undo (Z) and reset (R) move stones, not time.
## See docs/LEVEL_4_THE_GILDED_STAG.md for the full design and rationale.

const LANTERN_ON := preload("res://assets/level4/lantern_on.png")
const LANTERN_OFF := preload("res://assets/level4/lantern_off.png")
const CRYSTAL := preload("res://assets/level4/well_crystal.png")
const CRYSTAL_GOLD := preload("res://assets/level4/well_crystal_gold.png")
const BRIAR := preload("res://assets/level4/briar.png")
const BRIAR_WITHERED := preload("res://assets/level4/briar_withered.png")
const SAPLING := preload("res://assets/level4/sapling.png")
const SAPLING_WITHERED := preload("res://assets/level4/sapling_withered.png")

## Rows at or above this belong to the glade; below it, the Lantern Path.
const GLADE_LAST_ROW := 10
## Hits in the glade before Wren's first and second hint.
const HINT_AT := [6, 12]
const NUMBER_WORDS := ["no", "one", "two", "three", "four", "five", "six"]

@onready var board: MoonBoard = $MoonBoard
@onready var terrain: ForestTerrain = $Terrain
@onready var path_beam: LightBeam = $PathBeam
@onready var glade_beam: LightBeam = $GladeBeam
@onready var briar: StaticBody2D = $Briar
@onready var sapling: Sprite2D = $Sapling
@onready var well: Node2D = $Moonwell
@onready var crystal: Sprite2D = $Moonwell/Crystal
@onready var well_light: PointLight2D = $Moonwell/Light
@onready var stag: Node2D = $StagCircle/Follow/GildedStag
@onready var choice: CanvasLayer = $StagChoice
@onready var fade: ColorRect = $Fade/Black
@onready var telemetry: Telemetry = $Telemetry
@onready var chef_start: Marker2D = $ChefStart
@onready var glade_entry: Marker2D = $GladeEntry

var building: bool = true
var start_landings: Dictionary = {}
## Undo history of player rolls: [{"stone": node, "from": cell, "to": cell}]
var history: Array[Dictionary] = []
var glade_hits: int = 0
var hint_level: int = 0
var lantern_nodes: Dictionary = {}
var chef_light: PointLight2D
var controls_hint_shown: bool = false
var clock: float = 0.0


func _ready() -> void:
	add_to_group("dark_forest")
	well_light.texture = LightBeam.soft_light()
	(stag.get_node("Light") as PointLight2D).texture = LightBeam.soft_light()
	terrain.build(board)
	build_lanterns()
	build_chef_light()
	for id: String in board.lanterns:
		start_landings[id] = board.start_landing(id)
	for stone in stones():
		stone.rolled.connect(on_rolled)
	if State.flags.get("l4_well_lit", false):
		board.frozen_beats.append("glade")
	path_beam.traced.connect(on_traced.bind(path_beam))
	glade_beam.traced.connect(on_traced.bind(glade_beam))
	path_beam.setup(board)
	glade_beam.setup(board)
	stag.choice_requested.connect(on_choice_requested)
	stag.settled.connect(on_stag_settled)
	choice.chosen.connect(on_chosen)
	restore_progress()
	building = false


func stones() -> Array:
	return board.get_children().filter(func(n): return n.has_signal("rolled"))


func chef() -> ChefPlayer:
	return get_tree().get_first_node_in_group("player") as ChefPlayer


# ------------------------------------------------------------------ building

func build_lanterns() -> void:
	for id: String in board.lanterns:
		var holder := Node2D.new()
		holder.name = "Lantern_" + id
		holder.z_index = 10
		holder.position = to_local(board.cell_to_world(board.lanterns[id]["cell"])) + Vector2(0, -6)
		var sprite := Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture = LANTERN_ON
		holder.add_child(sprite)
		var light := PointLight2D.new()
		light.name = "Light"
		light.texture = LightBeam.soft_light()
		light.texture_scale = 2.2
		light.energy = 1.1
		light.color = Color("ff4fd8")
		holder.add_child(light)
		add_child(holder)
		lantern_nodes[id] = holder


func build_chef_light() -> void:
	# A small warm light around the chef, so the player never loses themselves.
	chef_light = PointLight2D.new()
	chef_light.texture = LightBeam.soft_light()
	chef_light.texture_scale = 1.3
	chef_light.energy = 0.7
	chef_light.color = Color("ffd9b0")
	add_child(chef_light)


## Puts the forest back the way the player left it (flags are saved).
func restore_progress() -> void:
	terrain.set_scars(saved_scars())
	sapling.texture = SAPLING_WITHERED if Vector2i(4, 18) in saved_scars() else SAPLING
	set_briar_open(State.flags.get("l4_briar_open", false))
	var lit: bool = State.flags.get("l4_well_lit", false)
	crystal.texture = CRYSTAL_GOLD if lit else CRYSTAL
	set_well_glow(lit)
	if State.flags.get("stag_killed", false):
		set_lanterns(false)
	elif lit:
		stag.appear_standing()


# ------------------------------------------------------------------ the light

func on_traced(result: Dictionary, beam: LightBeam) -> void:
	if building or State.flags.get("stag_killed", false):
		return
	if result["lit"]:
		if beam == path_beam:
			on_path_lit()
		else:
			on_well_lit()
		return
	var stop: Vector2i = result["stop"]
	if stop != start_landings[beam.lantern_id]:
		add_scar(stop)


## Stray light withers the spot it lands on, for good.
func add_scar(cell: Vector2i) -> void:
	var scars := saved_scars()
	if cell in scars:
		return
	scars.append(cell)
	var stored: Array = []
	for c in scars:
		stored.append("%d,%d" % [c.x, c.y])
	State.set_flag("l4_scars", stored)
	terrain.set_scars(scars)
	if cell == Vector2i(4, 18):
		sapling.texture = SAPLING_WITHERED
	Sound.effect("reflect")
	telemetry.log_event("scar", {"cell": [cell.x, cell.y]})
	if scars.size() == 1:
		State.notified.emit("The light scorched the forest where it landed.")


func saved_scars() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for entry: Variant in State.flags.get("l4_scars", []):
		var parts := str(entry).split(",")
		if parts.size() == 2:
			cells.append(Vector2i(int(parts[0]), int(parts[1])))
	return cells


func on_path_lit() -> void:
	if State.flags.get("l4_briar_open", false):
		return
	State.set_flag("l4_briar_open")
	set_briar_open(true)
	State.notified.emit("The light withers the briar. The way is open.")
	telemetry.log_event("briar_open")


func set_briar_open(open: bool) -> void:
	briar.get_node("Collision").set_deferred("disabled", open)
	briar.get_node("Sprite").texture = BRIAR_WITHERED if open else BRIAR


func on_well_lit() -> void:
	if State.flags.get("l4_well_lit", false):
		return
	State.set_flag("l4_well_lit")
	if "glade" not in board.frozen_beats:
		board.frozen_beats.append("glade")
	crystal.texture = CRYSTAL_GOLD
	set_well_glow(true)
	telemetry.log_event("well_lit", {"hits": glade_hits, "scars": saved_scars().size()})
	stag.appear()


func set_well_glow(lit: bool) -> void:
	well_light.color = Color("f2c94c") if lit else Color("8fe0ff")
	well_light.energy = 1.4 if lit else 0.6
	well_light.texture_scale = 2.6 if lit else 1.0


func set_lanterns(on: bool) -> void:
	for id: String in lantern_nodes:
		var holder: Node2D = lantern_nodes[id]
		(holder.get_node("Sprite") as Sprite2D).texture = LANTERN_ON if on else LANTERN_OFF
		(holder.get_node("Light") as PointLight2D).enabled = on
	path_beam.set_shining(on)
	glade_beam.set_shining(on)


# ------------------------------------------------------------------ rolling, undo, reset, hints

func on_rolled(stone: StaticBody2D, from_cell: Vector2i, to_cell: Vector2i) -> void:
	history.append({"stone": stone, "from": from_cell, "to": to_cell})
	telemetry.log_event("hit", {"stone": stone.stone_id, "to": [to_cell.x, to_cell.y]})
	if stone.beat == "glade" and not State.flags.get("l4_well_lit", false):
		glade_hits += 1
		while hint_level < HINT_AT.size() and glade_hits >= HINT_AT[hint_level]:
			hint_level += 1
			var lines := lines_for("wren_hint_%d" % hint_level)
			State.notified.emit(lines[0])
			telemetry.log_event("hint", {"level": hint_level})


# reset and undo are input actions now (R / Z, or Y / LB on a controller)
func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or State.controls_locked:
		return
	if event.is_action_pressed("undo"):
		get_viewport().set_input_as_handled()
		undo()
	elif event.is_action_pressed("reset"):
		get_viewport().set_input_as_handled()
		reset_beat.call_deferred()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F:
		get_viewport().set_input_as_handled()
		path_beam.reduced_flash = not path_beam.reduced_flash
		glade_beam.reduced_flash = path_beam.reduced_flash
		State.notified.emit("Reduced flashing " + ("on" if path_beam.reduced_flash else "off"))


## Z: roll the last stone back. Scars stay; the forest remembers.
func undo() -> bool:
	while not history.is_empty():
		var last: Dictionary = history[history.size() - 1]
		var stone: StaticBody2D = last["stone"]
		if stone.beat in board.frozen_beats or board.get_slab_cell(stone) != last["to"]:
			history.pop_back()
			continue
		var player := chef()
		if player and player.global_position.distance_to(board.cell_to_world(last["from"])) < 22.0:
			State.notified.emit("Step aside to undo.")
			return false
		if not board.move_instant(stone, last["from"]):
			return false
		history.pop_back()
		telemetry.log_event("undo")
		return true
	return false


## R: put the stones of the beat you are standing in back where they started.
func reset_beat() -> void:
	var player := chef()
	var in_glade := player != null and board.world_to_cell(player.global_position).y <= GLADE_LAST_ROW
	var beat := "glade" if in_glade else "path"
	if beat in board.frozen_beats:
		State.notified.emit("The well is already lit.")
		return
	if player:
		var spot := glade_entry.global_position if in_glade else chef_start.global_position
		player.global_position = spot
		player.checkpoint = spot
		player.velocity = Vector2.ZERO
		player.get_node("Camera2D").reset_smoothing()
		State.chef_position = spot
	for stone in stones():
		if stone.beat == beat:
			board.move_instant(stone, board.initial_cells[stone])
	history = history.filter(func(h): return h["stone"].beat != beat)
	State.input_grace_frames = 2
	telemetry.log_event("reset", {"beat": beat})


# ------------------------------------------------------------------ the stag and the choice

func on_stag_settled() -> void:
	var scars := saved_scars().size()
	var key := "spirit_solved_clean" if scars == 0 else "spirit_solved_scarred"
	State.dialogue_requested.emit("The Moon Spirit", lines_for(key))
	Sound.effect("talk")


func on_choice_requested() -> void:
	if State.flags.get("stag_killed", false) or choice.is_open:
		return
	telemetry.log_event("choice_opened")
	choice.open()


func on_chosen(kill: bool) -> void:
	telemetry.log_event("choice", {"choice": "kill" if kill else "spare"})
	if kill:
		swing_spatula()
	else:
		lower_spatula()


## The same verb as every flip. It happens off-screen: a cut to black.
func swing_spatula() -> void:
	State.controls_locked = true
	var player := chef()
	if player:
		player.facing = (stag.global_position - player.global_position).normalized()
	Sound.effect("whack")
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, 0.35)
	await tween.finished
	stag.hide()
	stag.standing = false
	State.set_flag("stag_killed")
	State.flags.erase("stag_spared")
	set_lanterns(false)
	State.collect("venison")
	await get_tree().create_timer(1.2).timeout
	tween = create_tween()
	tween.tween_property(fade, "color:a", 0.0, 0.9)
	await tween.finished
	State.controls_locked = false
	State.dialogue_requested.emit("Chef", lines_for("chef_kill"))


func lower_spatula() -> void:
	State.set_flag("stag_spared")
	State.dialogue_requested.emit("The Gilded Stag", lines_for("chef_spare"))
	stag.leave()
	State.save_game()


# ------------------------------------------------------------------ dialogue

## Which story.json entry a forest character should say right now.
func dialogue_key(role: String) -> String:
	var killed: bool = State.flags.get("stag_killed", false)
	if role == "wren":
		if killed:
			return "wren_after_kill"
		if hint_level > 0 and not State.flags.get("l4_well_lit", false):
			return "wren_hint_%d" % hint_level
		return "wren_repeat" if State.conversations.has("wren") else "wren"
	if killed:
		return "spirit_after_kill"
	if State.flags.get("l4_well_lit", false):
		return "spirit_solved_clean" if saved_scars().is_empty() else "spirit_solved_scarred"
	return "spirit_forest_repeat" if State.conversations.has("spirit_forest") else "spirit_forest"


## Lines for a story.json key, with the scar count written in words.
func lines_for(key: String) -> Array:
	var lines: Array = State.story.get(key, ["..."]).duplicate()
	var count := saved_scars().size()
	var words: String = NUMBER_WORDS[mini(count, NUMBER_WORDS.size() - 1)]
	var groves := ("one grove" if count == 1 else words + " groves")
	for i in range(lines.size()):
		lines[i] = str(lines[i]).replace("{groves}", groves)
	return lines


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	clock += delta
	var player := chef()
	if player == null:
		return
	chef_light.global_position = player.global_position + Vector2(0, -8)
	terrain.fade_canopies(player.global_position)
	crystal.position.y = -22.0 + sin(clock * 2.0) * 1.5
	if not controls_hint_shown and not State.controls_locked:
		controls_hint_shown = true
		State.notified.emit("Left-click a crystal stone to roll it.  Z undo · R reset")

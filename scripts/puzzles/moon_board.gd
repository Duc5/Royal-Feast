@tool
class_name MoonBoard
extends FlipBoard
## Level 4's puzzle board: Duc's FlipBoard with two extra rules.
##
## 1. Grooves: each crystal stone may only land on the cells of its own moss
##    groove, so every move can be reversed and the player can never get stuck.
## 2. Light: lanterns shine a beam that is traced cell by cell after every
##    landing. A stone turns the beam 90 degrees using the face of the tile it
##    sits on: light tiles (x + y even) read "/", dark tiles read "\".
##
## The layout comes from data/levels/dark_forest.json, the same file the
## solver (tools/moonpath_solver.py) reads, so the game and the proof agree.

const DATA_PATH := "res://data/levels/dark_forest.json"
## Map characters that light (and the chef) can pass through.
const FLOOR_CHARS := ".Cwmgf"
const DIRECTIONS := {"N": Vector2i.UP, "S": Vector2i.DOWN, "E": Vector2i.RIGHT, "W": Vector2i.LEFT}
## How a beam travelling in a direction turns at each face.
const TURN_SLASH := {"E": "N", "N": "E", "W": "S", "S": "W"}
const TURN_BACKSLASH := {"E": "S", "S": "E", "W": "N", "N": "W"}

# which level file to read. level 5's forge reuses this board with its own one
@export_file("*.json") var level_file: String = DATA_PATH

var rows: PackedStringArray = []
## lantern id -> {"cell": Vector2i, "dir": String, "target": String}
var lanterns: Dictionary = {}
## stone id -> {"groove": Array[Vector2i], "start": int, "solution": int, "beat": String}
var stone_data: Dictionary = {}
## Tree footprints (top-left cell of each 2x2 trunk).
var trees: Array[Vector2i] = []
## slab -> Array[Vector2i] of the cells it may occupy.
var grooves: Dictionary = {}
## Beats whose stones no longer move (set once a beat is solved).
var frozen_beats: Array[String] = []


func _enter_tree() -> void:
	# Runs before the stones' _ready, so they can ask for their start cells.
	load_level()


## Reads the shared level file. Safe to call more than once.
func load_level() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(level_file))
	if not data is Dictionary:
		push_error("MoonBoard could not read " + level_file)
		return
	cell_size = int(data["cell_size"])
	dimensions = Vector2i(int(data["size"][0]), int(data["size"][1]))
	rows = PackedStringArray(data["rows"])
	lanterns.clear()
	for lantern: Dictionary in data["lanterns"]:
		lanterns[lantern["id"]] = {
			"cell": Vector2i(int(lantern["cell"][0]), int(lantern["cell"][1])),
			"dir": str(lantern["dir"]),
			"target": str(lantern["target"]),
		}
	stone_data.clear()
	for stone: Dictionary in data["stones"]:
		var groove: Array[Vector2i] = []
		for cell: Array in stone["groove"]:
			groove.append(Vector2i(int(cell[0]), int(cell[1])))
		stone_data[stone["id"]] = {
			"groove": groove,
			"start": int(stone["start"]),
			"solution": int(stone.get("solution", stone["start"])),
			"beat": str(stone["beat"]),
		}
	trees.clear()
	for cell: Array in data["trees"]:
		trees.append(Vector2i(int(cell[0]), int(cell[1])))


## The map character at a cell; anything outside the map counts as forest edge.
func char_at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return "#"
	return rows[cell.y][cell.x]


func is_floor(cell: Vector2i) -> bool:
	return FLOOR_CHARS.contains(char_at(cell))


## The face a stone shows on this tile. The floor art is etched to match.
static func face_of(cell: Vector2i) -> String:
	return "/" if (cell.x + cell.y) % 2 == 0 else "\\"


## Where a stone should start: its solved cell if its beat is already solved.
func start_cell_for(stone_id: String, solved: bool) -> Vector2i:
	var info: Dictionary = stone_data[stone_id]
	return info["groove"][info["solution"] if solved else info["start"]]


func register_groove(slab: StaticBody2D, cells: Array[Vector2i]) -> void:
	grooves[slab] = cells


func beat_of(slab: StaticBody2D) -> String:
	return str(slab.get("beat"))


## Adds the groove rule on top of every FlipBoard check.
func request_flip(slab: StaticBody2D, direction: Vector2i, body_size: Vector2) -> bool:
	if beat_of(slab) in frozen_beats:
		return false
	if grooves.has(slab):
		var destination := get_slab_cell(slab) + direction
		if destination not in grooves[slab]:
			return false
	return super.request_flip(slab, direction, body_size)


## Traces a lantern's beam.
## mirror_cells: cells holding stones; pass null to use the stones' real cells.
## Returns {"corners": Array[Vector2i], "path": Array[Vector2i], "stop": Vector2i,
##          "lit": bool, "last_dir": String}
## corners starts at the lantern, includes every turn, and ends at the stop cell.
func trace(lantern_id: String, mirror_cells: Variant = null) -> Dictionary:
	var lantern: Dictionary = lanterns[lantern_id]
	var mirrors: Dictionary = {}
	if mirror_cells == null:
		for cell: Vector2i in occupants:
			mirrors[cell] = true
	else:
		for cell: Vector2i in mirror_cells:
			mirrors[cell] = true
	var cell: Vector2i = lantern["cell"]
	var direction: String = lantern["dir"]
	var corners: Array[Vector2i] = [cell]
	var path: Array[Vector2i] = []
	for i in range(dimensions.x * dimensions.y * 4):
		cell += DIRECTIONS[direction]
		var ch := char_at(cell)
		if ch == lantern["target"]:
			corners.append(cell)
			return {"corners": corners, "path": path, "stop": cell, "lit": true, "last_dir": direction}
		if not FLOOR_CHARS.contains(ch):
			corners.append(cell)
			return {"corners": corners, "path": path, "stop": cell, "lit": false, "last_dir": direction}
		path.append(cell)
		if mirrors.has(cell):
			direction = TURN_SLASH[direction] if face_of(cell) == "/" else TURN_BACKSLASH[direction]
			corners.append(cell)
	return {"corners": corners, "path": path, "stop": cell, "lit": false, "last_dir": direction}


## Where a lantern's light lands with every stone on its start cell. Light
## landing here never scars: it was already shining there when you arrived.
func start_landing(lantern_id: String) -> Vector2i:
	var cells: Array[Vector2i] = []
	for id: String in stone_data:
		cells.append(start_cell_for(id, false))
	return trace(lantern_id, cells)["stop"]


## Moves a stone straight to a cell with no animation (used by undo and reset).
func move_instant(slab: StaticBody2D, cell: Vector2i) -> bool:
	if is_busy() or (occupants.has(cell) and occupants[cell] != slab):
		return false
	occupants.erase(get_slab_cell(slab))
	occupants[cell] = slab
	slab.reset_motion(cell_to_world(cell))
	changed.emit()
	return true

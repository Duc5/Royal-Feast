extends Node
## Stores game progress, inventory, and save data.

#All signals
signal changed
signal notified(message: String)
signal dialogue_requested(title: String, lines: Array)
signal travel_requested(region_id: String)
signal ending_requested
# sent after an ingredient goes in the bag, the hud and main use it for the
# little celebration
signal collected(id: String)

const SAVE_PATH: String = "user://royal_feast.json"
const SAVE_VERSION := 2
# in the order the levels hand them out. the skyfeather egg came off this list because
# nothing leads to the mountains any more, so the bar could never fill up.
# the wheat is level 3's, at the end of the river crossing maze
const ITEMS: Array[String] = ["tomato", "mushroom", "wheat", "venison", "pepper"]

#Store dimension of different regions
const REGION_SIZES := {
	"village": Vector2i(640, 512),
	"tutorial_farm": Vector2i(960, 608),
}
var inventory: Array[String] = []
var flags: Dictionary = {}
var conversations: Dictionary = {}
var seed_value: int = 0
# flags that mean "a puzzle just got solved", set_flag plays the solve chime for them
const SOLVE_FLAGS := ["cave_bridge", "l3_crossed", "l4_briar_open", "l4_well_lit", "l5_stones_cold", "l5_furnace_lit"]
var region_id: String = "village"
var chef_position: Vector2 = Vector2.ZERO
var controls_locked: bool = true
var input_grace_frames: int = 0
var save_enabled: bool = true
var story: Dictionary = {}
# player settings from the settings menu. kept in their own file so starting
# a new game doesn't wipe them
const SETTINGS_PATH: String = "user://settings.cfg"
# text_size: 0 normal, 1 large, 2 largest. colour_mode: 0 off, 1 protanopia,
# 2 deuteranopia, 3 tritanopia. keys: remapped actions, action -> key code
var settings: Dictionary = {"volume": 1.0, "muted": false, "shake": true, "reduced_flash": false, "guide": true, "text_size": 0, "colour_mode": 0, "keys": {}}

# xbox layout (godot maps other pads onto the same positions)
const PAD_BUTTONS: Dictionary = {"jump": JOY_BUTTON_A, "dodge": JOY_BUTTON_B, "attack": JOY_BUTTON_X,
	"interact": JOY_BUTTON_RIGHT_SHOULDER, "reset": JOY_BUTTON_Y, "undo": JOY_BUTTON_LEFT_SHOULDER,
	"pause": JOY_BUTTON_START, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT}
const PAD_STICK: Dictionary = {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
# names for the controls screen and the pause menu
const PAD_NAMES: Dictionary = {"jump": "A", "dodge": "B", "attack": "X / RT", "interact": "RB",
	"reset": "Y", "undo": "LB", "pause": "Start", "up": "Left stick", "down": "Left stick",
	"left": "Left stick", "right": "Left stick"}
const AIM_STICK: Dictionary = {"aim_left": [JOY_AXIS_RIGHT_X, -1.0], "aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0], "aim_down": [JOY_AXIS_RIGHT_Y, 1.0]}
var using_pad: bool = false

# the actions the controls screen lets you rebind, with their default keys.
# R reset, Z undo and F flashing stay fixed, they're puzzle shortcuts. dodge
# and jump came off the list because no puzzle needs them, so the screen
# only offers what the readme and the controls bar talk about
const REMAPPABLE: Dictionary = {"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D, "interact": KEY_E}

#Load dialogue strings
func _ready() -> void:
	story = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues/story.json"))
	setup_input()
	load_settings()

#Setting up input mapping each key to each action
func setup_input() -> void:
	var actions: Dictionary = {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "interact": KEY_E, "dodge": KEY_SHIFT, "jump": KEY_SPACE, "pause": KEY_ESCAPE, "reset": KEY_R, "undo": KEY_Z}
#	Keyboard actions
	for action: String in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventKey.new() #keyboard input event
			event.physical_keycode = actions[action]
#			Register the action with the corresponding key in Godot's inputmap
			InputMap.action_add_event(action, event)
#	Mouse actions
	for action: String in ["attack"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			InputMap.action_add_event(action, event)
	setup_pad()


# controller support. every action gets a pad button as well as its key, the
# left stick and d-pad move, and the right stick aims the spatula (player.gd)
func setup_pad() -> void:
	for action: String in PAD_BUTTONS:
		var button := InputEventJoypadButton.new()
		button.button_index = PAD_BUTTONS[action]
		InputMap.action_add_event(action, button)
	for action: String in PAD_STICK:
		var stick := InputEventJoypadMotion.new()
		stick.axis = PAD_STICK[action][0]
		stick.axis_value = PAD_STICK[action][1]
		InputMap.action_add_event(action, stick)
	# right stick aiming, only used by player.gd while the pad's in use
	for action: String in AIM_STICK:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var aim_stick := InputEventJoypadMotion.new()
		aim_stick.axis = AIM_STICK[action][0]
		aim_stick.axis_value = AIM_STICK[action][1]
		InputMap.action_add_event(action, aim_stick)
	# the right trigger swings too, it's where a lot of people expect it
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	InputMap.action_add_event("attack", trigger)


# keeps track of whether the last thing touched was the pad or the mouse and
# keyboard, so aiming knows whether to follow the mouse or the stick
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventMouseMotion or event is InputEventKey or event is InputEventMouseButton:
		using_pad = false

func reset() -> void:
	inventory.clear()
	flags.clear()
	conversations.clear()
	# used to come from the clock, which only the cut forest and mountain
	# levels read. fixed now so nothing in the game can differ between runs
	seed_value = 0
	region_id = "village"
	chef_position = Vector2.ZERO
	changed.emit()

#Helper function for adding flags, any puzzle state we want to keep track of
func set_flag(id: String, value: Variant = true) -> void:
	# a little chime the first time any puzzle is solved, done here so every
	# level gets the same payoff without each one playing its own sound
	if id in SOLVE_FLAGS and value == true and not flags.get(id, false):
		Sound.effect("solve")
	flags[id] = value
	changed.emit()

func collect(id: String) -> bool:
	if id not in ITEMS or id in inventory:
		return false
	inventory.append(id)
	changed.emit()
	Sound.effect("collect")
	var ingredient_names := {
		"tomato": "Tomatoes",
		"mushroom": "Dewcrown Mushroom",
		"wheat": "Goldencrest Wheat",
		"pepper": "Cinderheart Pepper",
		"venison": "Gilded Venison"
	}
	notified.emit("Obtained · " + ingredient_names[id])
	collected.emit(id)
	save_game()
	return true

func all_collected() -> bool:
	return inventory.size() == ITEMS.size()

func talk(key: String, title: String) -> void:
	var use_key: String = key
#	If talked to npc before
	if conversations.has(key) and story.has(key + "_repeat"):
		use_key += "_repeat"
	conversations[key] = true
	var lines: Array = story.get(use_key)
#	Send dialogue signal and the lines for dialouge
	dialogue_requested.emit(title, lines)
	Sound.effect("talk")

## pushes the settings out to the audio and saves them. the shake and
## flashing ones are just read by whatever shakes or flashes
func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(settings["volume"], 0.001)))
	AudioServer.set_bus_mute(0, settings["muted"])
	save_settings()

func save_settings() -> void:
	if not save_enabled:
		return
	var config := ConfigFile.new()
	for key: String in settings:
		config.set_value("settings", key, settings[key])
	config.save(SETTINGS_PATH)

func load_settings() -> void:
	var config := ConfigFile.new()
	# no file yet just means the defaults
	if config.load(SETTINGS_PATH) == OK:
		for key: String in settings:
			settings[key] = config.get_value("settings", key, settings[key])
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(settings["volume"], 0.001)))
	AudioServer.set_bus_mute(0, settings["muted"])
	apply_keys()

## puts every remapped key into the InputMap. anything not remapped gets its
## default back, so resetting is just clearing settings["keys"]
func apply_keys() -> void:
	for action: String in REMAPPABLE:
		# only the keyboard events, a mouse or pad binding would stay
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var key := InputEventKey.new()
		key.physical_keycode = int(settings["keys"].get(action, REMAPPABLE[action]))
		InputMap.action_add_event(action, key)


## binds one action to a new key and saves it. a key that was already used by
## another action gets swapped onto that one, so nothing ends up with no key
func set_key(action: String, keycode: int) -> void:
	var old := key_for(action)
	for other: String in REMAPPABLE:
		if other != action and key_for(other) == keycode:
			settings["keys"][other] = old
	settings["keys"][action] = keycode
	apply_keys()
	save_settings()


## the key an action is on right now
func key_for(action: String) -> int:
	return int(settings["keys"].get(action, REMAPPABLE[action]))


func reset_keys() -> void:
	settings["keys"] = {}
	apply_keys()
	save_settings()

#get region_size of current region
func region_size() -> Vector2i:
	return REGION_SIZES.get(region_id, Vector2i(960, 768))

#Save game to local disk
func save_game(path: String = SAVE_PATH) -> bool:
	if not save_enabled:
		return true
	var safe_position: Vector2 = chef_position
	var data: Dictionary = {"version": SAVE_VERSION, "inventory": inventory,
	"flags":flags,
	"conversations":conversations,
	 "seed":seed_value, 
	"region":region_id, 
	"position":[safe_position.x,safe_position.y]}
#	
#	temporary file path
	var file := FileAccess.open(path+".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return DirAccess.rename_absolute(path+".tmp",path) == OK


#Load game frome existing saves and restore variables
func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return false
	var version: float = data.get("version", 0)
	if version != 1 and version != SAVE_VERSION:
		return false
	inventory.clear()
	
#	Restore all variables
	for id: Variant in data.get("inventory",[]):
		if str(id) in ITEMS and str(id) not in inventory:
			inventory.append(str(id))
	flags = data.get("flags",{})
	conversations = data.get("conversations",{})
	seed_value = int(data.get("seed",0))
	region_id = str(data.get("region","village"))
	# a save from an older build could still be sitting in one of the cut
	# regions (forest, mountains, kitchen), those go back to the village
	if region_id not in ["village","tutorial_farm","volcano","cave","cave_outside","level_3_terrain","dark_forest"]:
		region_id = "village"
	var pos: Array = data.get("position", [0, 0])
	chef_position = Vector2(float(pos[0]), float(pos[1]))
	# Old village coordinates refer to the previous layout.
	if version == 1 and region_id == "village":
		chef_position = Vector2.INF
	changed.emit()
	return true

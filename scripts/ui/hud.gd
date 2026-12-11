extends Control

signal new_game_requested
signal continue_requested
const REGION_NAMES: Dictionary = {"village":"Bramblewick Village","tutorial_farm":"Tomato Garden","volcano":"Emberfall Forge","cave":"The Moon Cave","cave_outside":"Outside The Moon Cave","level_3_terrain":"The River Crossing","dark_forest":"The Dark Forest"}
var mode: String = "title":
	set(value):
		if mode != "none" and value == "none":
			State.input_grace_frames = 2
		mode = value
		State.controls_locked = value != "none"
		if is_node_ready():
			show_mode()
var dialogue_title: String = ""
var lines: Array = []
var line_index: int = 0
var toast: String = ""
var toast_timer: float = 0
var ending_after_dialogue: bool = false
var ending_clock: float = 0
var autosave_clock: float = 0
var quests: Array[IngredientData] = []
# credits and settings can be opened from the title or the pause menu, so
# back needs to remember which one to go back to
var back_mode: String = "title"
# the action waiting for a new key on the controls screen, "" when none is
var rebinding: String = ""
# the font size each scalable label started at, so text size can scale from it
var base_sizes: Dictionary = {}

# where R and Z actually do something
const RESET_REGIONS := ["tutorial_farm", "cave", "level_3_terrain", "dark_forest", "volcano"]
const UNDO_REGIONS := ["tutorial_farm", "level_3_terrain", "dark_forest", "volcano"]
const TEXT_SIZE_NAMES := ["Normal", "Large", "Largest"]
const TEXT_SCALES := [1.0, 1.25, 1.5]
const COLOUR_NAMES := ["Off", "Protanopia", "Deuteranopia", "Tritanopia"]
# the text that pops up while playing, the bits the text size option grows
const SCALED_TEXT := ["DialogueScreen/Panel/Content/Speaker", "DialogueScreen/Panel/Content/Body",
	"DialogueScreen/Panel/Content/Footer/Help", "DialogueScreen/Panel/Content/Footer/Progress",
	"Toast/Text", "HUDOverlay/Guide/Objective", "HUDOverlay/Prompt/Text", "HUDOverlay/BottomBar/Text"]

@onready var overlay: Control = $HUDOverlay
@onready var screens: Dictionary = {
	"title": $TitleScreen,
	"dialogue": $DialogueScreen,
	"pause": $PauseScreen,
	"ending": $EndingScreen,
	"credits": $CreditsScreen,
	"settings": $SettingsScreen,
	"controls": $ControlsScreen
}
@onready var colour_filter: ColorRect = get_parent().get_node("ColourFilter/Filter")

# Initialise HUD. Preserve the named callbacks used by the current game state.
func _ready() -> void:
	State.dialogue_requested.connect(open_dialogue)
	State.notified.connect(show_notification)
	State.collected.connect(pulse_slot)
	for id: String in State.ITEMS:
		quests.append(load("res://data/quests/"+id+".tres"))
	for control: Node in find_children("*", "Button", true, false):
		var button := control as Button
		button.pressed.connect(perform.bind(str(button.get_meta("action"))))
	$DialogueScreen.gui_input.connect(dialogue_input)
	# the slider isn't a button so it doesn't go through perform
	$SettingsScreen/Panel/Content/Volume.value_changed.connect(set_volume)
	for path: String in SCALED_TEXT:
		var label: Control = get_node(path)
		var key := "normal_font_size" if label is RichTextLabel else "font_size"
		base_sizes[path] = label.get_theme_font_size(key)
	apply_accessibility()
	show_mode()

func show_notification(message: String) -> void:
	toast = message
	toast_timer = 5.5
	if is_node_ready():
		refresh_content()

#Return player object
func chef() -> ChefPlayer:
	return get_tree().get_first_node_in_group("player")

func _process(delta: float) -> void:
	# notification timer
	toast_timer = maxf(0,toast_timer-delta)
	# ending timer, how long the ending screen is active
	if mode == "ending":
		ending_clock += delta
		$EndingScreen/Content.visible = ending_clock > 1.5
		$EndingScreen/Content/Return.disabled = ending_clock <= 2
	# autosave timer every 12s. play time only counts while actually playing,
	# not sat in a menu, it goes on the ending screen
	if mode == "none":
		State.flags["play_time"] = float(State.flags.get("play_time", 0.0)) + delta
		autosave_clock += delta
		if autosave_clock >= 12:
			autosave_clock = 0
			State.save_game()
	refresh_content()

# there are multiple hud modes,none,dialouge,etc.
func set_mode(value: String) -> void:
	mode = value

func show_mode() -> void:
	for id: String in screens:
		(screens[id] as Control).visible = mode == id
	overlay.visible = mode != "ending"
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if mode == "none" else Input.CURSOR_ARROW)
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	match mode:
		"title":
			$TitleScreen/Panel/Content/Continue.visible = FileAccess.file_exists(State.SAVE_PATH)
			$TitleScreen/Panel/Content/New.grab_focus()
		"pause":
			var objective: String = $HUDOverlay/Guide/Objective.text
			$PauseScreen/Panel/Content/Objective.text = "Now: " + (objective if objective != "" else "Explore " + REGION_NAMES.get(State.region_id, "") + ".")
			$PauseScreen/Panel/Content/Controls.text = controls_text()
			$PauseScreen/Panel/Content/Resume.grab_focus()
		"credits":
			$CreditsScreen/Panel/Content/Back.grab_focus()
		"settings":
			show_settings()
			$SettingsScreen/Panel/Content/Back.grab_focus()
		"controls":
			rebinding = ""
			show_keys()
			$ControlsScreen/Panel/Content/Back.grab_focus()
		"ending":
			# the volcano ending has its own (darker) title
			if State.flags.get("l5_erupted", false):
				$EndingScreen/Content/Title.text = "THE KING GOT HIS FEAST"
				$EndingScreen/Content/Subtitle.text = "The kingdom paid for it."
			$EndingScreen/Content/Ledger.text = ledger_text()
			$EndingScreen/Content.hide()
			$EndingScreen/Content/Return.disabled = true
			$EndingScreen/Fade.play("reveal")
	refresh_content()

#Change mode to dialogue
func open_dialogue(title: String, content: Array) -> void:
	dialogue_title = title
	lines = content.duplicate()
	line_index = 0
	set_mode("dialogue")

#Triggered when Chef presents all 3 ingredients at kitchend counter,
#or straight after the eruption at the end of level 5
func begin_ending() -> void:
	State.set_flag("presented")
	var erupted: bool = State.flags.get("l5_erupted", false)

	# the volcano cutscene already told the story and ended on "The End", so
	# that ending goes straight to the end screen instead of more dialogue
	if erupted:
		State.set_flag("completed")
		State.save_game()
		ending_clock = 0
		set_mode("ending")
		return

	ending_after_dialogue = true
	open_dialogue("A Feast Fit for a King", State.story["ending"])

#Go to next line in dialogue
func advance() -> void:
	line_index += 1
	if line_index >= lines.size():
		if ending_after_dialogue:
			ending_after_dialogue = false
			State.set_flag("completed")
			State.save_game()
			ending_clock = 0
			set_mode("ending")
		else:
			set_mode("none")
	else:
		refresh_content()

func dialogue_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		advance()

func _input(event: InputEvent) -> void:
	# safeguard held down key press
	if event is InputEventKey and event.echo:
		return
	# waiting for a key on the controls screen, the next key press is the new
	# binding (escape just cancels) and nothing else gets to see it
	if mode == "controls" and rebinding != "" and event is InputEventKey and event.pressed:
		if event.physical_keycode != KEY_ESCAPE:
			State.set_key(rebinding, event.physical_keycode)
		rebinding = ""
		show_keys()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		# a cutscene keeps running under the pause menu, so just ignore esc
		# while one is playing (the eruption puts itself in this group)
		if mode == "none" and get_tree().get_nodes_in_group("cutscene").is_empty(): set_mode("pause")
		elif mode == "pause":
			set_mode("none")
		elif mode in ["credits", "settings"]:
			set_mode(back_mode)
		elif mode == "controls":
			set_mode("settings")
		elif mode == "dialogue": 
			advance()
		get_viewport().set_input_as_handled()
	elif mode == "dialogue" and (event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept")):
		advance()
		get_viewport().set_input_as_handled()
	elif mode == "ending" and event.is_action_pressed("ui_accept"):
		if ending_clock > 2: set_mode("title")
		get_viewport().set_input_as_handled()

#Match action from player input to change in game
func perform(action: String) -> void:
	match action:
		"new": new_game_requested.emit()
		"continue": continue_requested.emit()
		"resume": set_mode("none")
		"title": State.save_game(); set_mode("title")
		"quit": State.save_game(); get_tree().quit()
		# the title's quit doesn't save, there's nothing in play to save
		"exit": get_tree().quit()
		"credits", "settings":
			back_mode = mode
			set_mode(action)
		"back": set_mode(back_mode)
		"mute", "shake", "flash", "guide": toggle_setting(action)
		"text_size":
			State.settings["text_size"] = (int(State.settings["text_size"]) + 1) % TEXT_SCALES.size()
			State.apply_settings()
			apply_accessibility()
			show_settings()
		"colour":
			State.settings["colour_mode"] = (int(State.settings["colour_mode"]) + 1) % COLOUR_NAMES.size()
			State.apply_settings()
			apply_accessibility()
			show_settings()
		"controls": set_mode("controls")
		"controls_back": set_mode("settings")
		"keys_reset":
			State.reset_keys()
			show_keys()
		_:
			# the key buttons on the controls screen, "key:jump" and so on
			if action.begins_with("key:"):
				rebinding = action.trim_prefix("key:")
				show_keys()

# copies the saved settings onto the switches so they match when the menu opens
func show_settings() -> void:
	var content: Node = $SettingsScreen/Panel/Content
	content.get_node("Volume").set_value_no_signal(State.settings["volume"])
	content.get_node("Mute").set_pressed_no_signal(State.settings["muted"])
	content.get_node("Shake").set_pressed_no_signal(State.settings["shake"])
	content.get_node("Flash").set_pressed_no_signal(State.settings["reduced_flash"])
	content.get_node("Guide").set_pressed_no_signal(State.settings["guide"])
	content.get_node("TextSize").text = "Text size: " + TEXT_SIZE_NAMES[int(State.settings["text_size"])]
	content.get_node("Colour").text = "Colour-blind mode: " + COLOUR_NAMES[int(State.settings["colour_mode"])]


## the ending's tally. marks are every stone cracked by guessing (levels 2
## and 5), every grove burnt (level 4) and every forge scorch (level 5)
func ledger_text() -> String:
	var flags: Dictionary = State.flags
	var stag := "spared" if flags.get("stag_spared", false) else ("taken" if flags.get("stag_killed", false) else "never met")
	var cracks: int = flags.get("l2_cracks", []).size() + flags.get("l5_cracks", []).size()
	var scars: int = flags.get("l4_scars", []).size()
	var scorches: int = flags.get("l5_scorches", []).size()
	var seconds := int(flags.get("play_time", 0.0))
	var lines := ["The Gilded Stag: " + stag,
		"Stones cracked: %d   Groves burnt: %d   Forge scorched: %d" % [cracks, scars, scorches],
		"Time: %d min %02d s" % [seconds / 60, seconds % 60]]
	if cracks + scars + scorches == 0:
		lines.append("You left no mark on the way up.")
	else:
		lines.append("Every mark could have been avoided. Try again?")
	return "\n".join(lines)


## what to press for an action, the pad button if that's what's in use
func button_name(action: String) -> String:
	if State.using_pad:
		return State.PAD_NAMES[action]
	return OS.get_keycode_string(State.key_for(action))


# the controls strip at the bottom and the pause menu. built from the real
# bindings so remapping (or picking up a controller) changes what it says.
# simulated playtest: the strip listed jump, dodge, reset and undo everywhere,
# but jump and dodge do nothing in any level and undo only exists in levels 4
# and 5. now it only lists what works where you are
func controls_text() -> String:
	var reset: bool = State.region_id in RESET_REGIONS
	var undo: bool = State.region_id in UNDO_REGIONS
	if State.using_pad:
		return "Left stick Move  X Whack  Right stick Aim  RB Use" + ("  Y Reset" if reset else "") + ("  LB Undo" if undo else "") + "  Start Pause"
	var keys := ""
	for action: String in ["up", "left", "down", "right"]:
		keys += OS.get_keycode_string(State.key_for(action))
	return "%s Move  Left Click Whack  %s Use" % [keys, button_name("interact")] + ("  R Reset" if reset else "") + ("  Z Undo" if undo else "") + "  Esc Pause"


# fills in the key each action is on. the one waiting for a new key says so
func show_keys() -> void:
	for action: String in State.REMAPPABLE:
		var button: Button = get_node("ControlsScreen/Panel/Content/%s/Key" % action.capitalize())
		if action == rebinding:
			button.text = "Press a key..."
		else:
			# the pad button goes alongside, it can't be changed but it's good to know
			button.text = OS.get_keycode_string(State.key_for(action)) + "  /  " + State.PAD_NAMES[action]


## text size and the colour-blind filter. runs at the start and whenever
## either setting changes
func apply_accessibility() -> void:
	var scale: float = TEXT_SCALES[int(State.settings["text_size"])]
	for path: String in SCALED_TEXT:
		var label: Control = get_node(path)
		var key := "normal_font_size" if label is RichTextLabel else "font_size"
		label.add_theme_font_size_override(key, roundi(base_sizes[path] * scale))

	# bigger text needs a taller dialogue box, it grows upwards from the bottom
	$DialogueScreen/Panel.offset_top = 256.0 - 26.0 * int(State.settings["text_size"])

	var colour_mode := int(State.settings["colour_mode"])
	colour_filter.visible = colour_mode > 0
	(colour_filter.material as ShaderMaterial).set_shader_parameter("mode", colour_mode)

# the check buttons have already flipped themselves by the time this runs,
# so just read them back into the settings
func toggle_setting(action: String) -> void:
	var content: Node = $SettingsScreen/Panel/Content
	State.settings["muted"] = content.get_node("Mute").button_pressed
	State.settings["shake"] = content.get_node("Shake").button_pressed
	State.settings["reduced_flash"] = content.get_node("Flash").button_pressed
	State.settings["guide"] = content.get_node("Guide").button_pressed
	State.apply_settings()

# the ingredient's slot in the top bar pops when it's picked up, so your eye
# goes to the bar and you can see how many are left
func pulse_slot(id: String) -> void:
	var index := State.ITEMS.find(id)
	if index == -1:
		return
	var icon := $HUDOverlay/TopBar/Content/Ingredients.get_child(index) as TextureRect
	icon.pivot_offset = icon.size / 2.0
	icon.scale = Vector2(1.8, 1.8)
	var tween := icon.create_tween()
	tween.tween_property(icon, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func set_volume(value: float) -> void:
	State.settings["volume"] = value
	State.apply_settings()


func refresh_content() -> void:
	var player: ChefPlayer = chef()
	$HUDOverlay/TopBar/Content/Location/Region.text = REGION_NAMES[State.region_id]
	$HUDOverlay/TopBar/Content/Count.text = "INGREDIENTS   %d / %d" % [State.inventory.size(), State.ITEMS.size()]
	for i: int in range(quests.size()):
		var q: IngredientData = quests[i]
		var icon := $HUDOverlay/TopBar/Content/Ingredients.get_child(i) as TextureRect
		icon.texture = q.icon
		icon.modulate = Color.WHITE if q.stable_id in State.inventory else Color(0.4,0.47,0.45,1)
		($TitleScreen/Panel/Content/Ingredients.get_child(i) as TextureRect).texture = q.icon
	var target: Node2D = player.interaction.target if player != null else null
	$HUDOverlay/Prompt.visible = mode == "none" and is_instance_valid(target)
	if is_instance_valid(target):
		# the prompts all start with E, swap in whatever interact is really on
		$HUDOverlay/Prompt/Text.text = button_name("interact") + target.prompt().trim_prefix("E")
	# Save confirmation stays above pause, clear of its buttons.
	$Toast.visible = mode in ["none","pause"] and toast_timer > 0
	$Toast.position.y = 6 if mode == "pause" else 44
	$Toast/Text.text = toast
	$HUDOverlay/BottomBar/Text.text = controls_text()
	$DialogueScreen/Panel/Content/Speaker.text = dialogue_title.to_upper()
	$DialogueScreen/Panel/Content/Body.text = str(lines[line_index]) if line_index < lines.size() else ""
	$DialogueScreen/Panel/Content/Footer/Progress.text = "%d / %d" % [line_index+1,lines.size()]

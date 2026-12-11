extends SceneTree
# tests for the accessibility settings (text size, colour-blind mode, key
# remapping) and the chef's jump after the old wind code came out.
# same setup as the other test files. nothing here is saved to disk.
# run with: godot --headless --path . --fixed-fps 60 --script tests/test_settings.gd

var viewport: SubViewport
var state: Node
var game: Node2D
var hud: Control
var failed := false
var checks := 0
var saved_settings: Dictionary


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


func key(code: int, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	viewport.push_input(event, true)
	await frames(2)


func test_text_size() -> void:
	var body: RichTextLabel = hud.get_node("DialogueScreen/Panel/Content/Body")
	var toast: Label = hud.get_node("Toast/Text")
	var normal_body := body.get_theme_font_size("normal_font_size")
	var normal_toast := toast.get_theme_font_size("font_size")
	hud.perform("text_size")
	expect(state.settings["text_size"] == 1 and hud.get_node("SettingsScreen/Panel/Content/TextSize").text == "Text size: Large", "the text size button cycles to Large and says so")
	expect(body.get_theme_font_size("normal_font_size") > normal_body and toast.get_theme_font_size("font_size") > normal_toast, "dialogue and popups get bigger")
	hud.perform("text_size")
	hud.perform("text_size")
	expect(state.settings["text_size"] == 0 and body.get_theme_font_size("normal_font_size") == normal_body, "and it cycles back to normal")


func test_colour_mode() -> void:
	var filter: ColorRect = hud.colour_filter
	expect(not filter.visible, "the colour filter is off by default")
	hud.perform("colour")
	expect(filter.visible and (filter.material as ShaderMaterial).get_shader_parameter("mode") == 1, "one press turns on protanopia")
	expect(filter.get_parent().layer > 20, "the filter sits above the cutscene too")
	hud.perform("colour")
	hud.perform("colour")
	expect((filter.material as ShaderMaterial).get_shader_parameter("mode") == 3, "then deuteranopia and tritanopia")
	hud.perform("colour")
	expect(not filter.visible, "and back off")


func test_remapping() -> void:
	hud.set_mode("controls")
	await frames(2)
	var up_button: Button = hud.get_node("ControlsScreen/Panel/Content/Up/Key")
	expect(up_button.text == "W  /  Left stick", "the controls screen shows up on W")
	hud.perform("key:up")
	expect(up_button.text == "Press a key...", "picking up waits for a key")
	await key(KEY_K)
	expect(state.key_for("up") == KEY_K and up_button.text.begins_with("K "), "pressing K moves up to K")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_K
	expect(InputMap.event_is_action(k, "up"), "the InputMap uses the new key")

	# taking a key another action already has swaps them
	hud.perform("key:interact")
	await key(KEY_K)
	expect(state.key_for("interact") == KEY_K and state.key_for("up") == KEY_E, "taking up's key gives up the old interact key")

	hud.perform("key:down")
	await key(KEY_ESCAPE)
	expect(state.key_for("down") == KEY_S and hud.mode == "controls", "escape cancels without leaving the screen")

	hud.perform("keys_reset")
	expect(state.key_for("up") == KEY_W and state.key_for("interact") == KEY_E, "reset puts every key back")
	expect(not hud.has_node("ControlsScreen/Panel/Content/Jump") and not hud.has_node("ControlsScreen/Panel/Content/Dodge"), "the controls screen only lists movement and interact")
	hud.perform("controls_back")
	expect(hud.mode == "settings", "back goes to settings")


func test_pad() -> void:
	# every action has a controller button as well as its key
	for action: String in ["up", "down", "left", "right", "jump", "dodge", "attack", "interact", "reset", "undo", "pause"]:
		var found := false
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				found = true
		expect(found, action + " has a controller binding")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	expect(InputMap.event_is_action(stick, "left"), "left stick moves")
	state.using_pad = true
	expect(hud.controls_text().begins_with("Left stick"), "the controls strip switches to pad buttons")
	expect(hud.button_name("interact") == "RB", "and the interact prompt says RB")
	state.using_pad = false
	expect(hud.controls_text().begins_with("WASD"), "and back to keys")


func test_pause_menu() -> void:
	hud.set_mode("none")
	await frames(2)
	hud.set_mode("pause")
	await frames(2)
	var objective: String = hud.get_node("PauseScreen/Panel/Content/Objective").text
	var guide: String = hud.get_node("HUDOverlay/Guide/Objective").text
	expect(objective.begins_with("Now: ") and (guide == "" or guide in objective), "the pause menu shows the current objective")
	expect("Whack" in hud.get_node("PauseScreen/Panel/Content/Controls").text, "and the controls")
	# the strip only lists keys that do something where you are
	state.region_id = "village"
	expect(not "Reset" in hud.controls_text() and not "Undo" in hud.controls_text(), "no reset or undo in the village")
	state.region_id = "cave"
	expect("R Reset" in hud.controls_text() and not "Undo" in hud.controls_text(), "reset but no undo in the cave")
	state.region_id = "volcano"
	expect("R Reset" in hud.controls_text() and "Z Undo" in hud.controls_text(), "both in the volcano")
	expect(not "Jump" in hud.controls_text() and not "Dodge" in hud.controls_text(), "jump and dodge aren't advertised")
	state.region_id = "village"
	hud.set_mode("none")
	await frames(2)


# a spatula hit makes a dust puff and a short freeze that always wears off
func test_hit_feedback() -> void:
	var chef = game.chef
	var puffs: int = chef.get_parent().get_child_count()
	chef.impact(chef.global_position)
	expect(chef.get_parent().get_child_count() == puffs + 1, "a hit leaves a dust puff")
	expect(Engine.time_scale < 1.0, "and freezes for a moment")
	await frames(10)
	expect(Engine.time_scale == 1.0, "then the game carries on")
	state.settings["shake"] = false
	chef.impact(chef.global_position)
	expect(Engine.time_scale == 1.0, "no freeze with screen shake turned off")
	state.settings["shake"] = true
	await frames(30)
	expect(chef.get_parent().get_child_count() == puffs, "the puffs clean themselves up")
	expect(ResourceLoader.exists("res://assets/custom/volcano.wav"), "the volcano has its own music")


# the updraft code is gone, a normal hop should still work the same
func test_jump() -> void:
	hud.mode = "none"
	await frames(4)
	# untyped, the test script compiles before the autoloads exist
	var chef = game.chef
	expect(not "hovering" in chef and not chef.has_method("throw_rock"), "the old wind and stone code is gone from the chef")
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	expect(chef.height > 0, "space still makes the chef hop")
	await frames(60)
	expect(chef.height == 0.0, "and they land again")


func run_tests() -> void:
	state = root.get_node("State")
	state.save_enabled = false
	saved_settings = state.settings.duplicate(true)
	state.settings["text_size"] = 0
	state.settings["colour_mode"] = 0
	state.settings["keys"] = {}
	state.apply_keys()
	viewport = SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)
	state.reset()
	game = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(game)
	await frames(4)
	hud = game.get_node("HUD/Canvas")
	hud.apply_accessibility()
	hud.set_mode("settings")
	await frames(2)

	await test_text_size()
	await test_colour_mode()
	await test_remapping()
	await test_pad()
	await test_pause_menu()
	await test_hit_feedback()
	await test_jump()

	state.settings = saved_settings
	game.queue_free()
	await frames(2)
	print("Settings tests finished: %d checks, %s." % [checks, "FAILED" if failed else "all passed"])
	quit(1 if failed else 0)

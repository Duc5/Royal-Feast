extends CanvasLayer
# the end of level 5. the pepper going into the bag starts a short rumble
# (ari's earthquake from the cave), the screen fades out, then the story
# slideshow plays in its own scene (scenes/cutscenes/volcano_eruption.tscn).
# this script only picks the story lines and hands over to the ending.
# playtest change: there used to be a lava escape here after the eruption, it
# got cut so grabbing the pepper goes straight into the cutscene


signal finished

const CUTSCENE := preload("res://scenes/cutscenes/volcano_eruption.tscn")

@export var earthquake: Node2D

var playing: bool = false
var skipped: bool = false
var cutscene: VolcanoEruption

@onready var fade: ColorRect = $Fade
@onready var skip_hint: Label = $SkipHint


func _ready() -> void:
	fade.color.a = 0.0
	skip_hint.hide()

	# the pepper going into the bag is what sets it off
	State.changed.connect(check_trigger)


func check_trigger() -> void:

	if playing or State.flags.get("l5_erupted", false):
		return

	if "pepper" in State.inventory:
		# deferred so a continue that lands here has finished unlocking the
		# controls first, otherwise the chef could walk about during it
		playing = true
		play.call_deferred()


func play() -> void:
	playing = true
	skipped = false
	add_to_group("cutscene")
	State.controls_locked = true
	skip_hint.show()

	# a quick rumble, then fade out into the cutscene
	earthquake.start()
	await wait(1.6)
	await tween_alpha(fade, 1.0, 0.5)
	skip_hint.hide()

	cutscene = CUTSCENE.instantiate()
	cutscene.setup(story_lines(), story_pictures())
	add_child(cutscene)
	cutscene.play()
	await cutscene.finished
	end()


## every card in the cutscene in order. the middle depends on what you did:
## whether the stag lived, and whether you left any marks on the way up
func story_lines() -> Array:
	var level := get_tree().get_first_node_in_group("volcano")
	var lines: Array = State.story.get("eruption_cutscene", []).duplicate()
	lines += State.story.get("eruption_cutscene_killed" if State.flags.get("stag_killed", false) else "eruption_cutscene_spared", [])

	if level != null and level.mark_count() > 0:
		lines += level.lines_for("eruption_cutscene_marks")
	else:
		lines += State.story.get("eruption_cutscene_clean", [])

	lines += State.story.get("eruption_cutscene_end", ["The End"])
	return lines


## which backdrop goes behind each card from story_lines(): the waking for
## the first, the fury for the fire, the fall for what you did, the cooling
## for the feast, and plain black for "The End"
func story_pictures() -> Array:
	var pictures := [0, 1, 2, 2]
	var ending: Array = State.story.get("eruption_cutscene_end", ["The End"])

	for i in range(ending.size()):
		pictures.append(3 if i < ending.size() - 1 else -1)

	return pictures


# runs once the last card's gone. saves first so a continue after this never
# plays it again, then the HUD shows the ending screen
func end() -> void:
	State.set_flag("l5_erupted")
	State.save_game()

	cutscene.queue_free()
	cutscene = null
	remove_from_group("cutscene")
	playing = false
	fade.color.a = 0.0
	finished.emit()

	State.controls_locked = false
	State.ending_requested.emit()


func tween_alpha(rect: ColorRect, alpha: float, time: float) -> void:
	var tween := create_tween()
	tween.tween_property(rect, "color:a", alpha, time)
	await tween.finished


# like a timer but stops early if the player skips the rumble
func wait(seconds: float) -> void:
	var left := seconds

	while left > 0.0 and not skipped:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _unhandled_input(event: InputEvent) -> void:

	# once the cutscene's up it handles space itself
	if not playing or skipped or cutscene != null:
		return

	if event.is_action_pressed("jump") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()
		skipped = true

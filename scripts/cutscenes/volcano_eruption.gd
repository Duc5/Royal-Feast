class_name VolcanoEruption
extends CanvasLayer
# the ending cutscene after the pepper comes out of the forge. it's a
# slideshow: each story card sits over one of four volcano pictures from the
# Pyroclast pack (Firepious, free for games, licence in
# assets/level5/cutscene/pyroclast) and the picture drifts slowly while it's up.
# space skips the card you're on, so mashing it gets you to the end quickly.
# use_backdrops turns the pictures off and the cards go back to plain black


signal finished

# how long a card stays up if you don't press anything
const CARD_TIME := 4.0
# how far the picture drifts sideways while a card is up. the pictures are
# shown at 3x, which is 64px wider than the screen on each side, so this stays
# inside the picture
const DRIFT := 40.0

# the waking, the fury, the fall, the cooling, in that order
@export var backdrops: Array[Texture2D] = []
@export var use_backdrops: bool = true

# filled in by setup() before it starts, volcano_cutscene.gd picks the lines
# that fit what the player did with the stag and how many marks they left
var lines: Array = []
# which backdrop goes behind each card, -1 for plain black
var pictures: Array = []
var skip_part: bool = false
var running: bool = false
var drift: Tween

@onready var card_player: AnimationPlayer = $CardPlayer
@onready var card: Control = $Card
@onready var card_text: Label = $Card/Text
@onready var backdrop: Sprite2D = $Card/Backdrop
@onready var band: ColorRect = $Card/Band


func _ready() -> void:
	card.hide()

	if lines.is_empty():
		lines = State.story.get("eruption_cutscene_end", ["The End"])


## call before play(). lines is every story card in order, "The End" last,
## and story_pictures says which backdrop goes behind each one (-1 for none)
func setup(story_lines: Array, story_pictures: Array = []) -> void:
	lines = story_lines
	pictures = story_pictures


func play() -> void:
	running = true

	for i in range(lines.size()):
		await show_card(str(lines[i]), pictures[i] if i < pictures.size() else -1)

	running = false
	finished.emit()


func show_card(text: String, picture: int = -1) -> void:
	skip_part = false
	card_text.text = text

	# with a picture the text drops into the dark band at the bottom so the
	# volcano stays visible, without one it sits in the middle of the black
	var has_picture := use_backdrops and picture >= 0 and picture < backdrops.size()
	backdrop.visible = has_picture
	band.visible = has_picture

	if has_picture:
		backdrop.texture = backdrops[picture]
		# odd pictures drift left, even ones right, so it doesn't feel like
		# the same slide over and over
		var side := 1.0 if picture % 2 == 0 else -1.0
		backdrop.position.x = 320.0 - DRIFT / 2.0 * side

		if drift != null:
			drift.kill()
		drift = create_tween()
		drift.tween_property(backdrop, "position:x", 320.0 + DRIFT / 2.0 * side, CARD_TIME + 1.2)

	card_text.position.y = 260.0 if has_picture else 140.0
	card.show()
	card_player.play(&"card_in")
	await wait(CARD_TIME)

	card_player.play_backwards(&"card_in")
	await card_player.animation_finished
	card.hide()


# like a timer but space cuts it short
func wait(seconds: float) -> void:
	var left := seconds

	while left > 0.0 and not skip_part:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _unhandled_input(event: InputEvent) -> void:

	if not running:
		return

	var space: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE

	if space or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		skip_part = true

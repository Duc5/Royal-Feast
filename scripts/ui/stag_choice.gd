extends CanvasLayer
## The choice at the moonwell: "Swing the spatula" or "Lower the spatula".
## No timer. The cursor starts on Swing. Works with the mouse, A/D or the
## arrow keys to move, and E, Space or Enter to choose.

signal chosen(kill: bool)

@onready var root: Control = $Root
@onready var swing: Button = $Root/Panel/Content/Options/Swing
@onready var lower: Button = $Root/Panel/Content/Options/Lower

var is_open: bool = false


func _ready() -> void:
	root.visible = false
	swing.pressed.connect(choose.bind(true))
	lower.pressed.connect(choose.bind(false))
	# Show the selected option with a marker as well as the theme's focus style.
	swing.focus_entered.connect(mark_focus)
	lower.focus_entered.connect(mark_focus)


func mark_focus() -> void:
	swing.text = ("> " if swing.has_focus() else "") + "Swing the spatula"
	lower.text = ("> " if lower.has_focus() else "") + "Lower the spatula"


func open() -> void:
	is_open = true
	root.visible = true
	State.controls_locked = true
	swing.grab_focus()


func choose(kill: bool) -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	State.controls_locked = false
	State.input_grace_frames = 2
	chosen.emit(kill)


func _process(_delta: float) -> void:
	# Keep the world paused for as long as the choice is on screen.
	if is_open:
		State.controls_locked = true


func _input(event: InputEvent) -> void:
	if not is_open or (event is InputEventKey and event.echo):
		return
	if event.is_action_pressed("left") or event.is_action_pressed("ui_left"):
		swing.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("right") or event.is_action_pressed("ui_right"):
		lower.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		choose(lower.has_focus())

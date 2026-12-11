class_name LockedNotice
extends Area2D
# a little "hmm, that's shut" popup when the chef walks up to something that's
# locked. playtest: people walked up to the forge door, nothing happened and
# they didn't know if it was a wall or a door. whoever owns the door sets
# locked, this just watches for the chef and says the message


@export_multiline var message: String = "Hmm... seems to be locked."
@export var locked: bool = true

# so walking back and forth in front of it doesn't spam the same popup
const COOLDOWN := 4.0

var since_shown: float = COOLDOWN


func _ready() -> void:
	body_entered.connect(on_body_entered)


func _process(delta: float) -> void:
	since_shown += delta


func on_body_entered(body: Node2D) -> void:

	if not locked or not body.is_in_group("player") or since_shown < COOLDOWN:
		return

	since_shown = 0.0
	State.notified.emit(message)

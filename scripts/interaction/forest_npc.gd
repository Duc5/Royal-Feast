extends FeastInteractable
## Wren and the Moon Spirit in the Dark Forest. Their lines depend on how far
## the player has got (hints, the lit well, the choice), so the level script
## picks the story.json key and this node just asks for it.

## "wren" or "spirit"
@export var role: String = "wren"
# group the level script sits in, level 5 reuses this for flint ("volcano")
@export var level_group: String = "dark_forest"


func interact(_actor: Node2D) -> void:
	var level := get_tree().get_first_node_in_group(level_group)
	if level == null:
		State.talk(stable_id, display_name)
		return
	var key: String = level.dialogue_key(role)
	State.conversations[key] = true
	State.dialogue_requested.emit(display_name, level.lines_for(key))
	Sound.effect("talk")

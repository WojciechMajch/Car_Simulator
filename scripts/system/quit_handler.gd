class_name QuitHandler
extends Node
## Ends the game when the player presses Escape.
##
## The mouse is captured while walking and the window has no other way out, so the
## game owns its own quit key. This node reads one action and asks the scene tree
## to stop; it works the same whether the player is on foot or in a seat, because
## it never looks at who is being controlled.

const ACTION: StringName = &"quit_game"


func _ready() -> void:
	# A missing action would leave the running game with no way out, so it is
	# reported once at startup instead of failing silently on every key press.
	if not InputMap.has_action(ACTION):
		push_error("QuitHandler: input action '%s' is missing on %s." % [ACTION, name])


## Unhandled, so a control that consumes Escape first keeps it. Nothing does.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION):
		return

	get_viewport().set_input_as_handled()
	get_tree().quit()

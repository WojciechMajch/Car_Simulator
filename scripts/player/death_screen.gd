class_name DeathScreen
extends ColorRect
## Runs the monochrome impact, fade and respawn message overlay.

const MONOCHROME_DURATION: float = 2.0
const FADE_DURATION: float = 1.0
const MESSAGE_DURATION: float = 2.0

@onready var title_label: Label = get_node_or_null("TitleLabel") as Label
@onready var subtitle_label: Label = get_node_or_null("SubtitleLabel") as Label
@onready var world_environment: WorldEnvironment = get_node_or_null(
	"../../WorldEnvironment"
) as WorldEnvironment

var _original_adjustment_enabled: bool = false
var _original_saturation: float = 1.0


func _ready() -> void:
	visible = false
	color = Color.BLACK
	modulate.a = 0.0
	if title_label == null or subtitle_label == null:
		push_error("DeathScreen: TitleLabel and SubtitleLabel must be child nodes of %s." % name)
	if world_environment != null and world_environment.environment != null:
		_original_adjustment_enabled = world_environment.environment.adjustment_enabled
		_original_saturation = world_environment.environment.adjustment_saturation


func play_death_sequence() -> void:
	if title_label == null or subtitle_label == null:
		return

	visible = true
	modulate.a = 0.0
	title_label.visible = false
	subtitle_label.visible = false
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.adjustment_enabled = true
		world_environment.environment.adjustment_saturation = 0.0
	await get_tree().create_timer(MONOCHROME_DURATION).timeout

	var fade: Tween = create_tween()
	fade.tween_property(self, "modulate:a", 1.0, FADE_DURATION)
	await fade.finished

	title_label.visible = true
	subtitle_label.visible = true
	await get_tree().create_timer(MESSAGE_DURATION).timeout
	visible = false
	modulate.a = 0.0
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.adjustment_enabled = _original_adjustment_enabled
		world_environment.environment.adjustment_saturation = _original_saturation

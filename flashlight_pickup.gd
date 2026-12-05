@tool
extends Area2D

@export var icon: Texture2D:
	set(value):
		icon = value
		if is_node_ready():
			$Sprite2D.texture = value

func _ready():
	$Sprite2D.texture = icon
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.has_method("pick_up_flashlight"):
		body.pick_up_flashlight()
		queue_free()


@tool
extends Area2D

@export var item_name: String = "Harpoon"

@export var icon: Texture2D:
	set(value):
		icon = value
		if is_node_ready():
			$Sprite2D.texture = value

@export var held_texture: Texture2D

func _ready():
	$Sprite2D.texture = icon

	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.has_method("add_item"):
		if body.add_item(item_name, icon, held_texture):
			queue_free()

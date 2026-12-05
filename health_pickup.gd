
@tool
extends Area2D

@export var heal_amount: float = 25.0
@export var oxygen_amount: float = 0.0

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
	if body.is_in_group("player"):
		print("Health pickup touched!")
		print("Heal amount: ", heal_amount)
		print("Player health before: ", body.health)

		if heal_amount > 0:
			body.heal(body.max_health * (heal_amount / 100.0))

		if oxygen_amount > 0:
			body.refill_oxygen(oxygen_amount)

		print("Player health after: ", body.health)
		queue_free()

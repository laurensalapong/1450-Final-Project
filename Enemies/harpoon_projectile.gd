
extends Area2D

@export var speed: float = 500.0
@export var damage: float = 40.0
@export var lifetime: float = 1.5
@export var knockback_force: float = 250.0

var direction: Vector2 = Vector2.RIGHT
var life_timer: float = 0.0


func _ready():
	body_entered.connect(_on_body_entered)


func _physics_process(delta):
	# Move the harpoon forward
	global_position += direction * speed * delta

	# Track how long the projectile has existed
	life_timer += delta

	if life_timer >= lifetime:
		queue_free()


func _on_body_entered(body):
	# Damage an enemy if hit
	if body.is_in_group("enemies"):
		body.take_damage(
			damage,
			direction * knockback_force / 180.0
		)
	# Stops the harpoon when it hits an object

	queue_free()

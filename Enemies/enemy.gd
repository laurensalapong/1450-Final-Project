
extends CharacterBody2D

@export var wander_speed: float = 24.0
@export var chase_speed: float = 45.0
@export var detect_range: float = 80.0
@export var lose_range: float = 150.0
# added new shark behavior + animal behavior
@export var chase_on_sight: bool = false
@export var personal_radius_range: float = 35.0

# All animals become aggressive when attacked
var provoked: bool = false

@export var damage: float = 20.0

# Enemy health
@export var max_health: float = 100.0

# Floating animation
@export var bob_amount: float = 3.0
@export var bob_speed: float = 3.0
@export var move_bob_amount: float = 4.5
@export var move_bob_speed: float = 6.0

@onready var sprite = $EnemySprite
@onready var hit_area = $HitArea

var player = null
var chasing = false
var wander_dir = Vector2.ZERO
var wander_timer = 0.0

var bob_time = randf() * TAU
var current_bob_amount = 3.0
var current_bob_speed = 3.0
var sprite_start_y = 0.0

# Health
var health: float = 100.0
var health_bar: ProgressBar

# Knockback
var knockback_velocity = Vector2.ZERO
var knockback_friction = 500.0

# Damage animation
var damage_tween: Tween


func _ready():
	add_to_group("enemies")

	if sprite == null or hit_area == null:
		push_error("Enemy is missing EnemySprite or HitArea. Check the node names.")
		set_physics_process(false)
		return

	sprite_start_y = sprite.position.y
	current_bob_amount = bob_amount
	current_bob_speed = bob_speed

	player = get_tree().get_first_node_in_group("player")

	# Initialize health
	health = max_health


	# Create health bar
	health_bar = ProgressBar.new()
	health_bar.min_value = 0
	health_bar.max_value = max_health
	health_bar.value = health
	health_bar.show_percentage = false

	# Make the bar bigger
	health_bar.custom_minimum_size = Vector2(55, 8)
	health_bar.size = Vector2(55, 8)
	health_bar.position = Vector2(-27.5, -30)

	# Bright red fill
	var fill_style = StyleBoxFlat.new()
	fill_style.bg_color = Color("811515ff")
	fill_style.set_corner_radius_all(2)
	health_bar.add_theme_stylebox_override("fill", fill_style)

	# Dark background
	var background_style = StyleBoxFlat.new()
	background_style.bg_color = Color("#2B1115")
	background_style.border_color = Color("#8B4545")
	background_style.set_border_width_all(1)
	background_style.set_corner_radius_all(2)
	health_bar.add_theme_stylebox_override("background", background_style)

	# Keep the bar bright regardless of scene lighting
	var bar_material = CanvasItemMaterial.new()
	bar_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	health_bar.material = bar_material

	add_child(health_bar)


	pick_new_wander()


func _physics_process(delta):
	if player == null:
		return

	var dist = global_position.distance_to(player.global_position)

	if player.is_dead:
		chasing = false
	elif provoked:
		chasing = true
	elif chase_on_sight:
		if not chasing and dist < detect_range:
			chasing = true
		elif chasing and dist > lose_range:
			chasing = false
	else:
		if not chasing and dist < personal_radius_range:
			chasing = true
		elif chasing and dist > lose_range:
			chasing = false

	var desired_velocity = Vector2.ZERO

	# Chase player
	if chasing:
		var dir = (player.global_position - global_position).normalized()
		desired_velocity = dir * chase_speed

	# Wander around
	else:
		wander_timer -= delta

		if wander_timer <= 0:
			pick_new_wander()

		desired_velocity = wander_dir * wander_speed

	# Apply knockback
	velocity = desired_velocity + knockback_velocity

	knockback_velocity = knockback_velocity.move_toward(
		Vector2.ZERO,
		knockback_friction * delta
	)

	# Face movement direction
	if velocity.x != 0:
		sprite.flip_h = velocity.x < 0

	# Floating animation
	var moving = velocity.length() > 1.0

	var target_amount = move_bob_amount if moving else bob_amount
	var target_speed = move_bob_speed if moving else bob_speed

	if chasing:
		target_speed *= 1.4

	current_bob_amount = lerp(current_bob_amount, target_amount, 6.0 * delta)
	current_bob_speed = lerp(current_bob_speed, target_speed, 6.0 * delta)

	bob_time += delta * current_bob_speed

	sprite.position.y = sprite_start_y + sin(bob_time) * current_bob_amount

	sprite.rotation = lerp(
		sprite.rotation,
		sin(bob_time * 0.5) * 0.07 if moving else 0.0,
		6.0 * delta
	)

	move_and_slide()

	# Contact damage
	for body in hit_area.get_overlapping_bodies():
		if body.is_in_group("player"):
			body.take_damage(damage)


# Enemy takes damage
func take_damage(amount: float, knockback_direction: Vector2):
	if health <= 0:
		return
		# animals become aggresive after attacked
	provoked = true
	chasing = true
	health -= amount
	health = max(health, 0)

	# Update health bar
	health_bar.value = health

	# Flash red
	if damage_tween and damage_tween.is_running():
		damage_tween.kill()

	sprite.modulate = Color(1, 0.2, 0.2)

	damage_tween = create_tween()
	damage_tween.tween_property(
		sprite,
		"modulate",
		Color.WHITE,
		0.25
	)

	# Knockback
	knockback_velocity += knockback_direction * 180.0

	# Death
	if health <= 0:
		die()


# Enemy dies
func die():
	queue_free()


# Choose wandering direction
func pick_new_wander():
	wander_timer = randf_range(1.0, 3.0)

	if randf() < 0.3:
		wander_dir = Vector2.ZERO
	else:
		wander_dir = Vector2.from_angle(randf() * TAU)

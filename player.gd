
extends CharacterBody2D

const SPEED = 200.0
const BUBBLE = preload("res://bubble.tscn")
const HARPOON_PROJECTILE = preload("res://Enemies/harpoon_projectile.tscn")

@onready var animated_sprite = $AnimatedSprite2D
@onready var bubble_timer = $BubbleTimer
@onready var held_item = $HeldItem
@onready var player_light = $PlayerLight

@onready var oxygen_bar = get_tree().current_scene.get_node("HUD/OxygenBar")
@onready var health_bar = get_tree().current_scene.get_node("HUD/HealthBar")
@onready var game_over_label = get_tree().current_scene.get_node("HUD/GameOverLabel")
@onready var return_message = get_tree().current_scene.get_node("HUD/ReturnMessage")
@onready var inventory_grid = get_tree().current_scene.get_node("HUD/InventoryPanel/GridContainer")
@onready var ammo_label = get_tree().current_scene.get_node("HUD/AmmoLabel")

var idle_time = 0.0
var sprite_start_y = 0.0

# Damage animation
var damage_tween: Tween
var damage_offset_y = 0.0

# Health
var health = 100.0
var max_health = 100.0

# Oxygen
var oxygen = 100.0
var max_oxygen = 100.0
var oxygen_drain_rate = 0.75
var oxygen_damage_rate = 10.0

# Invincibility
var invulnerability_duration = 1.5
var invulnerability_timer = 0.0

# Inventory
var inventory = {}
var inventory_slots = []

# Currently equipped weapon
var current_weapon = ""

# Knife attack
var knife_damage = 25.0
var knife_cooldown = 0.45
var knife_cooldown_timer = 0.0
var knife_tween: Tween

# Harpoon
var harpoon_ammo: int = 10
var max_harpoon_ammo: int = 10
var harpoon_damage: float = 40.0

# Held weapon size
const HELD_ITEM_SCALE = Vector2(0.8, 0.8)

# Light
var has_flashlight = false
const LIGHT_SCALE_DEFAULT = 0.5
const LIGHT_ENERGY_DEFAULT = 0.8
const LIGHT_SCALE_FLASHLIGHT = 1.7
const LIGHT_ENERGY_FLASHLIGHT = 1.3

# Game state
var is_dead = false


func _ready():
	add_to_group("player")
	sprite_start_y = animated_sprite.position.y

	bubble_timer.timeout.connect(_on_bubble_timer_timeout)

	# Held item
	held_item.visible = false
	held_item.z_index = 2
	held_item.show_behind_parent = false
	held_item.scale = HELD_ITEM_SCALE
	held_item.position = Vector2(20, 3)
	held_item.flip_h = false

	# Light
	player_light.texture_scale = LIGHT_SCALE_DEFAULT
	player_light.energy = LIGHT_ENERGY_DEFAULT

	# Health bar
	health_bar.min_value = 0
	health_bar.max_value = max_health
	health_bar.value = health

	# Oxygen bar
	oxygen_bar.min_value = 0
	oxygen_bar.max_value = max_oxygen
	oxygen_bar.value = oxygen

	# Game over
	game_over_label.text = "GAME OVER"
	game_over_label.visible = false

	# Ammo display
	ammo_label.visible = false
	update_ammo_display()

	# Inventory slots
	for slot in inventory_grid.get_children():
		inventory_slots.append(slot)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return

	# Four-directional movement
	var direction = Input.get_vector(
		"ui_left",
		"ui_right",
		"ui_up",
		"ui_down"
	)

	velocity = direction * SPEED

	# Face toward mouse
	animated_sprite.flip_h = get_global_mouse_position().x < global_position.x

	# Held weapon position
	if animated_sprite.flip_h:
		held_item.position.x = -18
	else:
		held_item.position.x = 20

	held_item.position.y = 3

	# Different flipping for each weapon
	if current_weapon == "Knife":
		held_item.flip_h = not animated_sprite.flip_h
	elif current_weapon == "Harpoon":
		held_item.flip_h = animated_sprite.flip_h

	# Walking animation
	if direction != Vector2.ZERO:
		animated_sprite.play("new_animation")
	else:
		animated_sprite.stop()
		animated_sprite.frame = 0

	# Underwater bobbing
	idle_time += delta
	var bob_offset = sin(idle_time * 4.0) * 2.0

	animated_sprite.position.y = (
		sprite_start_y
		+ bob_offset
		+ damage_offset_y
	)

	# Oxygen
	drain_oxygen(delta)

	if oxygen <= 0:
		health -= oxygen_damage_rate * delta
		health = max(health, 0)
		update_health_bar()

		if health <= 0:
			die()

	oxygen_bar.value = oxygen

	move_and_slide()


func _process(delta: float) -> void:
	# Knife cooldown
	if knife_cooldown_timer > 0:
		knife_cooldown_timer -= delta

	# Invulnerability flashing
	if invulnerability_timer > 0:
		invulnerability_timer -= delta
		animated_sprite.visible = int(invulnerability_timer * 10.0) % 2 == 0
	else:
		animated_sprite.visible = true


# Updated Input that regristrers keyboard
func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return

	# Keyboard controls
	if event is InputEventKey and event.pressed and not event.echo:

		# Test damage
		if event.keycode == KEY_H:
			take_damage(20)

		# Switch to knife
		elif event.keycode == KEY_1:
			switch_weapon("Knife")

		# Switch to harpoon
		elif event.keycode == KEY_2:
			switch_weapon("Harpoon")

	# Mouse controls - outside the keyboard condition
	if event.is_action_pressed("shoot"):
		if current_weapon == "Knife":
			knife_attack()
		elif current_weapon == "Harpoon":
			fire_harpoon()


# Weapon switching
func switch_weapon(item_name: String):
	if not inventory.has(item_name):
		return

	var weapon_texture = inventory[item_name]["held_texture"]

	if weapon_texture == null:
		return

	current_weapon = item_name
	held_item.rotation_degrees = 0
	equip_item(weapon_texture)

	# Show ammo only when harpoon is equipped
	ammo_label.visible = current_weapon == "Harpoon"
	update_ammo_display()


# Knife attack
func knife_attack():
	if knife_cooldown_timer > 0:
		return

	knife_cooldown_timer = knife_cooldown

	# Determine facing direction
	var attack_direction = Vector2.RIGHT

	if animated_sprite.flip_h:
		attack_direction = Vector2.LEFT

	# Animate knife swing
	if knife_tween and knife_tween.is_running():
		knife_tween.kill()

	held_item.rotation_degrees = 0

	var swing_angle = -75.0 if not animated_sprite.flip_h else 75.0

	knife_tween = create_tween()

	knife_tween.tween_property(
		held_item,
		"rotation_degrees",
		swing_angle,
		0.10
	)

	knife_tween.tween_property(
		held_item,
		"rotation_degrees",
		0.0,
		0.15
	)

	# Find enemies in front of player
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue

		var difference = enemy.global_position - global_position
		var distance = difference.length()

		if distance > 90 or distance == 0:
			continue

		var direction_to_enemy = difference.normalized()

		# Only hit enemies in front
		if direction_to_enemy.dot(attack_direction) < 0.3:
			continue

		# Deal damage and knockback
		if enemy.has_method("take_damage"):
			enemy.take_damage(knife_damage, attack_direction)


# Harpoon attack
func fire_harpoon():
	if harpoon_ammo <= 0:
		return

	# Use one shot
	harpoon_ammo -= 1
	update_ammo_display()

	# Updated shooting mechanics
	var direction: Vector2 = (
		get_global_mouse_position() - global_position
	).normalized()

	# Create projectile
	var projectile = HARPOON_PROJECTILE.instantiate()

	get_tree().current_scene.add_child(projectile)

	projectile.direction = direction
	projectile.damage = harpoon_damage
	projectile.global_position = global_position + direction * 25

	# rotates the harpoon based of direction its traveling
	projectile.rotation = direction.angle()
# Update ammo display
func update_ammo_display():
	ammo_label.text = "AMMO %d/%d" % [
		harpoon_ammo,
		max_harpoon_ammo
	]


# Flashlight pickup
func pick_up_flashlight():
	if has_flashlight:
		return

	has_flashlight = true

	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(player_light, "texture_scale", LIGHT_SCALE_FLASHLIGHT, 0.6)
	tween.tween_property(player_light, "energy", LIGHT_ENERGY_FLASHLIGHT, 0.6)


# Bubbles
func _on_bubble_timer_timeout():
	if is_dead:
		return

	var bubble = BUBBLE.instantiate()
	get_tree().current_scene.add_child(bubble)
	bubble.global_position = global_position + Vector2(-10, -5)


# Damage
func take_damage(amount: float = 20.0):
	if is_dead or invulnerability_timer > 0:
		return

	health -= amount
	health = max(health, 0)

	update_health_bar()
	play_damage()

	invulnerability_timer = invulnerability_duration

	if health <= 0:
		die()


func update_health_bar():
	health_bar.value = health


# Damage animation
func play_damage():
	if damage_tween and damage_tween.is_running():
		damage_tween.kill()

	animated_sprite.modulate = Color(1, 0.2, 0.2)

	damage_tween = create_tween()
	damage_tween.tween_property(
		animated_sprite,
		"modulate",
		Color.WHITE,
		0.3
	)

	damage_tween.tween_property(
		self,
		"damage_offset_y",
		-5.0,
		0.1
	)

	damage_tween.tween_property(
		self,
		"damage_offset_y",
		0.0,
		0.15
	)


# Oxygen
func drain_oxygen(delta):
	oxygen -= oxygen_drain_rate * delta
	oxygen = max(oxygen, 0)


func refill_oxygen(amount: float):
	if is_dead:
		return

	oxygen += amount
	oxygen = min(oxygen, max_oxygen)
	oxygen_bar.value = oxygen


# Healing
func heal(amount: float):
	if is_dead:
		return

	health += amount
	health = min(health, max_health)
	update_health_bar()


# Inventory
func add_item(
	item_name: String,
	icon: Texture2D = null,
	held_texture: Texture2D = null
) -> bool:
	if is_dead:
		return false

	if inventory.has(item_name):
		return false

	if inventory.size() >= inventory_slots.size():
		print("Inventory is full!")
		return false

	inventory[item_name] = {
		"icon": icon,
		"held_texture": held_texture
	}

	update_inventory_display()

	# Automatically equip newly collected weapon
	if held_texture != null:
		equip_item(held_texture)
		current_weapon = item_name

		ammo_label.visible = current_weapon == "Harpoon"
		update_ammo_display()

	return true


func remove_item(item_name: String):
	if not inventory.has(item_name):
		return

	inventory.erase(item_name)
	update_inventory_display()

	if current_weapon == item_name:
		current_weapon = ""
		unequip_item()
		ammo_label.visible = false


func update_inventory_display():
	for slot in inventory_slots:
		for child in slot.get_children():
			child.queue_free()

	var index = 0

	for item_name in inventory:
		if index >= inventory_slots.size():
			break

		var icon = inventory[item_name]["icon"]

		if icon != null:
			var texture_rect = TextureRect.new()
			texture_rect.texture = icon
			texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			inventory_slots[index].add_child(texture_rect)

		index += 1


# Equip held item
func equip_item(item_texture: Texture2D):
	if item_texture == null:
		return

	held_item.texture = item_texture
	held_item.scale = HELD_ITEM_SCALE
	held_item.visible = true


func unequip_item():
	held_item.texture = null
	held_item.visible = false
	held_item.rotation_degrees = 0


# Death
func die():
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO

	bubble_timer.stop()

	animated_sprite.visible = true
	animated_sprite.modulate = Color.WHITE
	animated_sprite.stop()

	held_item.visible = false
	ammo_label.visible = false

	# Hide the return-to-door message when the player dies
	return_message.visible = false

	game_over_label.visible = true

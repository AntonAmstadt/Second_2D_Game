extends CharacterBody2D

enum State { NORMAL, LAND, ATTACK, AIR_ATTACK, THROW, HIT }

const SPEED = 180.0
const JUMP_VELOCITY = -400.0
const CLIMB_SPEED = 120.0
const AIR_ATTACK_BOOST = -250.0
const KNOCKBACK = Vector2(150, -150)
const HIT_FRAME = 1

@export var sword_projectile_scene: PackedScene = preload("res://scenes/sword_projectile.tscn")
@export var max_health := 3
@export var combo_window := 0.5

var facing := 1
var ladders_touching := 0
var is_climbing := false
var state := State.NORMAL
var combo_step := 0
var combo_timer := 0.0
var combo_in_air := false
var attack_queued := false
var can_air_attack := true
var health := 0
var hit_bodies: Array[Node2D] = []

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var sword_release_point: Marker2D = $SwordReleasePoint
@onready var shoot_cooldown: Timer = $ShootCooldown
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var air_attack_hitbox: Area2D = $AirAttackHitbox


func _ready() -> void:
	health = max_health
	add_to_group("player")
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)


func _physics_process(delta: float) -> void:
	var dir_x := Input.get_axis("move_left", "move_right")
	var dir_y := Input.get_axis("move_up", "move_down")
	var was_on_floor := is_on_floor()

	if ladders_touching > 0 and dir_y != 0 and can_act():
		is_climbing = true
	if ladders_touching == 0:
		is_climbing = false

	if is_climbing:
		velocity.y = dir_y * CLIMB_SPEED
	elif not is_on_floor():
		velocity += get_gravity() * delta

	if combo_timer > 0:
		combo_timer -= delta
		if combo_timer <= 0:
			combo_step = 0

	if state == State.LAND and dir_x != 0:
		state = State.NORMAL

	if state == State.HIT:
		velocity.x = move_toward(velocity.x, 0, SPEED * delta)
	else:
		move_horizontal(dir_x)

	if Input.is_action_just_pressed("jump") and can_act() and (is_on_floor() or is_climbing):
		velocity.y = JUMP_VELOCITY
		is_climbing = false
		state = State.NORMAL
		reset_combo()
	if Input.is_action_just_pressed("attack"):
		attack()
	if Input.is_action_just_pressed("throw"):
		throw_sword()

	move_and_slide()

	if sprite.frame >= HIT_FRAME:
		if state == State.ATTACK:
			damage_enemies(attack_hitbox)
		elif state == State.AIR_ATTACK:
			damage_enemies(air_attack_hitbox)

	if is_on_floor() and not was_on_floor:
		land()
	update_animation()


func can_act() -> bool:
	return state == State.NORMAL or state == State.LAND


func move_horizontal(dir_x: float) -> void:
	if dir_x != 0:
		velocity.x = dir_x * SPEED
		facing = 1 if dir_x > 0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)


func start_action(new_state: State, animation: StringName) -> void:
	state = new_state
	attack_queued = false
	hit_bodies.clear()
	sprite.play(animation)


func attack() -> void:
	if state == State.ATTACK or state == State.AIR_ATTACK:
		attack_queued = true
	elif can_act() and not is_climbing:
		next_attack()


func next_attack() -> void:
	var in_air := not is_on_floor()
	if in_air != combo_in_air:
		combo_step = 0
	combo_in_air = in_air
	combo_timer = 0.0

	if not in_air:
		combo_step = combo_step % 3 + 1
		start_action(State.ATTACK, "attack%d" % combo_step)
	elif combo_step < 2 and (combo_step > 0 or can_air_attack):
		combo_step += 1
		can_air_attack = false
		velocity.y = AIR_ATTACK_BOOST
		start_action(State.AIR_ATTACK, "air_attack%d" % combo_step)


func throw_sword() -> void:
	if not can_act() or is_climbing or not shoot_cooldown.is_stopped():
		return
	shoot_cooldown.start()
	start_action(State.THROW, "throw_sword")


func reset_combo() -> void:
	combo_step = 0
	combo_timer = 0.0
	attack_queued = false
	can_air_attack = true


func land() -> void:
	reset_combo()
	if not is_climbing and (state == State.NORMAL or state == State.AIR_ATTACK):
		start_action(State.LAND, "ground")


func _on_animation_finished() -> void:
	var was_attacking := state == State.ATTACK or state == State.AIR_ATTACK
	state = State.NORMAL
	if was_attacking:
		combo_timer = combo_window
		if attack_queued:
			next_attack()


func _on_frame_changed() -> void:
	if state == State.THROW and sprite.frame == HIT_FRAME:
		spawn_sword()


func damage_enemies(hitbox: Area2D) -> void:
	for body in hitbox.get_overlapping_bodies():
		if body != self and body not in hit_bodies and body.has_method("hit"):
			hit_bodies.append(body)
			body.hit()


func spawn_sword() -> void:
	var sword_projectile = sword_projectile_scene.instantiate()
	sword_projectile.direction = Vector2(facing, 0)
	sword_projectile.shooter = self
	sword_projectile.global_position = sword_release_point.global_position
	get_tree().current_scene.add_child(sword_projectile)


func update_animation() -> void:
	sprite.flip_h = facing < 0
	sword_release_point.position.x = abs(sword_release_point.position.x) * facing
	attack_hitbox.scale.x = abs(attack_hitbox.scale.x) * facing
	air_attack_hitbox.scale.x = abs(air_attack_hitbox.scale.x) * facing

	if state != State.NORMAL:
		return
	if is_climbing:
		sprite.play("idle")
	elif not is_on_floor():
		sprite.play("jump" if velocity.y < 0 else "fall")
	elif velocity.x != 0:
		sprite.play("run")
	else:
		sprite.play("idle")


func enter_ladder() -> void:
	ladders_touching += 1


func exit_ladder() -> void:
	ladders_touching -= 1


func hit() -> void:
	if state == State.HIT:
		return
	health -= 1
	if health <= 0:
		get_tree().reload_current_scene.call_deferred()
		return
	is_climbing = false
	reset_combo()
	velocity = Vector2(-facing * KNOCKBACK.x, KNOCKBACK.y)
	start_action(State.HIT, "hit")

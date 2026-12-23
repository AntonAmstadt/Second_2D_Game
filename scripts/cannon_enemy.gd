extends CharacterBody2D

enum State { IDLE, FIRING, HIT, DESTROYED }

@export var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")
@export var max_health := 4
@export var fire_frame := 2
@export var art_faces_left := true

var target: Node2D = null
var state := State.IDLE
var health := 0
var facing := -1
var spawn_offset_x := 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_zone: Area2D = $DetectionZone
@onready var shoot_timer: Timer = $ShootTimer
@onready var bullet_spawn_point: Marker2D = $BulletSpawnPoint


func _ready() -> void:
	health = max_health
	facing = -1 if art_faces_left else 1
	spawn_offset_x = abs(bullet_spawn_point.position.x)
	detection_zone.body_entered.connect(_on_detection_zone_body_entered)
	detection_zone.body_exited.connect(_on_detection_zone_body_exited)
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.play("idle")


func _physics_process(_delta: float) -> void:
	if target and state == State.IDLE:
		facing = -1 if target.global_position.x < global_position.x else 1
	sprite.flip_h = (facing > 0) == art_faces_left
	bullet_spawn_point.position.x = spawn_offset_x * facing


func _on_detection_zone_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		target = body
		shoot_timer.start()


func _on_detection_zone_body_exited(body: Node2D) -> void:
	if body == target:
		target = null
		shoot_timer.stop()


func _on_shoot_timer_timeout() -> void:
	if target and state == State.IDLE:
		state = State.FIRING
		sprite.play("fire_bullet")


func _on_frame_changed() -> void:
	if state == State.FIRING and sprite.frame == fire_frame:
		fire()


func fire() -> void:
	var bullet = bullet_scene.instantiate()
	bullet.direction = Vector2(facing, 0)
	bullet.shooter = self
	bullet.global_position = bullet_spawn_point.global_position
	get_tree().current_scene.add_child(bullet)


func _on_animation_finished() -> void:
	if state == State.DESTROYED:
		queue_free()
	else:
		state = State.IDLE
		sprite.play("idle")


func hit() -> void:
	if state == State.DESTROYED:
		return
	health -= 1
	if health > 0:
		state = State.HIT
		sprite.play("hit")
		return
	state = State.DESTROYED
	shoot_timer.stop()
	set_deferred("collision_layer", 0)
	detection_zone.set_deferred("monitoring", false)
	sprite.play("destroyed")

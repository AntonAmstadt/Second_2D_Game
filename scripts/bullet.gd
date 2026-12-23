extends Area2D
#bullet fired by enemy. plays idle while flying, plays explosion if it hits player or game world (layer 1)

@export var speed := 150.0
@export var lifetime := 5.0

var direction := Vector2.LEFT
var shooter: Node2D
var exploded := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	body_entered.connect(_on_body_entered)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	if not exploded:
		position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if exploded or body == shooter:
		return
	if body.has_method("hit"):
		body.hit()
	exploded = true
	set_deferred("monitoring", false)
	sprite.play("explosion")


func _on_animation_finished() -> void:
	if exploded:
		queue_free()

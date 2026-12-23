extends Area2D

@export var speed := 400.0
@export var lifetime := 3.0

var direction := Vector2.RIGHT
var shooter: Node2D


func _ready() -> void:
	rotation = direction.angle()
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if body == shooter:
		return
	if body.has_method("hit"):
		body.hit()
	queue_free()

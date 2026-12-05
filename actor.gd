extends CharacterBody2D
var hp: int = 100
var max_hp: int = 100
var heading := Vector2.DOWN
var walking := false
var phase := 0.0
var enemy := false
var home := Vector2.ZERO
var attack_wait := 0.0
var state := "idle"
var spawn_index := -1
func setup(is_enemy: bool) -> void:
	enemy = is_enemy
	max_hp = 60 if enemy else 100
	hp = max_hp
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4 if enemy else 1
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)
func travel(direction: Vector2, speed: float, delta: float) -> void:
	if direction.length_squared() > 0.001:
		heading = direction.normalized()
	velocity = direction.limit_length() * speed
	move_and_slide()
	walking = get_position_delta().length_squared() > 0.01
	if walking:
		phase += delta * 12.0
	queue_redraw()
func _draw() -> void:
	var bob: float = sin(phase) * 2.0 if walking else 0.0
	draw_set_transform(Vector2(0,bob))
	draw_circle(Vector2(0,0), 15, Color(0,0,0,0.35))
	if enemy:
		draw_colored_polygon(PackedVector2Array([Vector2(-18,-6),Vector2(-13,-22),Vector2(10,-19),Vector2(22,-10),Vector2(13,1),Vector2(-12,1)]),Color("82634e"))
		draw_circle(heading*12+Vector2(0,-12),8,Color("b59876"))
		draw_circle(heading*15+Vector2(0,-14),2,Color("ef5147"))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-13,-3),Vector2(-9,-28),Vector2(9,-28),Vector2(15,-3)]),Color("416b83"))
		draw_circle(Vector2(0,-31),9,Color("e0bd91"))
		draw_line(Vector2(8,-18),Vector2(8,-18)+heading*26,Color("dce5ea"),4)
		draw_circle(Vector2(0,-31)+heading*4,2,Color("332d2c"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-20,-48,40,5),Color("231e1b"))
	draw_rect(Rect2(-19,-47,38*float(hp)/max_hp,3),Color("d44f4f") if enemy else Color("63c778"))

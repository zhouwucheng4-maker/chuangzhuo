extends CharacterBody2D
var hp: int = 100
var max_hp: int = 100
var heading := Vector2.DOWN
var walking := false
var phase := 0.0
var swing := 0.0
var rank := 0
var hit_flash := 0.0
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
	collision_mask = 2 | (1 | 4)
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
	swing=maxf(0,swing-delta)
	hit_flash=maxf(0,hit_flash-delta)
	modulate=Color(1.5,0.75,0.75) if hit_flash>0 else Color.WHITE
	queue_redraw()
func _draw() -> void:
	var stride: float = sin(phase)*5.0 if walking else 0.0
	var direction:=Vector2.from_angle(roundf(heading.angle()/(PI/4))*(PI/4))
	var face: float = 1.0 if direction.x >= 0 else -1.0
	var back:=direction.y < -0.5
	var side:=absf(direction.x)>0.5
	var lunge:=sin(swing/0.24*PI)*8.0
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.43))
	draw_circle(Vector2.ZERO,22,Color(0,0,0,0.32))
	draw_set_transform(Vector2.ZERO)
	if enemy:
		var aura: Color = Color("e9b969") if rank==1 else Color("d25c50")
		if rank>0: draw_arc(Vector2(0,-4),29 if rank==2 else 22,0,TAU,40,aura,3,true)
		if rank>0: draw_string(ThemeDB.fallback_font,Vector2(-32,-74),"妖狼王" if rank==2 else "精英妖狼",HORIZONTAL_ALIGNMENT_LEFT,-1,14,aura)
		draw_set_transform(Vector2.ZERO,0,Vector2(face,1))
		for i in range(4):
			var x: float = -16.0+i*10
			draw_line(Vector2(x,-13),Vector2(x+stride*(1 if i%2==0 else -1),1),Color("403c36"),5,true)
		draw_line(Vector2(-20,-17),Vector2(-31,-27),Color("766b60"),7,true)
		draw_set_transform(Vector2(0,-18),0,Vector2(1,0.65))
		draw_circle(Vector2.ZERO,23,Color("514f49"))
		draw_circle(Vector2(0,-4),20,Color("8c8170"))
		draw_set_transform(Vector2.ZERO,0,Vector2(face,1))
		draw_colored_polygon(PackedVector2Array([Vector2(13,-23),Vector2(14,-40),Vector2(22,-29),Vector2(30,-39),Vector2(32,-19),Vector2(42,-13),Vector2(25,-9)]),Color("9b9180"))
		draw_circle(Vector2(29,-23),2.5,Color("ff6550"))
		draw_circle(Vector2(39,-14),3,Color("282b2b"))
	else:
		draw_line(Vector2(-7,-15),Vector2(-8+stride,0),Color("272d37"),7,true)
		draw_line(Vector2(7,-15),Vector2(8-stride,0),Color("272d37"),7,true)
		draw_colored_polygon(PackedVector2Array([Vector2(-12,-35),Vector2(11,-35),Vector2(21,-4),Vector2(0,-10),Vector2(-19,-3)]),Color("243b51"))
		draw_colored_polygon(PackedVector2Array([Vector2(-10,-34),Vector2(10,-34),Vector2(12,-17),Vector2(-12,-17)]),Color("638da0"))
		draw_line(Vector2(-11,-34),Vector2(9,-19),Color("d5c392"),3,true)
		draw_line(Vector2(-12,-17),Vector2(12,-17),Color("b69b63"),4,true)
		draw_circle(Vector2(direction.x*3,-43),10,Color("292a31") if back else Color("dcb18a"))
		if not back:
			draw_circle(Vector2(direction.x*5-3,-43),1.5,Color("302824"))
			if not side: draw_circle(Vector2(3,-43),1.5,Color("302824"))
		draw_arc(Vector2(0,-44),10,PI,TAU,20,Color("292a31"),7,true)
		draw_circle(Vector2(-3,-54),5,Color("292a31"))
		var hand:=Vector2(12*face,-24)
		var tip:=hand+Vector2(direction.x*(29+lunge),direction.y*(20+lunge)-9)
		if swing>0: draw_arc(hand,32,direction.angle()-0.9,direction.angle()+0.9,18,Color(0.8,0.9,1,0.55),4,true)
		draw_line(hand,tip,Color("303c4b"),7,true)
		draw_line(hand,tip,Color("dceef5"),4,true)
		draw_line(hand+Vector2(-4,-3),hand+Vector2(4,3),Color("bba16d"),5,true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-22,-65,44,6),Color("22232b"))
	draw_rect(Rect2(-21,-64,42*float(hp)/max_hp,4),Color("ce514c") if enemy else Color("73c69d"))

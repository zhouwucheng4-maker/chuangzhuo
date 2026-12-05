extends Node2D
const Actor = preload("res://actor.gd")
const SAVE = "user://starpath.json"
const SIZE = Vector2(1800,1100)
const ITEMS = {"stone":["灵石",999],"core":["妖兽内丹",99],"sword":["破损铁剑",1],"pill":["回春丹",99],"green":["青锋剑",1],"blue":["玄铁剑",1],"purple":["紫霄剑",1],"orange":["赤阳剑",1],"red":["星陨剑",1]}
var hero
var mobs: Array = []
var spawn_times: Array = []
var homes: Array[Vector2] = []
var ground: Array = []
var bag: Dictionary = {"pill":3}
var obstacles: Array[Rect2] = []
var bolts: Array = []
var flashes: Array = []
var floating: Array = []
var scenery: Array = []
var joystick: Control
var audio: AudioStreamPlayer
var tones: Dictionary = {}
var cd := 0.0
var skill_cd := 0.0
var autosave := 0.0
var kills := 0
var xp := 0
var level := 1
var quest := 0
var equipped := false
var weapon_rank := 0
var enhancement := 0
var boss_kills := 0
var auto_attack := false
var skill_button: Button
var auto_button: Button
var forge_button: Button
var quality_button: Button
var breakthrough_button: Button
var music: AudioStreamPlayer
const QUALITIES = ["白","绿","蓝","紫","橙","红"]
const WEAPONS = ["破损铁剑","青锋剑","玄铁剑","紫霄剑","赤阳剑","星陨剑"]
var quest_kill_base := 0
var last_pickup := 0.0
var equipment_button: Button
var inventory_grid: GridContainer
var touch_id := -1
var stick := Vector2.ZERO
var stick_origin := Vector2.ZERO
var hud: Label
var notice: Label
var inventory: PanelContainer
var inventory_text: Label
var save_button: Button
var pending: Array[Callable] = []
var touch_buttons: Array = []
var close_button: Button
var message_time := 0.0
var dead := false
var world: Node2D
var terrain: Node2D
var ui: CanvasLayer
func _ready() -> void:
	terrain=Node2D.new()
	add_child(terrain)
	terrain.draw.connect(draw_terrain)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	for i in range(10):
		homes.append(Vector2(430+(i%5)*270,260+int(i/5)*460))
		if i==9: homes[i]=Vector2(1550,890)
		mobs.append(null)
		spawn_times.append(0.0)
	for r in [Rect2(0,-32,1800,32),Rect2(0,1100,1800,32),Rect2(-32,0,32,1100),Rect2(1800,0,32,1100),Rect2(620,420,170,90),Rect2(1150,550,150,115),Rect2(300,680,100,125)]:
		obstacles.append(r)
		var body := StaticBody2D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		body.position = r.get_center()
		var s := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = r.size
		s.shape = shape
		body.add_child(s)
		world.add_child(body)
	hero = Actor.new()
	hero.setup(false)
	hero.position = Vector2(200,250)
	world.add_child(hero)
	var camera := Camera2D.new()
	camera.limit_left=0
	camera.limit_top=0
	camera.limit_right=int(SIZE.x)
	camera.limit_bottom=int(SIZE.y)
	camera.position_smoothing_enabled=true
	hero.add_child(camera)
	var rng:=RandomNumberGenerator.new()
	rng.seed=38291
	for i in range(760):
		var p:=Vector2(rng.randf_range(20,1780),rng.randf_range(20,1080))
		if p.y>205 and p.y<310: continue
		scenery.append([p,rng.randi_range(0,3),rng.randf_range(0.7,1.4)])
	camera.zoom=Vector2(1.12,1.12)
	audio=AudioStreamPlayer.new()
	add_child(audio)
	tones["hit"]=make_tone(145,0.12)
	tones["skill"]=make_tone(460,0.24)
	tones["loot"]=make_tone(720,0.12)
	music=AudioStreamPlayer.new()
	add_child(music)
	music.volume_db=-24
	music.stream=make_music()
	music.play()
	make_ui()
	load_game()
	for i in range(homes.size()):
		if spawn_times[i] <= 0.0: spawn(i)
	refresh()
func spawn(i: int) -> void:
	var m = Actor.new()
	m.setup(true)
	m.position=homes[i]
	m.home=homes[i]
	m.spawn_index=i
	m.rank=2 if i==9 else (1 if i==4 or i==8 else 0)
	m.max_hp=280 if m.rank==2 else (125 if m.rank==1 else 60)
	m.hp=m.max_hp
	world.add_child(m)
	mobs[i]=m
func make_music() -> AudioStreamWAV:
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=22050
	var count:=22050*8
	var samples:=PackedByteArray()
	samples.resize(count*2)
	var notes: Array[float]=[130.81,164.81,196.0,261.63,196.0,164.81,146.83,196.0]
	for i in range(count):
		var t:=float(i)/22050.0
		var note:float=notes[int(t)%8]
		var env:=sin(PI*fmod(t,1.0))
		var value:=int((sin(TAU*note*t)*env+0.3*sin(TAU*65.406*t))*2600)
		samples.encode_s16(i*2,value)
	wav.data=samples
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wav.loop_end=count
	return wav
func attack_power() -> int:
	return 15+(5+weapon_rank*8 if equipped else 0)+enhancement*3+mini(level-1,100)*2
func weapon_key(rank: int) -> String:
	return ["sword","green","blue","purple","orange","red"][rank]
func quality_color(rank: int) -> Color:
	return Color(["e1e1df","80df8a","76bbff","c08afc","ffb454","ff6259"][rank])
func make_tone(hz: float, duration: float) -> AudioStreamWAV:
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=22050
	var samples:=PackedByteArray()
	var count:=int(duration*22050)
	samples.resize(count*2)
	for i in range(count):
		var t:=float(i)/22050.0
		var envelope:=1.0-float(i)/count
		var sample:=int(sin(TAU*hz*t)*envelope*6500)
		samples.encode_s16(i*2,sample)
	wav.data=samples
	return wav
func sound(key: String) -> void:
	audio.stream=tones[key]
	audio.play()
func realm() -> String:
	var names:=["凡人","引灵","凝脉","筑基","灵海","化星"]
	return names[mini(int((level-1)/3),names.size()-1)]
func make_button(text: String, pos: Vector2, size: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text=text
	b.position=pos
	b.size=size
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",20)
	for state in ["normal","pressed","hover"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("384c56") if state!="pressed" else Color("887448")
		style.border_color=Color("c3a46b")
		style.set_border_width_all(2)
		style.set_corner_radius_all(24 if pos.y>300 else 8)
		b.add_theme_stylebox_override(state,style)
	b.pressed.connect(func(): pending.append(action))
	touch_buttons.append([b,action])
	ui.add_child(b)
	return b
func make_ui() -> void:
	ui=CanvasLayer.new()
	add_child(ui)
	hud=Label.new()
	hud.position=Vector2(16,10)
	hud.add_theme_font_size_override("font_size",18)
	ui.add_child(hud)
	hud.add_theme_color_override("font_color",Color("f1deb5"))
	hud.add_theme_color_override("font_shadow_color",Color("111b19"))
	hud.add_theme_constant_override("shadow_offset_x",2)
	hud.add_theme_constant_override("shadow_offset_y",2)
	notice=Label.new()
	notice.position=Vector2(250,95)
	notice.size=Vector2(460,60)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size",20)
	ui.add_child(notice)
	make_button("背包",Vector2(852,12),Vector2(96,48),toggle_bag)
	save_button=make_button("存档",Vector2(744,12),Vector2(96,48),save_game)
	make_button("普攻",Vector2(818,426),Vector2(120,94),basic)
	skill_button=make_button("剑气",Vector2(690,370),Vector2(112,75),skill)
	make_button("拾取",Vector2(818,335),Vector2(120,75),pickup)
	make_button("回春丹",Vector2(690,452),Vector2(112,68),use_pill)
	auto_button=make_button("自动：关",Vector2(690,290),Vector2(112,60),toggle_auto)
	make_button("修炼",Vector2(636,12),Vector2(96,48),cultivate)
	joystick=Control.new()
	joystick.mouse_filter=Control.MOUSE_FILTER_IGNORE
	joystick.position=Vector2(112,410)
	joystick.draw.connect(func():
		joystick.draw_circle(Vector2.ZERO,54,Color(0.05,0.1,0.12,0.55))
		joystick.draw_arc(Vector2.ZERO,54,0,TAU,48,Color("b6a278"),2,true)
		joystick.draw_circle(stick*38,23,Color("8c9e9b"))
		joystick.draw_circle(stick*38,23,Color("e4d2a2"),false,2)
	)
	ui.add_child(joystick)
	var hint := Label.new()
	hint.text="左侧摇杆移动  ·  靠近妖狼攻击  ·  村口安全区域"
	hint.position=Vector2(12,510)
	ui.add_child(hint)
	inventory=PanelContainer.new()
	inventory.position=Vector2(290,85)
	inventory.custom_minimum_size=Vector2(340,285)
	var v:=VBoxContainer.new()
	inventory.add_child(v)
	inventory_text=Label.new()
	v.add_child(inventory_text)
	inventory_grid=GridContainer.new()
	inventory_grid.columns=5
	v.add_child(inventory_grid)
	for i in range(20):
		var slot:=Label.new()
		slot.custom_minimum_size=Vector2(62,30)
		slot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		slot.add_theme_font_size_override("font_size",12)
		inventory_grid.add_child(slot)
	equipment_button=Button.new()
	equipment_button.pressed.connect(func(): pending.append(toggle_equipment))
	v.add_child(equipment_button)
	forge_button=Button.new()
	forge_button.pressed.connect(func(): pending.append(forge))
	v.add_child(forge_button)
	var close:=Button.new()
	close.text="关闭背包"
	close.pressed.connect(func(): pending.append(toggle_bag))
	close_button=close
	v.add_child(close)
	ui.add_child(inventory)
	inventory.hide()
func toggle_auto() -> void:
	auto_attack=not auto_attack
	auto_button.text="自动：开" if auto_attack else "自动：关"
func cultivate() -> void:
	if not active(): return
	if int(bag.get("stone",0))<10:
		tell("修炼需要10枚灵石")
		return
	bag.stone-=10
	gain_xp(25)
	tell("炼化灵石，修为提升25")
	refresh()
func forge() -> void:
	if not equipped or enhancement>=10 or dead: return
	var cost:=20*(enhancement+1)
	if int(bag.get("stone",0))<cost: return
	bag.stone-=cost
	enhancement+=1
	tell("武器强化成功 +%d" % enhancement)
	refresh()
	save_game(false)
func gain_xp(amount: int) -> void:
	xp+=amount
	while xp>=level*50 and level<9999:
		xp-=level*50
		level+=1
		hero.hp=hero.max_hp
		tell("突破：%s · %d级" % [realm(),level])
func toggle_bag() -> void:
	inventory.visible=not inventory.visible
	stick=Vector2.ZERO
	touch_id=-1
	refresh()
func tell(t: String) -> void:
	notice.text=t
	message_time=2.8
func refresh() -> void:
	var tasks=["初试锋芒：击杀5头妖狼","妖兽之谜：收集3枚内丹","踏上征途：再击杀10头妖狼","洞窟试炼：挑战妖狼王（已击杀%d）" % boss_kills]
	hud.text="星空证道  |  %s\n生命 %d/%d  Lv.%d  %s  经验 %d/%d\n%s" % ["青石村" if hero.position.x<320 else "荒古原野",hero.hp,hero.max_hp,level,realm(),xp,level*50,tasks[quest]]
	inventory_text.text="背包  %d/20 格" % used_slots()
	var slots: Array[String]=[]
	for key in ITEMS:
		var remaining:int=int(bag.get(key,0))
		while remaining>0 and slots.size()<20:
			var n:int=mini(remaining,int(ITEMS[key][1]))
			slots.append("%s\n%d" % [ITEMS[key][0],n])
			remaining-=n
	for i in range(20):
		var slot:=inventory_grid.get_child(i) as Label
		slot.text=slots[i] if i<slots.size() else "·"
		slot.modulate=Color.WHITE
		for j in range(6):
			if slot.text.begins_with(WEAPONS[j]): slot.modulate=quality_color(j)
	equipment_button.text="换装/卸下："+(WEAPONS[weapon_rank]+"+"+str(enhancement) if equipped else "自动装备最佳武器")
	equipment_button.disabled=dead
	forge_button.text="强化武器 +%d（%d灵石）" % [enhancement,20*(enhancement+1)]
	forge_button.disabled=dead or not equipped or enhancement>=10 or int(bag.get("stone",0))<20*(enhancement+1)
func used_slots() -> int:
	var n:=0
	for key in bag:
		if ITEMS.has(key): n+=ceili(float(bag[key])/int(ITEMS[key][1]))
	return n
func add_item(key: String, count: int) -> int:
	var old:=int(bag.get(key,0))
	var cap:=int(ITEMS[key][1])
	var space:=maxi(0,20-used_slots())*cap + (cap-old%cap)%cap
	var added:=mini(count,space)
	if added>0: bag[key]=old+added
	return added
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if inventory.visible and equipment_button.get_global_rect().has_point(e.position):
				pending.append(toggle_equipment)
				return
			if inventory.visible and forge_button.get_global_rect().has_point(e.position):
				pending.append(forge)
				return
			if inventory.visible and close_button.get_global_rect().has_point(e.position):
				pending.append(toggle_bag)
				return
			if inventory.visible and inventory.get_global_rect().has_point(e.position): return
			for entry in touch_buttons:
				if entry[0].get_global_rect().has_point(e.position):
					pending.append(entry[1])
					return
		if e.pressed and e.position.x<280 and e.position.y>290 and not inventory.visible and touch_id==-1:
			touch_id=e.index
			stick_origin=e.position
		elif not e.pressed and e.index==touch_id:
			touch_id=-1
			stick=Vector2.ZERO
	elif e is InputEventScreenDrag and e.index==touch_id:
		stick=((e.position-stick_origin)/60.0).limit_length()
func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		stick=Vector2.ZERO
		touch_id=-1
		pending.clear()
	if what==NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(hero) and is_instance_valid(notice):
		save_game(false)
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_SPACE: pending.append(basic)
		KEY_Q: pending.append(skill)
		KEY_F: pending.append(pickup)
		KEY_B: pending.append(toggle_bag)
		KEY_H: pending.append(use_pill)
func active() -> bool:
	return not dead and not inventory.visible
func _physics_process(delta: float) -> void:
	for action in pending: action.call()
	pending.clear()
	joystick.queue_redraw()
	last_pickup=maxf(0,last_pickup-delta)
	cd=maxf(0,cd-delta)
	skill_cd=maxf(0,skill_cd-delta)
	skill_button.text="剑气 %.1f" % skill_cd if skill_cd>0 else "剑气"
	if auto_attack and active() and cd<=0 and hero.position.x>=320:
		for m in mobs:
			if is_instance_valid(m) and hero.position.distance_to(m.position)<65:
				basic()
				break
	message_time-=delta
	if message_time<=0 and not dead: notice.text=""
	if active():
		var d:=stick+Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		hero.travel(d.limit_length(),160,delta)
		if hero.position.distance_to(Vector2(260,183))<65 and message_time<=0: tell("引路长老：点击普攻交谈")
	else: hero.travel(Vector2.ZERO,0,delta)
	for i in range(mobs.size()):
		var m=mobs[i]
		if not is_instance_valid(m):
			spawn_times[i]=maxf(0,float(spawn_times[i])-delta)
			if spawn_times[i]<=0 and ground.size()<180: spawn(i)
			continue
		m.attack_wait=maxf(0,m.attack_wait-delta)
		var to:Vector2=hero.position-m.position
		var dist: float = to.length()
		var d:=Vector2.ZERO
		if dead or m.position.distance_to(m.home)>280 or m.state=="return" or (m.state in ["chase","attack"] and dist>200):
			m.state="return"
			if m.position.distance_to(m.home)>8: d=m.position.direction_to(m.home)
			else: m.state="idle"
		elif hero.position.x>=320 and dist<=160 and clear_line(m.position,hero.position):
			m.state="chase"
			if dist<=43:
				m.state="attack"
				if m.attack_wait<=0:
					m.attack_wait=1.2
					m.swing=0.24
					var damage:int=8+int(m.rank)*5
					hero.hp=maxi(0,hero.hp-damage)
					floating.append({"pos":hero.position+Vector2(0,-58),"text":"-"+str(damage),"life":0.8,"color":Color("ff796a")})
					hero.queue_redraw()
					if hero.hp==0:
						dead=true
						bolts.clear()
						tell("你已陨落。再次点击普攻可重返村口。")
					refresh()
			else: d=to.normalized()
		else:
			var target:Vector2=m.home+Vector2(cos(Time.get_ticks_msec()/2600.0+i),sin(Time.get_ticks_msec()/2600.0+i))*70
			d=m.position.direction_to(target) if m.position.distance_to(target)>5 else Vector2.ZERO
			m.state="patrol"
		if not d.is_zero_approx() and not clear_line(m.position,m.position+d*24):
			var side:Vector2=d.rotated(PI/2)
			if not clear_line(m.position,m.position+side*24): side=-side
			d=side
		m.travel(d,75 if m.rank==2 else 90,delta)
	for i in range(bolts.size()-1,-1,-1):
		var b:Dictionary=bolts[i]
		var old:Vector2=b.pos
		var step:float=minf(320*delta,b.left)
		b.pos+=b.dir*step
		b.left-=step
		var hit=ray(old,b.pos,6)
		if not hit.is_empty():
			var target=hit.collider
			if target in mobs: hurt(target,int(b.damage))
			bolts.remove_at(i)
		elif b.left<=0: bolts.remove_at(i)
	for i in range(flashes.size()-1,-1,-1):
		flashes[i].life-=delta
		if flashes[i].life<=0: flashes.remove_at(i)
	for i in range(floating.size()-1,-1,-1):
		floating[i].life-=delta
		floating[i].pos.y-=delta*32
		if floating[i].life<=0: floating.remove_at(i)
	autosave+=delta
	if autosave>=60:
		autosave=0
		save_game(false)
	queue_redraw()
func ray(a: Vector2,b: Vector2,mask: int) -> Dictionary:
	var q:=PhysicsRayQueryParameters2D.create(a,b,mask)
	return get_world_2d().direct_space_state.intersect_ray(q)
func clear_line(a: Vector2,b: Vector2) -> bool:
	return ray(a,b,2).is_empty()
func basic() -> void:
	if active() and hero.position.distance_to(Vector2(260,183))<65:
		var tips:=["引路长老：前往东边原野，击败五头妖狼。","引路长老：收集三枚妖兽内丹，可换取回春丹。","引路长老：继续历练十头妖狼，磨炼剑术。","引路长老：试炼已成，自由修行吧。"]
		tell(tips[quest])
		return
	if dead:
		if inventory.visible: return
		bolts.clear()
		hero.position=Vector2(200,250)
		hero.hp=hero.max_hp
		dead=false
		refresh()
		return
	if not active() or cd>0: return
	hero.swing=0.24
	cd=0.6
	sound("hit")
	var target = null
	var best:=65.0
	for m in mobs:
		if is_instance_valid(m):
			var dist:float=hero.position.distance_to(m.position)
			if dist<best and clear_line(hero.position,m.position):
				best=dist
				target=m
	if target!=null:
		hero.heading=hero.position.direction_to(target.position)
		hurt(target,attack_power())
	flashes.append({"pos":hero.position+hero.heading*25,"life":0.18})
func skill() -> void:
	if not active() or skill_cd>0: return
	hero.swing=0.24
	skill_cd=5.0
	sound("skill")
	var nearest:float=180.0
	for m in mobs:
		if is_instance_valid(m) and hero.position.distance_to(m.position)<nearest and clear_line(hero.position,m.position):
			nearest=hero.position.distance_to(m.position)
			hero.heading=hero.position.direction_to(m.position)
	bolts.append({"pos":hero.position,"dir":hero.heading,"left":160.0,"damage":roundi(attack_power()*2.33)})
func hurt(m, amount: int) -> void:
	if not is_instance_valid(m) or m.hp<=0: return
	var critical:=randf()<0.12
	if critical: amount=roundi(amount*1.6)
	floating.append({"pos":m.position+Vector2(0,-60),"text":("暴击 " if critical else "")+str(amount),"life":0.8,"color":Color("ffd375") if critical else Color("fff0d0")})
	m.hp=maxi(0,m.hp-amount)
	m.hit_flash=0.17
	m.queue_redraw()
	if m.hp>0: return
	var index:int=m.spawn_index
	mobs[index]=null
	spawn_times[index]=15.0
	ground.append({"key":"stone","n":randi_range(1,5)*(1+int(m.rank)*3),"pos":m.position})
	if randf()<0.3: ground.append({"key":"core","n":1,"pos":m.position+Vector2(14,0)})
	if randf()<0.20: ground.append({"key":"pill","n":1,"pos":m.position})
	if randf()<(1.0 if m.rank==2 else (0.5 if m.rank==1 else 0.12)):
		var roll:=randf()
		var q:=0 if roll<0.45 else (1 if roll<0.72 else (2 if roll<0.88 else (3 if roll<0.96 else (4 if roll<0.995 else 5))))
		q=mini(5,q+int(m.rank))
		ground.append({"key":weapon_key(q),"n":1,"pos":m.position+Vector2(-14,0)})
		tell("宝物现世："+WEAPONS[q])
	m.queue_free()
	kills+=1
	if m.rank==2: boss_kills+=1
	gain_xp(10*(1+int(m.rank)*4))
	check_quest()
	refresh()
func pickup() -> void:
	if not active() or last_pickup>0: return
	last_pickup=0.15
	for i in range(ground.size()-1,-1,-1):
		var g:Dictionary=ground[i]
		if hero.position.distance_to(g.pos)>48 or not clear_line(hero.position,g.pos): continue
		var n: int = add_item(g.key,g.n)
		if n==0:
			tell("背包空间不足")
			continue
		g.n-=n
		sound("loot")
		tell("获得：%s ×%d" % [ITEMS[g.key][0],n])
		if g.n==0: ground.remove_at(i)
	check_quest()
	refresh()
func check_quest() -> void:
	if quest==0 and kills>=5:
		quest=1
		tell("初试锋芒完成！")
	if quest==1 and int(bag.get("core",0))>=3:
		bag.core-=3
		quest=2
		quest_kill_base=kills
		var added:=add_item("pill",3)
		if added<3: ground.append({"key":"pill","n":3-added,"pos":hero.position})
		tell("妖兽之谜完成！")
	if quest==2 and kills-quest_kill_base>=10:
		quest=3
		tell("原野试炼完成！")
func use_pill() -> void:
	if dead or hero.hp>=hero.max_hp or int(bag.get("pill",0))<=0: return
	bag.pill-=1
	var restored:int=mini(50,hero.max_hp-hero.hp)
	hero.hp+=restored
	hero.queue_redraw()
	refresh()
	tell("使用回春丹，恢复%d点生命" % restored)
func toggle_equipment() -> void:
	if dead: return
	var best: int=-1
	for i in range(5,-1,-1):
		if int(bag.get(weapon_key(i),0))>0:
			best=i
			break
	if equipped and best<=weapon_rank:
		if add_item(weapon_key(weapon_rank),1)!=1:
			tell("背包空间不足")
			return
		equipped=false
		enhancement=0
	elif best>=0:
		if equipped and add_item(weapon_key(weapon_rank),1)!=1:
			tell("背包空间不足")
			return
		bag[weapon_key(best)]-=1
		weapon_rank=best
		enhancement=0
		equipped=true
	refresh()
func save_game(show: bool=true) -> void:
	var rows:Array=[]
	for g in ground: rows.append({"key":g.key,"n":g.n,"x":g.pos.x,"y":g.pos.y})
	var data={"v":1,"x":hero.position.x,"y":hero.position.y,"hp":hero.hp,"bag":bag,"kills":kills,"xp":xp,"level":level,"quest":quest,"quest_kill_base":quest_kill_base,"equipped":equipped,"weapon_rank":weapon_rank,"enhancement":enhancement,"boss_kills":boss_kills,"cd":cd,"skill_cd":skill_cd,"ground":rows,"spawns":spawn_times}
	var f:=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if f==null:
		if show: tell("存档失败")
		return
	f.store_string(JSON.stringify(data))
	f.flush()
	var write_error:=f.get_error()
	f.close()
	if write_error!=OK or not valid_save(JSON.parse_string(FileAccess.get_file_as_string(SAVE+".tmp"))):
		if show: tell("存档校验失败")
		return
	if FileAccess.file_exists(SAVE) and valid_save(JSON.parse_string(FileAccess.get_file_as_string(SAVE))):
		if DirAccess.copy_absolute(SAVE,SAVE+".bak")!=OK:
			if show: tell("备份失败")
			return
	var result:=DirAccess.rename_absolute(SAVE+".tmp",SAVE)
	if show: tell("修行进度已保存" if result==OK else "存档失败")
func valid_save(d: Variant) -> bool:
	if not d is Dictionary or d.get("v",0)!=1: return false
	for key in ["x","y","hp","kills","xp","level","quest"]:
		var n:Variant=d.get(key)
		if not (n is float or n is int) or not is_finite(float(n)): return false
	if not d.get("bag") is Dictionary or not d.get("ground") is Array: return false
	if not d.get("spawns") is Array or d.spawns.size()!=10: return false
	var slots:=0
	for key in d.bag:
		if not ITEMS.has(key): return false
		var n:Variant=d.bag[key]
		if not (n is float or n is int) or not is_finite(float(n)): return false
		if n<0 or n>19980 or floorf(float(n))!=n: return false
		slots+=ceili(float(n)/int(ITEMS[key][1]))
	if slots>20 or d.ground.size()>1000: return false
	for n in d.spawns:
		if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>15: return false
	for g in d.ground:
		if not g is Dictionary or not ITEMS.has(g.get("key")): return false
		for key in ["n","x","y"]:
			var n:Variant=g.get(key)
			if not (n is float or n is int) or not is_finite(float(n)): return false
		if g.n<1 or g.n>19980 or floorf(float(g.n))!=g.n: return false
	return true
func load_game() -> void:
	var d=JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if not valid_save(d):
		d=JSON.parse_string(FileAccess.get_file_as_string(SAVE+".bak")) if FileAccess.file_exists(SAVE+".bak") else null
	if not valid_save(d): return
	var p:=Vector2(float(d.get("x",200)),float(d.get("y",250)))
	if Rect2(Vector2(16,16),SIZE-Vector2(32,32)).has_point(p):
		var valid:=true
		for r in obstacles:
			if r.grow(12).has_point(p): valid=false
		if valid: hero.position=p
	hero.hp=clampi(int(d.get("hp",100)),0,100)
	dead=hero.hp==0
	if d.get("bag") is Dictionary:
		bag.clear()
		for key in d.bag:
			if ITEMS.has(key): add_item(key,clampi(int(d.bag[key]),0,19980))
	kills=maxi(0,int(d.get("kills",0)))
	xp=maxi(0,int(d.get("xp",0)))
	level=clampi(int(d.get("level",1)),1,9999)
	quest=clampi(int(d.get("quest",0)),0,3)
	quest_kill_base=clampi(int(d.get("quest_kill_base",kills)),0,kills)
	equipped=d.get("equipped",false)==true
	weapon_rank=clampi(int(d.get("weapon_rank",0)),0,5)
	enhancement=clampi(int(d.get("enhancement",0)),0,10)
	boss_kills=maxi(0,int(d.get("boss_kills",0)))
	cd=clampf(float(d.get("cd",0)),0,0.6)
	skill_cd=clampf(float(d.get("skill_cd",0)),0,5)
	if d.get("spawns") is Array and d.spawns.size()==10:
		for i in range(10): spawn_times[i]=clampf(float(d.spawns[i]),0,15)
	if d.get("ground") is Array:
		for g in d.ground:
			if g is Dictionary and ITEMS.has(g.get("key")) and int(g.get("n",0))>0:
				ground.append({"key":g.key,"n":int(g.n),"pos":Vector2(float(g.x),float(g.y))})
	if dead: tell("你已陨落。再次点击普攻可重返村口。")
func draw_terrain() -> void:
	terrain.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("344d36"))
	for x in range(0,1800,48):
		for y in range(0,1100,48):
			if (x*17+y*13)%7<3: terrain.draw_rect(Rect2(x,y,48,48),Color("404e3b"))
	terrain.draw_rect(Rect2(0,215,1800,85),Color("847352"))
	for i in range(0,1800,34):
		terrain.draw_line(Vector2(i,220),Vector2(i+20,294),Color("938362"),1)
	for s in scenery:
		var p:Vector2=s[0]
		var k:int=s[1]
		var n:float=s[2]
		if k==0:
			for j in range(3):
				terrain.draw_line(p+Vector2(j*3,0),p+Vector2(j*4-4,-8*n),Color("66864b"),2,true)
		elif k==1:
			terrain.draw_circle(p,3*n,Color("a4a45b"))
		elif k==2:
			terrain.draw_circle(p,5*n,Color("59674d"))
		else:
			terrain.draw_line(p,p+Vector2(5,-3)*n,Color("89916b"),2)
	# Village courtyard and guide, decorative objects outside the main path.
	terrain.draw_rect(Rect2(28,70,282,132),Color("766d54"))
	for x in range(32,310,30):
		for y in range(74,200,22):
			terrain.draw_rect(Rect2(x,y,27,19),Color("8c8267"))
	for x in [65,190]:
		terrain.draw_rect(Rect2(x,95,94,62),Color("594936"))
		terrain.draw_colored_polygon(PackedVector2Array([Vector2(x-12,103),Vector2(x+47,59),Vector2(x+106,103),Vector2(x+47,121)]),Color("354e52"))
		terrain.draw_rect(Rect2(x+36,122,24,35),Color("302c24"))
	var guide:=Vector2(260,183)
	terrain.draw_circle(guide,12,Color("d1b77c"))
	terrain.draw_rect(Rect2(guide+Vector2(-8,9),Vector2(16,24)),Color("78628c"))
	terrain.draw_string(ThemeDB.fallback_font,guide+Vector2(-46,-16),"引路长老",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f5dba2"))
	for r in obstacles:
		if r.position.x<0 or r.position.y<0 or r.position.x>=SIZE.x or r.position.y>=SIZE.y: continue
		terrain.draw_rect(r,Color("293f30"))
		for x in range(int(r.position.x)+15,int(r.end.x),36):
			for y in range(int(r.position.y)+15,int(r.end.y),34):
				var p:=Vector2(x,y)
				terrain.draw_line(p,p-Vector2(0,36),Color("574736"),9,true)
				terrain.draw_circle(p-Vector2(0,32),24,Color("233e31"))
				terrain.draw_circle(p-Vector2(4,40),19,Color("426347"))
	terrain.draw_rect(Rect2(1370,770,390,290),Color("30343b"))
	for i in range(18):
		var p:=Vector2(1390+i*20,790+sin(i*1.3)*35)
		terrain.draw_colored_polygon(PackedVector2Array([p,p+Vector2(-15,85),p+Vector2(18,64)]),Color("55515a"))
	terrain.draw_string(ThemeDB.fallback_font,Vector2(1450,790),"妖兽洞窟 · 狼王",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("e0b48c"))
func _draw() -> void:
	for g in ground:
		var color:=Color("d9c46e") if g.key=="stone" else Color("83c8de") if g.key=="core" else Color("ce91ff")
		for j in range(6):
			if g.key==weapon_key(j):
				color=quality_color(j)
				draw_line(g.pos,g.pos-Vector2(0,46),Color(color,0.55),7)
		draw_circle(g.pos,6,color)
		draw_circle(g.pos,10,Color(color,0.45),false,2)
	for b in bolts:
		draw_line(b.pos-b.dir*26,b.pos+b.dir*16,Color(0.3,0.8,1,0.25),16,true)
		draw_line(b.pos-b.dir*16,b.pos+b.dir*12,Color("b4efff"),5,true)
	for f in flashes: draw_arc(f.pos,23+(0.18-f.life)*65,0,TAU,24,Color("f1ddaa"),4,true)
	for f in floating:
		draw_string(ThemeDB.fallback_font,f.pos,f.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color(f.color,f.life/0.8))

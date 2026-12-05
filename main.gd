extends Node2D
const Actor = preload("res://actor.gd")
const SAVE = "user://starpath.json"
const SIZE = Vector2(1800,1100)
const ITEMS = {"stone":["灵石",999],"core":["妖兽内丹",99],"sword":["破损铁剑",1],"pill":["回春丹",99]}
var hero
var mobs: Array = []
var spawn_times: Array = []
var homes: Array[Vector2] = []
var ground: Array = []
var bag: Dictionary = {"pill":3}
var obstacles: Array[Rect2] = []
var bolts: Array = []
var flashes: Array = []
var cd := 0.0
var skill_cd := 0.0
var autosave := 0.0
var kills := 0
var xp := 0
var level := 1
var quest := 0
var equipped := false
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
var ui: CanvasLayer
func _ready() -> void:
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	for i in range(10):
		homes.append(Vector2(430+(i%5)*270,260+int(i/5)*460))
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
	world.add_child(m)
	mobs[i]=m
func make_button(text: String, pos: Vector2, size: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text=text
	b.position=pos
	b.size=size
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",20)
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
	notice=Label.new()
	notice.position=Vector2(250,95)
	notice.size=Vector2(460,60)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size",20)
	ui.add_child(notice)
	make_button("背包",Vector2(852,12),Vector2(96,48),toggle_bag)
	save_button=make_button("存档",Vector2(744,12),Vector2(96,48),save_game)
	make_button("普攻",Vector2(818,426),Vector2(120,94),basic)
	make_button("剑气",Vector2(690,370),Vector2(112,75),skill)
	make_button("拾取",Vector2(818,335),Vector2(120,75),pickup)
	make_button("回春丹",Vector2(690,452),Vector2(112,68),use_pill)
	var hint := Label.new()
	hint.text="左下拖动移动 / WASD    空格攻击 · Q剑气 · F拾取 · B背包"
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
	var close:=Button.new()
	close.text="关闭背包"
	close.pressed.connect(func(): pending.append(toggle_bag))
	close_button=close
	v.add_child(close)
	ui.add_child(inventory)
	inventory.hide()
func toggle_bag() -> void:
	inventory.visible=not inventory.visible
	stick=Vector2.ZERO
	touch_id=-1
	refresh()
func tell(t: String) -> void:
	notice.text=t
	message_time=2.8
func refresh() -> void:
	var tasks=["初试锋芒：击杀5头妖狼","妖兽之谜：收集3枚内丹","踏上征途：再击杀10头妖狼","原野试炼完成：自由探索"]
	hud.text="星空证道  |  荒古原野\n生命 %d/%d  Lv.%d  击杀 %d\n%s" % [hero.hp,hero.max_hp,level,kills,tasks[quest]]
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
	equipment_button.text="卸下铁剑（攻击+5）" if equipped else "装备铁剑（攻击+5）"
	equipment_button.disabled=dead or (not equipped and int(bag.get("sword",0))==0)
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
	last_pickup=maxf(0,last_pickup-delta)
	cd=maxf(0,cd-delta)
	skill_cd=maxf(0,skill_cd-delta)
	message_time-=delta
	if message_time<=0 and not dead: notice.text=""
	if active():
		var d:=stick+Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		hero.travel(d.limit_length(),160,delta)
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
		elif dist<=160 and clear_line(m.position,hero.position):
			m.state="chase"
			if dist<=36:
				m.state="attack"
				if m.attack_wait<=0:
					m.attack_wait=1.2
					hero.hp=maxi(0,hero.hp-8)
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
		m.travel(d,90,delta)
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
	if dead:
		if inventory.visible: return
		bolts.clear()
		hero.position=Vector2(200,250)
		hero.hp=hero.max_hp
		dead=false
		refresh()
		return
	if not active() or cd>0: return
	cd=0.6
	var target = null
	var best:=49.0
	for m in mobs:
		if is_instance_valid(m):
			var dist:float=hero.position.distance_to(m.position)
			if dist<best and clear_line(hero.position,m.position):
				best=dist
				target=m
	if target!=null:
		hero.heading=hero.position.direction_to(target.position)
		hurt(target,15+(5 if equipped else 0))
	flashes.append({"pos":hero.position+hero.heading*25,"life":0.18})
func skill() -> void:
	if not active() or skill_cd>0: return
	skill_cd=5.0
	bolts.append({"pos":hero.position,"dir":hero.heading,"left":160.0,"damage":roundi((15+(5 if equipped else 0))*2.33)})
func hurt(m, amount: int) -> void:
	if not is_instance_valid(m) or m.hp<=0: return
	m.hp=maxi(0,m.hp-amount)
	m.queue_redraw()
	if m.hp>0: return
	var index:int=m.spawn_index
	mobs[index]=null
	spawn_times[index]=15.0
	ground.append({"key":"stone","n":randi_range(1,5),"pos":m.position})
	if randf()<0.3: ground.append({"key":"core","n":1,"pos":m.position+Vector2(14,0)})
	if randf()<0.20: ground.append({"key":"pill","n":1,"pos":m.position})
	if randf()<0.05:
		ground.append({"key":"sword","n":1,"pos":m.position+Vector2(-14,0)})
		tell("稀有宝物现世：破损铁剑")
	m.queue_free()
	kills+=1
	xp+=10
	if xp>=level*50:
		xp-=level*50
		level+=1
		tell("恭喜！等级提升至%d级" % level)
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
	if equipped:
		if add_item("sword",1)!=1:
			tell("背包空间不足，无法卸下")
			return
		equipped=false
	else:
		if int(bag.get("sword",0))<1: return
		bag.sword-=1
		equipped=true
	refresh()
func save_game(show: bool=true) -> void:
	var rows:Array=[]
	for g in ground: rows.append({"key":g.key,"n":g.n,"x":g.pos.x,"y":g.pos.y})
	var data={"v":1,"x":hero.position.x,"y":hero.position.y,"hp":hero.hp,"bag":bag,"kills":kills,"xp":xp,"level":level,"quest":quest,"quest_kill_base":quest_kill_base,"equipped":equipped,"cd":cd,"skill_cd":skill_cd,"ground":rows,"spawns":spawn_times}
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
	cd=clampf(float(d.get("cd",0)),0,0.6)
	skill_cd=clampf(float(d.get("skill_cd",0)),0,5)
	if d.get("spawns") is Array and d.spawns.size()==10:
		for i in range(10): spawn_times[i]=clampf(float(d.spawns[i]),0,15)
	if d.get("ground") is Array:
		for g in d.ground:
			if g is Dictionary and ITEMS.has(g.get("key")) and int(g.get("n",0))>0:
				ground.append({"key":g.key,"n":int(g.n),"pos":Vector2(float(g.x),float(g.y))})
	if dead: tell("你已陨落。再次点击普攻可重返村口。")
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("3a4939"))
	for x in range(0,1800,48):
		for y in range(0,1100,48):
			if (x*17+y*13)%7<3: draw_rect(Rect2(x,y,48,48),Color("404e3b"))
	draw_rect(Rect2(0,215,1800,85),Color("74684d"))
	for r in obstacles:
		draw_rect(r,Color("4c4943"))
		draw_rect(r.grow(-4),Color("777368"),false,3)
	for g in ground:
		var color:=Color("d9c46e") if g.key=="stone" else Color("83c8de") if g.key=="core" else Color("ce91ff")
		draw_circle(g.pos,6,color)
		draw_circle(g.pos,10,Color(color,0.45),false,2)
	for b in bolts: draw_line(b.pos-b.dir*16,b.pos+b.dir*12,Color("84e2ff"),5)
	for f in flashes: draw_arc(f.pos,23,0,TAU,18,Color("f1ddaa"),3)

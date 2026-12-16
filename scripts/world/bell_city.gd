extends Node2D
## A side district of the same expedition. Local columns start at the western gate.
const View := preload("res://scripts/world/bell_view.gd")
const Crew := preload("res://scripts/world/mine_crew.gd")
const Stall := preload("res://scripts/ui/bell_stall.gd")
const Caravan := preload("res://scripts/world/bell_caravan.gd")
var convoy: Caravan
var banner: PanelContainer
var health_strip: Control
var hp_scar := 1.
const MARKET := 68
const CELLAR := 298
const WATCH := 741
const WEST := 160
const WIDTH := 400
const STREET := 92
const DRAIN := 108
const CART := 247
const BELL := 146
const SHAFTS := [83,128,164,199,231,270,316,356]
# Site, storey, physical search profile, loot band.
const STOCK := [
	[89,92,14,"normal"],[105,82,10,"special"],[121,92,12,"normal"],
	[137,108,8,"normal"],[157,92,6,"special"],[179,92,15,"special"],
	[201,82,21,"special"],[216,92,7,"high"],[237,108,9,"normal"],
	[279,92,26,"special"],[291,76,28,"high"],[CELLAR,108,28,"high"],[320,108,0,"normal"],
	[343,92,11,"normal"],[376,92,5,"special"]]
var raid: AbyssRaidScene
var world: TileWorld
var gate := Vector2.ZERO
var inside := false
var silenced := false
var alarm := false
var posted := false
var discovered := false
var view: View
var stock := {}
var stall: Stall
var speech := Label.new()
var speaker: CaveEnemy
var until := 0.
var greetings := {}
var chapel_awake := false

static func opens(seed_value: int) -> bool:
	# A scheduled opening every third night plus unexpected breaches.
	return GameState.raid_route=="crypt" and GameState.day>=6 and FirstDay.stage() in ["","done"] \
		and (GameState.day%3==0 or posmod(seed_value,5)<2)

static func foot(x: int,y := STREET) -> Vector2:
	return Vector2((WEST+x)*16+8,y*16)

func build(scene: AbyssRaidScene) -> void:
	raid=scene
	world=raid.tile_world
	name="DrownedBelfry"
	stall=Stall.new()
	stall.at_counter=at_stall
	stall.closed.connect(raid._sync_locks)
	add_child(stall)
	InventorySkin.menu_caption(speech,11)
	speech.add_theme_constant_override("outline_size",3)
	speech.add_theme_color_override("font_outline_color",Color("#150e20"))
	speech.z_index=24
	speech.scale=Vector2.ONE*2
	speech.hide()
	add_child(speech)
	# Keep the landing, journal target and emergency route intact.
	for col in [65,64,66,63,67,62]:
		var at := Vector2(col*16+8,78*16)
		if scene.chests.any(func(c):return at.distance_to(c.pos)<40): continue
		if scene.extractions.any(func(e):return at.distance_to(e.pos)<56): continue
		if world.get_tile(col,77)==TileWorld.T_ROPE: continue
		gate=at
		break
	if gate==Vector2.ZERO: gate=Vector2(62*16+8,78*16)
	var mouth := world.world_to_tile(gate)
	raid._open_service_walkway(Vector2i(60,78),mouth.x)
	world.set_tile(mouth.x,78,TileWorld.T_MANOR_BRICK)
	world.set_fixture_light(mouth+Vector2i(0,-2),Color(.42,1.16,1.38))
	# Enclose both sides vertically, including the empty air over the original mine.
	for y in world.height:
		for x in [0,1,WIDTH-2,WIDTH-1]:
			world.set_tile(WEST+x,y,TileWorld.T_BEDROCK)
	for x in range(2,WIDTH-2):
		world.set_tile(WEST+x,39,TileWorld.T_BEDROCK)
		var drain := x>=79 and x<361
		# Give a climbing body clearance on both sides of the rope.
		var hatch := x in SHAFTS or x-1 in SHAFTS or x+1 in SHAFTS
		world.set_tile(WEST+x,STREET,TileWorld.T_BRICK_PLATFORM if hatch else TileWorld.T_MANOR_BRICK)
		if drain:
			world.set_tile(WEST+x,DRAIN,TileWorld.T_MANOR_BRICK)
			for y in range(STREET+1,DRAIN):
				if x==79 or x==360: world.set_tile(WEST+x,y,TileWorld.T_MANOR_BRICK)
				elif y>STREET+1: world.set_bg(WEST+x,y,TileWorld.BG_DUNGEON_WALL)
			if x in SHAFTS: _rope(x,STREET-2,DRAIN)
			if x%12==3 and not hatch: world.set_tile(WEST+x,DRAIN-4,TileWorld.T_LANTERN)
		if x<23 or x>380:
			var roof := STREET-7-int(absf(sin(x*.51))*3)
			for y in range(40,roof): world.set_tile(WEST+x,y,TileWorld.T_BEDROCK)
			for y in range(roof,STREET): world.set_bg(WEST+x,y,TileWorld.BG_DUNGEON_WALL)
			if x%6==2: world.set_tile(WEST+x,STREET-4,TileWorld.T_LANTERN)
	for floor_spec in [[84,96,87],[92,118,82],[110,127,87],[125,135,82],
		[135,150,77],[149,164,82],[160,173,87],[173,191,81],[186,203,76],
		[197,226,82],[221,232,87],[258,274,87],[266,280,82],[276,301,76],
		[299,311,82],[309,321,87],[324,352,82],[336,352,87],[358,376,86]]:
		for x in range(floor_spec[0],floor_spec[1]):
			var cell := Vector2i(WEST+x,floor_spec[2])
			world.set_tile(cell.x,cell.y,TileWorld.T_BRICK_PLATFORM)
			world.grapple_anchors[cell]=true
	for span in [[93,82],[131,82],[144,77],[169,87],[188,76],[221,82],[260,87],[290,76],[339,82],[367,86]]:
		_rope(span[0],span[1]-1,STREET)
	for x in range(28,380,12):
		world.set_fixture_light(Vector2i(WEST+x,STREET-2),Color(.86,.54,.32))
	world.set_fixture_light(Vector2i(WEST+BELL,84),Color(1,.55,.25))
	var rng := RandomNumberGenerator.new()
	rng.seed=raid.raid_seed^0x64fac9
	for entry in STOCK:
		raid._spawn_typed_container(rng,foot(entry[0],entry[1]),entry[3],2,false,"酒窖封存匣" if entry[0]==CELLAR else "",entry[2])
		var site: Dictionary=raid.chests.back()
		site.city=true
		stock[entry[0]]=site
		if entry[0]==CELLAR:
			site.cellar=true
			site.locked=true
		world.set_fixture_light(world.world_to_tile(site.pos)+Vector2i.UP,Color(.85,.68,.54))
	convoy=Caravan.new()
	add_child(convoy)
	convoy.setup(self)
	for x in [157,179,201,216]: stock[x].guarded=true
	raid._register_extraction("bell_cart","沉钟旧城 · 货运轨道",foot(CART),"paid_cart",3.5)
	raid.extractions.back().fare=100
	if DisplayServer.get_name()!="headless":
		world._light_sprite.material.set_shader_parameter("district_x",float(WEST))
		view=View.new()
		add_child(view)
		view.setup(gate,foot(0))

func _rope(x: int,top: int,bottom: int) -> void:
	for y in range(top,bottom):
		if world.get_tile(WEST+x,y)==TileWorld.T_EMPTY: world.set_tile(WEST+x,y,TileWorld.T_ROPE)

func interact(best: Dictionary,at: Vector2) -> void:
	if inside:
		if convoy.active():
			raid._consider_interaction(best,at,convoy.position-Vector2(0,14),62,"convoy")
		if convoy.can_divert():
			raid._consider_interaction(best,at,foot(Caravan.CHUTE,DRAIN)-Vector2(0,14),54,"chute")
		raid._consider_interaction(best,at,foot(MARKET)-Vector2(0,14),49,"night_stall")
		for x in [8,389]:
			raid._consider_interaction(best,at,foot(x)-Vector2(0,14),42,"city_back")
		if not alarm and not silenced:
			raid._consider_interaction(best,at,foot(BELL,77)-Vector2(0,14),38,"cut_bell")
	else:
		raid._consider_interaction(best,at,gate-Vector2(0,14),42,"city")

func cut() -> void:
	if not inside or alarm or silenced: return
	silenced=true
	if convoy.travel_pass or convoy.recognized: convoy.breach()
	AudioManager.play_sfx("sfx_fit")
	if view!=null: view.cut()

func cross() -> void:
	if raid._arena_switching or raid.raid_finished or raid._arena!=null: return
	raid._arena_switching=true
	raid._sync_locks()
	var fade := raid._arena_fade
	fade.modulate.a=0
	fade.show()
	AudioManager.play_sfx("sfx_gate",-5)
	var prior_mode := raid._mine_space.process_mode
	raid._mine_space.process_mode=Node.PROCESS_MODE_DISABLED
	await raid.create_tween().tween_property(fade,"modulate:a",1.,.18).finished
	if raid.raid_finished: return
	inside=not inside
	if not inside:
		if banner!=null: banner.hide()
		raid.hud.district_note=""
		speech.hide()
	var cam := raid.cam
	raid.player.switch_battlefield(world,foot(10) if inside else gate)
	cam.limit_left=(WEST+2 if inside else 2)*16
	cam.limit_right=(world.width-2 if inside else WEST-2)*16
	cam.position.y=-104 if inside else 0
	cam.reset_smoothing()
	cam.force_update_scroll()
	raid._refresh_survey()
	raid._update_terraria_cave_lighting()
	await raid.create_tween().tween_property(fade,"modulate:a",0.,.34).finished
	raid._mine_space.process_mode=prior_mode
	fade.hide()
	raid._arena_switching=false
	raid._sync_locks()

func _guard(x: int,site: int,delay: float,resident := true,row := STREET) -> void:
	var director := raid.rivals
	var crew := Crew.new()
	var first := director.routes.size()
	var veteran := alarm and GameState.day>=24 and row==STREET
	crew.deploy(director,stock[site],foot(x,row),3 if veteran else 2,director._clock+delay)
	for i in range(first,director.routes.size()):
		var plan: Dictionary=director.routes[i]
		plan.crew=WATCH
		plan.garrison=true
		plan.home_guard=resident
		plan.mobilized=alarm or GameState.bell_pacts.watch<=-2
		plan.cellar_guard=row==DRAIN
		if site==179 and x==190 and plan.role==1 and GameState.day>=GameState.bell_pacts.return_day:
			plan.captain=true
	crew.haul_at=director._clock+delay+14.

# Each roof post has a single sentry, independent of the street pairs.
# Climbers start below their post and use the same one-way ledges as the player.
func _lookout(x: int,row: int,base_x := -1) -> void:
	var director := raid.rivals
	var crew := Crew.new()
	crew.manager=director
	crew.direction=-1
	var point := foot(x,row)
	var origin := point if base_x<0 else foot(base_x)
	var watch := {"city":true,"pos":point}
	director.routes.append({"origin":origin,"site":watch,"time":director._clock+.1,"profile":"hirelings",
		"depth":2,"crew":WATCH,"role":2,"entered":false,"done":false,"squad":crew,
		"garrison":true,"home_guard":true,"perch":point,"grappler":base_x>=0})

func at_stall() -> bool:
	return inside and not raid.raid_finished and not raid._arena_switching and raid.player.position.distance_to(foot(MARKET))<=49

func unlock() -> void:
	if not inside or raid.player.position.distance_to(stock[CELLAR].pos)>51 or not stock[CELLAR].locked: return
	if GameState.keychain.consume_def("key_blood_cellar",1)==0: return
	stock[CELLAR].locked=false
	violation()
	AudioManager.play_sfx("sfx_bell")
	_guard(314,CELLAR,.25,true,DRAIN)

func _say(words: String,at: Vector2,guard: CaveEnemy=null) -> void:
	speaker=guard
	speech.text=Loc.t(words)
	speech.add_theme_color_override("font_color",Color("#fbe7cd") if guard==null else Color("#ffb18c"))
	speech.reset_size()
	speech.position=(at-Vector2(speech.size.x,82)).round()
	speech.show()
	until=raid.rivals._clock+1.85

func challenge(guard: CaveEnemy) -> void:
	if not inside or permits(guard.scavenger.plan) or guard.position.distance_to(raid.player.position)>340: return
	if speech.visible and until-raid.rivals._clock>1.1: return
	var col := guard.position.x/16-WEST
	var cry := "有外人闯营，堵住口子！"
	if guard.scavenger.plan.get("captain",false): cry="赤鸦，随我迎敌！"
	elif guard.position.y<=(STREET-5)*16: cry="高台架弩！"
	elif col>260: cry="有人动了酒窖！"
	elif col>201: cry="别让他过桥！"
	elif col>186: cry="看紧货箱！"
	elif silenced: cry="警铃断了，快来人！"
	_say(cry,guard.position,guard)

func _street(col: float) -> void:
	if stall.visible and not at_stall(): stall.close_modal()
	if stall.visible or raid.rivals._clock>=until: speech.hide()
	if speech.visible and is_instance_valid(speaker):
		speech.position=(speaker.position-Vector2(speech.size.x,144 if speaker==convoy.captain else 82)).round()
	var underground := raid.player.position.y>(STREET+3)*16
	var district := "沉钟旧城"
	if underground: district="排水渠"
	elif col>256 and col<317: district="礼拜堂"
	elif col>121 and col<235:
		district="警钟响起" if alarm else ("警铃已断" if silenced else "游荡者大本营")
	if col>78 and col<240:
		if underground and absf(col-Caravan.CHUTE)<13 and convoy.active() and convoy.position.x<=foot(Caravan.CHUTE).x:
			district="货车接近" if not convoy.can_divert() else "货车停靠"
		elif not underground:
			if convoy.travel_pass or convoy.recognized: district="持契通行"
			elif convoy.routed: district="赤鸦溃散"
			elif convoy.broken: district="商路封锁"
	raid.hud.district_note=district
	if underground or speech.visible or stall.visible: return
	if absf(col-MARKET)<13 and not greetings.has(MARKET):
		greetings[MARKET]=true
		_say("只收现钱。不问来路。",foot(MARKET)-Vector2(0,32))
	if not posted or convoy.routed: return
	for guard in world.rivals:
		if not is_instance_valid(guard) or guard.crew!=WATCH or guard.hp<=0 or not guard.visible: continue
		var squad_id: int=guard.scavenger.squad.get_instance_id()
		if greetings.has(squad_id) or guard.position.distance_to(raid.player.position)>265: continue
		if world.first_wall(guard.position-Vector2(0,16),raid.player.position-Vector2(0,16))!=TileWorld.NO_WALL: continue
		greetings[squad_id]=true
		if convoy.travel_pass or convoy.recognized: _say("挂着灯徽呢，放他过去。",guard.position,guard)
		elif alarm or silenced: challenge(guard)
		else: _say("站住！哪条道上的？",guard.position,guard)
		break

func tick() -> void:
	if not inside: return
	var col := raid.player.position.x/16-WEST
	convoy.tick(get_process_delta_time(),col)
	_street(col)
	if view!=null: _captain_banner()
	if view!=null: view.update_camera(raid.cam,col)
	if col>=24 and not discovered:
		discovered=true
		AudioManager.play_sfx("sfx_bell",-4)
		raid.story_banner.show_line("","沉钟旧城","#95edef",1.7,"",true)
	if col>109 and not posted:
		posted=true
		_guard(148,157,0.)
		_lookout(141,77)
		_lookout(154,82,162)
		_lookout(192,76)
		_lookout(213,82)
		if GameState.day>=12: _lookout(188,81,197)
		_guard(190,179,.15)
		if GameState.day>=GameState.bell_pacts.return_day:
			_guard(211,216,.4,not raid.rivals.available(stock[216]))
		raid.story_banner.show_line("","游荡者大本营","#ffba88",1.5,"",true)
	if posted and not convoy.travel_pass and not convoy.recognized and col>=151 and col<226 and raid.player.position.y<=(STREET+2)*16:
		raise_alarm()
	if col>=244 and not chapel_awake:
		chapel_awake=true
		_lookout(287,76)
		_lookout(343,82)
		CaveEnemy.spawn(raid.entity_layer,world,foot(284),"skeleton",2)
		CaveEnemy.spawn(raid.entity_layer,world,foot(319,DRAIN),"cave_spider",2)

func _captain_banner() -> void:
	var chief := convoy.captain
	if not is_instance_valid(chief) or chief.hp<=0 or not chief.visible or chief.position.distance_to(raid.player.position)>336 or raid.player.controls_locked:
		if banner!=null: banner.hide()
		return
	if banner==null:
		banner=InventorySkin.panel()
		banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		raid.hud.add_child(banner)
		var line := InventorySkin.row(banner,5)
		InventorySkin.picture(line,Caravan.RAVEN,Vector2(24,26))
		var strip := InventorySkin.column(line,1)
		var title := InventorySkin.label(strip,Loc.t(chief.scavenger.title),InventorySkin.GOLD)
		InventorySkin.menu_caption(title)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		health_strip=Control.new()
		health_strip.custom_minimum_size=Vector2(103,6)
		strip.add_child(health_strip)
		health_strip.draw.connect(_draw_health)
		banner.hide()
	if not banner.visible:
		banner.show()
		banner.reset_size()
		banner.position=Vector2(roundf((get_viewport_rect().size.x-banner.size.x)*.5),-10)
		banner.create_tween().tween_property(banner,"position:y",6.,.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	hp_scar=move_toward(hp_scar,float(chief.hp)/chief.max_hp,get_process_delta_time()*.52)
	health_strip.queue_redraw()

func _draw_health() -> void:
	var chief := convoy.captain
	if not is_instance_valid(chief): return
	var w := health_strip.size.x-2.
	health_strip.draw_rect(Rect2(0,0,w+2,6),InventorySkin.INK)
	health_strip.draw_rect(Rect2(1,1,roundf(w*hp_scar),4),Color("#e7a257"))
	health_strip.draw_rect(Rect2(1,1,roundf(w*maxi(0,chief.hp)/chief.max_hp),4),Color("#d44153"))
	for i in range(1,5):
		health_strip.draw_rect(Rect2(roundf(i*w/5.),1,1,4),Color("#491934"))

func raise_alarm() -> void:
	if silenced or alarm or convoy.routed: return
	alarm=true
	AudioManager.play_sfx("sfx_bell",0)
	world.noise_emitted.emit(foot(176),540)
	for plan in raid.rivals.routes:
		if plan.get("home_guard",false): plan.mobilized=true
	_guard(204,179,.55)
	for guard in world.rivals:
		if is_instance_valid(guard) and guard.crew==WATCH and guard.position.distance_to(raid.player.position)<364:
			challenge(guard)
			break
	if view!=null: view.warn()

func permits(plan: Dictionary) -> bool:
	if plan.get("dispersed",false): return true
	return (convoy.travel_pass or convoy.recognized) and not plan.get("cellar_guard",false)

func violation() -> void:
	if not inside: return
	var safe := convoy.travel_pass or convoy.recognized
	convoy.breach()
	if safe: raise_alarm()

func lost_captain(body: CaveEnemy,slain: bool) -> void:
	if convoy.routed: return
	convoy.routed=true
	if slain:
		GameState.bell_pacts.return_day=GameState.day+4
		convoy.log_event("拔旗",0,-2)
	_say("旗倒了，撤！",body.position)
	AudioManager.play_sfx_at("sfx_bell",body.position,-1,.03,480)
	if view!=null: view.lower_flags()
	for plan in raid.rivals.routes:
		if not plan.get("garrison",false) or plan.done or plan.get("captain",false): continue
		if plan.origin.x>foot(240).x: continue
		plan.dispersed=true
		if not plan.entered: plan.done=true
	for guard in world.rivals:
		if not is_instance_valid(guard) or not guard.scavenger.plan.get("dispersed",false): continue
		var actor=guard.scavenger
		actor.interrupt()
		actor._enemy=null
		actor._leaving=true
		actor._sound_left=0.

extends Node2D
## One physical consignment. Purchases, the drain chute and depot all consume the same stacks.
const Counter := preload("res://scripts/ui/caravan_counter.gd")
const COACH := preload("res://assets/sprites/backgrounds/bell_city/coach.png")
const WHEEL := preload("res://assets/sprites/backgrounds/bell_city/wheel.png")
const GUILD := preload("res://assets/sprites/backgrounds/bell_city/guild.png")
const RAVEN := preload("res://assets/sprites/backgrounds/bell_city/raven.png")
const PORTER := preload("res://assets/sprites/characters/estate_workers.png")
const START := 96
const CHUTE := 164
const TRADE := "pot_heal"
enum Stage { LOADING, MOVING, WAITING, DELIVERED, RAIDED }
var stage := Stage.LOADING
var city: Node2D
var counter: Counter
var freight := GridInventory.new(6,4)
var destination := 216
var stops: Array[int]
var wait := 7.
var begun := false
var turning := 0.
var unloading := 0.
var elapsed := 0.
var escorted := 0.
var contracted_at := 0.
var recognized := false
var travel_pass := false
var broken := false
var covert := false
var routed := false
var engaged := false
var captain: CaveEnemy
var ledger := {}
var _wheel_beat := 0
var _crate: Sprite2D
var _chute_signal := Node2D.new()

func setup(owner_city: Node2D) -> void:
	city=owner_city
	position=city.foot(START)
	# Keep the active seal legible above the mine lighting, without lighting up the drain.
	add_child(_chute_signal)
	_chute_signal.z_index=20
	_chute_signal.draw.connect(_draw_chute)
	_chute_signal.hide()
	recognized=GameState.bell_pacts.watch>=2
	z_index=-1
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	destination=279 if city.raid.raid_seed%2 else 216
	stops=[124,CHUTE,destination-5]
	for item in [TRADE,"med_bandage","find_porter_badge","pot_feather","find_choir_fork" if destination==279 else "find_telegram_key"]:
		freight.add_item_auto(item,1,false,false,true)
	counter=Counter.new()
	counter.cart=self
	add_child(counter)
	counter.closed.connect(city.raid._sync_locks)
	ledger={"guild":0,"watch":0,"fee":0,"events":[]}

func log_event(tag: String,guild: int,watch: int) -> void:
	if ledger.events.has(tag): return
	ledger.events.append(tag)
	for key in ["guild","watch"]:
		var before: int=GameState.bell_pacts[key]
		var value := clampi(before+(guild if key=="guild" else watch),-3,3)
		GameState.bell_pacts[key]=value
		ledger[key]+=value-before
	GameState.raid_run_buffs.bell_ledger=ledger

func price() -> int:
	return 125-15*int(GameState.bell_pacts.guild)-10*int(GameState.bell_pacts.watch)

func route_name() -> String:
	return "礼拜堂" if destination==279 else "东营仓库"

func active() -> bool:
	return stage!=Stage.DELIVERED and stage!=Stage.RAIDED

func at_cart() -> bool:
	return city.inside and active() and not city.raid.raid_finished and not city.raid._arena_switching and city.raid.player.position.distance_to(position)<62.

func room() -> GridInventory:
	if GameState.rig_inv.has_space_for(TRADE): return GameState.rig_inv
	return GameState.backpack if GameState.backpack.has_space_for(TRADE) else null

func blocked() -> String:
	if broken or engaged or city.alarm or city.silenced or routed: return "商路封锁"
	if travel_pass: return "持契通行"
	if GameState.gold<price(): return "钱币不足"
	if room()==null: return "背包已满"
	return ""

func buy() -> void:
	if not at_cart() or not counter.visible or not blocked().is_empty(): return
	var potion: ItemInstance
	for item in freight.items:
		if item.def_id==TRADE: potion=item
	if potion==null: return
	var fee := price()
	var target := room()
	freight.remove_by_uid(potion.uid)
	potion.searched=true
	potion.raid_count=0
	potion.cost_basis=fee
	if not target.try_place_instance_auto(potion):
		potion.searched=false
		potion.raid_count=1
		potion.cost_basis=0
		freight.try_place_instance_auto(potion)
		return
	travel_pass=true
	contracted_at=position.x
	ledger.fee=fee
	EstateBusiness.ledger(-fee,"旧城商队",false)
	GameState.add_gold(-fee)
	log_event("商契",1,0)
	counter.close_modal()
	wait=minf(wait,.45)
	AudioManager.play_sfx("sfx_coin")
	_say("认灯徽，放行！")

func breach() -> void:
	engaged=true
	if not travel_pass and not recognized: return
	recognized=false
	travel_pass=false
	broken=true
	log_event("毁约",-2,-1)
	_say("契约作废！")

func _say(words: String) -> void:
	if position.distance_to(city.raid.player.position)<400: city._say(words,position-Vector2(0,25))

func rob() -> void:
	if not at_cart() or not counter.visible: return
	counter.close_modal()
	breach()
	stage=Stage.RAIDED
	_chute_signal.hide()
	log_event("劫车",-2,-1)
	city.raid._spawn_loot_bag(position,freight,"灯车行货箱")
	city.raid.chests.back().city=true
	city.raid.chests.back().shipment=true
	unloading=.72
	AudioManager.play_sfx("sfx_chest_open")
	_say("有人劫车！喊赤鸦团！")
	if not city.silenced and not routed:
		city.raise_alarm()
		var x: int=roundi(position.x/16)-city.WEST
		city._guard(x+14,157,.25)
		for plan in city.raid.rivals.routes.slice(-2):
			plan.intercept=position
	_spawn_burst(false)

func can_divert() -> bool:
	return not covert and stage==Stage.WAITING and absf(position.x-city.foot(CHUTE).x)<4

func divert() -> void:
	var at: Vector2=city.foot(CHUTE,city.DRAIN)
	if not can_divert() or not city.inside or city.raid.player.position.distance_to(at)>56: return
	var parcel := GridInventory.new(4,3)
	for stack in freight.items.duplicate():
		if stack.def_id in ["pot_feather","find_porter_badge"]: freight.transfer_to(stack,parcel)
	if parcel.items.is_empty(): return
	covert=true
	if travel_pass or recognized: breach()
	log_event("暗取",-1,0)
	city.raid._spawn_loot_bag(at,parcel,"暗渠货包")
	city.raid.chests.back().city=true
	AudioManager.play_sfx("sfx_rummage")
	_spawn_burst(true)

func _spawn_burst(below: bool) -> void:
	_crate=Sprite2D.new()
	_crate.texture=preload("res://assets/sprites/furniture/field_cache.png")
	_crate.hframes=3
	_crate.vframes=2
	_crate.position=Vector2(0,8 if below else -30)
	if below:
		_crate.z_index=20
		_chute_signal.hide()
	add_child(_crate)
	var t := _crate.create_tween()
	if not below: t.tween_property(_crate,"position",Vector2(20,-58),.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(_crate,"position",Vector2(0,244 if below else -12),.48 if below else .27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_crate.queue_free)

func _unload() -> void:
	var site: Dictionary=city.stock[destination]
	var bin: GridInventory=site.container
	for stack in freight.items.duplicate():
		freight.transfer_to(stack,bin)
	if not freight.items.is_empty():
		city.raid._spawn_loot_bag(position,freight,"灯车行货箱")
		city.raid.chests.back().city=true
	city.raid._set_lid(site,is_same(city.raid._open_chest,site))
	if travel_pass and escorted>=maxf(400.,(position.x-contracted_at)*.65) and city.raid.player.position.distance_to(position)<210.:
		log_event("送达",0,1)
		_say("货齐了，赤鸦记你一功。")
	stage=Stage.DELIVERED
	unloading=1.2
	AudioManager.play_sfx_at("sfx_pack",position,-3,.05,320)

func tick(dt: float,col: float) -> void:
	if not begun:
		if col<78: return
		begun=true
		_say("灯车东行，可搭伴！")
	if counter.visible:
		if not at_cart(): counter.close_modal()
		else: return
	elapsed+=dt
	if not active():
		unloading=maxf(0,unloading-dt)
		visible=unloading>0
		if visible: queue_redraw()
		return
	if stage==Stage.MOVING:
		var next: Vector2=city.foot(stops.front())
		var old := position.x
		position=position.move_toward(next,102.*dt)
		turning+=(position.x-old)/13.
		var escort_offset: Vector2=city.raid.player.position-position
		if travel_pass and absf(escort_offset.x)<210 and absf(escort_offset.y)<75:
			escorted+=position.x-old
		if int(turning/3.14)!=_wheel_beat:
			_wheel_beat=int(turning/3.14)
			AudioManager.play_sfx_at("sfx_step_wood",position,-9,.09,225)
		if position==next:
			var station: int=stops.pop_front()
			if stops.is_empty(): _unload()
			else:
				stage=Stage.WAITING
				wait=6. if station==CHUTE else 2.5
				if station==CHUTE: AudioManager.play_sfx_at("sfx_lift_selector",position,-4,.04,370)
	elif wait>0:
		wait-=dt
	else: stage=Stage.MOVING
	_chute_signal.visible=can_divert()
	if _chute_signal.visible: _chute_signal.queue_redraw()
	queue_redraw()

func _draw() -> void:
	var moving := stage==Stage.MOVING
	var fade := 1. if active() else clampf(unloading*1.8,0.,1.)
	var tint := Color(1,1,1,fade)
	var y := roundf(sin(turning*3)*1.2) if moving else 0.
	draw_texture(COACH,Vector2(-56,-61+y),tint)
	for x in [-33,27]:
		draw_set_transform(Vector2(x,-13),turning)
		draw_texture(WHEEL,Vector2(-13,-13),tint)
	draw_set_transform(Vector2.ZERO)
	var light := Vector2(49,-41+y)
	draw_circle(light,11+sin(elapsed*7),Color(1,.58,.17,.19*fade))
	draw_circle(light,3,Color(1,.88,.5,fade))
	var step := int(elapsed*9)%4 if moving or stage==Stage.RAIDED else 0
	var run := (1.-fade)*48.
	draw_set_transform(Vector2(-59-run,0),0,Vector2(-1 if stage==Stage.RAIDED else 1,1))
	draw_texture_rect_region(PORTER,Rect2(-50,-54,100,54),Rect2(step*100,54,100,54),tint)
	draw_set_transform(Vector2.ZERO)
	if active():
		draw_texture_rect(GUILD,Rect2(-10,-84+roundf(2*sin(elapsed*3)),20,20),false)

func _draw_chute() -> void:
	var floor_y: float=(city.DRAIN-city.STREET)*16.
	var drop := Vector2(0,floor_y-68+roundf(3*sin(elapsed*5)))
	_chute_signal.draw_circle(drop,14,Color("#17122bdc"))
	_chute_signal.draw_texture_rect(GUILD,Rect2(drop-Vector2(12,12),Vector2(24,24)),false)
	for i in 3:
		var y := 16+i*50+floorf(fmod(elapsed*70,50.))
		_chute_signal.draw_rect(Rect2(-2,y,4,6),Color("#efc072"))
		_chute_signal.draw_rect(Rect2(-4,y+4,8,2),Color("#ffe39a"))
		_chute_signal.draw_rect(Rect2(-2,y+6,4,2),Color("#ffe39a"))

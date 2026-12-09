extends "res://scenes/preview/first_chest.gd"
## Playable first-mine fitting and encounter scene, using the normal equipment, loot and enemy systems.

const KITS := [
	["矿工", "helm_t1_miner", "arm_t1_leather", "legs_t1_cloth", "wpn_sbow_t1_oak", "bag_delver", "rig_scout"],
	["暗影猎手", "helm_t2_hood", "arm_t3_spider", "legs_t2_scout", "wpn_sbow_t1_bone", "bag_darkmoon", "rig_hunter"],
	["铁卫", "helm_t2_steel", "arm_inquisitor_plate", "legs_t4_plate", "wpn_shd_t4_tower", "bag_t3_tactical", "rig_t4_commando"],
	["烬龙骑士", "helm_t5_dragon", "arm_t5_obsidian", "legs_t5_dragon", "wpn_lbow_t5_dragonbone", "bag_abyss_expedition", "rig_abyss_tactical"],
	["虚空冠卫", "helm_t6_void", "arm_t6_sovereign", "legs_t6_phantom", "wpn_lbow_t5_void", "bag_t6_void_pack", "rig_t6_sovereign"],
]
const WEAPON_SAMPLES := [
	"wpn_blade_t3_katana", "wpn_mace_t4_inquisitor", "wpn_spear_t2_halberd", "wpn_lbow_t5_dragonbone",
	"wpn_flail_t3_spiked", "wpn_shd_t4_tower", "wpn_dag_t2_dirk", "wpn_shortsword", "wpn_axe_t2_battle",
	"wpn_crossbow", "wpn_musket", "wpn_scattergun", "wpn_sbow_t1_oak",
]
const SLOTS := ["helmet", "armor", "legs", "primary", "bag", "rig"]
const ENCOUNTERS := [
	"mimic", "spore_bomber", "sniper_skeleton", "lava_golem", "goblin_bomber", "cave_spider",
	"bat", "slime", "skeleton", "abyss_shieldbearer", "shadow_assassin", "crimson_warlock",
]
const FINDS := [
	"pot_heal", "ammo_lead", "med_antidote", "gift_blood_wine", "pot_crimson_elixir",
	"ore_copper", "ammo_silver_ap", "ore_gold", "ore_mithril", "ammo_abyss_tungsten",
	"acc_ore_magnet", "acc_ricochet_prism", "acc_rose_brooch", "acc_phoenix_totem", "acc_magic_quiver",
]

var _kit_index := 0
var _encounter_index := 0
var _boss_index := 0
var _encounter_layer: Node2D
var _preview_enemy: CaveEnemy
var _hint := Label.new()


func _ready() -> void:
	super._ready()
	for chest in chests:
		if chest.pos == Vector2(FIRST_MINE_CHEST * TileWorld.TILE_SIZE):
			var contents := GridInventory.new(8, 5)
			for id: String in FINDS:
				var item := ItemDB.get_item(id)
				contents.stock_loot(id, int(item.max_stack) if item.cat == "ammo" else 1)
			chest.container = contents
			chest.title = "矿道样品箱"
			break
	_hint.position = Vector2(9, 42)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.get_child(0).add_child(_hint)
	_fit_kit()
	GameState.state_changed.connect(_update_hint)


func _fit_kit() -> void:
	var kit: Array = KITS[_kit_index]
	var health_ratio := float(GameState.hp) / GameState.get_max_hp()
	for i in SLOTS.size():
		GameState.equip_item_by_id(SLOTS[i], kit[i+1], false)
	GameState.hp = roundi(health_ratio * GameState.get_max_hp())
	GameState.state_changed.emit()
	player.set_hotbar_slot(0)
	_update_hint()


func _next_weapon() -> void:
	var current := WEAPON_SAMPLES.find(GameState.equipped_weapon)
	var next_id: String = WEAPON_SAMPLES[(current + 1) % WEAPON_SAMPLES.size()]
	player._cancel_melee_swing()
	player.reload_timer = 0.0
	player._charge_hold_t = 0.0
	player._charge_ready_pinged = false
	GameState.equip_item_by_id("primary", next_id)
	var item := ItemDB.get_item(next_id)
	if item.get("wtype") == "ranged":
		GameState.primary_mag.count = int(item.mag_size)
	GameState.state_changed.emit()
	player.set_hotbar_slot(0)
	_update_hint()


func _update_hint() -> void:
	var weapon := ItemDB.get_item(GameState.equipped_weapon)
	var enemy_name := ""
	if is_instance_valid(_preview_enemy) and _preview_enemy.hp > 0:
		enemy_name = "　·　" + _preview_enemy._display_name()
		if _preview_enemy.is_boss(): enemy_name += "　阶段 %d" % _preview_enemy.boss_phase
	_hint.text = "%s · %s　 J 换武器　 V 换装　 E 搜箱　 Z 镜头\nN 换怪物　 B 换首领　 P 下一阶段%s" % [KITS[_kit_index][0], weapon.get("name", "空手"), enemy_name]


func _start_encounter(boss := false) -> void:
	if is_instance_valid(_encounter_layer):
		_encounter_layer.queue_free()
	_encounter_layer = Node2D.new()
	entity_layer.add_child(_encounter_layer)
	var at := Vector2((FIRST_MINE_CHEST + Vector2i(6, 0)) * TileWorld.TILE_SIZE)
	var kind: String
	if boss:
		kind = CaveEnemy.BOSS_KINDS[_boss_index]
		_boss_index = (_boss_index + 1) % CaveEnemy.BOSS_KINDS.size()
	else:
		kind = ENCOUNTERS[_encounter_index]
		_encounter_index = (_encounter_index + 1) % ENCOUNTERS.size()
	_preview_enemy = CaveEnemy.spawn(_encounter_layer, tile_world, at, kind)
	_preview_enemy.killed.connect(_on_preview_enemy_killed)
	_preview_enemy.boss_event.connect(func(_kind: String, _stage: String): _update_hint())
	_update_hint()


func _on_preview_enemy_killed(kind: String, pos: Vector2) -> void:
	_on_enemy_killed(kind, pos)
	_update_hint()


func _advance_preview_phase() -> void:
	if not is_instance_valid(_preview_enemy) or _preview_enemy.hp <= 0 or not _preview_enemy.is_boss(): return
	var threshold := CaveEnemy.SECOND_PHASE_HP
	if _preview_enemy.kind == "boss_warden":
		if _preview_enemy.boss_phase >= 3: return
		threshold = CaveEnemy.WARDEN_SECOND_HP if _preview_enemy.boss_phase == 1 else CaveEnemy.WARDEN_THIRD_HP
	elif _preview_enemy.boss_phase >= 2:
		return
	_preview_enemy.hp = mini(_preview_enemy.hp, floori(_preview_enemy.max_hp * threshold))
	_preview_enemy._check_boss_phase_transitions(0.0, player)


func _sync_locks() -> void:
	super._sync_locks()
	if player != null: _hint.visible = not player.controls_locked


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not player.controls_locked:
		if event.keycode == KEY_V:
			_kit_index = (_kit_index + 1) % KITS.size()
			_fit_kit()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_J:
			_next_weapon()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_N, KEY_B]:
			_start_encounter(event.keycode == KEY_B)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_P:
			_advance_preview_phase()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

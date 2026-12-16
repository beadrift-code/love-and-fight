class_name WorldDrop
extends Node2D
## 挖矿、回收与手动丢弃的散件：重力弹跳 + 磁力吸附飞向玩家并自动尝试装入塔科夫网格背包

var item_id: String = "ore_copper"
var count: int = 1
var vel: Vector2 = Vector2.ZERO
var tile_world: TileWorld = null
var _age: float = 0.0
var _full_warn_cd: float = 0.0
var _spr: Sprite2D = null
var _original: ItemInstance
var _waiting_for_player_to_leave := false
var _found_in_raid := true
var _grounded := false
var discarded := false
var _half_height := 5.0
var _spin_vel := 0.0


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_item_id: String, p_count: int = 1, original: ItemInstance = null, found_in_raid := true) -> WorldDrop:
	if parent == null or p_item_id == "":
		return null
	var d := WorldDrop.new()
	d.tile_world = world
	d.item_id = p_item_id
	d.count = maxi(1, p_count)
	d._original = original
	d._found_in_raid = found_in_raid
	if original == null and ItemDB.get_item(p_item_id).get("cat") == "loot":
		d._original = ItemInstance.create(p_item_id, d.count)
		d._original.raid_count = d.count if found_in_raid else 0
	d._waiting_for_player_to_leave = original != null
	d.position = pos
	d.vel = Vector2(randf_range(-58.0, 58.0), randf_range(-155.0, -95.0))
	d._spin_vel = randf_range(-8.5, 8.5)
	parent.add_child(d)
	return d


func _ready() -> void:
	if item_id in ["ore_iron","ore_copper"] and not _waiting_for_player_to_leave:
		add_to_group("fallen_ore")
	z_index = 6
	_spr = Sprite2D.new()
	var idef: Dictionary = ItemDB.get_item(item_id)
	var icon_path: String = str(idef.get("icon", ""))
	if _original != null and not _original.searched:
		_spr.texture = InventorySkin.symbol("search")
	elif icon_path != "" and ResourceLoader.exists(icon_path):
		_spr.texture = load(icon_path) as Texture2D
		var texture_size := _spr.texture.get_size()
		var factor := minf(1.0, 20.0 / maxf(texture_size.x, texture_size.y))
		_spr.scale = Vector2.ONE * factor
	if _spr.texture != null:
		_half_height = maxf(2.0, _spr.texture.get_height() * _spr.scale.y * 0.5)
	if tile_world != null: _spr.material = tile_world.terrain_effect_material(false)
	add_child(_spr)


func _physics_process(delta: float) -> void:
	_age += delta
	if _full_warn_cd > 0.0:
		_full_warn_cd -= delta
	if _spr != null:
		if _grounded and absf(vel.y) < 12.0:
			_spr.rotation = rotate_toward(_spr.rotation, 0.0, 12.0 * delta)
		else:
			_spr.rotation += _spin_vel * delta

	# Check magnet attraction toward player
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and _age > 0.22:
		var p := players[0] as Node2D
		var to_p: Vector2 = (p.global_position + Vector2(0, -14)) - global_position
		var dist: float = to_p.length()
		# A quest item must be recoverable even at a dead end.
		if FirstDay.reserved(_original) and _age > 0.65:
			_waiting_for_player_to_leave = false
		if dist >= 64.0:
			_waiting_for_player_to_leave = false
		elif not _waiting_for_player_to_leave and (not discarded or _age >= 1.5):
			var idef_chk: Dictionary = ItemDB.get_item(item_id)
			var grade := _original.display_grade() if _original != null else (1 if idef_chk.get("cat") in GearCraft.ROLLABLE else ItemDB.get_item_rarity(item_id))
			var eq_slot: String = GameState.slot_for_item_def(item_id)
			var identified := _original == null or _original.searched
			var can_auto_equip := not discarded and identified and eq_slot != "" and count == 1 and GameState.equip_slots.get(eq_slot) == null and GameState.carrier_contents_fit(eq_slot, item_id)
			if can_auto_equip and eq_slot in ["primary","secondary"]:
				var partner: ItemInstance = GameState.equip_slots.secondary if eq_slot == "primary" else GameState.equip_slots.primary
				var kind := str(idef_chk.get("subtype",""))
				if kind == "shield": can_auto_equip = GameState.hand_type(partner) in GameState.SHIELD_PARTNERS
				elif GameState.hand_type(partner) == "shield": can_auto_equip = kind in GameState.SHIELD_PARTNERS
			if can_auto_equip or GameState.backpack.capacity_for_stack(item_id,1,_original != null and _original.insured,_original) > 0:
				position += to_p.normalized() * 230.0 * delta
				if dist < 14.0:
					if can_auto_equip:
						if _original == null:
							_original = ItemInstance.create(item_id)
							_original.raid_count = 1 if _found_in_raid else 0
						GameState.equip_item_instance(eq_slot, _original)
						GameState.discover_item(item_id)
						Fx.play_vfx(get_parent(), "hunter-pickup", global_position, 0.40)
						AudioManager.play_sfx("sfx_fit", -5.0, 0.1)
						Fx.float_text(get_parent(), global_position, "已装备 %s" % str(idef_chk.get("name", item_id)), ItemDB.get_rarity_info(grade).color)
						queue_free()
						return
					var rem: int
					if _original == null:
						rem = GameState.backpack.add_item_auto(item_id, count, false, true, _found_in_raid)
					elif not GameState.backpack.try_place_instance_auto(_original):
						rem = _original.count
					var picked: int = count - rem
					if picked > 0:
						if identified: GameState.discover_item(item_id)
						Fx.play_vfx(get_parent(), "hunter-pickup", global_position, 0.40)
						AudioManager.play_sfx("sfx_pack", -7.0, 0.12)
						var label := str(idef_chk.get("name",item_id)) if identified else "未鉴定物品"
						var rare := identified and grade >= 5
						var color: Color = ItemDB.get_rarity_info(grade if identified else 1).color
						Fx.float_text(get_parent(), p.global_position if rare else global_position,
							"+%d %s" % [picked,label], color.lightened(0.22) if rare else color, 1.0, rare)
					if rem <= 0:
						queue_free()
						return
					count = rem
			elif dist < 18.0 and _full_warn_cd <= 0.0:
				_full_warn_cd = 2.4
				Fx.float_text(get_parent(), global_position, "背包已满 · Tab 整理 / R 旋转", Color("#e85d68"))

	# Elastic tile gravity, wall bounce & multi-bounce floor settle
	vel.y = minf(vel.y + 480.0 * delta, 290.0)
	var drag_x: float = 220.0 if _grounded else 65.0
	vel.x = move_toward(vel.x, 0.0, drag_x * delta)
	var next_pos: Vector2 = position + vel * delta
	_grounded = false
	if tile_world != null:
		var tc_x: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, position.y))
		if tile_world.is_solid(tc_x.x, tc_x.y):
			vel.x = -vel.x * 0.48
			_spin_vel = -_spin_vel * 0.6
			next_pos.x = position.x
		var tc_y: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, next_pos.y + _half_height))
		if vel.y > 0.0 and (tile_world.is_solid(tc_y.x, tc_y.y) or (position.y + _half_height <= tc_y.y * TileWorld.TILE_SIZE and tile_world.is_platform(tc_y.x, tc_y.y))):
			next_pos.y = float(tc_y.y * TileWorld.TILE_SIZE) - _half_height
			if vel.y > 62.0:
				vel.y = -vel.y * 0.44
				vel.x *= 0.76
				_spin_vel *= 0.55
			else:
				vel.y = 0.0
				_spin_vel = 0.0
				_grounded = true
	position = next_pos

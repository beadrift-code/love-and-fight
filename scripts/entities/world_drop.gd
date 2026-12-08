class_name WorldDrop
extends Node2D
## 地下挖矿与怪物击杀爆出的实体战利品：重力弹跳 + 磁力吸附飞向玩家并自动尝试装入塔科夫网格背包

var item_id: String = "ore_copper"
var count: int = 1
var vel: Vector2 = Vector2.ZERO
var tile_world: TileWorld = null
var _age: float = 0.0
var _full_warn_cd: float = 0.0
var _spr: Sprite2D = null
var _original: ItemInstance
var _waiting_for_player_to_leave := false


static func spawn(parent: Node, world: TileWorld, pos: Vector2, p_item_id: String, p_count: int = 1, original: ItemInstance = null) -> WorldDrop:
	if parent == null or p_item_id == "":
		return null
	var d := WorldDrop.new()
	d.tile_world = world
	d.item_id = p_item_id
	d.count = maxi(1, p_count)
	d._original = original
	d._waiting_for_player_to_leave = original != null
	d.position = pos
	d.vel = Vector2(randf_range(-48.0, 48.0), randf_range(-135.0, -85.0))
	parent.add_child(d)
	return d


func _ready() -> void:
	z_index = 6
	_spr = Sprite2D.new()
	var idef: Dictionary = ItemDB.get_item(item_id)
	var icon_path: String = str(idef.get("icon", ""))
	if icon_path != "" and ResourceLoader.exists(icon_path):
		_spr.texture = load(icon_path) as Texture2D
		var texture_size := _spr.texture.get_size()
		var factor := minf(1.0, 20.0 / maxf(texture_size.x, texture_size.y))
		_spr.scale = Vector2.ONE * factor
	add_child(_spr)


func _physics_process(delta: float) -> void:
	_age += delta
	if _full_warn_cd > 0.0:
		_full_warn_cd -= delta
	if _spr != null:
		_spr.position.y = roundf(sin(_age * 5.0) * 2.0)

	# Check magnet attraction toward player
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and _age > 0.22:
		var p := players[0] as Node2D
		var to_p: Vector2 = (p.global_position + Vector2(0, -14)) - global_position
		var dist: float = to_p.length()
		if dist >= 64.0:
			_waiting_for_player_to_leave = false
		elif not _waiting_for_player_to_leave:
			var idef_chk: Dictionary = ItemDB.get_item(item_id)
			var eq_slot: String = GameState.slot_for_item_cat(str(idef_chk.get("cat", "")))
			var can_auto_equip := eq_slot != "" and count == 1 and GameState.equip_slots.get(eq_slot) == null and GameState.carrier_contents_fit(eq_slot, item_id)
			if can_auto_equip or GameState.backpack.has_space_for(item_id, 1, _original != null and _original.insured):
				position += to_p.normalized() * 230.0 * delta
				if dist < 14.0:
					if can_auto_equip:
						GameState.equip_item_instance(eq_slot, _original if _original != null else ItemInstance.create(item_id))
						Fx.play_vfx(get_parent(), "hunter-pickup", global_position, 0.40)
						AudioManager.play_sfx("sfx_reload", -5.0, 0.1)
						Fx.float_text(get_parent(), global_position, "★ 直接装备 %s!" % str(idef_chk.get("name", item_id)), ItemDB.get_item_color(item_id))
						queue_free()
						return
					var rem: int
					if _original == null:
						rem = GameState.backpack.add_item_auto(item_id, count)
					elif not GameState.backpack.try_place_instance_auto(_original):
						rem = _original.count
					var picked: int = count - rem
					if picked > 0:
						Fx.play_vfx(get_parent(), "hunter-pickup", global_position, 0.40)
						AudioManager.play_sfx("sfx_coin", -7.0, 0.12)
						Fx.float_text(get_parent(), global_position, "+%d %s" % [picked, str(idef_chk.get("name", item_id))], ItemDB.get_item_color(item_id))
					if rem <= 0:
						queue_free()
						return
					count = rem
			elif dist < 18.0 and _full_warn_cd <= 0.0:
				_full_warn_cd = 2.4
				Fx.float_text(get_parent(), global_position, "背包空间不足！(Tab整理/R旋转)", Color("#e85d68"))

	# Simple tile gravity & floor stop
	vel.y = minf(vel.y + 420.0 * delta, 260.0)
	vel.x = move_toward(vel.x, 0.0, 140.0 * delta)
	var next_pos: Vector2 = position + vel * delta
	if tile_world != null:
		var tc_x: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, position.y))
		if tile_world.is_solid(tc_x.x, tc_x.y):
			vel.x = -vel.x * 0.4
			next_pos.x = position.x
		var tc_y: Vector2i = tile_world.world_to_tile(Vector2(next_pos.x, next_pos.y + 5.0))
		if vel.y > 0.0 and (tile_world.is_solid(tc_y.x, tc_y.y) or tile_world.is_platform(tc_y.x, tc_y.y)):
			next_pos.y = float(tc_y.y * TileWorld.TILE_SIZE) - 5.0
			vel.y = 0.0
	position = next_pos

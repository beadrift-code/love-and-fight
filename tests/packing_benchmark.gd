extends SceneTree
## Compare packing decisions on identical loot. Run with --headless --script res://tests/packing_benchmark.gd.

const TRIALS := 48
const SHALLOW := [["normal", 1], ["normal", 1], ["special", 1]]
const VAULT := [["special", 1], ["high", 2], ["locked_vault", 3]]
const POLICIES := ["箱内顺序", "每格估值", "每格估值＋安全箱和胸挂"]
var db: Node


func _initialize() -> void:
	call_deferred("_run")


func _stats() -> Dictionary:
	return {"offered": 0, "taken": 0, "partial": 0, "value": 0, "earned": 0, "all_taken": 0}


func _stack_value(item: ItemInstance) -> int:
	return item.unit_value() * item.count


func _higher_value_per_cell(a: ItemInstance, b: ItemInstance) -> bool:
	var first := _stack_value(a) * b.get_size().x * b.get_size().y
	var second := _stack_value(b) * a.get_size().x * a.get_size().y
	return a.uid < b.uid if first == second else first > second


func _collect(source: GridInventory, pack: GridInventory, stats: Dictionary, choose_by_value: bool, secure: GridInventory = null) -> bool:
	var chest := source.copy_layout()
	var order := chest.items.duplicate()
	if choose_by_value:
		order.sort_custom(_higher_value_per_cell)
	var emptied := true
	for item: ItemInstance in order:
		item.searched = true
		var def: Dictionary = db.get_item(item.def_id)
		var count := item.count
		var moved := 0
		if secure != null and def.cat in ["loot", "gift"]:
			moved = chest.transfer_to(item, secure)
		if moved < count:
			moved += chest.transfer_to(item, pack)
		stats.offered += 1
		stats.value += item.unit_value() * count
		stats.earned += item.unit_value() * moved
		if moved == count:
			stats.taken += 1
		else:
			emptied = false
			if moved > 0: stats.partial += 1
	return emptied


func _run() -> void:
	db = root.get_node("ItemDB")
	var state := root.get_node("GameState")
	var raid = load("res://scenes/preview/field_kit.tscn").instantiate()
	root.add_child(raid)
	for chest: Dictionary in raid.chests:
		if chest.title != "矿道样品箱": continue
		for by_value: bool in [false, true]:
			var pack: GridInventory = state.backpack.copy_layout()
			var sample := _stats()
			_collect(chest.container, pack, sample, by_value)
			print("sample, by_value=", by_value, ", free=", pack.free_cells(), " ", JSON.stringify(sample))

	state.reset_new_game()
	for route: Array in [SHALLOW, VAULT]:
		var totals := [_stats(), _stats(), _stats()]
		for trial in TRIALS:
			var rng := RandomNumberGenerator.new()
			rng.seed = 202699 + trial * 223
			var packs := [state.backpack.copy_layout(), state.backpack.copy_layout(), state.backpack.copy_layout()]
			var secure: GridInventory = state.safe_box.copy_layout()
			var rig: GridInventory = state.rig_inv.copy_layout()
			var complete := [true, true, true]
			raid.raid_seed = rng.seed
			for index in route.size():
				var stop: Array = route[index]
				var depth: int = stop[1]
				var cell := Vector2i(30 + index*32,[28,84,144][depth-1])
				var pos := Vector2(cell*int(raid.tile_world.TILE_SIZE))
				assert(raid._depth_tier_for_ty(raid.tile_world.world_to_tile(pos-Vector2.DOWN).y)==depth)
				raid._spawn_typed_container(rng, pos, stop[0], depth, false)
				var chest: GridInventory = raid.chests.back().container
				for policy in totals.size():
					if not _collect(chest, packs[policy], totals[policy], policy > 0, secure if policy == 2 else null):
						complete[policy] = false
				# Between boxes the player can open their pack and move ammunition to the rig.
				var field_pack: GridInventory = packs[2]
				for item: ItemInstance in field_pack.items.duplicate():
					if db.get_item(item.def_id).cat == "ammo":
						field_pack.transfer_to(item, rig)
			for policy in totals.size():
				if complete[policy]: totals[policy].all_taken += 1
		for policy in totals.size():
			print(route, " ", POLICIES[policy], " ", JSON.stringify(totals[policy]))
	raid.free()
	quit()

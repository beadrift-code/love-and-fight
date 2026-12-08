extends HomesteadScene
## Isolated furnishing and conversation presets. E talks, V changes resident, Z changes zoom.

const DETAIL_ZOOM := TileWorld.WORLD_ZOOM * 2.0
const RESIDENTS := ["vivian", "arachne", "luna", "ignis", "celine"]
const ROOMS := [
	["furn_coffin_bed", "furn_wine_cabinet", "furn_crimson_rug"],
	["furn_silk_hammock", "furn_silk_canopy", "furn_silk_carpet"],
	["furn_jelly_bed", "furn_alchemy_shelf", "furn_slime_fountain"],
	["furn_gold_hoard_bed", "furn_dragon_throne", "furn_obsidian_brazier"],
	["furn_prayer_cot", "furn_astral_orrery", "furn_star_altar"],
]

var _resident_index := 0
var _sample_props: Array[int] = []


func _ready() -> void:
	SaveSystem.save_path = "user://estate_room_art_preview.json"
	GameState.reset_new_game()
	_arrange_room()
	super._ready()
	var hint := Label.new()
	hint.text = "V 换伙伴    Z 切换镜头"
	hint.position = Vector2(9, 41)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.get_child(0).add_child(hint)
	_stand_by_resident()
	cam.zoom = DETAIL_ZOOM
	_frame_conversation(false)


func _arrange_room() -> void:
	var gid: String = RESIDENTS[_resident_index]
	var profile := ItemDB.get_girl(gid)
	var room: Dictionary = GameState.lair_rooms[1]
	for other: String in RESIDENTS:
		GameState.girls_state[other].status = "settled" if other == gid else "away"
		GameState.girls_state[other].lair_idx = 1 if other == gid else -1
	room.resident_id = gid
	room.wallpaper = profile.theme
	for i in range(GameState.placed_furniture.size()-1, -1, -1):
		if GameState.placed_furniture[i].uid in _sample_props:
			GameState.placed_furniture.remove_at(i)
	_sample_props.clear()
	for i in range(3):
		var id: String = ROOMS[_resident_index][i]
		var furniture := ItemDB.get_furniture(id)
		var x := int([106, 116, 109][i])
		if i == 2 and int(furniture.th) > 1: x = 113
		GameState._seed_furniture(id, 1, x, GROUND_Y - int(furniture.th))
		_sample_props.append(int(GameState.placed_furniture.back().uid))
	if GameState.count_all_owned(profile.fav_gift) == 0:
		GameState.stash.add_item_auto(profile.fav_gift, 1)


func _stand_by_resident() -> void:
	var sprite: Sprite2D = _girl_ai[RESIDENTS[_resident_index]].spr
	player.position = Vector2(sprite.position.x - 36, GROUND_Y * 16 - 1)
	player.velocity = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Z:
			Fx.finish_camera_punch(cam)
			cam.zoom = TileWorld.WORLD_ZOOM if cam.zoom == DETAIL_ZOOM else DETAIL_ZOOM
			_frame_conversation(romance_modal.visible)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_V and not _any_modal_open() and not build_mode:
			_resident_index = (_resident_index + 1) % RESIDENTS.size()
			_arrange_room()
			_on_furniture_or_room_updated()
			_stand_by_resident()
			_frame_conversation(false)
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

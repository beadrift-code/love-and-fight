extends RefCounted
## A finish belongs to one restored object. It never changes collection rarity.
enum Grade { NONE, SOUND, FINE, MASTER }
const TITLES := ["","完好","精工","典藏"]
const BONUS := [0,0,8,18]
const SIGNS := {
	"find_lens_grinding_jig":["初星印","井底磨出的第一片镜，献给星空。"],
	"find_escapement_model":["夜校钟记","末班钟响，学徒的第一课才开始。"],
	"find_choir_lark":["余音谱记","留一把空椅，给还没唱完的人。"],
}


static func roll(seed_value: int, day: int, id: String) -> Dictionary:
	# A commission survives retries, ingredient swaps, changes in inventory order
	# and unrelated RNG use. Only the tower rolls a finish, never a mined copy.
	var rng := RandomNumberGenerator.new()
	rng.seed=("%d/clock/%d/%s"%[seed_value,day,id]).hash()
	var draw:=rng.randi_range(0,99)
	var grade:=Grade.MASTER if draw<8 else (Grade.FINE if draw<35 else Grade.SOUND)
	var signed:=grade==Grade.MASTER or (grade==Grade.FINE and rng.randi_range(1,6)==1)
	return {"grade":grade,"mark":signed}


static func read(id: String, raw: Variant) -> Dictionary:
	if not SIGNS.has(id) or not raw is Dictionary: return {}
	var grade:=int(raw.get("grade",0))
	if grade<Grade.SOUND or grade>Grade.MASTER: return {}
	return {"grade":grade,"mark":grade==Grade.MASTER or (grade==Grade.FINE and raw.get("mark",false))}


static func bonus(finish: Dictionary) -> int:
	return int(BONUS[int(finish.get("grade",0))])+(6 if finish.get("mark",false) else 0)


static func caption(id: String, finish: Dictionary) -> String:
	if finish.is_empty(): return ""
	var title:=Loc.t(TITLES[int(finish.grade)])
	if finish.mark: title+=" · "+Loc.t(SIGNS[id][0])
	return title

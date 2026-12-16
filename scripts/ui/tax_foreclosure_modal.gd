class_name TaxForeclosureModal
extends CanvasLayer

const Desk := preload("res://scripts/ui/estate_desk.gd")

var _summary: Label
var _retry: Button
var _menu: Button
var _notice: Label


func _ready() -> void:
	layer = 46
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.09, 0.045, 0.055, 0.84)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Desk.panel(center)
	panel.custom_minimum_size.x = 350
	var paper := InventorySkin.column(panel, 8)
	Desk.place_header(paper, "clock", "庄园已被查封", "教会催缴令", Desk.RED)
	_summary = Desk.label(paper, "", Desk.CREAM)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InventorySkin.rule(paper)
	var actions := InventorySkin.row(paper, 8)
	_retry = Desk.button(actions, "重试本税季", _retry_season, true)
	_menu = Desk.button(actions, "返回主菜单", func(): get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	_notice = Desk.label(paper, "", Desk.RED)
	_notice.hide()


func open_modal() -> void:
	if visible: return
	var debt := int(GameState.business.get("arrears", 0))
	var deadline := int(GameState.business.get("deadline", 0))
	var retry_day := SaveSystem.tax_retry_day()
	_summary.text = "宽限期于第 %d 天结束，尚欠 %s。" % [deadline, GameState.format_money(debt)]
	if retry_day > 0:
		_summary.text += "\n可回到第 %d 天重新筹款，查封前的存档将归档。" % retry_day
	_notice.hide()
	_retry.disabled = retry_day == 0
	show()
	(_menu if _retry.disabled else _retry).grab_focus()


func _retry_season() -> void:
	if not SaveSystem.retry_tax_season():
		_notice.text = "重试存档写入失败，请检查存储空间后再试。"
		_notice.show()
		return
	get_tree().change_scene_to_file("res://scenes/world/homestead.tscn")

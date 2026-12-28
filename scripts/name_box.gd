class_name NameBox
extends Control
## A small box that asks for the player's name.
var _panel: Panel
var _edit: LineEdit
var _then: Callable

func _ready() -> void:
	var sheet := UI.shade(self)
	_panel = UI.panel(sheet, Rect2(0, 0, 540, 270))
	UI.label(_panel, "What's your name?", Rect2(36, 24, 468, 50), 32, 800)
	_edit = LineEdit.new()
	UI.put(_edit, 36, 92, 468, 60)
	_edit.max_length = 12
	_edit.text_submitted.connect(func(_t): _done(true))
	_panel.add_child(_edit)
	UI.button(_panel, "Skip", Rect2(190, 182, 140, 60), _done.bind(false))
	UI.button(_panel, "Save", Rect2(344, 182, 160, 60), _done.bind(true), true)
	hide()

func ask(area: Vector2, then: Callable) -> void:
	_then = then
	if UI.web() and UI.phone(): # a phone browser only opens its keyboard for its own boxes
		var typed = JavaScriptBridge.eval("prompt(\"What's your name?\", %s)" % JSON.stringify(Scores.player()), true)
		if typed is String:
			Scores.set_player(typed)
		then.call()
		return
	UI.put(_panel, (area.x - 540) / 2, area.y * .2, 540, 270)
	_edit.text = Scores.player()
	show()
	_edit.grab_focus()
	_edit.select_all()

func _done(keep: bool) -> void:
	if keep:
		Scores.set_player(_edit.text)
	hide()
	_then.call()

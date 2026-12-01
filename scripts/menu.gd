extends Control
## 主菜单：新游戏 / 继续。样式与店内 UI 一致，存档路径与主场景共用。

const SAVE_PATH := "user://guild_inn_save.json"
const MAIN_SCENE := "res://scenes/main.tscn"


func _ready() -> void:
	var th := UITheme.make_theme()
	theme = th
	for c in get_children():
		if c is Control:
			c.theme = th
	var new_btn: Button = $Panel/VBox/NewGameBtn
	var cont_btn: Button = $Panel/VBox/ContinueBtn
	new_btn.pressed.connect(_on_new_game)
	cont_btn.pressed.connect(_on_continue)
	if FileAccess.file_exists(SAVE_PATH):
		cont_btn.disabled = false
		cont_btn.text = "🔔 继续"
	else:
		cont_btn.disabled = true
		cont_btn.text = "🔔 继续（暂无存档）"


func _on_new_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		# 已有存档：先确认再清档，避免误删
		var dlg := ConfirmationDialog.new()
		dlg.dialog_text = "开新游戏会删除现在的存档，确定吗？"
		dlg.ok_button_text = "删除并重新开始"
		dlg.cancel_button_text = "取消"
		dlg.title = "确认新游戏"
		add_child(dlg)
		dlg.confirmed.connect(func():
			DirAccess.remove_absolute(SAVE_PATH)
			get_tree().change_scene_to_file(MAIN_SCENE)
		)
		dlg.popup_centered()
		return
	get_tree().change_scene_to_file(MAIN_SCENE)


func _on_continue() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	get_tree().change_scene_to_file(MAIN_SCENE)

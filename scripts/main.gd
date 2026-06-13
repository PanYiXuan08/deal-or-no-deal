extends Node

## Main — 游戏主控制器，管理所有 UI 屏幕切换

const BOX_COUNT := 26
const BOX_COLS := 5
const SCREEN_W := 480.0
const SCREEN_H := 720.0

enum Screen { MAIN_MENU, GAME, RESULT }

var _gui: CanvasLayer = null
var _current_screen: Screen = Screen.MAIN_MENU


func _ready() -> void:
	_setup_gui()
	_connect_signals()
	_show_screen(Screen.MAIN_MENU)


# -- 信号处理 ------------------------------------------------------
func _on_game_state_changed(state: String) -> void:
	match state:
		"MAIN_MENU":
			_show_screen(Screen.MAIN_MENU)
		"SELECT_BOX":
			_show_screen(Screen.GAME)
			_refresh_game_screen()
		"OPEN_BOXES":
			_refresh_game_screen()
		"BANKER_OFFER":
			_refresh_game_screen()
			_show_banker_dialog()
		"FINAL_SWAP":
			_refresh_game_screen()
			_show_final_swap_dialog()
		"GAME_OVER":
			pass


func _on_box_opened(_box_number: int, _value: float) -> void:
	_refresh_amount_board()
	_refresh_box_buttons()


func _on_game_ended(own_value: float, accepted_deal: bool, deal_amount: float) -> void:
	_show_screen(Screen.RESULT)
	_show_result(own_value, accepted_deal, deal_amount)


# -- UI 构建 -------------------------------------------------------
func _setup_gui() -> void:
	_gui = CanvasLayer.new()
	_gui.name = "GUI"
	add_child(_gui)
	_build_main_menu()
	_build_game_screen()
	_build_result_screen()


func _build_main_menu() -> void:
	var menu := Control.new()
	menu.name = "MainMenu"
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gui.add_child(menu)
	
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.05, 0.08, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(bg)
	
	var title := Label.new()
	title.text = "一掷千金"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(0, 100)
	title.size = Vector2(SCREEN_W, 80)
	menu.add_child(title)
	
	var subtitle := Label.new()
	subtitle.text = "Deal or No Deal"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	subtitle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	subtitle.position = Vector2(0, 165)
	subtitle.size = Vector2(SCREEN_W, 40)
	menu.add_child(subtitle)
	
	var start_btn := Button.new()
	start_btn.text = "开始游戏"
	start_btn.add_theme_font_size_override("font_size", 28)
	start_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	start_btn.size = Vector2(200, 70)
	start_btn.add_theme_color_override("font_color", Color.WHITE)
	
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.2, 0.6, 0.2)
	_set_radius(btn_style, 15)
	start_btn.add_theme_stylebox_override("normal", btn_style)
	
	var btn_hover := StyleBoxFlat.new()
	btn_hover.bg_color = Color(0.25, 0.75, 0.25)
	_set_radius(btn_hover, 15)
	start_btn.add_theme_stylebox_override("hover", btn_hover)
	
	var btn_pressed := StyleBoxFlat.new()
	btn_pressed.bg_color = Color(0.15, 0.45, 0.15)
	_set_radius(btn_pressed, 15)
	start_btn.add_theme_stylebox_override("pressed", btn_pressed)
	
	start_btn.pressed.connect(_on_start_pressed)
	menu.add_child(start_btn)
	
	var rules := Label.new()
	rules.text = "26 个箱子，金额从 $0.01 到 $100 万\n选一个幸运箱，分轮排除其余箱子\n银行家会出价购买你的箱子\n接受交易？还是坚持到底？"
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD
	rules.add_theme_font_size_override("font_size", 13)
	rules.add_theme_color_override("font_color", Color(0.55, 0.55, 0.65))
	rules.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	rules.position = Vector2(0, -180)
	rules.size = Vector2(400, 140)
	menu.add_child(rules)


func _build_game_screen() -> void:
	var gs := Control.new()
	gs.name = "GameScreen"
	gs.set_anchors_preset(Control.PRESET_FULL_RECT)
	gs.visible = false
	_gui.add_child(gs)
	
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	gs.add_child(bg)
	
	# 顶部 HUD
	var hud := Panel.new()
	hud.name = "HUD"
	hud.size = Vector2(SCREEN_W, 55)
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.08, 0.12, 0.28)
	hud.add_theme_stylebox_override("panel", hud_style)
	gs.add_child(hud)
	
	var round_label := Label.new()
	round_label.name = "RoundLabel"
	round_label.position = Vector2(15, 10)
	round_label.size = Vector2(150, 35)
	round_label.add_theme_font_size_override("font_size", 18)
	round_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	hud.add_child(round_label)
	
	var status_label := Label.new()
	status_label.name = "StatusLabel"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.position = Vector2(SCREEN_W - 250, 10)
	status_label.size = Vector2(235, 35)
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	hud.add_child(status_label)
	
	# 金额面板
	var amount_panel := Panel.new()
	amount_panel.name = "AmountPanel"
	amount_panel.size = Vector2(140, SCREEN_H - 55)
	amount_panel.position = Vector2(SCREEN_W - 140, 55)
	var ap_style := StyleBoxFlat.new()
	ap_style.bg_color = Color(0.06, 0.1, 0.22)
	amount_panel.add_theme_stylebox_override("panel", ap_style)
	gs.add_child(amount_panel)
	
	var ap_title := Label.new()
	ap_title.text = " 金额面板"
	ap_title.add_theme_font_size_override("font_size", 13)
	ap_title.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	ap_title.position = Vector2(0, 0)
	ap_title.size = Vector2(140, 25)
	amount_panel.add_child(ap_title)
	
	var scroll := ScrollContainer.new()
	scroll.name = "AmountScroll"
	scroll.position = Vector2(0, 25)
	scroll.size = Vector2(140, SCREEN_H - 80)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	amount_panel.add_child(scroll)
	
	var amount_list := VBoxContainer.new()
	amount_list.name = "AmountList"
	amount_list.add_theme_constant_override("separation", 1)
	scroll.add_child(amount_list)
	
	_populate_amount_labels(amount_list)
	
	# 箱子网格
	var box_scroll := ScrollContainer.new()
	box_scroll.name = "BoxScroll"
	box_scroll.position = Vector2(0, 55)
	box_scroll.size = Vector2(SCREEN_W - 140, SCREEN_H - 55)
	box_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gs.add_child(box_scroll)
	
	var box_grid := GridContainer.new()
	box_grid.name = "BoxGrid"
	box_grid.columns = BOX_COLS
	box_grid.add_theme_constant_override("h_separation", 6)
	box_grid.add_theme_constant_override("v_separation", 6)
	box_grid.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box_grid.position = Vector2(10, 10)
	box_scroll.add_child(box_grid)
	
	_populate_box_buttons(box_grid)


func _build_result_screen() -> void:
	var rs := Control.new()
	rs.name = "ResultScreen"
	rs.set_anchors_preset(Control.PRESET_FULL_RECT)
	rs.visible = false
	_gui.add_child(rs)
	
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	rs.add_child(bg)
	
	var title := Label.new()
	title.text = "游戏结束"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(0, 80)
	title.size = Vector2(SCREEN_W, 60)
	rs.add_child(title)
	
	var detail_label := Label.new()
	detail_label.name = "DetailLabel"
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_label.add_theme_font_size_override("font_size", 20)
	detail_label.add_theme_color_override("font_color", Color.WHITE)
	detail_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	detail_label.position = Vector2(0, 170)
	detail_label.size = Vector2(SCREEN_W, 250)
	rs.add_child(detail_label)
	
	var restart_btn := Button.new()
	restart_btn.text = "再来一局"
	restart_btn.add_theme_font_size_override("font_size", 24)
	restart_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	restart_btn.size = Vector2(200, 60)
	restart_btn.add_theme_color_override("font_color", Color.WHITE)
	
	var r_style := StyleBoxFlat.new()
	r_style.bg_color = Color(0.2, 0.5, 0.7)
	_set_radius(r_style, 12)
	restart_btn.add_theme_stylebox_override("normal", r_style)
	
	var r_hover := StyleBoxFlat.new()
	r_hover.bg_color = Color(0.25, 0.6, 0.8)
	_set_radius(r_hover, 12)
	restart_btn.add_theme_stylebox_override("hover", r_hover)
	
	restart_btn.pressed.connect(_on_restart_pressed)
	rs.add_child(restart_btn)


# -- 箱子按钮 ------------------------------------------------------
func _populate_box_buttons(grid: GridContainer) -> void:
	var box_size := 52
	
	for i in range(1, BOX_COUNT + 1):
		var btn := Button.new()
		btn.name = "Box_%d" % i
		btn.text = str(i)
		btn.custom_minimum_size = Vector2(box_size, box_size)
		btn.add_theme_font_size_override("font_size", 18)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.set_meta("box_number", i)
		
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.8, 0.55, 0.1)
		_set_radius(style, 8)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 2
		style.border_color = Color(0.6, 0.4, 0.05)
		btn.add_theme_stylebox_override("normal", style)
		
		var hover_style := StyleBoxFlat.new()
		hover_style.bg_color = Color(0.95, 0.65, 0.15)
		_set_radius(hover_style, 8)
		hover_style.border_width_left = 2
		hover_style.border_width_right = 2
		hover_style.border_width_top = 2
		hover_style.border_width_bottom = 2
		hover_style.border_color = Color(0.8, 0.55, 0.1)
		btn.add_theme_stylebox_override("hover", hover_style)
		
		btn.pressed.connect(_on_box_pressed.bind(i))
		grid.add_child(btn)


func _populate_amount_labels(list: VBoxContainer) -> void:
	var all_values: Array[float] = GameManager.get_all_values_sorted()
	
	for value in all_values:
		var lbl := Label.new()
		lbl.text = _format_money(value)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl.size_flags_horizontal = Control.SIZE_FILL
		lbl.set_meta("amount", value)
		list.add_child(lbl)


# -- 屏幕切换 ------------------------------------------------------
func _show_screen(screen: Screen) -> void:
	_current_screen = screen
	var main_menu: Control = _gui.get_node_or_null("MainMenu")
	var game_screen: Control = _gui.get_node_or_null("GameScreen")
	var result_screen: Control = _gui.get_node_or_null("ResultScreen")
	
	if main_menu: main_menu.visible = (screen == Screen.MAIN_MENU)
	if game_screen: game_screen.visible = (screen == Screen.GAME)
	if result_screen: result_screen.visible = (screen == Screen.RESULT)


func _refresh_game_screen() -> void:
	_refresh_status_label()
	_refresh_amount_board()
	_refresh_box_buttons()


func _refresh_status_label() -> void:
	var game_screen: Control = _gui.get_node_or_null("GameScreen")
	if not game_screen: return
	var hud: Panel = game_screen.get_node_or_null("HUD")
	if not hud: return
	
	var status_label: Label = hud.get_node_or_null("StatusLabel")
	var round_label: Label = hud.get_node_or_null("RoundLabel")
	
	if not status_label or not round_label:
		return
	
	var state: String = GameManager.get_state()
	
	match state:
		"SELECT_BOX":
			status_label.text = "请选择你的幸运箱！"
			round_label.text = "准备开始"
		"OPEN_BOXES":
			var left: int = GameManager.get_boxes_to_open_count()
			status_label.text = "请打开 %d 个箱子" % left
			round_label.text = "第 %d 轮" % (GameManager.get_current_round() + 1)
		"BANKER_OFFER":
			status_label.text = "银行家已报价！"
		"FINAL_SWAP":
			status_label.text = "最终抉择！"
			round_label.text = "最终轮"


func _refresh_amount_board() -> void:
	var amount_list: VBoxContainer = _gui.get_node_or_null("GameScreen/AmountPanel/AmountScroll/AmountList")
	if not amount_list: return
	
	var opened_boxes: Array[int] = GameManager.get_opened_boxes()
	var opened_values: Array[float] = []
	for box in opened_boxes:
		opened_values.append(GameManager.get_box_value(box))
	
	for child in amount_list.get_children():
		if child is Label:
			var amount: float = child.get_meta("amount", 0.0)
			if amount in opened_values:
				child.add_theme_color_override("font_color", Color(0.3, 0.3, 0.3))
			else:
				if amount >= 50000:
					child.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
				elif amount >= 10000:
					child.add_theme_color_override("font_color", Color(1.0, 0.7, 0.2))
				elif amount >= 1000:
					child.add_theme_color_override("font_color", Color(1.0, 1.0, 0.5))
				else:
					child.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))


func _refresh_box_buttons() -> void:
	var box_grid: GridContainer = _gui.get_node_or_null("GameScreen/BoxScroll/BoxGrid")
	if not box_grid: return
	
	var player_box: int = GameManager.get_player_box()
	var opened_boxes: Array[int] = GameManager.get_opened_boxes()
	var state: String = GameManager.get_state()
	
	for child in box_grid.get_children():
		if child is Button:
			var box_num: int = child.get_meta("box_number", 0)
			
			if box_num in opened_boxes:
				var value: float = GameManager.get_box_value(box_num)
				child.text = _format_short_money(value)
				child.disabled = true
				var opened_style := StyleBoxFlat.new()
				opened_style.bg_color = Color(0.18, 0.18, 0.22)
				_set_radius(opened_style, 8)
				child.add_theme_stylebox_override("normal", opened_style)
				child.add_theme_font_size_override("font_size", 10)
			elif box_num == player_box:
				child.text = "★%d" % box_num
				child.disabled = true
				var player_style := StyleBoxFlat.new()
				player_style.bg_color = Color(0.8, 0.2, 0.2)
				_set_radius(player_style, 8)
				player_style.border_width_left = 3
				player_style.border_width_right = 3
				player_style.border_width_top = 3
				player_style.border_width_bottom = 3
				player_style.border_color = Color(1.0, 0.85, 0.2)
				child.add_theme_stylebox_override("normal", player_style)
				child.add_theme_font_size_override("font_size", 14)
			else:
				child.text = str(box_num)
				child.disabled = (state != "SELECT_BOX" and state != "OPEN_BOXES")
				child.add_theme_font_size_override("font_size", 18)


# -- 弹窗 ----------------------------------------------------------
func _show_banker_dialog() -> void:
	var offer: float = GameManager.get_banker_offer()
	
	var dialog := AcceptDialog.new()
	dialog.name = "BankerDialog"
	dialog.title = "🏦 银行家报价"
	dialog.size = Vector2(320, 220)
	dialog.set_anchors_preset(Control.PRESET_CENTER)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	dialog.add_child(vbox)
	
	var desc_label := Label.new()
	desc_label.text = "银行家出价购买你的箱子："
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.add_theme_font_size_override("font_size", 16)
	desc_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	vbox.add_child(desc_label)
	
	var amount_label := Label.new()
	amount_label.text = _format_money(offer)
	amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount_label.add_theme_font_size_override("font_size", 42)
	amount_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	vbox.add_child(amount_label)
	
	var question := Label.new()
	question.text = "接受交易吗？"
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_size_override("font_size", 17)
	question.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	vbox.add_child(question)
	
	dialog.add_button("✅ Deal 接受", true, "deal")
	dialog.add_button("❌ No Deal 拒绝", false, "nodeal")
	
	dialog.confirmed.connect(func():
		GameManager.accept_deal()
	)
	dialog.custom_action.connect(func(action: String):
		if action == "nodeal":
			GameManager.reject_deal()
	)
	
	_gui.add_child(dialog)
	dialog.popup_centered()


func _show_final_swap_dialog() -> void:
	var dialog := AcceptDialog.new()
	dialog.name = "FinalSwapDialog"
	dialog.title = "🔥 最终抉择"
	dialog.size = Vector2(340, 240)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	dialog.add_child(vbox)
	
	var title_label := Label.new()
	title_label.text = "只剩最后 2 个箱子！"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	vbox.add_child(title_label)
	
	var other_box: int = GameManager.get_unopened_other_box()
	var info_text := "你的箱子：★%d\n台上剩余：%d 号箱\n\n要交换箱子吗？" % [GameManager.get_player_box(), other_box]
	
	var info_label := Label.new()
	info_label.text = info_text
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.add_theme_font_size_override("font_size", 16)
	info_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	vbox.add_child(info_label)
	
	dialog.add_button("💰 Deal 接受报价", true, "deal")
	dialog.add_button("📦 保留我的箱子", false, "keep")
	dialog.add_button("🔄 交换箱子", false, "swap")
	
	dialog.confirmed.connect(func():
		GameManager.accept_deal()
	)
	dialog.custom_action.connect(func(action: String):
		match action:
			"keep":
				GameManager.reveal_final_box()
			"swap":
				GameManager.swap_box()
				GameManager.reveal_final_box()
	)
	
	_gui.add_child(dialog)
	dialog.popup_centered()


func _show_result(own_value: float, accepted_deal: bool, deal_amount: float) -> void:
	var result_screen: Control = _gui.get_node_or_null("ResultScreen")
	var detail_label: Label = result_screen.get_node_or_null("DetailLabel") if result_screen else null
	if not detail_label: return
	
	if accepted_deal:
		detail_label.text = "你接受了银行家的报价\n\n获得：%s\n\n你的箱子里原本是：\n%s" % [_format_money(deal_amount), _format_money(own_value)]
		if deal_amount > own_value:
			detail_label.text += "\n\n🎉 明智的选择！"
		else:
			detail_label.text += "\n\n😅 你的箱子更值钱..."
	else:
		detail_label.text = "你坚持到了最后！\n\n你的幸运箱里有：\n%s" % _format_money(own_value)
		if own_value >= 100000:
			detail_label.text += "\n\n🎉 太厉害了！"
		elif own_value >= 10000:
			detail_label.text += "\n\n👏 不错的收获！"
		else:
			detail_label.text += "\n\n😅 下次好运！"


# -- 信号连接 ------------------------------------------------------
func _connect_signals() -> void:
	GameManager.game_state_changed.connect(_on_game_state_changed)
	GameManager.box_opened.connect(_on_box_opened)
	GameManager.game_ended.connect(_on_game_ended)


# -- 按钮回调 ------------------------------------------------------
func _on_start_pressed() -> void:
	GameManager.start_new_game()


func _on_restart_pressed() -> void:
	GameManager.start_new_game()


func _on_box_pressed(box_number: int) -> void:
	var state: String = GameManager.get_state()
	if state == "SELECT_BOX":
		GameManager.select_player_box(box_number)
	elif state == "OPEN_BOXES":
		GameManager.open_box(box_number)


# -- 工具函数 ------------------------------------------------------
func _format_money(value: float) -> String:
	if value < 1.0:
		return "$%.2f" % value
	elif value < 1000.0:
		return "$%.0f" % value
	elif value < 1000000.0:
		return "$%.0fK" % (value / 1000.0)
	else:
		return "$1,000,000"


func _format_short_money(value: float) -> String:
	if value < 1.0:
		return "%.2f" % value
	elif value < 10000.0:
		return "%.0f" % value
	elif value < 1000000.0:
		return "%.0fK" % (value / 1000.0)
	else:
		return "1M"


func _set_radius(style: StyleBoxFlat, radius: int) -> void:
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius

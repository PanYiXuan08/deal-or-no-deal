extends Node

## GameManager — 游戏核心状态机（Autoload 单例）
## 管理 26 个箱子的金额分配、分轮淘汰、银行家报价、Deal/No Deal 决策

# -- 信号 ---------------------------------------------------------
signal game_state_changed(new_state: String)
signal box_opened(box_number: int, value: float)
signal banker_offer_made(offer: float)
signal game_ended(own_box_value: float, accepted_deal: bool, deal_amount: float)

# -- 常量 ---------------------------------------------------------
const BOX_VALUES: Array[float] = [
	0.01, 1.0, 5.0, 10.0, 25.0, 50.0, 75.0, 100.0,
	200.0, 300.0, 400.0, 500.0, 750.0, 1000.0, 5000.0,
	7500.0, 10000.0, 25000.0, 50000.0, 75000.0,
	100000.0, 200000.0, 300000.0, 400000.0, 500000.0,
	750000.0, 1000000.0
]

const BOX_COUNT := 26
const ROUNDS: Array[int] = [6, 5, 4, 3, 2, 1, 1, 1, 1, 1]

enum GameState { MAIN_MENU, SELECT_BOX, OPEN_BOXES, BANKER_OFFER, FINAL_SWAP, GAME_OVER }

# -- 变量 ---------------------------------------------------------
var _state: GameState = GameState.MAIN_MENU
var _box_values: Dictionary = {}
var _opened_boxes: Array[int] = []
var _player_box: int = -1
var _current_round: int = 0
var _boxes_to_open_this_round: int = 0
var _banker_offer: float = 0.0
var _pending_final_swap: bool = false


func get_state() -> String:
	match _state:
		GameState.MAIN_MENU:    return "MAIN_MENU"
		GameState.SELECT_BOX:   return "SELECT_BOX"
		GameState.OPEN_BOXES:   return "OPEN_BOXES"
		GameState.BANKER_OFFER: return "BANKER_OFFER"
		GameState.FINAL_SWAP:   return "FINAL_SWAP"
		GameState.GAME_OVER:    return "GAME_OVER"
	return "UNKNOWN"


func start_new_game() -> void:
	_reset_game()
	_state = GameState.SELECT_BOX
	game_state_changed.emit(get_state())


func select_player_box(box_number: int) -> void:
	assert(_state == GameState.SELECT_BOX)
	assert(box_number >= 1 and box_number <= BOX_COUNT)
	assert(not box_number in _opened_boxes)
	
	_player_box = box_number
	_current_round = 0
	_boxes_to_open_this_round = ROUNDS[_current_round]
	_pending_final_swap = false
	_state = GameState.OPEN_BOXES
	game_state_changed.emit(get_state())


func open_box(box_number: int) -> float:
	assert(_state == GameState.OPEN_BOXES)
	assert(box_number >= 1 and box_number <= BOX_COUNT)
	assert(box_number != _player_box)
	assert(not box_number in _opened_boxes)
	
	_opened_boxes.append(box_number)
	var value: float = _box_values[box_number]
	box_opened.emit(box_number, value)
	
	_boxes_to_open_this_round -= 1
	
	if _boxes_to_open_this_round <= 0:
		_banker_offer = _calculate_banker_offer()
		banker_offer_made.emit(_banker_offer)
		
		var unopened_count: int = _count_unopened()
		if unopened_count <= 2:
			_pending_final_swap = true
		
		_state = GameState.BANKER_OFFER
		game_state_changed.emit(get_state())
	
	return value


func accept_deal() -> void:
	assert(_state == GameState.BANKER_OFFER or _state == GameState.FINAL_SWAP)
	var own_value: float = _box_values[_player_box]
	_state = GameState.GAME_OVER
	game_ended.emit(own_value, true, _banker_offer)
	game_state_changed.emit(get_state())


func reject_deal() -> void:
	assert(_state == GameState.BANKER_OFFER)
	
	if _pending_final_swap:
		_pending_final_swap = false
		_state = GameState.FINAL_SWAP
	else:
		_current_round += 1
		_boxes_to_open_this_round = ROUNDS[_current_round]
		_state = GameState.OPEN_BOXES
	
	game_state_changed.emit(get_state())


func swap_box() -> void:
	assert(_state == GameState.FINAL_SWAP)
	var unopened: Array[int] = _get_unopened_boxes()
	var other_box: int = unopened[0] if unopened[0] != _player_box else unopened[1]
	_player_box = other_box


func reveal_final_box() -> void:
	assert(_state == GameState.FINAL_SWAP)
	var own_value: float = _box_values[_player_box]
	_state = GameState.GAME_OVER
	game_ended.emit(own_value, false, 0.0)
	game_state_changed.emit(get_state())


func get_player_box() -> int:
	return _player_box


func get_player_box_value() -> float:
	if _player_box > 0:
		return _box_values[_player_box]
	return 0.0


func get_banker_offer() -> float:
	return _banker_offer


func get_current_round() -> int:
	return _current_round


func get_boxes_to_open_count() -> int:
	return _boxes_to_open_this_round


func get_box_value(box_number: int) -> float:
	return _box_values.get(box_number, 0.0)


func is_box_opened(box_number: int) -> bool:
	return box_number in _opened_boxes


func get_opened_boxes() -> Array[int]:
	return _opened_boxes.duplicate()


func get_remaining_values() -> Array[float]:
	var result: Array[float] = []
	var unopened: Array[int] = _get_unopened_boxes()
	for box in unopened:
		result.append(_box_values[box])
	result.sort()
	return result


func get_all_values_sorted() -> Array[float]:
	var result: Array[float] = BOX_VALUES.duplicate()
	result.sort()
	return result


func get_unopened_boxes() -> Array[int]:
	return _get_unopened_boxes()


func get_unopened_other_box() -> int:
	var unopened: Array[int] = _get_unopened_boxes()
	for box in unopened:
		if box != _player_box:
			return box
	return -1


# -- 私有方法 ------------------------------------------------------
func _reset_game() -> void:
	_box_values.clear()
	_opened_boxes.clear()
	_player_box = -1
	_current_round = 0
	_boxes_to_open_this_round = 0
	_banker_offer = 0.0
	_pending_final_swap = false
	
	var shuffled: Array[float] = BOX_VALUES.duplicate()
	shuffled.shuffle()
	for i in range(BOX_COUNT):
		_box_values[i + 1] = shuffled[i]


func _count_unopened() -> int:
	return BOX_COUNT - _opened_boxes.size()


func _get_unopened_boxes() -> Array[int]:
	var result: Array[int] = []
	for i in range(1, BOX_COUNT + 1):
		if not i in _opened_boxes:
			result.append(i)
	return result


func _calculate_banker_offer() -> float:
	var remaining: Array[float] = get_remaining_values()
	if remaining.is_empty():
		return 0.0
	
	var total: float = 0.0
	for v in remaining:
		total += v
	var average: float = total / remaining.size()
	
	var remaining_ratio: float = float(remaining.size()) / float(BOX_COUNT)
	
	# 银行家系数：早期 ~55%, 后期 ~95%
	var coefficient: float = lerpf(0.55, 0.95, 1.0 - remaining_ratio)
	
	# 如果有高金额，略微降低系数
	var high_count: int = 0
	for v in remaining:
		if v >= 50000.0:
			high_count += 1
	var high_ratio: float = float(high_count) / maxf(float(remaining.size()), 1.0)
	coefficient -= high_ratio * 0.1
	
	coefficient = clampf(coefficient, 0.4, 0.98)
	
	return roundf(average * coefficient)

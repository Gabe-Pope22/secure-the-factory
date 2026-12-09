extends Node2D
class_name DataQueue

@export var request_data: Array[String] = []

const ITEM_W := 46
const ITEM_H := 26
const ITEM_GAP := 4
var item_nodes: Array[Node] = []
var _target_slot: int = -1
var _composer: bool = false
var _editing_enabled: bool = true


func _ready():
	rebuild_visuals()

func rebuild_visuals():
	for node in item_nodes:
		if is_instance_valid(node):
			node.queue_free()
	item_nodes.clear()
	
	# Header
	var header = Label.new()
	header.name = "Header"
	header.text = "── DATA QUEUE ──"
	header.position = Vector2(0, -25)
	header.add_theme_font_size_override("font_size", 14)
	add_child(header)
	item_nodes.append(header)
	
	# Draw each data item as a small box in a horizontal row
	for i in range(request_data.size()):
		var box = ColorRect.new()
		box.size = Vector2(ITEM_W, ITEM_H)
		box.position = Vector2(i * (ITEM_W + ITEM_GAP), 0)
		box.color = Color(0.2, 0.8, 0.6)
		box.name = "DataItem_" + str(i)
		add_child(box)
		
		var lbl = Label.new()
		lbl.text = request_data[i]
		lbl.size = Vector2(ITEM_W, ITEM_H)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)
		
		box.gui_input.connect(_on_box_gui_input.bind(i))
		item_nodes.append(box)

func dequeue() -> String:
	if request_data.size() > 0:
		var val = request_data.pop_front()
		rebuild_visuals()
		return val
	return ""
	
func set_slot(index: int, value: String) -> void:
	"""Overwrite one payload cell and re-render. The single mutation editors go through."""
	if index >= 0 and index < request_data.size():
		request_data[index] = value
		rebuild_visuals()


func configure_picker(candidates: Array[String], target_slot: int) -> void:
	"""Turn on the dropdown for a Model C level: fill options, wire selection, stamp the default."""
	_target_slot = target_slot
	var picker := get_node_or_null("PayloadPicker") as OptionButton
	if picker == null:
		return
	picker.clear()
	for c in candidates:
		picker.add_item(c)
	picker.visible = true
	picker.disabled = false
	if not picker.item_selected.is_connected(_on_picker_selected):
		picker.item_selected.connect(_on_picker_selected)
	if candidates.size() > 0:
		set_slot(target_slot, candidates[0])   # show a concrete value on the belt from the start

func _on_picker_selected(index: int) -> void:
	var picker := get_node_or_null("PayloadPicker") as OptionButton
	if picker:
		set_slot(_target_slot, picker.get_item_text(index))

func set_editing_enabled(enabled: bool) -> void:
	"""Lock the dropdown while the robot is running; unlock on reset."""
	_editing_enabled = enabled
	var picker := get_node_or_null("PayloadPicker") as OptionButton
	if picker and picker.visible:
		picker.disabled = not enabled

func reapply_picker() -> void:
	"""After a reset restores request_data from input_data, re-stamp the player's current choice
	so the belt shows what they'll actually run."""
	var picker := get_node_or_null("PayloadPicker") as OptionButton
	if picker and picker.visible and _target_slot >= 0 and picker.selected >= 0:
		set_slot(_target_slot, picker.get_item_text(picker.selected))
		

func enable_composer() -> void:
	_composer = true
	
func is_drop_target(global_pos: Vector2) -> bool:
	"""True if a global point is inside the QueueBG tray — the palette's drop hit-box."""
	var bg := get_node_or_null("QueueBG") as ColorRect
	if bg:
		return Rect2(bg.global_position, bg.size).has_point(global_pos)
	return false

func accept_dropped_byte(value: String, drop_global_pos: Vector2) -> void:
	if not (_composer and _editing_enabled):
		return
	request_data.insert(_index_for_global_x(drop_global_pos.x), value)
	rebuild_visuals()

func _index_for_global_x(global_x: float) -> int:
	"""Which payload index a drop at this global X lands on (append if past the end)."""
	if request_data.size() == 0:
		return 0
	var local_x := global_x - global_position.x
	for i in range(request_data.size()):
		var mid := i * (ITEM_W + ITEM_GAP) + ITEM_W * 0.5
		if local_x < mid:
			return i
	return request_data.size()

func _on_box_gui_input(event: InputEvent, index: int) -> void:
	if not (_composer and _editing_enabled):
		return   # non-composer levels: boxes stay static exactly as before
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if index >= 0 and index < request_data.size():
			request_data.remove_at(index)
			rebuild_visuals()
	
func item_global_pos(i: int) -> Vector2:
	return to_global(Vector2(i * (ITEM_W + ITEM_GAP), 0) + Vector2(ITEM_W * 0.5, ITEM_H * 0.5))

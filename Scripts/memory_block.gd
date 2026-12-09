extends Node2D

var stored_value: String = "---"

func get_width() -> float:
	return %Belt_Slot.size.x

func set_data(value: String, color: Color = Color(1, 1, 1)):
	stored_value = value
	if has_node("Block_Item/Label"):
		$Block_Item/Label.text = value
	if has_node("Block_Item"):
		$Block_Item.color = color

func clear():
	stored_value = "---"
	if has_node("Block_Item/Label"):
		$Block_Item/Label.text = "---"
	if has_node("Block_Item"):
		$Block_Item.color = Color(0, 1, 0, 1)

func get_stored_value() -> String:
	return stored_value
	
func highlight(is_highlighted: bool):
	if is_highlighted:
		%Belt_Slot.color = Color(1, 1, 0, 1)
	else:
		%Belt_Slot.color = Color(0.605, 0.605, 0.605, 1)

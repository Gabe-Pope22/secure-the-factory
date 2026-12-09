extends Node2D
class_name PointerManifest

signal pointer_registered(pointer: PointerData)
signal pointer_updated(pointer: PointerData)
signal pointer_invalidated(pointer: PointerData)

var pointers: Dictionary = {}
@export var entry_scene: PackedScene

const ENTRY_START_Y := 35
const ENTRY_HEIGHT := 35

func register_pointer(name_val: String, address: int, memory: String):
	if pointers.has(name_val):
		return
		
	var new_ptr = PointerData.new()
	new_ptr.pointer_name = name_val
	new_ptr.target_address = address
	new_ptr.target_memory = memory
	new_ptr.state = PointerData.PointerState.VALID
	pointers[name_val] = new_ptr
	
	if entry_scene:
		var entry = entry_scene.instantiate()
		entry.name = name_val
		add_child(entry)
		entry.setup(new_ptr)
		entry.position = Vector2(10, ENTRY_START_Y + (pointers.size() - 1) * ENTRY_HEIGHT)
		
	pointer_registered.emit(new_ptr)

func update_pointer(name_val: String, new_address: int):
	if pointers.has(name_val):
		var ptr = pointers[name_val]
		ptr.target_address = new_address
		if has_node(name_val):
			get_node(name_val).update_visuals()
		pointer_updated.emit(ptr)

func invalidate_pointer(name_val: String, new_state: int = PointerData.PointerState.DANGLING):
	if pointers.has(name_val):
		var ptr = pointers[name_val]
		ptr.state = new_state
		if has_node(name_val):
			get_node(name_val).update_visuals()
		pointer_invalidated.emit(ptr)

func get_pointer(name_val: String) -> PointerData:
	return pointers.get(name_val, null)

func flash_pointer(name_val: String):
	"""Briefly highlight a pointer entry to show it's being dereferenced."""
	if has_node(name_val):
		var entry_node = get_node(name_val)
		if entry_node.has_node("ColorRect"):
			var rect = entry_node.get_node("ColorRect")
			var orig_color = rect.color
			rect.color = Color(1, 1, 0, 1)  # yellow flash
			var tween = create_tween()
			tween.tween_property(rect, "color", orig_color, 0.5)

func reset():
	pointers.clear()
	# Remove pointer entries but keep background + header
	for child in get_children():
		if child.name != "Background" and child.name != "Header":
			child.queue_free()

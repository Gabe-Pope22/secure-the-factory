extends Node2D

# TODO(art): replace HeapBlock.tscn ColorRect with storage-rack/box artwork (handoff #6).

@export var heap_block: PackedScene

var config: HeapData:
	set(value):
		config = value

var blocks: Dictionary = {}   # addr → Node2D (the HeapBlock instance)
var _next_y := 30              # vertical stacking position for new blocks

const BLOCK_HEIGHT := 50
const BLOCK_GAP := 8


func allocate_visual(addr: int, size: int, label_text: String):
	"""Create a labeled block in the heap area."""
	var new_block = heap_block.instantiate()
	new_block.position = Vector2(10, _next_y)
	new_block.name = "Block_" + str(addr)
	add_child(new_block)

	# Label the block with the pointer name
	if new_block.has_node("Label"):
		new_block.get_node("Label").text = label_text

	# Set color to unwritten (dark blue)
	if new_block.has_node("ColorRect"):
		new_block.get_node("ColorRect").color = Color(0.15, 0.15, 0.4, 1)

	blocks[addr] = new_block
	_next_y += BLOCK_HEIGHT + BLOCK_GAP


var _block_contents: Dictionary = {}   # addr → String (accumulated content)


func write_to_block(addr: int, value: String):
	"""Append a value to the block's stored content and update the label."""
	var block = blocks.get(addr, null)
	if block == null:
		return
	# Accumulate the content
	if not _block_contents.has(addr):
		_block_contents[addr] = ""
	_block_contents[addr] += value
	# Change color to written (blue)
	if block.has_node("ColorRect"):
		block.get_node("ColorRect").color = Color(0.2, 0.6, 1.0, 1)
	# Update label to show accumulated values
	if block.has_node("Label"):
		block.get_node("Label").text = _block_contents[addr]


func free_visual(addr: int):
	"""Grey out a freed block to show it's been released."""
	var block = blocks.get(addr, null)
	if block == null:
		return
	if block.has_node("ColorRect"):
		block.get_node("ColorRect").color = Color(0.3, 0.3, 0.3, 0.6)


func highlight_block(addr: int):
	var block = blocks.get(addr, null)
	if block == null:
		return
	if block.has_node("ColorRect"):
		block.get_node("ColorRect").color = Color(1, 1, 0, 1)


func get_block_global_pos(addr: int) -> Vector2:
	"""Return global position of a heap block for robot targeting."""
	var block = blocks.get(addr, null)
	if block:
		return block.global_position
	return global_position

func reset():
	# Keep the background and header label, only remove heap blocks
	for child in get_children():
		if child.name != "ColorRect" and child.name != "HeapLabel":
			child.queue_free()
	blocks.clear()
	_block_contents.clear()
	_next_y = 30

extends Node2D
class_name PointerEntry

var pointer: PointerData

func setup(p: PointerData):
	pointer = p
	update_visuals()

func update_visuals():
	if pointer == null:
		return
	var label = get_node_or_null("Label")
	if label:
		# Ambiguous format: "ptr_name -> memory @ address"
		# We omit the exact state (VALID/FREED/DANGLING) so the player has to figure it out
		label.text = pointer.pointer_name + " -> " + pointer.target_memory + " @ " + str(pointer.target_address)

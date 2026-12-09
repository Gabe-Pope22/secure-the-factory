extends Node2D
class_name InstructionNode

@export var data: InstructionData:
	set(value):
		data = value
		update_visuals()

const CARD_WIDTH := 200
const CARD_HEIGHT := 35

# Color mapping for instruction types (uses enum keys for safety)
const CARD_COLORS := {
	InstructionData.OpCode.ALLOC:   Color(0.2, 0.6, 1.0),   # blue (stack ALLOC default)
	InstructionData.OpCode.WRITE:   Color(0.9, 0.5, 0.1),   # orange
	InstructionData.OpCode.STRCPY:  Color(0.85, 0.15, 0.15),# red — unsafe stack copy
	InstructionData.OpCode.STRNCPY: Color(0.25, 0.7, 0.35), # green — safe stack copy
	InstructionData.OpCode.GETS:    Color(0.9, 0.2, 0.5),   # magenta — unsafe heap read
	InstructionData.OpCode.FGETS:   Color(0.2, 0.7, 0.6),   # teal — safe heap read
	InstructionData.OpCode.CHECK:   Color(0.3, 0.9, 0.3),   # green
	InstructionData.OpCode.FREE:    Color(0.6, 0.3, 0.8),   # purple
	InstructionData.OpCode.RETURN:  Color(0.9, 0.9, 0.2),   # yellow
	InstructionData.OpCode.CRIT:    Color(0.8, 0.2, 0.2),   # dark red
	InstructionData.OpCode.NOP:     Color(0.5, 0.5, 0.5),   # gray
}

# ALLOC splits its color by target so stack-vs-heap allocations are distinguishable
# even though they share an OpCode.
const ALLOC_HEAP_COLOR := Color(0.1, 0.4, 0.85)


func _ready():
	update_visuals()


func update_visuals():
	var bg = get_node_or_null("CardBG")
	var label = get_node_or_null("Label")

	if data == null:
		# Default NOP appearance
		if bg:
			bg.color = CARD_COLORS.get(InstructionData.OpCode.NOP, Color(0.5, 0.5, 0.5))
		if label:
			label.text = "NOP"
		return

	if bg:
		if data.op == InstructionData.OpCode.ALLOC and data.target == "heap":
			bg.color = ALLOC_HEAP_COLOR
		else:
			bg.color = CARD_COLORS.get(data.op, Color(0.5, 0.5, 0.5))
	if label:
		label.text = data.label if data.label != "" else str(InstructionData.OpCode.keys()[data.op])


func get_display_text() -> String:
	if data == null:
		return "NOP"
	return data.label if data.label != "" else str(InstructionData.OpCode.keys()[data.op])


func get_card_color() -> Color:
	if data == null:
		return CARD_COLORS.get(InstructionData.OpCode.NOP, Color(0.5, 0.5, 0.5))
	if data.op == InstructionData.OpCode.ALLOC and data.target == "heap":
		return ALLOC_HEAP_COLOR
	return CARD_COLORS.get(data.op, Color(0.5, 0.5, 0.5))

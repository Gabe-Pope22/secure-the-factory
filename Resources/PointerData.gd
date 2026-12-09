class_name PointerData
extends Resource

enum PointerState { VALID, DANGLING, NULL, FREED }

@export var pointer_name: String = ""      # e.g. "buffer_ptr", "ret_addr_ptr"
@export var target_address: int = -1       # address on stack/heap this points to
@export var target_memory: String = "stack" # "stack" or "heap"
@export var state: PointerState = PointerState.NULL

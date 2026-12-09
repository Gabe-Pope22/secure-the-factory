extends Resource
class_name HeapData

signal fault_triggered(reason: String)

@export var heap_size: int = 100
var allocations: Dictionary = {}

var _next_addr: int = 1000

func allocate(size: int, label: String = "") -> int:
	if _next_addr + size > 1000 + heap_size:
		fault_triggered.emit("HEAP_OOM")
		return -1
		
	var addr = _next_addr
	allocations[addr] = { "size": size, "label": label }
	_next_addr += size
	return addr
	
func free_memory(addr: int) -> bool:
	if allocations.has(addr):
		allocations.erase(addr)
		return true
	return false

func reset():
	allocations.clear()
	_next_addr = 1000

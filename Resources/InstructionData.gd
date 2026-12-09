class_name InstructionData
extends Resource

enum OpCode { ALLOC, WRITE, STRCPY, STRNCPY, GETS, FGETS, CHECK, FREE, RETURN, CRIT, NOP }

@export var op: OpCode = OpCode.NOP
@export var label: String = ""
@export var target: String = "stack"   # "stack" or "heap"
@export var arg_name: String = ""
@export var arg_size: int = 0
@export var arg_values: Array[String] = []

# ── Factory helpers ──
# Each creates a fully-configured InstructionData with a readable label.

static func alloc_stack(name_val: String, size: int) -> InstructionData:
	"""Creates: char name_val[size];  (stack allocation, no pointer)"""
	var i = InstructionData.new()
	i.op = OpCode.ALLOC
	i.target = "stack"
	i.arg_name = name_val
	i.arg_size = size
	i.label = "ALLOC " + name_val + "[" + str(size) + "] (stack)"
	return i

static func alloc_heap(name_val: String, size: int) -> InstructionData:
	"""Creates: char* name_val = malloc(size);  (heap allocation, returns pointer)"""
	var i = InstructionData.new()
	i.op = OpCode.ALLOC
	i.target = "heap"
	i.arg_name = name_val
	i.arg_size = size
	i.label = name_val + " = malloc(" + str(size) + ")"
	return i

static func write_heap(name_val: String, values: Array[String]) -> InstructionData:
	"""Creates: *name_val = "values";  (write through pointer to heap)"""
	var i = InstructionData.new()
	i.op = OpCode.WRITE
	i.target = "heap"
	i.arg_name = name_val
	i.arg_values.assign(values)
	i.label = "*" + name_val + ' = "' + "".join(values) + '"'
	return i

static func strcpy(dst: String) -> InstructionData:
	"""Creates: strcpy(dst, data);  (unbounded stack copy from DataQueue — overflow risk)"""
	var i = InstructionData.new()
	i.op = OpCode.STRCPY
	i.target = "stack"
	i.arg_name = dst
	i.label = "strcpy(" + dst + ", data)"
	return i

static func strncpy(dst: String, count: int) -> InstructionData:
	"""Creates: strncpy(dst, data, count);  (bounded stack copy from DataQueue — safe)"""
	var i = InstructionData.new()
	i.op = OpCode.STRNCPY
	i.target = "stack"
	i.arg_name = dst
	i.arg_size = count
	i.label = "strncpy(" + dst + ", data, " + str(count) + ")"
	return i

static func gets(dst: String) -> InstructionData:
	"""Creates: gets(dst);  (unbounded heap read from DataQueue — overflow risk)"""
	var i = InstructionData.new()
	i.op = OpCode.GETS
	i.target = "heap"
	i.arg_name = dst
	i.label = "gets(" + dst + ")"
	return i

static func fgets(dst: String, count: int) -> InstructionData:
	"""Creates: fgets(dst, count, stdin);  (bounded heap read from DataQueue — safe)"""
	var i = InstructionData.new()
	i.op = OpCode.FGETS
	i.target = "heap"
	i.arg_name = dst
	i.arg_size = count
	i.label = "fgets(" + dst + ", " + str(count) + ", stdin)"
	return i

static func free_mem(name_val: String) -> InstructionData:
	"""Creates: free(name_val);  (free heap allocation, pointer becomes dangling)"""
	var i = InstructionData.new()
	i.op = OpCode.FREE
	i.target = "heap"
	i.arg_name = name_val
	i.label = "free(" + name_val + ")"
	return i

static func nop(label_text: String = "NOP") -> InstructionData:
	"""Creates a no-operation placeholder (visual spacer or comment)"""
	var i = InstructionData.new()
	i.op = OpCode.NOP
	i.label = label_text
	return i
	
static func ret() -> InstructionData:
	var i = InstructionData.new()
	i.op = OpCode.RETURN
	i.label = "return"
	return i

class_name LevelData
extends Resource

@export var conveyor_data: ConveyorData
@export var heap_data: HeapData
@export var initial_queue: Array[InstructionData] = []
@export var bank_templates: Array[InstructionData] = []
@export var input_data: Array[String] = []
@export var target_stack: Array[String] = []
@export var target_heap: Dictionary[String, String] = {}
@export var target_freed: Array[String] = []
@export var payload_palette: Array[String] = []

enum AttackGoal { NONE, RET_HIJACK, UAF_WRITE, HEAP_OVERFLOW }
enum HijackGoal { ANY, EXACT }

@export var attack_goal: AttackGoal = AttackGoal.NONE
@export var hijack_goal: HijackGoal = HijackGoal.EXACT
@export var hijack_target: String = ""
@export var win_message: String = ""
@export var title: String = ""

enum PayloadEditor { NONE, PICKER, SLOTS, COMPOSER }

@export var payload_editor: PayloadEditor = PayloadEditor.NONE
@export var payload_target_slot: int = -1             
@export var payload_candidates: Array[String] = [] 
@export_multiline var tutorial_text: String = ""
@export var lock_run: bool = false
@export_multiline var takeaway: String = "PLACEHOLDER"
@export_multiline var hint: String = "TEMP PLACEHOLDER"

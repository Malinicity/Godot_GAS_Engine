"""Independent lifecycle allocation measurements in a strict consumer, without GUT."""
from pathlib import Path

from engine_cli import EDITOR_FLAG, IMPORT_FLAG


DRIVER = """extends Node

const ROUNDS: int = 101
const WIDTH: int = 16
const AbilityScript = preload("res://consumer_ability.gd")
var asc: AbilitySystemComponent = null
var faults: int = 0


func _ready() -> void:
	call_deferred("_measure")


func _measure() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0] in ["batch", "interleaved"]:
		printerr("S6_MEMORY_INVALID_ARGS=", args)
		get_tree().quit(1)
		return
	var mode: String = args[0]
	var owner_node: Node = Node.new()
	asc = AbilitySystemComponent.new()
	asc.attribute_sets = [ConsumerAttributes.new()]
	asc.share_attributes = true
	owner_node.add_child(asc)
	add_child(owner_node)
	asc.set_process(false)
	var children: int = asc.get_child_count()
	var static_bytes: PackedInt64Array = []
	var objects: PackedInt64Array = []
	var causal: PackedInt64Array = []
	static_bytes.resize(ROUNDS)
	objects.resize(ROUNDS)
	causal.resize(ROUNDS)
	for round_index: int in ROUNDS:
		var identities: PackedInt64Array = _round(mode == "batch")
		await get_tree().process_frame
		await get_tree().process_frame
		for identity: int in identities:
			if is_instance_id_valid(identity):
				faults += 1
		if asc.get_child_count() != children or not asc.get_ability_specs().is_empty():
			faults += 1
		if asc.effects.active_count() != 0 or asc.effects.index.filed_count() != 0:
			faults += 1
		causal[round_index] = asc.command_queue.ingress.recent().size()
		if causal[round_index] != mini((round_index + 1) * WIDTH, GameplayIngressLedger.CAPACITY):
			faults += 1
		static_bytes[round_index] = OS.get_static_memory_usage()
		objects[round_index] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var owner_id: int = owner_node.get_instance_id()
	asc.cleanup()
	asc = null
	owner_node.free()
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_id_valid(owner_id):
		faults += 1
	for index: int in ROUNDS:
		print("S6_MEMORY_ROW=", mode, ",", index, ",", static_bytes[index], ",", objects[index], ",", causal[index])
	print("S6_MEMORY_MODE=", mode)
	print("S6_MEMORY_ROWS=", ROUNDS)
	print("S6_MEMORY_FAULTS=", faults)
	print("S6_MEMORY_OK=", faults == 0)
	get_tree().quit(0 if faults == 0 else 1)


func _round(batch: bool) -> PackedInt64Array:
	var ids: PackedInt64Array = []
	var grants: Array[GameplayAbilityHandle] = []
	var effects: Array[ActiveGameplayEffect] = []
	for _entry: int in WIDTH:
		_admit(grants, effects, ids)
		if not batch:
			_retire(grants, effects)
	_retire(grants, effects)
	return ids


func _admit(grants: Array[GameplayAbilityHandle], effects: Array[ActiveGameplayEffect], ids: PackedInt64Array) -> void:
	var authored: GameplayAbility = AbilityScript.new()
	var scene: PackedScene = PackedScene.new()
	var packed: Error = scene.pack(authored)
	authored.free()
	if packed != OK:
		faults += 1
		return
	var handle: GameplayAbilityHandle = asc.give_ability(scene)
	var spec: GameplayAbilitySpec = asc.ability_runtime.get_spec(handle)
	if spec == null:
		faults += 1
	else:
		grants.append(handle)
		ids.append(spec.get_instance_id())
		if is_instance_valid(spec.per_actor_instance):
			ids.append(spec.per_actor_instance.get_instance_id())
		else:
			faults += 1
	var definition: GameplayEffect = GameplayEffect.new()
	definition.policy = GameplayEffect.DurationPolicy.INFINITE
	var active: ActiveGameplayEffect = asc.apply_gameplay_effect(definition)
	if active == null:
		faults += 1
	else:
		effects.append(active)
		ids.append(active.get_instance_id())


func _retire(grants: Array[GameplayAbilityHandle], effects: Array[ActiveGameplayEffect]) -> void:
	for handle: GameplayAbilityHandle in grants:
		if not asc.remove_ability_handle(handle):
			faults += 1
	for active: ActiveGameplayEffect in effects:
		asc.remove_active_effect(active)
	grants.clear()
	effects.clear()
"""


def run_memory(check, snapshot: Path, workspace: Path, prepare_consumer, policy) -> None:
    project = workspace / "memory"
    config = prepare_consumer(snapshot, project)
    (project / "consumer_main.gd").write_text(DRIVER, encoding="utf-8")
    if not check.engine("memory-import", project, [EDITOR_FLAG, IMPORT_FLAG], policy("Godot Engine")):
        return
    (project / "project.godot").write_text(config, encoding="utf-8")
    for mode in ("batch", "interleaved"):
        markers = ("S6_MEMORY_MODE=" + mode, "S6_MEMORY_ROWS=101", "S6_MEMORY_FAULTS=0")
        check.engine("memory-" + mode, project, ["--", mode],
                     policy("S6_MEMORY_OK=true", exact_markers=markers))

## Native calculation and hook compatibility.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectEvaluation extends GameplayEffectEvaluationPort

var _source: AbilitySystemComponent = null
var _target: AbilitySystemComponent = null
var _source_reader: GameplayEvaluationReadPort = null
var _target_reader: GameplayEvaluationReadPort = null


func _init(source: AbilitySystemComponent, target: AbilitySystemComponent) -> void:
	_source = source
	_target = target
	_source_reader = GodotEvaluationRead.new(source)
	_target_reader = GodotEvaluationRead.new(target)


func target_reads() -> GameplayEvaluationReadPort:
	return _target_reader


func magnitudes(spec: GameplayEffectSpec) -> GameplayMagnitudeContext:
	var context: GameplayMagnitudeContext = GameplayMagnitudeContext.of(spec, _source, _target)
	context.source_reader = _source_reader
	context.target_reader = _target_reader
	return context


func execute(spec: GameplayEffectSpec) -> GameplayExecutionOutput:
	# The historical execution source is the spec's source, not the request override.
	return GameplayExecutionPipeline.run(spec, _target)


func bind_hook(data: GameplayEffectExecuteData) -> void:
	data.source_asc = _source
	data.target_asc = _target

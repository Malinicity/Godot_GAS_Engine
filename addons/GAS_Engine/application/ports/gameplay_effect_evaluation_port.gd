## Evaluation-side contract for authored calculations and execute-hook context.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectEvaluationPort extends RefCounted


func target_reads() -> GameplayEvaluationReadPort:
	return GameplayEvaluationReadPort.new()


func magnitudes(spec: GameplayEffectSpec) -> GameplayMagnitudeContext:
	var context: GameplayMagnitudeContext = GameplayMagnitudeContext.new()
	context.spec = spec
	context.level = spec.level
	return context


func execute(_spec: GameplayEffectSpec) -> GameplayExecutionOutput:
	return null


func bind_hook(_data: GameplayEffectExecuteData) -> void:
	pass

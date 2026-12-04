## Read side of an evaluation environment; native calculations extend this capability.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectReadEnvironment extends RefCounted


func target_reads() -> GameplayEvaluationReadPort:
	return GameplayEvaluationReadPort.new()

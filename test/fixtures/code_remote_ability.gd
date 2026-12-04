## The scene-only wire adapter must explicitly refuse this code definition.
## @meta_license: GAS_Engine Community Use License 1.0
extends GameplayAbility


func _init() -> void:
	net_execution_policy = NetExecutionPolicy.SERVER_INITIATED

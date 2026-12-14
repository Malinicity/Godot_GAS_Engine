## Native fields are populated at the adapter boundary, once per notification dispatch.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectComponentContexts extends GameplayEffectComponentContextPort

var _owner: AbilitySystemComponent = null
var _target: GameplayEffectComponentTargetPort = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner
	_target = GodotEffectComponentTarget.new(owner)


func bind_request(request: GameplayEffectComponentApplyRequest) -> void:
	request.target_asc = _owner
	request.source_asc = request.spec.source_asc if request.spec != null else null
	request.target_port = _target


func bind_context(context: GameplayEffectComponentContext) -> void:
	context.target_asc = _owner
	context.target_port = _target

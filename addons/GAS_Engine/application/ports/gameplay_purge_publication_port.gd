## Output for a resolved purge; provisional mutation never calls this port.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayPurgePublicationPort extends RefCounted


func publish_tag_receipt(receipt: GameplayTagState.ChangeReceipt) -> void:
	publish_tag_removal(receipt.tag, receipt.change, receipt.count_after)


func publish_tag_removal(_tag: StringName, _change: GameplayTagState.Change, _count: int) -> void:
	pass


func publish_attribute_mutation(_mutation: AttributeMutationResult) -> void:
	pass


func publish_purged_effect(_active: GameplayEffectIndexedRow) -> void:
	pass

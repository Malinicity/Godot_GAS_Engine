## The reference abilities execute against a plain ASC fixture.
##
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const Factory = preload("res://test/fixtures/test_effect_factory.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")
const CueProbe = preload("res://test/fixtures/cue_probe.gd")
const CueManagerScript = preload("res://addons/GAS_Engine/managers/gameplay_cue_manager.gd")

const REFERENCE: String = "res://addons/GAS_Engine/reference/%s.gd"

const HEALTH: StringName = &"health"
const MANA: StringName = &"mana"
const ATTACK: StringName = &"attack"
const DAMAGE: float = -12.0
const BLESSING: float = 6.0
const BLESSING_SECONDS: float = 30.0
const COST: float = -20.0
const START_MANA: float = 50.0
const START_HEALTH: float = 100.0
const COOLDOWN_TAG: StringName = &"Cooldown.Reference"
const COOLDOWN_SECONDS: float = 8.0
const LAUNCH: StringName = &"Cue.Dash.Launch"
const LANDING: StringName = &"Cue.Dash.Land"
const SWEEP_RADIUS: float = 64.0
const BODY_RADIUS: float = 8.0
const TOLERANCE: float = 0.0001

var caster: ASCFixture = null


func before_each() -> void:
	caster = Fixture.create("Caster")
	add_child_autofree(caster.owner)
	caster.set_base(MANA, START_MANA)


func after_each() -> void:
	caster = null


#region Runtime behavior
func _path(ability_name: String) -> String:
	return REFERENCE % ability_name


func _instance(ability_name: String, fields: Dictionary) -> GameplayAbility:
	var ability: GameplayAbility = (load(_path(ability_name)) as GDScript).new()
	for field: String in fields:
		ability.set(field, fields[field])
	var spec: GameplayAbilitySpec = AbilityFactory.give(caster.asc, ability)
	return spec.per_actor_instance


func _damage() -> GameplayEffect:
	return Factory.instant([Factory.add(HEALTH, DAMAGE)])


func _victim(victim_name: String) -> ASCFixture:
	var made: ASCFixture = Fixture.create(victim_name)
	add_child_autofree(made.owner)
	made.set_base(HEALTH, START_HEALTH)
	return made


func _targets(nodes: Array[Node]) -> GameplayAbilityTargetData:
	var data: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	data.append_overlap(nodes)
	return data


func test_instant_damage_pays_asks_and_lands() -> void:
	var ability: GameplayAbility = _instance("instant_damage", {"damage": _damage()})
	var victim: ASCFixture = _victim("Victim")

	ability.try_activate()
	assert_true(ability.is_active, "it holds, waiting to be told where")

	ability.submit_target_data(_targets([victim.owner]))

	assert_almost_eq(
		victim.base_of(HEALTH), START_HEALTH + DAMAGE, TOLERANCE, "the target took it"
	)
	assert_false(ability.is_active, "and the ability finished")


func test_the_timed_buff_leaves_something_running_behind_it() -> void:
	var blessing: GameplayEffect = Factory.duration(
		[Factory.add(ATTACK, BLESSING)], BLESSING_SECONDS
	)
	var ability: GameplayAbility = _instance("timed_buff", {"blessing": blessing})
	var before: float = caster.current_of(ATTACK)

	ability.try_activate()

	assert_almost_eq(
		caster.current_of(ATTACK), before + BLESSING, TOLERANCE, "the blessing is on"
	)
	assert_false(ability.is_active, "and the ability did not stay to watch it")


func test_the_volley_finds_its_own_targets_in_the_world() -> void:
	var caster_body: StaticBody2D = _body("Caster2D", Vector2.ZERO)
	var near: ASCFixture = _in_world("Near", Vector2(SWEEP_RADIUS * 0.5, 0.0))
	var far: ASCFixture = _in_world("Far", Vector2(SWEEP_RADIUS * 8.0, 0.0))
	await wait_physics_frames(2)

	var component: AbilitySystemComponent = _asc_of(caster_body)
	var ability: GameplayAbility = (
		load(_path("sweeping_volley")) as GDScript
	).new()
	ability.set("damage", _damage())
	ability.set("radius", SWEEP_RADIUS)
	var spec: GameplayAbilitySpec = AbilityFactory.give(component, ability)

	spec.per_actor_instance.try_activate()

	assert_almost_eq(
		near.base_of(HEALTH), START_HEALTH + DAMAGE, TOLERANCE, "the one inside the circle"
	)
	assert_almost_eq(far.base_of(HEALTH), START_HEALTH, TOLERANCE, "and not the one outside")


func test_the_costly_strike_refuses_rather_than_half_paying() -> void:
	var ability: GameplayAbility = _instance(
		"costly_strike",
		{"damage": _damage(), "costs": _mana_cost(), "cooldown_effect": _cooldown()}
	)
	caster.set_base(MANA, 0.0)

	ability.try_activate()

	assert_false(ability.is_active, "it declined")
	assert_almost_eq(caster.base_of(MANA), 0.0, TOLERANCE, "having charged nothing")
	assert_false(caster.asc.has_tag(COOLDOWN_TAG), "and started nothing")


func test_the_costly_strike_charges_once_when_it_can_afford_itself() -> void:
	var ability: GameplayAbility = _instance(
		"costly_strike",
		{"damage": _damage(), "costs": _mana_cost(), "cooldown_effect": _cooldown()}
	)
	var victim: ASCFixture = _victim("Struck")

	ability.try_activate()
	ability.submit_target_data(_targets([victim.owner]))

	assert_almost_eq(
		caster.base_of(MANA), START_MANA + COST, TOLERANCE, "charged exactly once"
	)
	assert_true(caster.asc.has_tag(COOLDOWN_TAG), "and on cooldown")
	assert_almost_eq(
		victim.base_of(HEALTH), START_HEALTH + DAMAGE, TOLERANCE, "and it landed"
	)


## The cost is committed after the confirmation, so a spell called off between
## the two waits leaves nothing behind.
func test_the_confirmed_blast_charges_nothing_until_it_is_confirmed() -> void:
	var ability: GameplayAbility = _instance(
		"confirmed_blast", {"blast": _damage(), "costs": _mana_cost()}
	)
	var victim: ASCFixture = _victim("Blasted")

	ability.try_activate()
	ability.submit_target_data(_targets([victim.owner]))

	assert_true(ability.is_active, "aimed, and still waiting to be told to fire")
	assert_almost_eq(caster.base_of(MANA), START_MANA, TOLERANCE, "nothing charged yet")

	caster.asc.ability_local_input_pressed(ability.get_input_id())

	assert_almost_eq(caster.base_of(MANA), START_MANA + COST, TOLERANCE, "now it is")
	assert_almost_eq(
		victim.base_of(HEALTH), START_HEALTH + DAMAGE, TOLERANCE, "and it landed"
	)


func test_the_dash_says_something_at_both_ends() -> void:
	var manager: CueManagerScript = (
		caster.asc.get_node_or_null("/root/GameplayCueManager") as CueManagerScript
	)
	CueProbe.install(manager, LAUNCH)
	CueProbe.install(manager, LANDING)

	var haste: GameplayEffect = Factory.duration([Factory.add(ATTACK, BLESSING)], 1.0)
	var ability: GameplayAbility = _instance(
		"cued_dash", {"haste": haste, "travel_time": 0.02}
	)

	ability.try_activate()
	assert_eq(
		CueProbe.executions(manager, caster.owner, LAUNCH), 1, "it announced the launch"
	)
	assert_eq(
		CueProbe.executions(manager, caster.owner, LANDING), 0, "and had not landed yet"
	)

	caster.asc._process(0.02)

	assert_eq(
		CueProbe.executions(manager, caster.owner, LANDING), 1, "and then it landed"
	)
	assert_false(ability.is_active, "and was done")

	CueProbe.uninstall(manager, LAUNCH)
	CueProbe.uninstall(manager, LANDING)
#endregion


#region A world to sweep
func _shape() -> CollisionShape2D:
	var holder: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = BODY_RADIUS
	holder.shape = circle
	return holder


func _body(body_name: String, at: Vector2) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = body_name
	body.position = at
	body.add_child(_shape())
	add_child_autofree(body)
	return body


func _in_world(victim_name: String, at: Vector2) -> ASCFixture:
	var made: ASCFixture = Fixture.create(victim_name)
	var body: StaticBody2D = _body(victim_name, at)
	made.owner.remove_child(made.asc)
	body.add_child(made.asc)
	made.owner.free()
	made.owner = body
	made.set_base(HEALTH, START_HEALTH)
	return made


func _asc_of(body: Node) -> AbilitySystemComponent:
	var made: ASCFixture = Fixture.create("CasterComponent")
	made.owner.remove_child(made.asc)
	body.add_child(made.asc)
	made.owner.free()
	made.owner = body
	return made.asc
#endregion


#region Authoring
func _mana_cost() -> Array[GameplayAbilityCost]:
	var cost: GameplayAbilityCost = GameplayAbilityCost.new()
	cost.mode = GameplayAbilityCost.Mode.ABSOLUTE
	cost.target_attribute = MANA
	cost.amount = GameplayScalableFloat.new()
	cost.amount.value = absf(COST)
	return [cost] as Array[GameplayAbilityCost]


func _cooldown() -> GameplayEffect:
	var effect: GameplayEffect = Factory.duration([], COOLDOWN_SECONDS)
	return Factory.granting(effect, [COOLDOWN_TAG] as Array[StringName])
#endregion


## The reference scripts intentionally demonstrate different termination
## ownership after a cancelled wait. With auto-end disabled, only the
## explicit abort ends the strike; instant damage leaves end to its caller.
func test_reference_cancelled_aim_preserves_explicit_and_manual_end_policies() -> void:
	for named: String in ["costly_strike", "instant_damage"] as Array[String]:
		var ability: GameplayAbility = _instance(
			named, {"damage": _damage(), "auto_end_on_activate_return": false}
		)
		ability.try_activate()
		assert_true(ability.is_active)
		var found: AbilityTaskWaitTargetData = null
		for task: GameplayAbilityTask in caster.asc.ability_runtime.tasks.active_tasks():
			if task.owner_ability == ability and task is AbilityTaskWaitTargetData:
				found = task as AbilityTaskWaitTargetData
				break
		assert_not_null(found)
		if found == null:
			ability.abort_ability()
			continue
		found.cancel(GameplayAbilityTask.CancelReason.MANUAL)
		await wait_process_frames(2)
		assert_eq(ability.is_active, named == "instant_damage")
		ability.abort_ability()
		assert_false(ability.is_active)


## Runtime metadata on the concrete public class, not just source lines of
## the extracted abstract contract. The original exported names and Variant
## type codes must still be visible to scene storage and the Inspector.
func test_concrete_ability_retains_inherited_export_and_signal_metadata() -> void:
	var ability: GameplayAbility = GameplayAbility.new()
	add_child_autofree(ability)
	var expected: Dictionary[StringName, int] = {
		&"ability_name": TYPE_STRING,
		&"activation_policy": TYPE_INT,
		&"net_execution_policy": TYPE_INT,
		&"net_security_policy": TYPE_INT,
		&"replication_policy": TYPE_INT,
		&"server_respects_remote_cancellation": TYPE_BOOL,
		&"replicate_input_directly": TYPE_BOOL,
		&"ability_tags": TYPE_ARRAY,
		&"instancing_policy": TYPE_INT,
		&"auto_end_on_activate_return": TYPE_BOOL,
		&"retrigger_while_active": TYPE_BOOL,
		&"ability_level": TYPE_FLOAT,
		&"activation_required_query": TYPE_OBJECT,
		&"activation_blocked_query": TYPE_OBJECT,
		&"activation_owned_tags": TYPE_ARRAY,
		&"cancel_abilities_query": TYPE_OBJECT,
		&"allow_self_cancel": TYPE_BOOL,
		&"block_abilities_query": TYPE_OBJECT,
		&"source_required_query": TYPE_OBJECT,
		&"source_blocked_query": TYPE_OBJECT,
		&"target_required_query": TYPE_OBJECT,
		&"target_blocked_query": TYPE_OBJECT,
		&"costs": TYPE_ARRAY,
		&"cost_effect": TYPE_OBJECT,
		&"custom_costs": TYPE_ARRAY,
		&"cooldown_effect": TYPE_OBJECT,
		&"shared_cooldown_effects": TYPE_ARRAY,
		&"shared_cooldown_tags": TYPE_ARRAY,
		&"gameplay_event_triggers": TYPE_ARRAY,
		&"input_id": TYPE_INT,
		&"input_action": TYPE_STRING_NAME,
	}
	var seen: Dictionary[StringName, bool] = {}
	for property: Dictionary in ability.get_property_list():
		var named: StringName = property["name"]
		if not expected.has(named):
			continue
		var type_code: int = property["type"]
		var usage: int = property["usage"]
		var expected_type: int = expected[named]
		assert_eq(type_code, expected_type, String(named))
		assert_true((usage & PROPERTY_USAGE_STORAGE) != 0, String(named))
		assert_true((usage & PROPERTY_USAGE_EDITOR) != 0, String(named))
		seen[named] = true
	assert_eq(seen.size(), expected.size())
	assert_eq(ability.activation_policy, GameplayAbility.ActivationPolicy.MANUAL)
	assert_eq(ability.instancing_policy, GameplayAbility.InstancingPolicy.PER_ACTOR)
	assert_eq(ability.net_execution_policy, GameplayAbility.NetExecutionPolicy.LOCAL_ONLY)
	assert_eq(ability.net_security_policy, GameplayAbility.NetSecurityPolicy.CLIENT_OR_SERVER)
	assert_eq(ability.replication_policy, GameplayAbility.ReplicationPolicy.REPLICATE_NO)
	assert_true(ability.auto_end_on_activate_return)
	assert_false(ability.server_respects_remote_cancellation)
	assert_false(ability.replicate_input_directly)
	assert_eq(ability.input_id, -1)
	assert_almost_eq(ability.ability_level, 1.0, TOLERANCE)
	var ended_found: bool = false
	for info: Dictionary in ability.get_signal_list():
		var named: StringName = info["name"]
		if named != &"ability_ended":
			continue
		ended_found = true
		var arguments: Array = info["args"]
		assert_eq(arguments.size(), 1)
		if arguments.size() == 1:
			var argument: Dictionary = arguments[0]
			var type_code: int = argument["type"]
			assert_eq(type_code, TYPE_BOOL)
	assert_true(ended_found)

## Compare the two authoring doors through actual loadout and effect lifecycles.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const EffectFactory = preload("res://test/fixtures/test_effect_factory.gd")
const ScriptAbility = preload("res://test/fixtures/probe_ability.gd")
const PredictedScript = preload("res://test/fixtures/s5_predicted_ability.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")


func _entry(code: bool) -> GameplayAbilitySetEntry:
	var entry: GameplayAbilitySetEntry = GameplayAbilitySetEntry.new()
	entry.level = 2.0
	entry.input_id = 4
	if code:
		entry.ability_script = ScriptAbility
	else:
		entry.ability_scene = EffectFactory.ability_scene(ProbeAbility.new())
	return entry


func _fixture(label: String) -> ASCFixture:
	var fixture: ASCFixture = Fixture.create(label)
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	return fixture


func _verify_grant(fixture: ASCFixture) -> void:
	var specs: Array[GameplayAbilitySpec] = fixture.asc.get_ability_specs()
	assert_eq(specs.size(), 1)
	if specs.size() != 1:
		return
	var spec: GameplayAbilitySpec = specs[0]
	assert_eq(spec.level, 2.0)
	assert_eq(spec.input_id, 4)
	var result: GameplayAbilityActivationResult = fixture.asc.try_activate_ability_handle(spec.handle)
	assert_true(result.is_ok())
	assert_false(result.instance.is_active)


func test_scene_and_script_loadouts_restore_same_initial_state() -> void:
	for code: bool in [false, true]:
		var fixture: ASCFixture = _fixture("LoadoutParity")
		var before: Dictionary = fixture.snapshot()
		var set: GameplayAbilitySet = GameplayAbilitySet.new()
		set.abilities.append(_entry(code))
		var receipt: GameplayAbilitySetHandles = set.grant(fixture.asc)
		_verify_grant(fixture)
		assert_true(receipt.take_back())
		assert_eq(fixture.snapshot(), before)
		assert_true(receipt.take_back())


func test_effect_grants_use_same_prepare_commit_and_retirement_pipeline() -> void:
	for code: bool in [false, true]:
		var fixture: ASCFixture = _fixture("EffectGrantParity")
		var before: Dictionary = fixture.snapshot()
		var entry: GameplayAbilitySetEntry = _entry(code)
		var grant: GameplayEffectAbilityGrant = GameplayEffectAbilityGrant.new()
		grant.ability_scene = entry.ability_scene
		grant.ability_script = entry.ability_script
		grant.input_id = entry.input_id
		var component: GameplayEffectGrantAbilitiesComponent = GameplayEffectGrantAbilitiesComponent.new()
		component.grants.append(grant)
		var effect: GameplayEffect = EffectFactory.infinite([])
		effect.components.append(component)
		var active: ActiveGameplayEffect = fixture.asc.apply_gameplay_effect(effect, fixture.asc, 2.0)
		assert_not_null(active)
		if active == null:
			return
		_verify_grant(fixture)
		fixture.asc.effects.remove(active)
		assert_eq(fixture.snapshot(), before)


func test_effect_with_ambiguous_source_refuses_without_partial_grant() -> void:
	var fixture: ASCFixture = _fixture("AmbiguousSource")
	var grant: GameplayEffectAbilityGrant = GameplayEffectAbilityGrant.new()
	grant.ability_scene = EffectFactory.ability_scene(ProbeAbility.new())
	grant.ability_script = ScriptAbility
	var component: GameplayEffectGrantAbilitiesComponent = GameplayEffectGrantAbilitiesComponent.new()
	component.grants.append(grant)
	var effect: GameplayEffect = EffectFactory.infinite([])
	effect.components.append(component)
	var before: Dictionary = fixture.snapshot()
	assert_false(EffectFactory.apply_result(fixture.asc, effect).is_ok())
	assert_eq(fixture.snapshot(), before)

func _network_grant(fixture: ASCFixture, source: Resource) -> GameplayAbilityHandle:
	if source is GDScript:
		return fixture.asc.give_ability_script(source as GDScript)
	return fixture.asc.give_ability(source as PackedScene)


func _exercise_network_source(source: Resource) -> void:
	var server_fixture: ASCFixture = _fixture("S5Authority")
	var client_fixture: ASCFixture = _fixture("S5Client")
	var server_handle: GameplayAbilityHandle = _network_grant(server_fixture, source)
	var client_handle: GameplayAbilityHandle = _network_grant(client_fixture, source)
	assert_true(server_handle.is_valid() and client_handle.is_valid())
	if not server_handle.is_valid() or not client_handle.is_valid():
		return
	var server: GameplayNetworkRuntime = GameplayNetworkRuntime.new()
	var client: GameplayNetworkRuntime = GameplayNetworkRuntime.new()
	server.role = GameplayNetAuthority.Role.AUTHORITY
	client.role = GameplayNetAuthority.Role.CLIENT
	server.peer = 1
	client.peer = 2
	assert_true(server.enable_strict_authority())
	assert_true(client.enable_strict_authority())
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(73)
	assert_true(server.attach(server_fixture.asc, entity, 2))
	assert_true(client.attach(client_fixture.asc, entity, 2))
	server.registry.register_definition(source)
	var requests: Array[GameplayNetMessage] = []
	var replies: Array[GameplayNetMessage] = []
	client.message_ready.connect(func(message: GameplayNetMessage) -> void:
		if message.kind == GameplayNetMessage.Kind.ACTIVATION_REQUEST:
			requests.append(message)
	)
	server.message_ready.connect(func(message: GameplayNetMessage) -> void:
		if message.kind == GameplayNetMessage.Kind.ACTIVATION_CONFIRM or message.kind == GameplayNetMessage.Kind.ACTIVATION_FINISHED:
			replies.append(message)
	)
	assert_eq(client.start(client_fixture.asc, source), GameplayNetAuthority.Start.PREDICT_AND_ASK)
	assert_eq(requests.size(), 1)
	if requests.size() == 1:
		var key: GameplayPredictionKey = requests[0].prediction_key
		var before: float = client_fixture.base_of(&"health")
		assert_not_null(GameplayPredictionOperation.predict_cost(key, client_fixture.asc, &"health", 5.0))
		assert_eq(client.journal.size(), 1)
		assert_true(server.receive_packet(GameplayNetCodec.encode(requests[0]), 2))
		assert_eq(replies.size(), 2)
		for reply: GameplayNetMessage in replies:
			assert_true(client.receive_packet(GameplayNetCodec.encode(reply), 1))
		assert_eq(client.pending_intents.size(), 0)
		assert_eq(client.journal.size(), 0)
		assert_almost_eq(client_fixture.base_of(&"health"), before - 5.0, 0.001)
		var probe: ProbeAbility = server_fixture.asc.get_ability_spec(server_handle).per_actor_instance as ProbeAbility
		assert_not_null(probe)
		if probe != null:
			assert_eq(probe.activations, 1)
	server.dispose()
	client.dispose()


func test_scene_and_code_network_admission_and_prediction_equivalence() -> void:
	var scene: PackedScene = AbilityFactory.net_ability(GameplayAbility.NetExecutionPolicy.LOCAL_PREDICTED, "res://test_only/s5_predicted_scene.tscn")
	_exercise_network_source(scene)
	_exercise_network_source(PredictedScript)

func test_persisted_loadout_round_trips_both_authoring_sources() -> void:
	for code: bool in [false, true]:
		var original: GameplayAbilitySet = GameplayAbilitySet.new()
		original.abilities.append(_entry(code))
		var path: String = "user://s5_loadout_%s_%d.tres" % [str(code), OS.get_process_id()]
		assert_eq(ResourceSaver.save(original, path), OK)
		var loaded: GameplayAbilitySet = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as GameplayAbilitySet
		DirAccess.remove_absolute(path)
		assert_not_null(loaded)
		if loaded == null:
			continue
		assert_eq(loaded.abilities.size(), 1)
		if loaded.abilities.size() != 1:
			continue
		assert_eq(loaded.abilities[0].ability_script != null, code)
		assert_eq(loaded.abilities[0].ability_scene != null, not code)
		var fixture: ASCFixture = _fixture("PersistedLoadout")
		var before: Dictionary = fixture.snapshot()
		var receipt: GameplayAbilitySetHandles = loaded.grant(fixture.asc)
		_verify_grant(fixture)
		assert_true(receipt.take_back())
		assert_eq(fixture.snapshot(), before)


func test_persisted_effect_grants_all_removal_policies() -> void:
	for code: bool in [false, true]:
		for raw: int in GameplayEffectAbilityGrant.RemovalPolicy.values():
			_verify_persisted_policy(code, raw as GameplayEffectAbilityGrant.RemovalPolicy)


func _verify_persisted_policy(code: bool, policy: GameplayEffectAbilityGrant.RemovalPolicy) -> void:
	var entry: GameplayAbilitySetEntry = _entry(code)
	var grant: GameplayEffectAbilityGrant = GameplayEffectAbilityGrant.new()
	grant.ability_scene = entry.ability_scene
	grant.ability_script = entry.ability_script
	grant.input_id = entry.input_id
	grant.removal_policy = policy
	var component: GameplayEffectGrantAbilitiesComponent = GameplayEffectGrantAbilitiesComponent.new()
	component.grants.append(grant)
	var effect: GameplayEffect = EffectFactory.infinite([])
	effect.components.append(component)
	var path: String = "user://s5_effect_%s_%d_%d.tres" % [str(code), int(policy), OS.get_process_id()]
	assert_eq(ResourceSaver.save(effect, path), OK)
	var loaded: GameplayEffect = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as GameplayEffect
	DirAccess.remove_absolute(path)
	assert_not_null(loaded)
	if loaded == null:
		return
	var fixture: ASCFixture = _fixture("PersistedGrant")
	var active: ActiveGameplayEffect = fixture.asc.apply_gameplay_effect(loaded, fixture.asc, 2.0)
	assert_not_null(active)
	if active == null or active.granted_ability_handles.size() != 1:
		fail_test("persisted grant not published")
		return
	var handle: GameplayAbilityHandle = active.granted_ability_handles[0]
	var spec: GameplayAbilitySpec = fixture.asc.get_ability_spec(handle)
	assert_not_null(spec)
	if spec == null:
		return
	var probe: ProbeAbility = spec.per_actor_instance as ProbeAbility
	assert_not_null(probe)
	if probe == null:
		return
	probe.channels = true
	assert_true(fixture.asc.try_activate_ability_handle(handle).is_ok())
	assert_true(probe.is_active)
	fixture.asc.effects.remove(active)
	match policy:
		GameplayEffectAbilityGrant.RemovalPolicy.CANCEL_AND_REMOVE_ON_EFFECT_END:
			assert_null(fixture.asc.get_ability_spec(handle))
		GameplayEffectAbilityGrant.RemovalPolicy.REMOVE_ON_ACTIVE_END:
			assert_not_null(fixture.asc.get_ability_spec(handle))
			probe.channel_gate.emit()
			assert_null(fixture.asc.get_ability_spec(handle))
		GameplayEffectAbilityGrant.RemovalPolicy.KEEP_AFTER_EFFECT_END:
			assert_not_null(fixture.asc.get_ability_spec(handle))
			probe.channel_gate.emit()
			assert_not_null(fixture.asc.get_ability_spec(handle))

## Measured, not guessed - and the part that does not depend on the machine,
## asserted.
##
## The phase asks for numbers at three scales across seven workloads, with p50,
## p95 and p99 and an object delta, and it asks for them before anything is
## indexed or batched. So the numbers are recorded and nothing here fails for
## being slow: a threshold measured on one machine is a fact about that machine,
## and a suite that failed on somebody's laptop for it is a suite people learn
## to ignore.
##
## What is asserted is what a machine cannot change. Nothing is retained after a
## teardown. The one place gameplay depends on chance takes a seed, and the same
## seed gives the same run. The order targets are reported in is the order they
## were captured in. And physics is not sold as any of that.
##
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const EffectFactory = preload("res://test/fixtures/test_effect_factory.gd")

const RESULTS: String = "res://artifacts/gates/full"
const RESULTS_FILE: String = RESULTS + "/performance.md"

## Enough runs for a percentile to mean something, few enough that the biggest
## scale does not turn the suite into something people skip.
const RUNS: int = 5
const TAIL_RUNS: int = 101
const CHURN_ROUNDS: int = 101
const CHURN_SIZE: int = 16
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")
const Probe = preload("res://test/fixtures/probe_ability.gd")

const HEADER: String = (
	"# Performance and determinism\n"
	+ "\n"
	+ "Written by `test/unit/test_performance_and_determinism.gd` on every suite\n"
	+ "run. Microseconds, on whatever machine ran it: a number here is a fact\n"
	+ "about that machine and nothing in the suite fails for it. Nothing is\n"
	+ "indexed or batched on the strength of these yet, which is the order the\n"
	+ "phase asks for - one thing has been, and it is named below.\n"
	+ "\n"
	+ "Each sample uses an independent fixture, with one excluded warmup.\n"
	+ "Scale 10 and the effect/recomposition/network workloads at 100 and 1000 use 101 samples.\n"
	+ "Five-sample p95/p99 are descriptive maxima, not stable tail estimates.\n"
	+ "Object and static-memory deltas are measured after teardown, not peak RSS.\n"
	+ "\n"
	+ "## Historical measurement context\n"
	+ "\n"
	+ "Applying effects to one character is super-linear: ten cost a few\n"
	+ "milliseconds, a hundred cost tens, a thousand cost seconds. Composing an\n"
	+ "attribute used to walk every contribution on the entity once per channel,\n"
	+ "so a set of five attributes walked the whole list twenty times. That half\n"
	+ "is indexed by attribute now, and is most of the difference between the\n"
	+ "first measurement and this one.\n"
	+ "\n"
	+ "The passes each application made over every effect already running are\n"
	+ "gone as of F6.5: the stack search, the immunity check and the\n"
	+ "reevaluation a tag change causes each read a bucket now rather than the\n"
	+ "whole list. The immunity check was the expensive one - every application\n"
	+ "asked every active effect whether it granted immunity, and almost none\n"
	+ "of them do. What those cost is measured structurally rather than in\n"
	+ "milliseconds by `test/unit/test_indexed_search_performance_certification.gd`, and\n"
	+ "written to `artifacts/gates/full/performance-indexed.md` (historical baseline: `artifacts/parity/PERFORMANCE_F6.md`).\n"
	+ "\n"
	+ "| workload | scale | runs | p50 us | p95 us | p99 us | objects left | static delta bytes | sampled static peak delta bytes |\n"
	+ "|---|---|---|---|---|---|---|---|---|\n"
)


#region What it costs
## Seven workloads, three scales each, measured and written down.
func test_every_workload_is_measured_at_every_scale() -> void:
	var rows: Array[String] = []
	var raw: Array[Dictionary] = []
	var measured: int = 0

	for scale: int in GameplayPerfScenarios.SCALES:
		for named: String in _workloads():
			var scenarios: GameplayPerfScenarios = GameplayPerfScenarios.on(self)
			var prepare: Callable = Callable(scenarios, named).bind(scale)
			var warm: Callable = prepare.call()
			warm.call()
			warm = Callable()
			scenarios.clean()
			var critical: bool = named in ["effects", "recomposition", "network_serialization"]
			var sample_count: int = TAIL_RUNS if scale == 10 or critical else RUNS
			var probe: GameplayPerfProbe = GameplayPerfProbe.measure_isolated(
				prepare, scenarios.clean, sample_count
			)
			rows.append(probe.to_row(named, scale))
			raw.append({"workload": named, "scale": scale, "samples_us": probe.samples.duplicate()})
			assert_true(scenarios.built.is_empty(), "all sample fixtures were released")
			measured += 1

			assert_eq(probe.runs(), sample_count, "%s at %d was actually run" % [named, scale])
			assert_gt(probe.at(50.0), 0.0, "%s at %d took a measurable time" % [named, scale])

	_write(rows)
	var receipt: FileAccess = FileAccess.open(RESULTS + "/s6-general-samples.json", FileAccess.WRITE)
	assert_not_null(receipt)
	if receipt != null:
		receipt.store_string(JSON.stringify(raw))
		receipt.close()
	assert_eq(
		measured, GameplayPerfScenarios.SCALES.size() * _workloads().size(),
		"every workload at every scale"
	)


func _workloads() -> Array[String]:
	return [
		"components",
		"effects",
		"tag_lookups",
		"recomposition",
		"passive_reevaluation",
		"targeting_queries",
		"network_serialization",
	] as Array[String]
#endregion


#region What it keeps
## A hundred characters stood up, torn down, and nothing left holding anything.
##
## The other way an ability system goes wrong at scale, and the one the timings
## would never show: a workload that runs in microseconds and keeps four
## hundred objects per call is a session that dies after twenty minutes.
func test_standing_a_hundred_characters_up_and_taking_them_down_keeps_nothing() -> void:
	var scenarios: GameplayPerfScenarios = GameplayPerfScenarios.on(self)
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)

	for _round: int in 3:
		scenarios.components(100).call()
		for node: Node in scenarios.built:
			var asc: AbilitySystemComponent = AbilitySystemLocator.find_for_node(node)
			if asc != null:
				asc.dispose()
		scenarios.clean()

	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_almost_eq(
		after, before, 8.0,
		"three hundred characters came and went and nothing was retained"
	)
#endregion


#region What a seed decides
## The one place gameplay depends on chance takes a seed.
##
## A chance-to-apply component asks an RNG the runtime owns. Seeded the same
## way twice, the same applications land - which is the whole of what a
## deterministic contract can promise about randomness: not that there is none,
## but that a game can decide it.
func test_the_same_seed_gives_the_same_run() -> void:
	var first: Array[bool] = _coin_flips(20, 12345)
	var again: Array[bool] = _coin_flips(20, 12345)
	var different: Array[bool] = _coin_flips(20, 99)

	assert_eq(first, again, "the same seed, the same run")
	assert_ne(first, different, "and a different seed is a different one")


func _coin_flips(count: int, seed_value: int) -> Array[bool]:
	var fixture: ASCFixture = Fixture.create("Chance")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	fixture.asc.effects.components.rng.seed = seed_value

	var chance: GameplayEffectChanceToApplyComponent = (
		GameplayEffectChanceToApplyComponent.new()
	)
	chance.chance = 0.5
	var effect: GameplayEffect = EffectFactory.infinite(
		[] as Array[GameplayEffectModifier]
	)
	effect.components.append(chance)

	var landed: Array[bool] = []
	for _flip: int in count:
		var result: GameplayEffectApplicationResult = EffectFactory.apply_result(
			fixture.asc, effect
		)
		landed.append(result.is_ok())
	return landed
#endregion


#region What the index must not let go of
## The list a caller is handed is a copy.
##
## Composing reads the stored list directly, for the speed; everybody else
## gets a copy, because a caller that appended to the stored one would be
## adding a contribution past the validation every one of them goes through
## on the way in - and the index and the ordered list would disagree from
## then on.
func test_the_contributions_a_caller_is_handed_are_not_the_stored_ones() -> void:
	var fixture: ASCFixture = Fixture.create("Copies")
	add_child_autofree(fixture.owner)
	EffectFactory.apply(
		fixture.asc,
		EffectFactory.infinite(
			[EffectFactory.add(&"attack", 3.0)] as Array[GameplayEffectModifier]
		)
	)
	var handed: Array[AttributeModifierContribution] = (
		fixture.asc.attributes.contributions_for(&"attack")
	)
	assert_eq(handed.size(), 1, "one contribution to hand over")

	handed.clear()

	assert_eq(
		fixture.asc.attributes.contributions_for(&"attack").size(), 1,
		"and clearing the copy left the entity's own alone"
	)


## A reset clears both lists, or the entity keeps buffs it no longer has.
##
## Asked of the runtime directly rather than through `cleanup()`, because by
## the time cleanup calls this the effects have already taken their own
## contributions out one at a time and there is nothing left for it to clear.
## The method is public and its contract is its own: everything, gone. A
## caller using it on a live component - which is what cleanup is, a reusable
## reset rather than a teardown - would otherwise put every modifier from
## before the reset back into the next composition while the ordered list
## said they were gone.
func test_a_reset_clears_the_index_as_well_as_the_list() -> void:
	var fixture: ASCFixture = Fixture.create("Reset")
	add_child_autofree(fixture.owner)
	fixture.set_base(&"attack", 10.0)
	EffectFactory.apply(
		fixture.asc,
		EffectFactory.infinite(
			[EffectFactory.add(&"attack", 5.0)] as Array[GameplayEffectModifier]
		)
	)
	assert_almost_eq(
		fixture.asc.get_attribute_current(&"attack"), 15.0, 0.001, "the buff is on"
	)

	fixture.asc.attributes.clear_contributions()

	assert_eq(
		fixture.asc.attributes.contributions_for(&"attack").size(), 0,
		"nothing is contributing any more"
	)
	fixture.asc.attributes.recompose(&"attack")
	assert_almost_eq(
		fixture.asc.get_attribute_current(&"attack"), 10.0, 0.001,
		"and the value is what the character is again"
	)
#endregion


#region What order things are in
## Targets are reported in the order they were captured.
##
## Which matters wherever the result depends on order - the first thing hit, the
## nearest three - and is a promise this engine can keep. Physics is not: the
## order a query reports overlapping bodies in is the physics server's, and
## nothing here can sell that as a contract. Said out loud rather than left for
## somebody to find out.
func test_targets_are_reported_in_the_order_they_were_captured() -> void:
	var aimed: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	var order: Array[Node] = []
	for index: int in 6:
		var node: Node = Node.new()
		node.name = "Target%d" % index
		add_child_autofree(node)
		order.append(node)
		aimed.append_node(node)

	assert_eq(aimed.get_target_nodes(), order, "capture order, every time")
#endregion


## The results, where somebody can read them.
func _write(rows: Array[String]) -> void:
	DirAccess.make_dir_recursive_absolute(RESULTS)
	var file: FileAccess = FileAccess.open(RESULTS_FILE, FileAccess.WRITE)
	assert_not_null(file, "performance receipt opened")
	if file == null:
		return
	var machine: String = "\nCPU: %s; cores: %d; OS: %s; Godot: %s.\n" % [
		OS.get_processor_name(), OS.get_processor_count(), OS.get_name(),
		str(Engine.get_version_info())
	]
	file.store_string(HEADER + "\n".join(rows) + "\n" + machine)
	file.close()


## Scene grants and persistent effects must retire through the real runtime.
## Check the actual Node identity after deferred deletion, not only registry size.
func test_repeated_grant_revoke_and_effect_churn_releases_owned_state() -> void:
	var subject: ASCFixture = Fixture.create("Churn")
	add_child_autofree(subject.owner)
	subject.asc.set_process(false)
	var baseline_children: int = subject.asc.get_child_count()
	var memory_rows: Array[String] = []
	for round_index: int in CHURN_ROUNDS:
		var grants: Array[GameplayAbilityHandle] = []
		var retired: Array[WeakRef] = []
		var effects: Array[ActiveGameplayEffect] = []
		var retired_resources: Array[int] = []
		var started: int = Time.get_ticks_usec()
		for _entry: int in CHURN_SIZE:
			var spec: GameplayAbilitySpec = AbilityFactory.give(subject.asc, Probe.build(&"Ability.Churn"))
			assert_not_null(spec)
			if spec != null:
				grants.append(spec.handle)
				retired.append(weakref(spec.per_actor_instance))
				retired_resources.append(spec.get_instance_id())
			var active: ActiveGameplayEffect = EffectFactory.apply(
				subject.asc, EffectFactory.infinite([] as Array[GameplayEffectModifier])
			)
			assert_not_null(active)
			if active != null:
				effects.append(active)
				retired_resources.append(active.get_instance_id())
		var admitted_us: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		for handle: GameplayAbilityHandle in grants:
			subject.asc.remove_ability_handle(handle)
		for active: ActiveGameplayEffect in effects:
			subject.asc.remove_active_effect(active)
		effects.clear()
		grants.clear()
		var revoked_us: int = Time.get_ticks_usec() - started
		assert_eq(subject.asc.get_ability_specs().size(), 0)
		assert_eq(subject.asc.effects.active_count(), 0)
		assert_eq(subject.asc.effects.index.filed_count(), 0)
		await wait_process_frames(2)
		for reference: WeakRef in retired:
			var remaining: Object = reference.get_ref()
			assert_null(remaining, "retired ability Node must be freed")
		assert_eq(subject.asc.get_child_count(), baseline_children)
		for identity: int in retired_resources:
			assert_false(is_instance_id_valid(identity), "retired gameplay resource must be released")
		retired.clear()
		retired_resources.clear()
		var ledger_count: int = subject.asc.command_queue.ingress.recent().size()
		assert_eq(ledger_count, mini((round_index + 1) * CHURN_SIZE, GameplayIngressLedger.CAPACITY))
		memory_rows.append("%d,%d,%d,%d,%d,%d" % [
			round_index, admitted_us, revoked_us, OS.get_static_memory_usage(),
			GameplayPerfProbe._objects(), ledger_count
		])
	subject.asc.cleanup()
	var owner_identity: WeakRef = weakref(subject.owner)
	subject.destroy()
	await wait_process_frames(2)
	var remaining_owner: Object = owner_identity.get_ref()
	assert_null(remaining_owner)
	DirAccess.make_dir_recursive_absolute(RESULTS)
	var file: FileAccess = FileAccess.open(RESULTS + "/s6-lifecycle-churn.csv", FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string("round,admit_us,revoke_us,static_bytes,objects,causal_records\n" + "\n".join(memory_rows) + "\n")
		file.close()


## Independent measurement without per-operation GUT assertion allocation or
## a growing CSV string. The existing assertion-rich churn remains unchanged.
func test_churn_without_assertion_log_growth_observes_post_saturation_residual() -> void:
	var subject: ASCFixture = Fixture.create("QuietChurn")
	add_child_autofree(subject.owner)
	subject.asc.set_process(false)
	var baseline_children: int = subject.asc.get_child_count()
	var static_bytes: PackedInt64Array = []
	var object_counts: PackedInt64Array = []
	static_bytes.resize(CHURN_ROUNDS)
	object_counts.resize(CHURN_ROUNDS)
	var faults: int = 0
	for round_index: int in CHURN_ROUNDS:
		var identities: PackedInt64Array = []
		for _entry: int in CHURN_SIZE:
			var spec: GameplayAbilitySpec = AbilityFactory.give(subject.asc, Probe.build(&"Ability.Churn"))
			if spec == null:
				faults += 1
				continue
			identities.append(spec.get_instance_id())
			identities.append(spec.per_actor_instance.get_instance_id())
			if not subject.asc.remove_ability_handle(spec.handle):
				faults += 1
			var active: ActiveGameplayEffect = EffectFactory.apply(
				subject.asc, EffectFactory.infinite([] as Array[GameplayEffectModifier])
			)
			if active == null:
				faults += 1
				continue
			identities.append(active.get_instance_id())
			subject.asc.remove_active_effect(active)
		await wait_process_frames(2)
		for identity: int in identities:
			if is_instance_id_valid(identity):
				faults += 1
		if subject.asc.get_child_count() != baseline_children or subject.asc.get_ability_specs().size() != 0 or subject.asc.effects.active_count() != 0:
			faults += 1
		static_bytes[round_index] = OS.get_static_memory_usage()
		object_counts[round_index] = GameplayPerfProbe._objects()
	subject.destroy()
	assert_eq(faults, 0, "all independently measured churn identities and registries released")
	var file: FileAccess = FileAccess.open(RESULTS + "/s6-quiet-churn.csv", FileAccess.WRITE)
	assert_not_null(file)
	if file == null:
		return
	file.store_line("round,static_bytes,objects")
	for index: int in CHURN_ROUNDS:
		file.store_line("%d,%d,%d" % [index, static_bytes[index], object_counts[index]])
	file.close()

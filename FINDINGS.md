# Sandbox findings

Defects, gaps and rough edges the sandbox surfaces in `addons/GAS_Engine`.

**Nothing in the addon is fixed in this branch.** Each entry is written up so it
can be reproduced on `main`, where the regression test and the repair belong.
See `SANDBOX.md` for the workflow.

Problems in the *host game* - Dialogic, the base project - are fixed here
directly, since the sandbox has to be in working order to test anything. Those
are recorded under **Sandbox-side** below.

## How to read an entry

| Field | Meaning |
|---|---|
| Status | `OPEN` · `FIXED ON MAIN <sha>` · `VERIFIED IN SANDBOX` · `NOT A DEFECT` |
| Where | the addon file and function, not the sandbox file that tripped it |
| Repro | the shortest path that shows it |
| Expected / Actual | what the addon's own contract promises, and what happened |
| Impact | what a game integrating GAS_Engine would suffer |

An entry stays `OPEN` until a regression test exists on `main`. It becomes
`VERIFIED IN SANDBOX` only after the addon is re-deployed here and the repro is
run again.

---

# Open — GAS_Engine

The frozen addon passed the scoped independent automated consumer gate; manual and performance acceptance remain open. Findings in the sections below are historical evidence for retained runtime contracts, not fresh GF-08 acceptance. New engine defects must be reproduced and recorded here; no change to the frozen addon or main is authorized.

## Open questions - for a decision, not defects

An unresolved design question, not an established defect:

1. **A tag nobody declared.** The Dialogic bridge checks that a tag is spelled
   like a tag and deliberately does not repair it; it does not check that the
   project declares it. A typo in a timeline - `State.Sword` for `State.Sworn` -
   is granted as a new tag that nothing listens for, and nothing says so. Whether
   the runtime refuses, warns, or allows an undeclared tag decides what a game may
   do at runtime, so it is not a bug fix.

## GAS-001 — a file-local enum loses its name to a host project's autoload · **BLOCKER**

**Status:** `VERIFIED IN SANDBOX` — fixed on main at `ad10a2b`, re-deployed here
**Severity:** was a blocker - the addon did not compile at all in this project
**Where:** `addons/GAS_Engine/abilities/tasks/ability_task_wait_input.gd:13,19,22,31,35,39`

### Repro

The host game declares an autoload named `Transition`:

```text
project.godot
[autoload]
Transition="*res://src/common/screen_transitions/ScreenTransition.tscn"
```

The addon file declares its own enum with the same name and then uses the bare
name as a type annotation:

```gdscript
enum Transition { PRESSED, RELEASED }
var transition: Transition = Transition.PRESSED
static func create(ability: GameplayAbility, slot: int, wanted: Transition) -> AbilityTaskWaitInput:
func _answer(slot: int, arrived: Transition) -> void:
```

Open the project. Godot reports:

```text
ability_task_wait_input.gd:19 - Parse Error: Cannot assign a value of type
  AbilityTaskWaitInput.Transition to variable "transition" with specified type ScreenTransition.
ability_task_wait_input.gd:31 - Parse Error: Invalid argument for "_answer()" function:
  argument 2 should be "ScreenTransition" but is "AbilityTaskWaitInput.Transition".
ability_task_wait_input.gd:35 - (same)
```

Reproducible from a clean state with the class cache already built:

```powershell
# in the sandbox project
godot --validate  # or: MCP validate_script on that path
```

### Expected / Actual

**Expected:** inside the file that declares `enum Transition`, the bare name
`Transition` means that enum.

**Actual:** an autoload's name is registered in global scope and outranks the
file's own enum in a *type annotation* position. The annotation resolves to the
autoload's type (`ScreenTransition`), the enum value cannot be assigned to it,
and the file fails to parse. Note the error message itself distinguishes them -
Godot knows the value is `AbilityTaskWaitInput.Transition`; it is the
annotation that binds to the wrong thing.

### Impact

The failure is not contained to one task. It cascades through every dependent:

```text
ability_task_wait_input.gd
 └─ ability_task_runtime.gd
     └─ ability_runtime.gd
         └─ ability_system_component.gd
             ├─ gameplay_effect.gd
             ├─ gameplay_effect_cancel_ability_tags_component.gd
             └─ gameplay_ability_cost_resolver.gd
```

Every one of those reports `Compile Error: Failed to compile depended scripts`.
**A consumer project with an autoload named `Transition` cannot use GAS_Engine
at all.** `Transition` is a common autoload name in Godot games - screen
transitions are exactly what the host game uses it for.

The addon's own unit suite cannot catch this by construction: GAS_Engine's
project declares only one autoload, `GameplayCueManager`. The collision only
exists in a consumer's project.

### The class, not just this instance

`Transition` is one of **44** enums the addon uses as a bare type annotation.
Every one is the same landmine for a project that happens to declare a global
with that name. Sorted by how likely a game is to own that name:

```text
high risk:  Transition, State, Status (x11 files), Mode (x2), Type (x2),
            Shape, Actor, Value, Change, Code, Operation, Decision,
            Comparison, Severity, Policy, Moment, Operator
lower risk: ActivationError, ActivationPolicy, AbilityRemovalPolicy,
            CancelReason, DurationPolicy, InhibitionFilter, InstancingPolicy,
            PeriodInhibitionPolicy, RemovalPolicy, SpaceKind, StackingType,
            StackDurationRefreshPolicy, StackExpirationPolicy,
            StackPeriodResetPolicy, InhibitionFilter,
            EditorTagsTagEditorPropertyMatchType
```

Command that produced the list, from the sandbox root:

```bash
for f in $(find addons/GAS_Engine -name '*.gd'); do
  for e in $(grep -oP '^enum \K\w+' "$f"); do
    n=$(grep -cP ":\s*$e\b|->\s*$e\b" "$f")
    [ "$n" -gt 0 ] && echo "$e <- $(basename $f) ($n)"
  done
done | sort -u
```

### Attribution — is this the addon's defect or the game's?

Asked deliberately, because the rule is that `main` stays agnostic of any game
and the game is built on the addon, never the reverse. If the game were at
fault, the game is what gets fixed. Measured in an isolated project with
neither the addon nor the game present - one autoload, four scripts:

| Probe | Declares | Annotation | Result |
|---|---|---|---|
| A | `enum Transition` + autoload `Transition` exists | bare `Transition` | **fails** |
| B | same | `BQualified.Transition` | passes |
| C | `enum Zzzz`, no global by that name | bare `Zzzz` | passes |
| D | `enum ScreenTransition` + **`class_name ScreenTransition`** exists | bare | **fails** |

Confirmed by the engine at runtime, not only by the validator:

```text
Debugger Break, Reason: 'Parser Error: Cannot assign a value of type
  ABare.Transition to variable "transition" with specified type ScreenTransition.'
*Frame 0 - res://a_bare_with_autoload.gd:3
```

Two facts come out of this that the original write-up did not have:

1. **It is not autoloads.** Probe D shows a plain `class_name` in the consumer's
   project shadows a file-local enum exactly the same way. Any global does.
2. **The shadowing is annotation-only.** In probe A the right-hand side still
   resolved to `ABare.Transition` - the enum wins for value access and loses for
   the type annotation, in the same statement. That asymmetry is why the message
   reads as a type mismatch against a name the file never mentions.

**Verdict: this is GAS_Engine's defect, not the game's.** Four reasons, in order
of weight:

- **The addon does not own the name.** `Transition` here is
  `AbilityTaskWaitInput.Transition` - a file-local implementation detail. The
  addon declares no `class_name` called `Transition`, `State`, `Status`, `Mode`,
  `Type`, `Shape`, `Actor` or `Value`. It never claimed the global name, so the
  game did not take anything from it.
- **The game cannot honour a contract that was never published.** Staying safe
  would mean avoiding all 44 internal enum names - among them `State`, `Status`,
  `Type`, `Mode`, `Value`, `Actor`, `Code`, `Change`, `Operation`. The addon's
  README publishes no such list, and no README could: those are the most
  ordinary words in game code. A consumer cannot avoid names it cannot see.
- **The addon already knows the right form.** `gameplay_ability.gd:423,427,431`
  writes `AbilityTaskWaitInput.Transition`, qualified. Qualifying is already the
  convention; `ability_task_wait_input.gd` is the file that departs from it,
  inside its own declaration file, where the bare name felt safe.
- **This is what "agnostic" has to mean.** An addon is agnostic when nothing a
  consumer does inside their own namespace can break it. One that works only
  while the consumer avoids 44 specific words is not agnostic - it imposes a
  naming contract it never stated and cannot enforce.

The case where the game *would* be at fault is a real one and worth naming: if a
game collided with something GAS_Engine publishes globally - `class_name
GameplayAbility`, `GameplayEffect`, `AbilitySystemComponent` - then the game
renames, because the addon owns those names and says so. That is not this.

Cost of each direction, for completeness: qualifying the annotation is a
three-line internal change that makes the addon robust for every consumer
forever. The alternative asks every consumer, forever, to avoid words like
`State` and `Type`.

### Suggested shape of the fix (for `main`, not here)

Qualify the annotation with its declaring class - `AbilityTaskWaitInput.Transition`
- which is what `gameplay_ability.gd:434` already does correctly for the same
enum, and what the error message reports as the real type. A gate that fails
when an addon enum is used as a bare annotation would close the class rather
than this one instance; the sandbox is not the place to decide that.

---

# Sandbox-side — fixed here

## SBX-001 — Dialogic does not parse under Godot 4.7 · **FIXED**

**Status:** `FIXED IN SANDBOX`
**Where:** the host game's vendored Dialogic, not GAS_Engine

Two parse errors stopped Dialogic loading entirely, which took
`DialogicGameHandler` and the default layout with it:

```text
addons/dialogic/Modules/Wait/subsystem_wait.gd:13 - Cannot infer the type of
  "clear_flag" parameter because the value doesn't have a set type.
addons/dialogic/Modules/Text/node_name_label.gd:18 - Not all code paths return a value.
```

`subsystem_wait.gd` defaulted a parameter to `Dialogic.ClearFlags.FULL_CLEAR`
with `:=`. `Dialogic` is the autoload, and an autoload's type is not resolvable
while the subsystem it loads is being parsed, so there was nothing to infer
from. Typed against the class instead of the autoload -
`DialogicGameHandler.ClearFlags` - which is resolvable and is the same int enum.

`node_name_label.gd::_set` returned `true` down one path and fell off the end
down the other. Godot's `_set` contract is "did I handle this property", so the
fall-through now says `false` out loud.

Same family as the fix the base project already carries in
`subsystem_variables.gd`: this Dialogic build predates Godot 4.7's stricter
inference.

## SBX-002 — Dialogic empties its own directories on first import · **NOT A DEFECT**

**Status:** `NOT A DEFECT` (of GAS_Engine, and not persistent)

Opening the project with no `.godot/` present rewrites `project.godot` with

```text
directories/dch_directory={}
directories/dtl_directory={}
```

losing 25 character and timeline path entries.

**Attribution, measured rather than assumed.** Three runs:

| Run | GAS_Engine plugin | `.godot` | dch entries after |
|---|---|---|---|
| 1 | enabled | fresh | wiped |
| 2 | **disabled** | fresh | wiped |
| 3 | enabled | **existing** | intact |

Run 2 rules GAS_Engine out - the wipe happens with the plugin disabled. Run 3
shows it is a first-import artifact, not an ongoing one: with a cache present,
`project.godot` is not touched at all.

The committed `project.godot` on this branch holds the correct entries. After a
fresh clone, let the editor import once and then `git checkout -- project.godot`
before committing anything.

---

## SBX-003 — the choreography ran on a clock the engine does not own · **FIXED**

`BattlerAbility._pause()` waited on `tree.create_timer(seconds).timeout`. That is
the one thing `AbilityTaskWaitDelay` was written to refuse, and its doc says why:
a tree timer keeps its own clock, so it answers to a different authority than the
effect scheduler running beside it.

The consequence here was not cosmetic. `Battler.act()` awaits
`ability.completed()`, so a cancelled ability ends the turn - but the body stayed
suspended on the tree timer, woke up afterwards, and called `_land()`. **A swing
cancelled mid-air still applied its payload, into a fight that had already moved
on.** The `is_instance_valid(caster)` guards covered only the freed-node case.

Fixed with the ability's own `wait_delay()`, which is registered through
`register_ability_task()` and therefore cancelled with the ability, and with an
`is_active` check after each tween - a tween finishes on its own clock too.

**Not an engine defect, and worth saying why.** The first read of this was that
`AbilityTaskFactory` is missing `wait_delay` - four of its seventeen task classes
have no factory entry. They are all reachable on `GameplayAbility` itself
(`wait_delay`, `wait_input_pressed`, `wait_input_released`, `wait_gameplay_event`,
`wait_target_data`), which is the surface the engine's own tests use. The engine
was complete; the game had simply not used it.

## SBX-004 — a turn spent swinging at a corpse · **FIXED**

Intentions are declared for a whole round and resolved in speed order, so a
target chosen at the start can be downed by someone faster before the ability
that named it ever runs. `possible_targets()` filters `is_targetable()` at menu
time, which is the wrong moment and the only moment the game checked. `act()`
takes the targets as given.

Reachable in any fight with more than one enemy: a fast ally finishes the ghost
a slower ally had aimed at, and the slower one still swings, still rolls for
accuracy, still applies its effect to a battler that is already down.

**The gate was already there with nothing written on it.** `GameplayAbility`
exports `target_blocked_query`, `accepts_target()` reads it, and
`apply_effect_to_targets()` - which `_land()` already calls - is what the engine's
own doc calls the sole enforcement route. The game had no target queries at all.
`BattlerAbility._init()` now blocks `State.Downed`.

Built in `_init()`, not `_ready()`: the definition is frozen at grant, so
`_ready()` would be reported as drift and never read - the lesson GAS-003 left.
The ability scenes store no override for that property, so the assignment
survives instantiation.

Known consequence: a target downed mid-round is dropped inside
`apply_effect_to_targets()`, after `_connects_with()` has already rolled for
accuracy, so nothing is shown for it. Left that way on purpose - filtering in
`_land()` as well would put the same rule in two places, and the engine's gate
is the one that cannot be forgotten.

## SBX-005 — the GAS probe is not reproducible, and says it is · **FIXED**

`test/gas_probe.gd` opens by promising a record: *"Plays a fixed hand rather
than a random one - same ability, same target, every run. Random play makes a
failure unreproducible, and the point of this is a record that can be re-run and
disagreed with."* The hand is fixed. The fight is not.

### Repro

The unchanged engine, the same seed, three runs:

```text
--seed=8  arena1: ended=true victory=false rounds=3 reason=combat_finished
--seed=8  arena1: ended=true victory=false rounds=2 reason=combat_finished
--seed=8  arena1: ended=true victory=false rounds=4 reason=combat_finished
```

### Why

Accuracy is rolled with `randf()` - `src/combat/abilities/battler_ability.gd`
`_connects_with()` - which draws from the process-wide stream the probe seeds.
That would be reproducible if the draws happened in a fixed order, and they do
not: the probe drives the fight on a wall clock (`HASTE`, `TICK`, `SETTLE`, and a
`STALL` deadline), so which battler acts inside which frame moves with the
machine, and the order of the draws moves with it. Same seed, different
sequence, different fight.

### Why it matters more than it looks

It is a trap for exactly the person doing the right thing. A re-deploy of the
addon is supposed to be checked by re-running this probe, and the natural check
is to compare the run against the last one - which produces a different fight
every time and reads as a regression in the engine. That happened: a deploy of
FASE 6 showed arena1 finishing in 3 rounds where the previous run took 5, and it
took six runs across both engines to establish that the unchanged engine does
the same thing.

### What was done

The promise was removed and replaced with what the probe actually guarantees,
which is the thing its pass condition has always been: **both arenas reach
`combat_finished`**. Round counts, who falls and in what order are not
comparable between runs and are not to be read as evidence of anything.

Making it genuinely reproducible would mean taking the wall clock out of the
fight - the combat loop's own timing, not the probe's - and that is a change to
the game rather than to the harness. Left undone deliberately, and written down
here so the next person does not rediscover it by mistaking noise for a defect.

# Milestones

## SBX-008 — the re-deploy copied the addon and left the generated half behind · **FIXED**

A re-deploy was understood as "copy `addons/GAS_Engine` from `main`", and by
that definition every re-deploy since `08bd807` was complete. The addon here is
byte for byte `main`'s - same git tree, `2d53709`, 817 files. `gas_engine/` was
not, and had not been for two phases.

### Repro

```bash
git rev-parse origin/main:addons/GAS_Engine
git rev-parse origin/godot-open-rpg_GAS_Engine:addons/GAS_Engine   # the same
git rev-parse origin/main:gas_engine
git rev-parse origin/godot-open-rpg_GAS_Engine:gas_engine          # not the same
```

### Expected / Actual

Five declarations a current engine writes were absent here:

| declaration | in | added by |
|---|---|---|
| `REDIRECTS`, `RESTRICTED`, `COMMENTS` | `gameplay_tags.gd` | F6.4.3 |
| `HANDLERS` | `gameplay_cues.gd` | F6.2.5 |
| `OVERRIDE_PARENT` | `gameplay_cues.gd` | `d2f0588` |

### Why it was silent

Both registries are read as *text*, not loaded as scripts, and both readers walk
the file looking for a declaration to step inside - `_body_of()` in each
generator. A declaration that is not there is not an error; the walk simply
never steps in and the reader returns empty. An absent `OVERRIDE_PARENT` reads
exactly like an `OVERRIDE_PARENT` nobody filled in.

So nothing broke, and that is the whole problem: the cue family walk, tag
redirects, restricted tags and tag comments were all live in the addon here
while the file they read from could not express any of them. Any probe written
to exercise them would have passed against nothing.

### The class, not just this instance

The fix is not to copy `main`'s two files - their `.uid`s belong to `main`'s
project and this project's own must survive. It is to notice that a host project
has a *generated* surface as well as a copied one, and that only the copied half
had a procedure. `SANDBOX.md` now defines a re-deploy as both steps, and the
second is the generators writing back what this project already declares, so it
stays correct for whatever declaration the next phase adds.

### Fix

Re-rendered here with the deployed generators. The host registries were re-rendered using the deployed generators while preserving the project-owned UIDs. Both battle arenas reached `combat_finished` in the historical run. GF-08 requires a fresh registry round-trip.

### Noticed on the way - fixed on main at `76958eb`

`GameplayCueGenerator.generate_cues_file()` called `render_source(bindings,
overrides)` and never passed `handlers`, so a regeneration would drop a
project's cue handlers - where the tag generator round-trips all three of its
declarations. Recorded here as latent, because it was: the only two callers are
the legacy `.tres` migration, which predates handlers, and the first-run seed,
which is guarded by `file_exists`.

Repairing it on `main` ran the strict-typing pass over the cue files for what
looks like the first time, and that found something that was **not** latent:
`gameplay_cue_catalog.gd:61` called `new()` on a var typed `Script` and put the
result straight into a `Dictionary[StringName, CueHandler]`. A `HANDLERS` entry
naming a loadable script that is not a handler therefore ended
`load_from_project()` with an invalid-assignment error and took every cue after
it with it. `HANDLERS` is hand-authored - no editor writes it - so that is a
normal way for a host project to be wrong. It now names the tag and the file,
skips that one and loads the rest.

---


## SBX-010 — a cancelled swing left the caster standing out there · **FIXED**

`test/gas_contract_probe.gd`, case `cancel_travel` - the wolf sets off, and its
ability is cancelled on the way:

```text
ok    cancel_travel · a swing cancelled on its way never lands
ok    cancel_travel · its turn still ends, once
FAIL  cancel_travel · and the caster comes home rather than staying out there   (0, 0) -> (350, 0)
```

`BattlerAbility._lunge()` returned at every await a cancel can land across, which
is right - the payload must not land - and every one of those returns skipped the
way home. Not the engine's: the cancel reached the ability, its task stopped and
the turn ended exactly once. The game forgot where it had put its battler.

Fixed here: the swing is its own function, and `_lunge()` puts the caster back
where it started however the swing ended. Put back rather than tweened back, so
the next ability never reads a position that is still moving.

## SBX-011 — health nobody could see, under a ceiling that came down · **FIXED**

`test/gas_contract_probe.gd`, case `max_drop`:

```text
ok    max_drop · with max health raised to 150, health may reach 150
ok    max_drop · when the raise ends, max health is 100 again
ok    max_drop · and health is not left standing above it
FAIL  max_drop · and the next hit of thirty takes thirty off what is shown     health 100.0, base 100.0
```

`BattlerAttributes` bounded what is shown (`pre_attribute_change`) and what is
written (`pre_attribute_base_change`), and nothing brought the base down when the
ceiling dropped. So the battler read 100 and carried 150 underneath; a blow of
thirty wrote 120, was clamped to 100, and took nothing off the bar.

The engine names the hook for exactly this - `post_attribute_change`, "e.g.
clamping Health when MaxHealth drops" - and its own test attribute set does it.
The game had not used it. Fixed here: health and energy are brought down to a
ceiling that dropped under them, through `set_attribute_base`, so the change is
recomposed and announced like any other.

## SBX-012 — this game's effects had no names · **FIXED**

The overlay's effects page showed Focus as a row with an empty name. Every
effect this game applies is built in code - the payloads, the cooldowns, the
energy tick - and none was named, so the debugger had nothing to show.

Fixed here: `_land()` names a payload after its ability, a cooldown is named by
its tag, and the energy tick by what it is. `test/gas_overlay_probe.gd` checks
that the row says Focus. Asking why it was blank also turned up GAS-014.

## SBX-013 — this branch called the engine MIT · **FIXED**

`SANDBOX.md` said `addons/GAS_Engine` was MIT and pointed at a
`addons/GAS_Engine/LICENSE` that does not exist. The engine is under the
GAS_Engine Community Use License 1.0, with modification reserved to a paid
Commercial Modification License, and both files live at the root of `main`.
Found while writing the manual's installation page.

Fixed here: `SANDBOX.md` names both licences and where they are.

---

## 2026-09-01 — combat runs on GAS_Engine end to end

A battle was played through: entered from the field, action menu, target
selection, attacks resolved, battle won. No console errors.

That is the first time the engine has been exercised by a game rather than by
its own suite - the whole reason this sandbox exists. What it proves: attribute
composition, ability activation and commit, effect application through
`apply_effect_to_targets`, per-target accuracy, turn order read live from an
attribute, defeat detection through a tag, and the AI asking the component what
is legal instead of guessing.

## 2026-09-01 — losing a battle, exercised by losing one

A fight against the ghost was lost, then won on the third attempt. Losing
exercises what winning does not: `State.Downed` cascading until a whole side is
out, `is_side_defeated` on the player's side, `_finish(false)` and the loss
timeline. No errors.

Feedback from that session, and it was a regression rather than a taste: the
fight read as hurried. The original combat held ~0.1s beats between the phases
of a swing and the rewrite dropped them, so impact and recovery landed in the
same instant and the damage number was gone before it could be read. Restored as
named, exported beats - windup, impact_hold, recovery - rather than the bare
sleeps they were.

Not yet exercised, and worth aiming at next: energy costs (every authored
ability costs 0, so the commit path has never refused), the `Focus` buff and
therefore the contribution-and-withdrawal that justifies effects over
arithmetic, evasion and misses, and losing a battle.

## 2026-09-01 — the engine's refusal, verified by playing it

Baloo's energy and Punch's availability, round by round, from screenshots:

| Round | Energy | Punch |
|---|---|---|
| 1 | 1 | dimmed |
| 2 | 2 | dimmed |
| 3 | 3 | full brightness, usable |

That is `INSUFFICIENT_RESOURCES` refusing an activation, the action menu asking
the engine rather than deciding for itself, and the answer reaching the player.
The last of the paths flagged as never-exercised. Battle won, no console errors.

Worth keeping in mind about what this took: the cost was silently free for one
whole session, and the only reason anyone noticed is that a screenshot showed a
bright button next to one energy. A green console said nothing, and neither
would any number of clean runs - the ability worked, it simply worked for free.

## 2026-09-01 — a screenshot proved a cost was never charged

Play showed `Punch` offered at full brightness on round one, with one energy
against a cost of three. It should have been unpressable. It was not merely
mis-drawn: the cost never reached the engine at all, so the ability was free.

Granting an ability snapshots its definition immediately after
`instantiate()` - `GameplayAbilityDefinitionSnapshot` copies `costs` there, and
its own header warns that mutating the instance afterwards changes nothing. The
cost was being built in `_ready()`, which runs later, when the instance is added
to the tree. The engine was right and said so in its documentation; the sandbox
read it wrong.

Built in the exported property's setter now, which runs while the scene is being
instantiated - before the snapshot is taken.

Second, smaller, and also from the screenshot: a disabled `TextureButton` looks
exactly like a live one. The engine refused the press and the player was left
without a reason, which reads as the game ignoring them. Unavailable entries are
dimmed now, and still legible, because a player deciding what to save energy for
is reading them.

## GAS-003 — a cost written after the grant was swallowed in silence

**Status:** `FIXED ON MAIN 440a5d8` — deployed here

The behaviour was correct and documented: granting freezes the definition, the
commit prices from it, and costs assigned to a running instance are ignored.
What was missing is that nothing said so. This sandbox shipped a free ability
for a whole session on exactly that, and a screenshot caught it rather than any
log - the ability worked, it simply worked for free.

`GameplayAbilityDefinitionSnapshot.report_drift()` now pushes an error naming
the ability and which fields drifted. Once per instance, through the error
channel alone: a game that wired up no listener is still told, and two ways to
learn the same thing is the shape this codebase keeps removing.

Closed as a class rather than as the cost that exposed it. The snapshot freezes
seventeen fields and all seventeen are watched - a cooldown that never arrives
leaves an ability with none, a blocked-tag query that never arrives leaves it
ungated, and both look exactly like an ability behaving correctly. A test reads
`from_probe()` and fails when anything it captures is missing from the list, so
the guard cannot rot back into the silence it exists to end.

## GAS-004 — attribute sets handed over after _ready were dropped in silence

**Status:** `FIXED ON MAIN 3ba3233` — deployed here

A component given its sets after it was running kept neither of the things
`_ready()` does with them: the runtime held the array it was wired with, so new
sets were never read, and isolation was skipped, so two components handed the
same authored resource shared one pool of health.

This sandbox never hit it, and only because its battler happens to assign
`attribute_sets` before `add_child`. Nothing would have said so had it done the
reverse - and a game that builds its actors in code naturally does the reverse.
The shared-pool half is the one that would have shipped: it looks like a working
game until the whole party dies at once.

Found by asking what ordering the engine requires and does not enforce - the
same question that produced GAS-003.

## GAS-005 — the handover rewrote the caller's array and read its policy once

**Status:** `FIXED ON MAIN 1b980dd` — deployed here

Three failures with one root: the runtime aliased the array it was handed and
applied the copy policy in place, at a single moment.

- **Isolation wrote into the caller's array.** It replaced the elements rather
  than the array, to avoid re-entering the setter. Those elements belong to the
  game: one array assigned to two components left the second holding the first's
  live, already-damaged copies, and left the game's own variable no longer
  holding what it authored.
- **`share_attributes` was read only at the handover.** Assigning it to a
  running component was ignored in silence - the same ordering trap GAS-004
  found in the sets themselves, one export over.
- **`_wire_runtimes()` handed the sets over a second time without isolating**,
  immediately before the real handover did it properly. Two ways in, and the
  shorter one was the unsafe one. `isolate` also lost its default value: the
  protective choice must not be the one a caller has to remember to ask for.

Found by generalising GAS-004 rather than waiting to trip over it: every
`@export` in the addon, asked whether the engine reads it again after start-up.
`share_attributes` was the only other one, and pulling on it exposed the rest.

The unit test for GAS-004's isolation asserted that the export had been
overwritten with the copies - the first bug above, stated as the contract. A
test that verifies a property by observing the side effect that caused it will
defend the side effect. It asks the runtime for its live sets now.

**Deployed here, and this sandbox now leans on the fix.** `battler.gd` used to
hand over `attributes.duplicate()`, defending itself against exactly this; its
comment gave a reason ("a runtime write would reach the file on disk") that was
never quite right and is now not true at all. It hands over the authored
resource directly. Two battlers sharing one `.tres` get the same cached
Resource, so if the engine ever stops copying, they share a health pool and the
next battle says so.

# Deployed from main, not found here

The sandbox runs whatever `main` runs, so this section says which engine it is.
None of these were found by playing: they came from sweeping the addon itself,
mostly by asking where a rule is applied in one place and not in its neighbour.
They are listed so that a behaviour change noticed here has somewhere to be
looked up.

| commit | what changed |
| --- | --- |
| `1b980dd` | The attribute-set handover stopped rewriting the caller's array, and `share_attributes` became assignable to a running component. |
| `426c3dd` | `AbilityTaskRepeat` with an interval of zero or INF ends itself instead of waiting forever. |
| `20aa035` | A spec whose `duration` or `period` is not a finite number is refused rather than applied. |
| `fc08af7` | One period-clock restart instead of two that disagreed; `tick_time()` now answers the same way whoever restarted it. |
| `23fd19d` | The Dialogic/GLoot/QuestSystem bridges survive the node they watch being freed first. |
| `ae713db` | A capture left blank reports INVALID_DEFINITION rather than MISSING_CAPTURE. |
| `7afb25e` | An overlap sweep is no longer capped at 32 targets by Godot's own default; `max_results` is authored. |
| `f4653ad` | The dashboard refuses an attribute named for a GDScript keyword, which used to generate a file that would not parse. |
| `bab301b` | The asset validator reports an empty row in an authored array instead of stepping over it. |
| `6704f19` | The network wire is a bit stream instead of JSON: typed messages, a names table both machines check by fingerprint, places to the centimetre. Applying an effect no longer re-reads which attributes a set declares, and granting a tag reevaluates only the effects whose requirements name it. |
| `81634bc` | GAS_Engine 4.0.0, because the wire above cannot be mixed with a 3.x build: its packets are refused as `unsupported_schema`. Nothing else changed. |

Of these, `7afb25e` is the one this game could meet: a crowded battle sweeping
for targets was silently answered with at most thirty-two colliders. `6704f19`
reaches it through its half about effects, which every action a battler takes
applies, and not through its wire: this game runs in one process.

# Checked and not defects

## A wait begun inside a long frame is charged for that frame · **NOT A DEFECT**

**Status:** `NOT A DEFECT` (of GAS_Engine). Historical measurement: 2026-09-14.

It looked like a clock running double. It was not: the probe reloaded the
script, packed the scene and granted the ability in one long frame, and
activated it straight afterwards. Measured on the deltas themselves:

```text
wall 248 ms, frames 38
delta of the frame the wait began in   0.150 s
deltas of the frames after it          0.357 s
```

The ASC advances a task once per `_process`, with that frame's delta, and the
frame a wait begins in is one of them - so the wait was handed exactly the half
second, 0.15 s of it time spent before the wait existed. Godot's own timers
count the same way, and a clock is what `AbilityTaskWaitDelay` promises. Started
at the top of an ordinary frame, the probe measures 517 ms.

A game that grants and activates in the frame it loads something will see the
same thing, and the answer there is the one the probe now uses: activate on the
next frame.

## The battle probe's arena1 can run past its round cap · **NOT A DEFECT**

**Status:** `NOT A DEFECT` (of GAS_Engine). Measured 2026-09-14, at the re-deploy
of `81634bc`, whose first `gas_probe` run ended
`arena1: ended=false victory=false rounds=10 reason=hit the round cap`.

The deploy before it had been green and only a version string lay between the
two, so the question was whether `6704f19` - the change to how effects are
applied, deployed just before - had changed how a fight goes. Twenty-four runs,
the engine from before that change (`1619cc2`) against the current one, the last
twelve interleaved so the machine's load fell on both alike:

```text
before (3.0.0)   11 of 11 finished   rounds 5 5 5 6 5 4 5 3 7 5 5
current (4.0.0)  11 of 13 finished   rounds 4 6 4 3 5 4 4 3 4 5 4, and 2 at the cap
```

Nothing about how a round plays out differs. Read column by column, both engines
show the same energy climbing one a turn, Punch unaffordable for two turns,
landing on the third and then four turns on cooldown, one more Focus effect on
Baloo each turn he cannot punch, 40 from a bugcat's Quick Attack (10 attack plus
30) and 50 from Nutsy's Heal. Neither capped run stalled - a stuck round is
reported as `STALLED`, and neither said so.

What decides the fight is the hand the probe plays. Baloo's Punch is the only
thing that damages an enemy, once every four turns at 65%, so after its first
target is down the fight ends only when the party falls. When the bugcats land on
Nutsy early, Baloo follows within two turns. When they spread their hits, Nutsy's
50 outheals one 40 a turn on Baloo, and the fight outlasts nine rounds. Which of
those happens is accuracy rolls and target picks drawn off a stream whose order
moves with the wall clock - SBX-005 - and the engine before these changes already
ran one fight to seven of the nine.

The cap was left where it is. Raising it until the probe passes would make its
one claim mean less, and the race is in that claim rather than in the engine.
Read a round-cap result the way SBX-005 says to read round counts: re-run it, and
compare the columns rather than how many rounds there were.

## `can_activate(get_spec(handle))` with a stale handle

The obvious line a consumer writes, and it is safe: `get_spec()` returns null
for a handle that no longer resolves, and `activation_error(null)` returns
INTERNAL_ERROR rather than dereferencing it. No crash, and `can_activate`
answers false.

## Handle to instance takes two steps

Getting the ability behind a handle is `get_spec(handle).per_actor_instance`
with a null check at each step, and this sandbox writes it in five places.
Ergonomics, not a defect - and the component states plainly that handle-keyed
operations live on the runtime while the facade carries the instance-shaped
conveniences. Noted rather than changed: inventing a shortcut against a stated
design is worse than the five lines.

## The paths a played battle has not reached are covered by the suite

Both of the behaviours the playthrough could not exercise are already pinned on
main: an unaffordable cost reports INSUFFICIENT_RESOURCES and starts no
cooldown, and a buff's contribution withdrawn on expiry lands "exactly back to
base, no float drift". What a playtest would add is confirmation that this game
wires them correctly - not evidence about the engine.

# Closed

## GAS-012 — the runtime overlay drew its text at the game's size · **VERIFIED IN SANDBOX**

**Status:** `VERIFIED IN SANDBOX` — fixed on `main` at `4bbfca0`, re-deployed here
2026-09-14 and re-run: `GAS_OVERLAY_RESULT: PASS passed=16 failed=0`, heading and
table at 16 over this game's 96
**Severity:** medium - the overlay was unreadable in this game
**Where:** `addons/GAS_Engine/debug/gas_debug_overlay.gd:_ready()`

### Repro

`test/gas_overlay_probe.gd`, case `theme`, in this project, whose theme says 96:

```text
FAIL  theme · heading 96, table 96; the table 1248 px wide and about 8 rows tall;
              a panel anchored to half of 1920x1080 needed 1193x1408
```

### Expected / Actual

**Expected:** an overlay anchored to half the screen fits in it, at a size of its own.

**Actual:** none of its controls said how big their text was, so every one took
the game's size. In the editor the overlay looked right because its theme is quiet.

### Fix

The overlay builds its own theme in `_ready()`, naming the size for Label,
Button, Tree and the Tree's column titles, with `font_size` exported at 16 for a
game that wants it larger. Godot's theme names now have one owner outside
`editor/`, `GASThemeNames`, which the editor's themes and the overlay both read.

Regression on `main`: `test/unit/test_gas_debug_overlay_in_a_themed_game.gd`
raises Godot's fallback theme to 96 and proves the raise on a bystander Label
before measuring the overlay - a theme set on the root window does not reach a
CanvasLayer's controls, and the first version of that test passed against nothing.

---

## GAS-014 — an effect saved as a file showed with no name · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 4bbfca0` — deployed here. Nothing this game applies is
an effect file, so there is no repro here to re-run; the regression test on
`main` is what closes it
**Severity:** low
**Where:** `addons/GAS_Engine/debug/gas_runtime_snapshot.gd:_effects_of()`

The runtime debugger named an effect by `resource_name`, which the Inspector
leaves empty unless somebody fills it in. An effect authored as
`smouldering.tres` was a row with nothing where the name goes, in the overlay and
in the editor's debugger alike.

Found by asking why this game's Focus row was blank (SBX-012). The game's half
was that it named nothing; the engine's half was that a file-authored effect
came out blank too.

**Fix:** the name it was given, or else the file it was saved as. An effect built
in code has neither, and a game that wants it shown names it - as the engine's
own sample does. Regression on `main`: `test/unit/test_gas_runtime_debugger.gd`.

---

## GAS-015 — nothing told a writer what to type into a timeline · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 4bbfca0` — the README is `main`'s. Against real Dialogic
here the bridge stays at `DIALOGIC_BRIDGE_RESULT: PASS passed=34 failed=0`
**Severity:** medium - the bridge was usable only by reading its parser
**Where:** `README.md`, Optional integrations

The Dialogic bridge is a protocol - a dictionary carrying `bridge`, `channel`,
`command`, `tag` and `magnitude` - and the README named the bridge and nothing
else. `test/dialogic_bridge_probe.gd` had to be written from
`dialogic_gas_command_parser.gd`, which is the only place the keys were written.

**Fix:** a Dialogic section with the binding, the three timeline lines a writer
types, what each command does, and how a refusal is reported. On `main`,
`test_dialogic_bridge.gd` reads every such line out of the README, sends it
through the bridge, and fails when one is not applied or a command in the
vocabulary is not shown - so the page cannot drift away from the parser.

---

## GAS-016 — the Dialogic double sent a message no timeline can send · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 4bbfca0` — a test fixture, which is not part of the
addon and never reaches this branch
**Severity:** low - no wrong behaviour, a suite that could not have seen one
**Where:** `test/fixtures/fake_dialogic.gd:say()`

Measured here against real Dialogic: `DialogicSignalEvent` parses what the writer
typed as JSON, so a message arrives with String keys and float numbers, frozen.
The double handed over whatever a test built - StringName keys, int magnitudes -
so the bridge's tests proved it against a shape it never meets. The bridge was
right, because its parser reads both; the suite could not have said so if that
ever stopped being true.

**Fix:** the double parses what it is given as JSON and freezes it, as Dialogic
does, and a test pins the shape it hands over.

---

GAS-017 to GAS-024 were found while writing the GAS_Engine manual, by checking
every sentence of it against the code. None of them is reachable from this
game's own content, so each is closed by its regression test on `main`, and the
probes below re-ran green on the re-deploy.

## GAS-017 — an attribute chosen with the picker was never read · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — deployed here. This game names every
attribute by its bare name, so there is no repro here to re-run
**Severity:** high - an effect authored the way the Inspector invites did nothing,
and said nothing
**Where:** every runtime reader of `GameplayEffectModifier`,
`GameplayAttributeCaptureDefinition` and `GameplayAbilityCost`

The attribute picker writes the typed references - `attribute`, `target`,
`reference` - and leaves the bare names beside them empty. The runtime read only
the bare names: a modifier chosen with the picker was skipped, and a capture or a
cost was refused as an invalid definition. The manual's first draft had to tell
every reader to fill in both.

**Fix:** every reader asks the resource which attribute it names, reference first;
a capture and a cost's percentage reference read the set their reference names.
Regression on `main`: `test/unit/test_attribute_reference.gd`, region "What the
runtime reads".

---

## GAS-018 — the Gameplay Effect editor was never in the editor · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — editor-only, nothing headless here reaches it
**Severity:** medium - a finished screen nobody could open
**Where:** `addons/GAS_Engine/editor/effects/gameplay_effect_editor_plugin.gd`

The effect editor existed as an `EditorPlugin` of its own that nothing
registered, so its bottom panel never appeared.

**Fix:** the addon's plugin attaches the panel through `GameplayEffectPanelHost`,
which follows the Inspector; the orphan plugin is gone. Regression on `main`:
`test/unit/test_gameplay_effect_editor.gd`, region "The bottom panel".

---

## GAS-019 — the editor's debugger kept what the game said and drew none of it · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — editor-only, nothing headless here reaches it
**Severity:** medium
**Where:** `addons/GAS_Engine/editor/debugger/gas_runtime_debugger_plugin.gd`,
`addons/GAS_Engine/debug/gas_debug_channel.gd`

Every component reported snapshots and traces to the editor, and the editor
kept them in a log with no screen. The snapshot was sent once, when watching
began, so a screen would have shown each entity as it started. And the console
had no word for the Abilities page the overlay drew.

**Fix:** a GAS_Engine tab per session in the Debugger dock, drawn with the
overlay's own pages; a snapshot resent four times a second while watched; one
list of pages for the overlay, the console and the tab. Regression on `main`:
`test/unit/test_gas_runtime_debugger_panel.gd`, `test_gas_runtime_debugger.gd`
and `test_gas_debug_commands.gd`.

---

## GAS-020 — a magnitude's declared dependencies were never followed · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — deployed here; this game's magnitudes read
attributes only
**Severity:** medium
**Where:** `addons/GAS_Engine/magnitudes/gameplay_magnitude.gd:external_dependencies()`

Declared and documented as how a magnitude says it reads something outside the
attribute system, and read by nothing: a lasting contribution drawn from the
weather kept the value it had when the effect landed.

**Fix:** the live-magnitude registry subscribes to those signals for as long as a
lasting effect carries the modifier, and `GameplayCustomMagnitude` answers with its
calculation's. Regression on `main`: `test/unit/test_gameplay_live_magnitudes.gd`.

---

## GAS-021 — a press by action name did half of what a press by slot does · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — this game acts through `Battler.act()`, not
input, so there is no repro here to re-run
**Severity:** medium
**Where:** `addons/GAS_Engine/components/ability_runtime.gd:_route_action()`

The route by action carried its own copy of the delivery and had lost two halves
of it: a `PER_EXECUTION` grant was never started, and no task heard the press - an
ability bound by action and waiting on its own input waited forever.

**Fix:** one press path for both routes, tasks hear actions, and `wait_input_*`
waits on the grant's action as well as its slot. Regression on `main`:
`test/unit/test_ability_instancing.gd` and `test_ability_input.gd`.

---

## GAS-022 — a refused commit was never announced · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — historical engine fix
**Severity:** low - a debugger never showed the commit somebody was debugging
**Where:** `addons/GAS_Engine/abilities/gameplay_ability.gd:commit_ability()`

`ability_committed` and the comment beside the call promised every attempt; the
code emitted only on success.

**Fix:** every attempt is announced with its status, and `wait_ability_commit`
still wakes only on a commit that paid. Regression on `main`:
`test/unit/test_ability_commit.gd` and `test_new_ability_task_behaviour.gd`.

---

## GAS-023 — the reference abilities awaited a signal a task may already have fired · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6` — historical engine fix
**Severity:** low - the examples a reader copies taught the unsafe wait
**Where:** `addons/GAS_Engine/reference/`

Four of the six awaited `task.finished`, which never returns for a task that ended
inside its own `start()` - the trap `GameplayAbilityTask.completed()` exists for.

**Fix:** `completed()`, in them and in the suite's fixtures.

---

## GAS-024 — the READMEs described an engine that had moved on · **FIXED ON MAIN**

**Status:** `FIXED ON MAIN 9a26ef6`
**Severity:** low
**Where:** `README.md`; `examples/action_sample/README.md` and two of its scripts

The README incorrectly described effects as having no authored-resource alternative (`.tres` effect assets exist). The action sample told a project to
list its cues where the `registry_file` setting points - a setting that now only
says where a registry from before the generated file used to live, so its
bindings can be folded in once - and named an effect editor by a phase number.

**Fix:** rewritten against the code, and the manual in `documentation/` beside it.

---

## GAS-025 — the Debugger tab left an entity's table two rows · **VERIFIED IN SANDBOX**

**Status:** `VERIFIED IN SANDBOX` — fixed on main at `3b3ae38`, found and then
re-checked by `gas_editor_probe`'s screenshot: at the re-deploy of `cd7134f` the
same dock shows all six of a battler's attributes, with its events beside them
**Severity:** low - everything was there, and most of it out of sight
**Where:** `addons/GAS_Engine/editor/debugger/gas_runtime_debugger_panel.gd:_build()`

The tab stacked the page above the list of what happened. The Debugger dock is
wide and short, so the two shared its height: at the dock's usual size in a real
editor the attributes table showed its heading and two rows, and the rest sat
behind a scrollbar.

Nothing headless could have seen it. The suite asks the table how many rows it
holds, and it held all of them.

**Fix:** the page and what happened side by side, in a split. Checked by the
editor probe's screenshot rather than by a test, because the defect was the
room on a screen.

---

## GAS-002 — no safe way to await an ability that may already have ended

**Status:** `FIXED ON MAIN 321a020` — deployed here, awaiting a played battle

`try_activate()` returns when activation BEGINS. An ability that refuses - an
unaffordable cost, nothing left to aim at - runs, fails and finishes inside that
same call, so its end has already been announced by the time the caller reads
the result. Awaiting it then waits for something that will not happen again.

The addon offered no counterpart to `GameplayAbilityTask.completed()`, so every
consumer had to hand-roll the race guard. This sandbox hand-rolled it and only
noticed because the rebuilt combat was swept the way the addon is; a played
battle could not have found it, because every authored ability costs zero energy
and no activation has ever been refused.

`GameplayAbility.completed()` now returns at once for an ability that has ended
and awaits `ability_ended` otherwise. The battler uses it, and no longer watches
`ability_runtime_ended` for every ability on the component when it cares about
one.


## GAS-001 — verified

Fixed on `main` at `ad10a2b`, closed as a class rather than as one name: all 45
bare enum annotations across 34 files are qualified, and `project_invariants.py`
now fails the build when any addon enum is used as a bare annotation. Two files
qualify through a self-preload instead of a class name and say why - one is in
the autoload's parse closure where a global name does not resolve, the other
declares no `class_name` at all.

Re-deployed into this branch from `main` and verified **in the running game**,
not only by the validator:

```gdscript
var asc := AbilitySystemComponent.new()          # the class that would not compile
var t := AbilityTaskWaitInput.Transition.RELEASED # the shadowed enum
get_tree().current_scene.add_child(asc)           # a real tree, real _ready
```

```text
ASC instanciado: true
AbilityTaskWaitInput.Transition.RELEASED = 1
autoload Transition sigue siendo: CanvasLayer
GameplayCueManager en el arbol: true
runtimes cableados tras _ready: true
tags iniciales: 0, efectos activos: 0
```

The third line is the one worth keeping: the game's own `Transition` autoload is
still a `CanvasLayer`, unchanged. The addon stopped taking the name rather than
the game giving it up - which is what "agnostic of the game" had to mean.

The eight scripts that previously reported `Failed to compile depended scripts`
- ability_task_runtime, ability_runtime, ability_system_component,
gameplay_effect, the cancel-tags component, the cost resolver, project_settings
and the tag editor property - all validate clean here.

Suite on `main`: 30192 assertions, 0 failures, 0 orphans. Unchanged, as expected
- qualifying an annotation changes no behaviour.

## GF08-SBX-001 — clean import attempts the custom theme before the font cache exists

**Status:** host verification correction verified in run 49363645930. Run [49361009172](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49361009172) verified the exact addon tree and Godot version, then failed on first import with six resource errors rooted in missing `Kenney Pixel.ttf` imported fontdata. The process itself returned zero; the strict log check correctly refused it. No runtime contract probe was reached. The next candidate bootstraps the cache with only `theme/custom` temporarily unset, restores the full original project settings even on failure, and performs a second strict import with the real theme. The game's theme, font, assets and source remain intact. Both imports retain strict error detection. The original editor exit reported two ObjectDB instances; retain the logs and distinguish this editor observation from runtime leaks.

## GF08-SBX-002 — host Dialogic accessor allocation and shutdown

CI run [49361923123](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49361923123) passed both import stages and the registry round-trip (11 tags, zero bindings and handlers), but the strict gate rejected process shutdown: 61 ObjectDB instances and 26 resources remained in use. The remaining gameplay stages were not executed in that run. Static inspection of the game's vendored Dialogic identifies 19 generated Node-valued property initializers calling .new() even though the getters return the distinct tree-owned nodes installed by _collect_subsystems(). Those initializer instances are not parented or freed. The candidate replaces the allocations with typed, nonallocating accessors and updates the editor generator to emit exactly the same form. This addresses a concrete host-side ownership defect, not a proven explanation of every reported instance. Only the two Dialogic source files are approved to differ; the GAS tree and original game assets and game code remain byte-identical. Keep all error checks. Collect every independent runtime probe with verbose diagnostics so any residual leaks or API incompatibilities are exposed in one run. Subsequent verification: run 49363645930 passed all runtime probes; see the acceptance entry below.

## GF-08 automated acceptance — 2026-12-14

Run [49363645930](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) on game source `3a9fd2d4236069252339eaaf4518d20447a3fe7d` passed the full independent gate with the frozen addon tree `e66601a3dd13114a1e38df31a0b09a1f830f66b8`. Clean-cache import and strict full-theme import passed; registry round-trip preserved 11 tags and zero cue bindings/handlers; real startup passed; 47/47 gameplay, 16/16 overlay, 34/34 real Dialogic checks; 2/2 actual battle completions, both defeats. No runtime resource-retention errors were reported after the Dialogic correction; each editor import still reported two ObjectDB instances. The arena isolation field was empty; independent pools were covered by the separate contract probe. No interactive playthrough, graphical editor probe, victory coverage or sustained representative performance certification is claimed. Artifact [16796635351](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930/artifacts/16796635351) preserves the receipt. GF-08 automated gate is verified, remaining manual/performance acceptance is open. No engine patch is authorized.

Documentation synchronized from main commit `f8d900817635d73f74049fe381928cf262ac52f5`; the runtime remains byte-identical to the frozen source `89d8295`. This documentation-only consumer revision requires its own CI; the above result is evidence for the exact tested game source, not an unexecuted checkout. See [verification status](documentation/docs/verification-status.md) and [agent contract](llms.md).

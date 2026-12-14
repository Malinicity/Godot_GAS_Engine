# Auditoría forense del runtime — backlog posterior a HEX-002

> **Status / evidence:** Registro histórico de la revisión 17490a24. Las rutas, métricas y estados de esta auditoría corresponden a ese SHA; no son instrucciones actuales de integración. El backlog maestro del 7 de diciembre conserva los IDs y criterios posteriores. HEX-002 sigue cerrado en su alcance, sin implicar certificación integral. See [Master LLM skill / public API](../../../llms.md).


Fecha local: 2026-12-04, Costa Rica. Revisión de código: `17490a24236ff017c46d175685d03b2b5c26d34b` (commit documental sobre el código validado `3dca28b45b8d5c77000652ab1bc8379e235b3a41`). No se altera código en esta auditoría.

## 1. Alcance y evidencia

Inventario completo de rutas de GitLab en el SHA fijado: 2.103 archivos versionados, 717 GDScript, 40 Python, 204 GDScript bajo test/ (incluye auxiliares; no equivale a 204 suites ejecutadas). Último reporte local aportado: 410 scripts del addon, 1.766 relaciones léxicas, cero de 61 raíces dominio/aplicación alcanzan fronteras nativas; importación, GUT, diff y verificador completo PASS. HEX-002 continúa cerrado en ese alcance. No se conoce el total exacto de casos GUT de esa corrida a partir del resumen aportado. No se certifica todo GAP-01/02 por un grafo léxico.

Método: inventario de todo el árbol y revisión estática dirigida de los contratos y caminos de ejecución críticos, herramientas y tests identificados en las referencias de abajo. No se ha leído cada uno de los 2.103 archivos ni ejecutado Godot, benchmark, fuzzer, export o procesos de red desde este entorno. No hay una nueva medición de duplicación o memoria. Los hallazgos de código describen propiedades reproducibles o riesgos derivados del código, no incidentes de producción observados. Las referencias son rutas y funciones del SHA auditado; los rangos son orientativos en ese SHA. Las observaciones de ausencia de pruebas se limitan a las suites inspeccionadas; no equivalen a una cobertura exhaustiva negativa.

Clasificación: **C** = condición o defecto demostrable por inspección estática; **R** = riesgo con escenario de reproducción pendiente; **E** = evidencia de aceptación faltante. P0 = integridad/seguridad/liveness crítica; P1 = contrato funcional o arquitectónico; P2 = calidad, diagnóstico o rendimiento. Ninguno se declara corregido por aparecer aquí. Las condiciones C requieren regresión que falle antes del arreglo y pase después cuando aplique. P0 no significa explotación observada.

## 2. Dictamen y matriz maestra

| Área | Estado real | Cierre requerido |
|---|---|---|
| GAP-01/02 | Avance sustancial; HEX-002 cerrado | Propiedad, encapsulación, compatibilidad y ciclo de vida residuales |
| GAP-04 | Abierto | Definición semántica profundamente inmutable, identidad de fuente/versiones separada |
| GAP-08 | Abierto, crítico | Transacción compartida, reentrada y compensación verificadas |
| GAP-03/05 | Base funcional validada | Ownership por ejecución, resultados tipados y composición de cancelación |
| GAP-09 | Base FIFO validada | Ingress común, recibos inviolables, orden y política temporal |
| GAP-06/07 | Base schema 3/ACK validada | Idempotencia, sesiones, admisión, resync y pruebas multiproceso |
| GAP-10 | Modelo inicial existente | Modelos independientes, fuzz reproducible y adversarial |
| GAP-11 | Verificador local PASS | Ampliar evidencia sin romper sello; verificar cada entrega |
| GAP-13/14/15 | Base funcional | Causalidad, paridad code-first y consumidor/export certificados |
| Calidad | Gates actuales PASS | Eliminar deuda real y medir antes/después |
| GAP-12 | BLOQUEADO | Todos los demás requisitos certificados y autorización explícita |

## 3. Hallazgos accionables

### GAP-01/02 — arquitectura y composición

**FA-ARCH-01 — P1/C. Membresía semántica todavía entrega almacenamiento mutable.** `application/effects/gameplay_effect_membership.gd:6-56`: index reemplazable; rows_view devuelve _ordered directamente; append/restore no rechazan una fila ya presente; erase/drop pueden dejar un duplicado sin índice. La fachada nativa ya proyecta copias (`adapters/godot/effects/gameplay_effect_active_registry.gd:13-19`), por lo que el riesgo está en el propio núcleo. Fix: propiedad exclusiva, lecturas sin capacidad de mutación, identidad única, restauración validada; no duplicar listas. Test: doble append, doble restore, eliminación de no miembro, corrupción por vista prestada, igualdad entre membresía e índice tras secuencia aleatoria.

**FA-ARCH-02 — P1/C. Coordinadores nativos mantienen demasiadas responsabilidades.** `abilities/gameplay_ability.gd` 1.239 líneas: activación, commit, targeting, cues, entrada, tareas y compensación; `networking/gameplay_network_runtime.gd` 664 líneas; `effects/gameplay_effect_runtime.gd` 534 líneas. `composition/gameplay_entity_composition.gd:44-120` construye y conecta adaptadores, pero la fachada de habilidad todavía invoca operaciones nativas. No se propone una fragmentación sólo por LOC. Extraer casos de uso con autoridad clara, reloj explícito, ownership y contratos probables sin ASC; conservar puentes y UIDs. Aceptación: flujos unidireccionales, pruebas de sustitución, grafo 0/N sin excepciones, mismos resultados públicos.

**FA-ARCH-03 — P1/R. Transiciones de composición ante callbacks.** `composition/gameplay_entity_composition.gd:121-193`: flags _wired/_disposed/_resetting/_retire_requested, reset llama callbacks, advance_time ejecuta cola, scheduler, ability runtime. Ya hay protección de retiro durante reset. Probar reset/advance/dispose anidados, rebind de avatar y fallo parcial de construcción; formalizar estados válidos y cierre terminal, sin aceptar trabajo durante teardown salvo contrato explícito. Aceptación: matriz de transiciones y ninguna referencia, tarea, binding o señal residual.

**FA-ARCH-04 — P1/E. Auditoría léxica no es una prueba universal de arquitectura.** `tooling/gates/tests/hexagonal_dependency_report.py` clasifica referencias estáticas y loads literales a fronteras definidas. Preservar HEX-002 y revisar dependencias dinámicas, Callable, callbacks, ciclos de ownership y puentes heredados. Revisar HEX-004/005/006/008 con evidencia actual, no cerrar GAP-01/02 por extensión. Probar runtime sin editor, configuración ausente y adaptadores falsos. Documentar exactamente qué servicios Godot siguen siendo deliberados.

### GAP-04 — definiciones

**FA-DEF-01 — P1/C. Snapshot superficialmente sellado.** `abilities/gameplay_ability_definition_snapshot.gd:18-148,158-172,205-269`: setters bloquean reemplazo; siete arrays read-only; _duplicate_resource usa duplicate(true), pero getters públicos exponen costos, queries, triggers, cooldowns y custom costs mutables. Congelar membership no congela elementos. Separar DTO semántico de recurso de autoría; no confiar en duplicación automática para el contrato completo. Test: modificar propiedades de cada hijo, arrays/dicts, curvas, expresiones y recursos anidados desde el autor y desde el consumidor; la activación existente no cambia.

**FA-DEF-02 — P1/C. Definición de efecto sigue viva.** `effects/gameplay_effect.gd:50-151` expone política, duración, stacking, modifiers, executions, components, cues; scheduler lee get_effect_def().policy en cada avance (`adapters/godot/effects/gameplay_effect_scheduler.gd:59-71`). Cambiar definición activa puede alterar reloj, indexación o cálculo. Capturar semántica validada por aplicación/grant, conservar identidad de origen para stacking y registro de red; distinguir datos por aplicación legítimamente variables (nivel, duración resuelta, stacks, capturas LIVE). Test: mutación de policy/stacking/componentes después de aplicar, reapply y efectos anidados; comprobar index invariants.

**FA-DEF-03 — P1/R. Identidad, aliasing, versiones y custom authoring.** `GameplayAbilityDefinitionSnapshot.from_probe` deduplica cooldowns compartidos explícitamente; `GameplayNetAbilityPolicy._authored` consulta definición grant/escena. No cambiar identidad de fuente o red al congelar datos. Definir ciclo/recursión en queries, custom resources, curves, recursos compartidos y código mutable con policy de rechazo/opt-in explícita. Pruebas: compartición intencional, ciclos, duplicación fallida, versionado, escenas/script y políticas de red. No forzar formato JSON/TRES como autoría.

### GAP-08 — transacciones

**FA-TXN-01 — P0/R. Rollback puede revertir escrituras ajenas al commit.** `abilities/costs/gameplay_ability_cost_transaction.gd:34-43,64-105` captura todos los atributos; restore_base en `adapters/godot/attributes/gameplay_attribute_rollback.gd:31-39` comprueba identidad pero restaura el preimage sin verificar quién produjo la escritura actual. `GameplayAbility._attempt_commit:708-728` ejecuta cooldown y reevalúa coste tras señales. Escenario: custom cost A publica una señal que muta un atributo por otra operación, custom cost B falla, undo restaura el atributo ajeno. Reproducir; resolver con journal de escrituras efectivas, owner/version y conflicto explícito. No borrar cambios legítimos por comparar sólo valores. Test de intercalado, dependencia calculada, clamp, storage reemplazado, rollback fallido.

**FA-TXN-02 — P1/C. Purga provisional no es una transacción general.** `effects/gameplay_effect_purge_transaction.gd:67-107,124-161` modifica membership/tags/contribuciones y recompone antes de evaluar; rollback void, ignora resultado de restaurar handles y no devuelve conflicto. `effects/gameplay_effect_runtime.gd:123-190,243-282` tiene preparación y purga, pero publicación y finalización nativa siguen separadas. Unificar journal y etapas prepare/validate/stage/commit/compensate/publish; no prometer atomicidad sobre callbacks irreversibles. Aceptación: inyección de fallo en cada etapa, restauración exacta de índices, orden, handles, tags y contribuciones; ninguna publicación de estado provisional como confirmado.

**FA-TXN-03 — P0/C. Predicción conserva reversión aritmética y pérdida de resultado.** `networking/gameplay_prediction_operation.gd:110-122,216-255` ofrece receipt exacto, pero cost/attribute_delta aún usan delta; tag usa igualdad numérica, no revisión, y puede emitir callbacks entre cambios. `gameplay_prediction_journal.gd:187-207` elimina todas las operaciones al rechazar aunque reverse_with devuelva false. El bool mezcla no-op legítimo, conflicto y fallo. Fix: resultados tipados RESTORED/ALREADY_RESOLVED/CONFLICT/FAILED, journal por entidad/sesión, reconciliación y resync cuando falte compensación; mantener compatibilidad explícita de delta, no usarla para nuevas escrituras. Tests: clamp, authoritative write coincidente, ABA de tags, reentrada y rechazo de cadena.

**FA-TXN-04 — P1/R. Commit publica antes del desenlace definitivo.** `abilities/gameplay_ability.gd:588-747` conserva guard _committing, comprobación is_current, reevalúa costes; callbacks de cooldown y custom costs ocurren antes del resultado. Auditar efectos irreversibles y listeners que terminan/retiran/reemplazan el grant. Reunir commits semánticos y separar notificaciones terminales; documentar cuándo una acción externa no es compensable. Tests de observador reentrante y fallo en custom cost parcial.

### GAP-03/05 — ejecución y tareas

**FA-ACT-01 — P1/C. Owner de ejecución cubre retorno, no todos los recursos.** `abilities/ability_lifecycle_runtime.gd:31-65` crea ActivationExecution irreutilizable y revoca finalización; `abilities/gameplay_ability.gd:266-282,776-809,1103-1115` aún guarda flags, contexto, aiming y cues en la habilidad reutilizable. Migrar recursos de una activación al scope de ejecución; mantener contexto y getters compatibles. Test: cancel/retrigger en mismo frame y posterior, finalización vieja, cambio avatar y dispose. Un raw await authored no se cancela mágicamente; contrato cooperativo con token de activación.

**FA-ACT-02 — P1/C. Payload no es un snapshot inmutable.** `abilities/gameplay_ability_activation_context.gd:16-28` conserva referencias a event/effect context. Auditar aliasing entre listeners, target data y ejecución; definir snapshot semántico por activación más referencias nativas limitadas. Test: listener modifica payload de otro, caller muta tras dispatch, target liberado, context compartido.

**FA-TASK-01 — P1/R. Membresía de grupos no expresa ownership exclusivo.** `abilities/tasks/gameplay_ability_task_group.gd:14-35,38-84` impide duplicados dentro de un grupo y exige misma activación, pero no mantiene relación explícita de padre por tarea entre grupos. Un ANY puede cancelar un miembro que otro ALL está esperando. Definir si se permite observar vs poseer, impedir ciclos, aclarar nested groups y cancelación de losers, conservar razón terminal. `test/unit/test_ability_task_groups.gd:33-69` cubre ALL/ANY/duplicado intragrupo, no demuestra la matriz completa. Tests de grupos solapados, cancelación anidada, éxito inmediato y retiro.

**FA-TASK-02 — P1/R. Reentrada de cancelación y registro.** `abilities/tasks/ability_task_runtime.gd:26-41,72-88` protege CREATED, dueño, ending y snapshot de despacho. Auditar registros iniciados desde finished durante cancel_all/teardown y tareas no scoped permitidas. Definir estado CLOSING y tokens de scope, terminalidad exacta, liberación de señales, resultado tipado con payload. Tests de creación durante cancelación, registro cruzado, timeout, completion vieja y 100 ciclos de churn.

### GAP-09 — comandos

**FA-CMD-01 — P1/C. Ingress incompleto.** `abilities/gameplay_ability_command_queue.gd:8-12,56-78,117-172` FIFO acotado sólo ACTIVATE/REMOVE/SELF_EVENT; la composición avanza la cola, luego scheduler, luego habilidades. Entradas, red, aplicación de efectos y transiciones de lifecycle todavía tienen caminos síncronos propios. Unificar intención/orden/recibo de cada productor y determinar compatibilidad de APIs síncronas, sin forzar retraso de llamadas que requieren resultado inmediato. Test de orden de frame, eventos anidados, empates, epochs, backpressure y teardown.

**FA-CMD-02 — P1/C. Receipt mutable participa en causalidad.** `gameplay_ability_command_queue.gd:17-34,95-110,141-145,192-201` devuelve el mismo Receipt que guarda Request; el caller puede cambiar sequence, kind, parent_sequence antes del flush. _executing_sequence y trace leen esos campos. Reproducible por asignación a receipt.sequence antes de flush. Fix: estado interno protegido, getters inmutables, identidad capturada separadamente; conservar activation receipt. Test de mutación hostil, FULL/CLOSED/CANCELLED, trace y handles.

**FA-CMD-03 — P2/R. Coste y política temporal.** FIFO pop_front con CAPACITY 1024, presupuesto 64 y bloqueo deliberado por cabeza delayed (139-142). Documentar head-of-line como semántica, no cambiarla silenciosamente. Medir ring buffer, fairness entre entidades, presupuesto global y latencia de cola; añadir métricas de rechazo y antigüedad. Sólo optimizar si evidencia justifica.

### GAP-06/07 — red y replicación

**FA-NET-01 — P0/C. Secuencia y ACK pueden avanzar sin aplicación válida.** `networking/gameplay_net_state_runtime.gd:198-213`: guarda _applied_sequence/_received antes de llamar GameplayReplicationUseCase.apply_to, ignora su bool y devuelve true con ACK. `application/networking/gameplay_replication_use_case.gd:109-127` puede devolver false por entidad no disponible; además no recoge resultados individuales de escrituras. Fix: validar y stage, aplicar transacción con resultado verificable, promover baseline y ACK sólo después de commit; si falla, resync/refusal; ninguna notificación de éxito en fallo. Tests con puerto no disponible, storage inexistente, mutación fallida, teardown callback y batch. Aceptación: ACK sólo de estado realmente aplicado.

**FA-NET-02 — P0/C. ACK tardío puede quedar perpetuamente obsoleto.** `gameplay_net_state_runtime.gd:83-137` sustituye el único _pending por cada envío y sólo acepta el último sequence; si se publica más rápido que RTT, cada ACK anterior se rechaza y el siguiente delta se degrada a snapshot. Fix: estado por stream/peer, ventana acotada o un in-flight con coalescing, retry/deadline, reenvío y resync; mantener monotonía y privacidad. Test simulado a RTT 0/100/250/1000 ms con ritmo de envío superior al RTT, pérdida de ACK y silencio posterior. Aceptación: convergencia y baseline confirmable sin crecimiento ilimitado.

**FA-NET-03 — P0/C. Límites de cardinalidad no limitan trabajo por tag.** `networking/wire/gameplay_net_state_serializer.gd:158-162` limita entradas mediante read_count(MOST_ENTRIES), pero lee cada count con read_packed sin cota por valor; `gameplay_replication_use_case.gd:149-156` ejecuta una operación por incremento/decremento, con callbacks. Un snapshot con count enorme puede disparar trabajo desproporcionado. No implica que un cliente ordinario pueda enviar estado de autoridad; sí afecta datos inválidos o autoridad comprometida. Definir límites semánticos por campo, payload y trabajo agregado antes de mutar; operación exacta de conteo con publicación coherente o rechazo. Test de máximo, máximo+1, overflow, valores inválidos y bounded runtime.

**FA-NET-04 — P0/R. Replay por sobre no equivale a idempotencia de acción.** `gameplay_network_runtime.gd:173-197,503-543` ventana por peer de 1024 y reset al cambiar transporte; `gameplay_net_message.gd:100-113` contador estático de secuencia. El wire schema 3 no expresa aquí una época de sesión explícita. Dos sobres con distinto sequence pueden nombrar la misma intención/prediction key. Reproducir con mismo key, reconexión/reuso, salto extremo y wrap, reenvío y distinto payload; diseñar handshake/versionado, dedup semántico acotado y retención por sesión. Autenticación del transporte no sustituye idempotencia.

**FA-NET-05 — P0/R. Admisión de activaciones debe exigir grant efectivo y resultado real.** `gameplay_net_activation_runtime.gd:138-158,175-205` valida política/ownership y confirma antes de notify_activation; `gameplay_net_ability_policy.gd:57-72` puede caer a SceneState cuando no hay grant vigente. Distinguir confirmación de transporte/autorización de éxito de gameplay; si contrato actual confirma sólo admisión, documentarlo y crear resultado terminal separado. Reproducir grant inexistente, pending_remove, múltiples grants, cooldown, rechazo del callback y predicción. Aceptación: identidad exacta de grant, no confirmación semántica falsa y no doble ejecución.

**FA-NET-06 — P1/R. Atomicidad de batches y aislamiento de destinatarios.** `networking/gameplay_net_batch_runtime.gd:14-89,108-145` particiona rutas; state.apply_atomic consolida estados de una entidad. No promete atomicidad arbitraria de comandos ni de varios recipients. Revalidar envío parcial, fallo de miembro, reentrada, ACK individual, pérdida/desorden, recipients mixed/full/minimal y late join; no intentar revertir acciones remotas ya observadas sin protocolo. Test con autoridad y dos clientes reales, cada uno distinto owner.

**FA-NET-07 — P1/R. Journal de predicción y presión de memoria.** `networking/gameplay_prediction_journal.gd:21-53,101-127,137-207` almacena operaciones, ventanas y entidad; sin límite/timeout demostrado en esas rutas. accept/reject opera sobre descendientes y _forget cierra sólo key entregada; comprobar descendientes abiertos, rechazo entre entidades, falta de respuesta y reutilización. Cotas, deadlines, limpieza y resolución por sesión/entidad; medir retención.

**FA-NET-08 — P1/E. Certificación multiproceso insuficiente para los requisitos actuales.** `test/integration/test_network_two_processes.gd:80-166` comprueba recibo, autoridad y un cliente, convergencia. `test/gut_headless_runner.gd:23` descubre test/unit. No hay evidencia nueva de la matriz de tres procesos con pérdida/reorden/duplicado/reconnect/privacy para el SHA. Ejecutar harness separado con versión, semilla, configuración de red y estados finales; ampliar a dos clientes. Rechazar recibos stale o incompletos. P0 anteriores no se certifican sólo con tests in-process.

### GAP-10 — generativos y fuzzing

**FA-QA-01 — P1/C. Modelo existente demasiado estrecho para certificar todo el runtime.** `test/unit/test_code_authoring_and_commands.gd:205-226` semilla 190713, 128 pasos, enqueue_activate/flush/cancel_pending; no cubre todos los comandos, eventos diferidos, epochs y fallos de commit. `test/unit/test_network_codec_refusals.gd` incluye casos negativos y objetos no deserializables; `test/unit/test_performance_and_determinism.gd:132-145` prueba RNG. Ampliar modelos independientes de grant/activation, tasks, tags, effect membership, ledger transaccional, queue y replica. Invariantes después de cada transición, no sólo estado final.

**FA-QA-02 — P1/E. Fuzzing y escenarios de estrés reproducibles.** No hay evidencia actual de campañas de codec/protocolo y secuencias adversariales con corpus, shrinking y presupuesto temporal. Diseñar generador de entradas válidas/inválidas, overflow, NaN/INF, truncamiento, versionado, duplicación, pérdida, orden y reconnect. Gate smoke fijo + campaña local extensa independiente; persistir seed, replay mínimo, SHA y duración. No incluir tests que pretendan certificar algo sólo por no lanzar excepción.

### GAP-13/14/15 — trazabilidad, code-first y distribución

**FA-TRACE-01 — P1/C. Trazabilidad limitada a comandos terminales.** `gameplay_ability_command_queue.gd:36-53,192-214` trace de 256 entradas con sequence/parent/activation/status, copia al leer. Faltan identidad causal compartida de efectos/tasks/predicción/transacciones y refusals detalladas, y correlación entre entidades/procesos. Diseñar contexto causal de valor, bounded buffers, sampling, sin objetos vivos; guardar conflicto y resultado de rollback. Test de nested event->ability->cost->effect->task->prediction y captura durante teardown.

**FA-CODE-01 — P1/E. Paridad code-first aún no certificada integralmente.** `test/unit/test_code_authoring_and_commands.gd:29-72,148-169` cubre grant script, PER_EXECUTION, source inválida, binding y policy; `AbilityInstancingRuntime.prepare_grant` comparte pipeline escena/script. Verificar scene/script/sets/loadouts/effect grants/replication/prediction con misma identidad semántica, sin depender de formato de recurso obligatorio. Definir política de script nombrado/versionado y no instanciación de código pedido arbitrariamente por red. No sustituir editor ni iniciar Graph.

**FA-DIST-01 — P1/C. Verificador de distribución puede declarar PASS con exit no cero.** `tooling/distribution_check.py:257-289` descarta códigos de import/editor/smoke y decide con complaints y marcador. :364 devuelve 0 si no hay FAIL, incluso SKIPPED de export; eso es admisible sólo como diagnóstico, no certificación. Fix: código de salida + marcador/diagnóstico + artefacto verificable; estado INCOMPLETE para ausencia de templates en certificación sin relajar sello. Revisar si cambios requeridos alcanzan archivos de política sellados: no modificar sello sin autorización; añadir runner independiente no sellado si procede. Tests con exit no cero sin texto, marcador falso, templates ausentes y export inexistente.

**FA-DIST-02 — P1/E. Consumidor limpio y plugin lifecycle requieren recibos actuales.** `distribution_check.py:246-329` ya crea consumidor aislado, import/editor/smoke/2D/3D/bridges absent/exports. Falta evidencia actual de plugin enable/disable/re-enable, autoload ownership, selección de recursos, arranque del export y ausencia de dependencias de test/examples/editor en runtime. Revisar distribución y licencias desde inventario; no cambiar UI existente. Aceptación: todos los pasos PASS, sin SKIPPED de export, con logs y hashes de salida.

### Calidad integral — redundancia, código muerto, rendimiento

**FA-QUAL-01 — P2/E. Duplicación no bloqueante no equivale a código muerto.** Último valor histórico conocido en esta conversación: 379 hallazgos no bloqueantes en una baseline anterior; no atribuirlo a este SHA. Los artefactos versionados T0/T1/T2/T11 no sustituyen artifacts/gates/full de la corrida actual. Clasificar pares exactos, semánticos intencionales, wrappers, test fixtures y verdaderas duplicaciones; resolver canónicas sin ampliar allowlist. Auditar código sin llamadas, signals/export callbacks, paths dinámicos, integración opcional; no borrar por ausencia de referencia léxica. Aceptación: registro por hallazgo, regresiones y cero bloqueantes.

**FA-QUAL-02 — P2/R. Proyecciones tipadas e indexación.** `adapters/godot/effects/gameplay_effect_active_registry.gd:13-19` materializa array; `application/effects/gameplay_effect_membership.gd:23-37` contains/find lineales; `gameplay_effect_membership_index.gd:156-206` ordena candidatos y elimina duplicados con has; scheduler snapshot y comprobaciones de pertenencia por fila. El riesgo de coste cuadrático en ciertos caminos se deriva de iteraciones con contains lineal, no es una medición. Mantener orden determinista y snapshots seguros; medir antes de introducir índices/hash, reuse de buffers o caché con invalidación.

**FA-QUAL-03 — P2/R. Presupuesto de scheduler es por efecto, no global.** `gameplay_effect_scheduler.gd:21,36-52,90-108`: 64 ticks de catch-up por efecto/actualización; N efectos pueden exigir 64*N ticks. No perder deuda ni alterar vencimiento para acelerar. Medir con población y backlog; si se confirma cuello, presupuesto global/fairness determinista con debt accounting. Test de picos, cero delta, expiry, inhibición y ausencia de starvation.

**FA-QUAL-04 — P2/E. Benchmarks existen, falta comparación vigente.** `test/unit/test_performance_and_determinism.gd:63-118` mide workloads y churn; `test/unit/test_indexed_search_performance_certification.gd:71-154` comprueba trabajo del índice y registra tiempos, no falla por tiempo. Reutilizar harness; medir p50/p95/p99, allocations/retención, tamaño de estado/paquete y trabajo por frame en escalas acordadas. Incluir atributos/aggregators, effects/stacking/inhibition, tags/queries, targeting, passives, tasks, scheduler, cola, codec, debugger. Reportar hardware, build, seed y carga; separar umbral funcional de presupuesto de rendimiento. Sin regresión aceptada sin justificación y aprobación cuando cambie contrato.

**FA-QUAL-05 — P2/E. Documentación y distribución de conocimiento.** Revisar guías, README, receipts históricos, ejemplos, licencias, activos huérfanos, referencias a rutas movidas y contratos obsoletos. No iniciar Graph Core ni nueva UI. Conservar evidencia histórica, marcar fecha/SHA y estado superseded.

## 4. Orden de implementación y dependencias

La lista anterior no es un orden rígido de ejecución: elevar FA-NET-01/02/03 y FA-TXN-01/03 por riesgo, aunque networking figure más tarde en el backlog original. No cerrar seguridad sólo después de optimizar. Propuesta de lotes cohesivos, cada uno con doble revisión y commit único:

1. Encapsulación de membership/índice, composición residual, contrato de estados y auditoría de ownership (FA-ARCH); reproducciones P0 net/txn en tests existentes o nuevos, sin declarar arreglo.
2. Definiciones profundas (FA-DEF) e identidad estable; base necesaria para costes, grants, stacking y red.
3. Journal transaccional común; scope de escritura, compensación y publicación (FA-TXN); incorporar apply/ACK consistente y límites de admisión (FA-NET-01/03) en el mismo contrato.
4. Ownership de activación y tareas (FA-ACT/TASK), receipts y productores de comandos (FA-CMD); pruebas de reentrada en cada fase.
5. Protocolo/sesión, idempotencia, ACK/coalescing/retry/resync y predicción, privacidad/batches y harness multiproceso (FA-NET-02/04-08). Si el P0 es aislable antes, reparar antes de las fases largas.
6. Modelos/fuzz y trazabilidad se incorporan desde el primer lote, luego campaña integrada (FA-QA/TRACE); no dejar todas las pruebas para el final.
7. Paridad code-first, consumidor limpio/export y calidad/perfil (FA-CODE/DIST/QUAL); auditoría final integral.

## 5. Criterios de cierre y protocolo de evidencia

- Reproducción que falle antes del arreglo, test positivo y adversarial después; invariantes de ownership, identidad, atomicidad y no publicación prematura; ningún test removido, ningún gate debilitado, ningún límite ampliado para maquillar resultado.
- GDScript estricto, arquitectura hexagonal, contratos semánticos tipados, flujo unidireccional, UID estable, compatibilidad explícita. No usar wrappers o traslados sin separación real de responsabilidades.
- Verificador local completo y reporte 0/N para cada SHA de código. No depender de output histórico ni confundir PASS de import/GUT con PASS del verificador.
- Separar evidencia adicional: model/fuzz, red real autoridad+2 clientes, performance, memoria, distribución y export. SKIPPED/ausente = no certificado. Guardar seed, SHA y escenario; usar herramientas locales, sin CI ni servicios de pago.
- Auditoría de todo el árbol por contenido, incluidas áreas no inspeccionadas individualmente en esta pasada, antes de la certificación final. La cifra de archivos inventariados no equivale a una revisión línea por línea.
- GAP-12, Graph Core, compilador de grafos y nueva UI bloqueados hasta certificación de todo lo anterior y autorización explícita.

## 6. Evidencia adicional que conviene obtener en el entorno Windows

No es necesario repetir GUT sólo por registrar este documento. Conservar la evidencia reciente del código 3dca28b4; para el siguiente cambio de código ejecutar:

```powershell
git pull --ff-only origin main
python tooling/local_verify.py
python tooling/gates/tests/hexagonal_dependency_report.py
```

Para la fase de calidad, leer el reporte de duplicación de artifacts/gates/full generado por el verifier; para distribución ejecutar el harness existente y revisar todos los estados, no sólo exit code. Para multiproceso, usar tooling/run_multiplayer_sample.ps1 como punto de partida, no confundir su alcance actual con autoridad+dos clientes. No se solicitan logs completos de nuevo mientras no sean necesarios para el lote concreto.

## 7. Estado final de la auditoría

No utilizar el número de hallazgos como porcentaje de avance. El inventario de IDs es la unidad de seguimiento, con estado, SHA, pruebas y recibos por cierre. Esta revisión es estática y dirigida; no certifica los GAP restantes. El siguiente trabajo de implementación debe comenzar por FA-ARCH-01 y las reproducciones P0, con prioridad inmediata para integridad de replicación y transacciones. Cualquier hallazgo nuevo se agrega sin perder los requisitos originales GAS-001–012 y GAP-01–15. No iniciar Graph Core o nueva UI.

## Subsequent verification — 2026-12-14

This document records its original audit scope and findings; its historical measurements, dispositions and source references are not retroactively changed. The frozen GF-01–07 runtime at `89d8295` passed the four main CI lanes, and the independent OpenRPG host at `3a9fd2d` passed its automated GF-08 gate without modifying the addon. For current status, residual boundaries and exact evidence, use [Verification status](../verification-status.md) and the [master runtime backlog](runtime-forensic-backlog-2026-12-07.md). The historical audit is not a complete current API or production certification.

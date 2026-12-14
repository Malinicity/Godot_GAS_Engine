# Documentation forensic reconciliation — 2026-12-14

## Scope and authority

Baseline main commit `89d829527a036e6b4610966087f993c6e98172b6`, tree `1efd8e59c6291675a6a3eca98cb548e2b5d2fe76`, addon tree `e66601a3dd13114a1e38df31a0b09a1f830f66b8`. GitHub recursive tree enumeration was complete (not truncated). Every tracked blob was classified by path and identity. The scope combines complete inventory/diff analysis, targeted source declaration/implementation review, current user documentation review and actual CI receipt reconciliation. It is not a fresh line-by-line semantic audit of all 2234 blobs; binary assets, third-party sources, historical receipts and all individual runtime bodies were not re-executed or exhaustively re-reviewed. The existing forensic source audits and exact CI receipts remain the detailed runtime evidence.

## Complete baseline inventory by root

| Root | Tracked blobs |
|---|---:|
| `.gitattributes` | 1 |
| `.github` | 1 |
| `.gitignore` | 1 |
| `COMMERCIAL-LICENSE.md` | 1 |
| `LICENSE` | 1 |
| `README.md` | 1 |
| `THIRD_PARTY.md` | 1 |
| `addons` | 1192 |
| `artifacts` | 433 |
| `documentation` | 51 |
| `examples` | 33 |
| `gas_engine` | 4 |
| `llms.md` | 1 |
| `project.godot` | 1 |
| `test` | 466 |
| `tooling` | 46 |
| **Total** | **2234** |

The approved addon contains 933 tracked blobs, including 444 GDScript files. The documentation directory contains 45 existing Markdown pages and six sidebar category JSON files; all existing Markdown pages are refreshed, category configuration is preserved. No DOCX or PDF file was tracked in this baseline.

## Documentation disposition

216 baseline files matched the document/notice extensions and names in this inventory. 51 existing Markdown files were updated; 2 new Markdown files were added before this report. All remaining matching files are deliberately retained byte-identical:

| Preserved category | Files |
|---|---:|
| Governing license | 1 |
| Third-party GUT license and code-generation templates | 7 |
| Historical artifacts / receipts | 157 |

Do not rewrite historical test receipts, raw logs, dependency verification evidence, third-party templates or legal license text. They are provenance, executable inputs or legal notices, not current instructions. Their age does not make them false. New evidence is documented separately in [verification status](docs/verification-status.md).

## Reconciled surfaces

- Root README, licensing program explanation and third-party notices: explicit scope and exact-revision links.
- Every existing manual/guide/tutorial Markdown page: integration boundaries, new detached readings, activation scope and task completion distinctions, costs/effects, scheduling, cues, tags, targeting, networking and dependency/host evidence where applicable.
- Historical audit pages and master backlog: current checkpoint without replacing original measurements or dispositions.
- Agent catalogue `llms.md` and portable [SKILL.md](skills/gas-engine/SKILL.md): source-first, no fabricated API/MCP tool, game-only adaptation, explicit verification outcomes.
- Sample README and receipt hygiene guidance: separate historical/reference evidence from present execution.

Targeted source inspection included ASC public/inherited facades, ability execution and activation scope, tasks, detached readings and identity, attribute revisions, target data, effect application, causal ledger and prediction operation declarations. The approved full-verifier, distribution, multiplayer and quality audit results are exact-source evidence, not permission to infer all arbitrary custom behavior.

## Verification of documentation-only boundary

Before publication, compare every blob at the candidate tree with the baseline. All changed paths must be Markdown; no deletion, runtime/test/workflow/policy/config change or third-party source change is allowed. The entire addon tree remains identical. The independent consumer must receive the manual and agent guidance while retaining its own game README, license, registries, code, assets and CI; never merge the two branches. Each new documentation commit requires its own CI result. No new PASS asserted by this report.

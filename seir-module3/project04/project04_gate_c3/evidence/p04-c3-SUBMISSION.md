# Project 04 Gate C3 - LangGraph durable incident lifecycle and human review

**Student:** Jacques Payne
**Date:** 2026-12-21
**Scope:** local only. LangGraph 1.3.5, langgraph-checkpoint-sqlite 3.2.0, deterministic specialists. No AWS, no model calls, no financial writes.

## Results

- `pytest -q`: **39 passed**, 0 skipped (LangGraph installed, so the integration test really ran). 32 from the lab (including the C2 copy) + 4 C2 tests carried over from my C2 fixes + 3 C3 hardening tests.
- CLI walkthrough [`p04-c3-walkthrough.sh`](../p04-c3-walkthrough.sh), each step a separate Python process reading the same SQLite checkpoint: screenshot [`p04-c3-01-pytest-39-cli-walkthrough.png`](p04-c3-01-pytest-39-cli-walkthrough.png).

| Step | Result |
|---|---|
| 1 start HIGH incident `eb5e6a8c...` | `AWAITING_REVIEW`, pending `human_review`, 4 findings, HIGH |
| 2 inspect from a fresh process | same state and report read back from the checkpoint |
| 3 duplicate start | refused: "already exists; use inspect/resume (never restart)" |
| 4 reject closure | `REJECTED`, `decision_approved=False`, reviewer `instructor` |
| 5 inspect | still `REJECTED`, nothing pending |
| 6 resume a terminal case | refused: "incident already terminal" |
| 7 approval path, copied fixture with new UUID | `AWAITING_REVIEW`, then `COMPLETED`, `decision_approved=True` |
| 8 unknown incident | refused: "unknown incident / invalid thread binding" |

`actions_executed=[]` on every step.

## Acceptance tests

| # | Test | Result |
|---|---|---|
| 1 | Starts once per incident UUID, checked against thread binding | Steps 3 and 8. Now also enforced inside the graph (H5). |
| 2 | Checkpoint after the analyst report; fresh process can read it | Step 2; `test_persists_resume_without_reanalyzing` |
| 3 | HIGH/CRITICAL pause at `human_review`; invalid decision data rejected | Step 1; `test_bad_decision_rejected` (5 cases). An invalid decision now re-prompts instead of locking the case (H4). |
| 4 | Resume ends COMPLETED or REJECTED; duplicate starts and terminal resumes blocked | Steps 4 to 7 |
| 5 | No agent tools with ledger writes or remediation; `actions_executed` empty | every step; C2 contract `max_length=0`, re-checked at the boundary |
| 6 | `run_specialists()` only in the bounded `analyze` node; output matched to incident/evidence IDs | [`graph.py`](../code/workflows/graph.py) `analyze` calls `validate_report_against_event` |
| 7 | Operator identity is a classroom string only | Yes: `--reviewer instructor` is not authenticated. C4 must bind it to a real OIDC identity (e.g. the Entra user from B3) and a policy decision. |

## Hardening I added

The C2 fixes (H1 to H3 and the CrewAI adapter fixes L1 to L5) were copied into C3's copy of the C2 code, which was identical to the original C2.

Probes against the C3 graph itself:

| ID | Probe | Lab result | Fix | Test |
|---|---|---|---|---|
| H4 | Resume with an invalid decision (rationale too short), then resume again with a valid one | **The case is locked for good.** LangGraph stores the resume value; the node raised, and every later resume replayed the same bad value and failed. The CLI checks the decision first, so the CLI is safe, but any caller using the graph directly (the C4 API/worker) would be stuck. | `human_review` loops: an invalid decision triggers a new `interrupt` with the error field names, so the case stays `AWAITING_REVIEW` | `test_invalid_decision_does_not_lock_case` |
| H5 | Invoke the graph again on a COMPLETED thread (bypassing the CLI) | **Re-analyzed and reopened** as `AWAITING_REVIEW` | `validate_event` refuses a thread that already has a report or decision | `test_graph_refuses_restart_of_existing_case` |
| H6 | HIGH evidence, but the specialist report rates everything LOW | **Auto-COMPLETED with no human review.** The deterministic engine cannot do this, but a CrewAI model can (C2 showed models mis-rate severity). | `route_review` sends any case with HIGH/CRITICAL input evidence to a human, whatever the report says | `test_high_evidence_needs_human_even_if_model_says_low` |

Each test was confirmed to fail on the original [`graph.py`](../code/workflows/graph.py) (3 failed) and pass with the fix.

## Who owns state

LangGraph. The only status changes happen in graph nodes (`validate`, `analyze`, `prepare_review`, `human_review`, `auto_complete`), saved by the SQLite checkpointer under `thread_id = incident_id`. CrewAI/deterministic specialists only return a report. The human decision is data passed into `Command(resume=...)`; the `human_review` node validates it and sets COMPLETED or REJECTED.

## Limits (from the lab, confirmed)

- SQLite is single-writer and local; C4 uses PostgreSQL with its own user, TLS and backups, separate from the ledger.
- A checkpoint is not an audit log. C4 needs an append-only record of decisions (who, when, why) outside the checkpoint.
- `interrupt` re-runs the whole `human_review` node on resume, so nothing with side effects may come before it (true now: the loop only validates).
- Closure approval only; it never authorizes a financial or remediation action.
- `.local/` (where the CLI writes the checkpoint DB) is not in `.gitignore`; do not commit it.

"""Student hardening carried from C3 (H4-H6), using an in-memory checkpointer (no database)."""
import json
from pathlib import Path
import pytest
pytest.importorskip("langgraph")
from langgraph.checkpoint.memory import InMemorySaver
from langgraph.types import Command
import workflows.graph as wg
from common.schemas.contracts import IncidentEvent, SpecialistReport

OK = {"approved": True, "reviewer": "instructor", "rationale": "Reviewed and closed", "decided_at": "2026-12-22T03:00:00Z"}

def _setup():
    event = IncidentEvent.model_validate_json(Path("fixtures/incident.json").read_text())
    cfg = {"configurable": {"thread_id": str(event.incident_id)}}
    start = {"event": event.model_dump(mode="json"), "mode": "deterministic", "status": "RECEIVED", "actions_executed": []}
    return wg.build_graph(InMemorySaver()), cfg, start

def test_invalid_decision_does_not_lock_case():
    g, cfg, start = _setup()
    g.invoke(start, cfg)
    g.invoke(Command(resume={**OK, "rationale": "short"}), cfg)
    assert g.get_state(cfg).values["status"] == "AWAITING_REVIEW"
    g.invoke(Command(resume=OK), cfg)
    assert g.get_state(cfg).values["status"] == "COMPLETED"

def test_graph_refuses_restart_of_existing_case():
    g, cfg, start = _setup()
    g.invoke(start, cfg); g.invoke(Command(resume=OK), cfg)
    with pytest.raises(ValueError):
        g.invoke(start, cfg)

def test_high_evidence_needs_human_even_if_model_says_low(monkeypatch):
    real = wg.run_specialists
    def lowball(event, mode):
        r = json.loads(real(event, "deterministic").model_dump_json())
        for f in r["findings"]: f["severity"] = "LOW"
        r.update(overall_severity="LOW", requires_human_review=False, engine="crewai")
        return SpecialistReport.model_validate_json(json.dumps(r))
    monkeypatch.setattr(wg, "run_specialists", lowball)
    g, cfg, start = _setup()
    g.invoke(start, cfg)
    assert g.get_state(cfg).values["status"] == "AWAITING_REVIEW"

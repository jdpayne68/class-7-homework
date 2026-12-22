"""Executed when LangGraph/SQLite extras are available; skipped otherwise."""
import tempfile
from pathlib import Path
import pytest
pytest.importorskip('langgraph')
pytest.importorskip('langgraph.checkpoint.sqlite')
from langgraph.types import Command
from workflows.cli import graph_context, settings
from common.schemas.contracts import IncidentEvent

def test_persists_resume_without_reanalyzing():
    event=IncidentEvent.model_validate_json(Path('fixtures/incident.json').read_text())
    case_id=str(event.incident_id)
    with tempfile.TemporaryDirectory() as td:
        path=str(Path(td)/'checkpoint.sqlite')
        with graph_context(path) as g:
            result=g.invoke({'event':event.model_dump(mode='json'),'mode':'deterministic','status':'RECEIVED','actions_executed':[]}, settings(case_id))
            state=g.get_state(settings(case_id))
            assert state.values['status']=='AWAITING_REVIEW'
            assert 'human_review' in state.next
            report=state.values['report']
        with graph_context(path) as g:
            state=g.get_state(settings(case_id))
            assert state.values['report']==report
            assert 'human_review' in state.next
            g.invoke(Command(resume={'approved':False,'reviewer':'instructor','rationale':'Further investigation required','decided_at':'2026-12-20T12:00:00Z'}), settings(case_id))
            state=g.get_state(settings(case_id))
            assert state.values['status']=='REJECTED'
            assert state.values['actions_executed']==[]
            assert not state.next



# --- Student hardening (2026-12-21): probes Q1-Q3 ---
import json
import workflows.graph as wg
from common.schemas.contracts import SpecialistReport

OK = {'approved': True, 'reviewer': 'instructor', 'rationale': 'Reviewed and closed', 'decided_at': '2026-12-22T03:00:00Z'}

def _start(event):
    return {'event': event.model_dump(mode='json'), 'mode': 'deterministic', 'status': 'RECEIVED', 'actions_executed': []}

def test_invalid_decision_does_not_lock_case():
    event = IncidentEvent.model_validate_json(Path('fixtures/incident.json').read_text()); cid = str(event.incident_id)
    with tempfile.TemporaryDirectory() as td, graph_context(str(Path(td) / 'c.sqlite')) as g:
        g.invoke(_start(event), settings(cid))
        g.invoke(Command(resume={**OK, 'rationale': 'short'}), settings(cid))
        state = g.get_state(settings(cid))
        assert state.values['status'] == 'AWAITING_REVIEW' and 'human_review' in state.next
        g.invoke(Command(resume=OK), settings(cid))
        assert g.get_state(settings(cid)).values['status'] == 'COMPLETED'

def test_graph_refuses_restart_of_existing_case():
    event = IncidentEvent.model_validate_json(Path('fixtures/incident.json').read_text()); cid = str(event.incident_id)
    with tempfile.TemporaryDirectory() as td, graph_context(str(Path(td) / 'c.sqlite')) as g:
        g.invoke(_start(event), settings(cid)); g.invoke(Command(resume=OK), settings(cid))
        with pytest.raises(ValueError):
            g.invoke(_start(event), settings(cid))

def test_high_evidence_needs_human_even_if_model_says_low(monkeypatch):
    real = wg.run_specialists
    def lowball(event, mode):
        r = json.loads(real(event, 'deterministic').model_dump_json())
        for f in r['findings']: f['severity'] = 'LOW'
        r.update(overall_severity='LOW', requires_human_review=False, engine='crewai')
        return SpecialistReport.model_validate_json(json.dumps(r))
    monkeypatch.setattr(wg, 'run_specialists', lowball)
    event = IncidentEvent.model_validate_json(Path('fixtures/incident.json').read_text()); cid = str(event.incident_id)
    with tempfile.TemporaryDirectory() as td, graph_context(str(Path(td) / 'c.sqlite')) as g:
        g.invoke(_start(event), settings(cid))
        state = g.get_state(settings(cid))
        assert state.values['status'] == 'AWAITING_REVIEW' and 'human_review' in state.next

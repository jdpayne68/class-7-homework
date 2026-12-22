"""Student D4 tests (E1-E3). Each failed on the original assessment builder."""
import json
from pathlib import Path
import pytest
from capstone.assessment import assessment
from evidence.pipeline import assemble
from evidence.contracts import RawEvent, Outcome

ROOT = Path(__file__).resolve().parents[1]
R = ROOT / 'evidence_output/d3-offline-report.json'
M = ROOT / 'frameworks/control_matrix.json'

def write(tmp_path, obj):
    p = tmp_path / 'r.json'; p.write_text(json.dumps(obj)); return p

def test_genuine_report_consistent():
    a = assessment(R, M)
    assert a.offline_chain_valid and a.evidence_consistent

def test_report_relabelled_live_rejected(tmp_path):
    r = json.loads(R.read_text()); r['scenario']['mode'] = 'live_verified_by_aws'
    with pytest.raises(ValueError):
        assessment(write(tmp_path, r), M)

def test_regenerated_chain_with_flipped_deny_inconsistent(tmp_path):
    r = json.loads(R.read_text())
    evs = [RawEvent.model_validate_json(json.dumps(x['event'])) for x in r['evidence']['manifests'][0]['records']]
    evs[1] = evs[1].model_copy(update={'outcome': Outcome.ALLOW})
    r['evidence']['manifests'] = [json.loads(assemble(evs).model_dump_json())]
    a = assessment(write(tmp_path, r), M)
    assert a.offline_chain_valid and not a.evidence_consistent
    assert not any(row['synthetic_evidence_present'] for row in a.control_results)

def test_deleted_receipts_inconsistent(tmp_path):
    r = json.loads(R.read_text()); r['evidence']['receipts'] = []
    assert not assessment(write(tmp_path, r), M).evidence_consistent

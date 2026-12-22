"""D1 student tests carried into D2 (P2, P4-P8). Each failed on the original code."""
import json
from pathlib import Path
import pytest
from pydantic import ValidationError
from evidence.contracts import Manifest, RawEvent
from evidence.pipeline import ZERO, assemble, decode_line, hash_step, load_jsonl, redact, verify

LINES = (Path(__file__).resolve().parents[1] / "fixtures/synthetic_trace.jsonl").read_text().splitlines()

def rechain(base, events):
    """What a holder of the data can do: rebuild a self-consistent chain around chosen events."""
    prev, recs = ZERO, []
    for i, ev in enumerate(events, 1):
        h = hash_step(prev, i, RawEvent.model_validate_json(json.dumps(ev)))
        recs.append({'sequence': i, 'event': ev, 'previous_sha256': prev, 'record_sha256': h}); prev = h
    srcs = sorted({e['source'] for e in events})
    return Manifest.model_validate_json(json.dumps(dict(base, records=recs, event_count=len(recs), sources=srcs,
        first_sha256=recs[0]['record_sha256'], final_sha256=prev,
        all_sources_verified=all(e['source_verified'] for e in events))))

@pytest.fixture
def base():
    return json.loads(assemble(load_jsonl('\n'.join(LINES))).model_dump_json())

def test_input_cannot_claim_source_verified():
    e = json.loads(LINES[0]); e['source_verified'] = True
    with pytest.raises(ValueError, match='source_verified'):
        decode_line(json.dumps(e))
    with pytest.raises(ValueError, match='line 1'):
        load_jsonl(json.dumps(e))

def test_verified_flag_alone_is_not_proof_d2(base):
    """D2 limitation: a hand-built manifest can claim all_sources_verified; only receipts/signatures prove it."""
    evs = [r['event'] for r in base['records']]
    for e in evs: e['source_verified'] = True
    m = rechain(base, evs)
    assert verify(m) and m.all_sources_verified

def test_verify_rejects_out_of_order_chain(base):
    assert not verify(rechain(base, [r['event'] for r in base['records']][::-1]))

def test_verify_rejects_duplicate_event_ids(base):
    e = base['records'][0]['event']
    assert not verify(rechain(base, [e, e]))

def test_verify_rejects_unredacted_summary(base):
    e = dict(base['records'][0]['event'], summary='password=hunter2')
    assert not verify(rechain(base, [e]))

@pytest.mark.parametrize('s', ['Bearer: abc.def.ghi', 'token eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiJ4In0.sig'])
def test_redaction_variants(s):
    assert 'abc.def' not in redact(s) and 'eyJzdWIi' not in redact(s)

def test_jwt_in_ref_rejected():
    e = json.loads(LINES[0]); e['evidence_ref'] = 'eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiJhZ2VudCJ9.c2ln'
    with pytest.raises(ValidationError):
        decode_line(json.dumps(e))

def test_full_regeneration_still_passes_limitation(base):
    """Documents README point 3: a holder can change a decision and regenerate; only an external anchor catches it."""
    evs = [json.loads(l) for l in LINES]
    evs[1]['outcome'] = 'allow'; evs[1]['summary'] = 'Within assigned account permissions'
    forged = assemble(load_jsonl('\n'.join(json.dumps(v) for v in evs)))
    assert verify(forged) and forged.final_sha256 != base['final_sha256']

"""Student D3 tests: the live checker must not PASS forged or unre-verified evidence (A1-A3)."""
import base64, json
from datetime import timedelta
from uuid import UUID
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives import serialization
from adversarial.scenario import AttackRequest, run, events_for, BASE
from adversarial.acceptance import assess
from evidence.contracts import Source
from evidence.pipeline import assemble
from evidence.provenance import TrustRegistry, sign_demo
from collectors.ingest import ingest_lines, safe_output

REQ = AttackRequest.model_validate_json(open('fixtures/d3-request.json').read())

def relabelled():
    col = json.loads(json.dumps(run(REQ)['evidence']))
    for r in col['receipts']: r['transport'] = 'cloudwatch_iam'
    return col

def test_relabelled_fixture_receipts_fail():
    a = assess(relabelled(), REQ.incident_id, REQ.correlation_id)
    assert a.status == 'FAIL' and not a.signatures_reverified

def test_receipts_not_matching_events_fail_even_if_reverified():
    col = relabelled()
    for r in col['receipts']: r['source'] = 'aws'; r['payload_sha256'] = '0' * 64
    a = assess(col, REQ.incident_id, REQ.correlation_id, signatures_reverified=True)
    assert 'receipt does not match manifest event' in a.reasons

def test_hand_typed_collection_without_signatures_fails():
    evs = [e.model_copy(update={'source_verified': True}) for e in events_for(REQ)]
    rec = [{'receipt_version': '1.0', 'event_id': str(e.event_id), 'source': e.source.value, 'key_id': 'x.yz',
            'payload_sha256': 'a' * 64, 'signature_verified': True, 'origin_verified': True,
            'collected_at': '2026-12-21T00:00:00Z', 'transport': 'cloudwatch_iam', 'locator': 'forged/1'} for e in evs]
    col = {'schema_version': '1.0', 'manifests': [assemble(evs).model_dump(mode='json')], 'receipts': rec,
           'quarantine': [], 'claims': {'signature_verified_count': 7, 'cloud_origin_proven': False,
                                        'complete_log_delivery_proven': False}}
    assert assess(col, REQ.incident_id, REQ.correlation_id).status == 'FAIL'

def test_genuinely_signed_reverified_collection_passes():
    """Positive control: real per-source signatures, collected as if from CloudWatch, re-verified -> PASS."""
    keys = {s: Ed25519PrivateKey.generate() for s in Source}
    reg = TrustRegistry.from_config({'keys': [{'source': s.value, 'key_id': f'live.{s.value}', 'public_key_b64':
        base64.b64encode(k.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)).decode()}
        for s, k in keys.items()]})
    lines = [(e.source.value, f'/aws/ecs/x/{i}', sign_demo(e, f'live.{e.source.value}', keys[e.source]).model_dump_json())
             for i, e in enumerate(events_for(REQ))]
    ms = int(BASE.timestamp() * 1000)
    col = safe_output(ingest_lines(lines, reg, transport='cloudwatch_iam', window_ms=(ms - 60_000, ms + 60_000)))
    a = assess(col, REQ.incident_id, REQ.correlation_id, signatures_reverified=True)
    assert a.status == 'PASS', a.reasons

"""Student D2 tests (Q1, Q4). Each failed on the original D2 code."""
import base64, json
from datetime import datetime, timezone, timedelta
from pathlib import Path
from uuid import uuid4
import pytest
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives import serialization
from evidence.pipeline import load_jsonl
from evidence.provenance import sign_demo, TrustRegistry
from collectors.ingest import ingest_lines
from collectors.cli import read_config

RAW = load_jsonl(Path('fixtures/synthetic_trace.jsonl').read_text())

@pytest.fixture
def keyreg():
    k = Ed25519PrivateKey.generate()
    pub = base64.b64encode(k.public_key().public_bytes(encoding=serialization.Encoding.Raw, format=serialization.PublicFormat.Raw)).decode()
    return k, TrustRegistry.from_config({'keys': [{'key_id': 'jwt.k1', 'source': 'jwt', 'public_key_b64': pub}]})

def signed(k, when):
    return sign_demo(RAW[0].model_copy(update={'event_id': uuid4(), 'observed_at': when}), 'jwt.k1', k).model_dump_json()

def test_future_dated_signed_event_quarantined(keyreg):
    k, reg = keyreg
    out = ingest_lines([('jwt', 'loc/1', signed(k, datetime.now(timezone.utc) + timedelta(days=1)))], reg)
    assert not out.receipts and len(out.quarantine) == 1

def test_small_clock_skew_allowed(keyreg):
    k, reg = keyreg
    out = ingest_lines([('jwt', 'loc/1', signed(k, datetime.now(timezone.utc) + timedelta(minutes=2)))], reg)
    assert len(out.receipts) == 1

def test_old_event_replayed_into_window_quarantined(keyreg):
    k, reg = keyreg
    now = datetime.now(timezone.utc); ms = int(now.timestamp() * 1000)
    old = signed(k, datetime(2000, 1, 1, tzinfo=timezone.utc)); fresh = signed(k, now)
    out = ingest_lines([('jwt', 'loc/1', old), ('jwt', 'loc/2', fresh)], reg, window_ms=(ms - 60_000, ms + 60_000))
    assert len(out.receipts) == 1 and len(out.quarantine) == 1

def test_cloudformation_named_group_allowed_but_arbitrary_refused(tmp_path):
    ok = tmp_path / 'ok.json'
    ok.write_text(json.dumps({'keys': [], 'log_groups': [{'source': 'jwt', 'log_group': 'seir-m3-project04-b3-GatewayLogs-X'}]}))
    read_config(ok)
    bad = tmp_path / 'bad.json'
    bad.write_text(json.dumps({'keys': [], 'log_groups': [{'source': 'jwt', 'log_group': '/aws/lambda/anything'}]}))
    with pytest.raises(ValueError):
        read_config(bad)

"""D2 live signed emitter (classroom). Assumes the write-only EmitterRole, signs synthetic jwt events with an
Ed25519 key that exists only in memory, writes 8 lines (2 valid, 6 adversarial) to CloudWatch, and writes ONLY the
public key into an operator trust file outside Git. Usage: python p04_d2_emit.py <emitter_role_arn> <config_dir>"""
import base64, json, os, sys, time
sys.path.insert(0, os.getcwd())   # run from project04_gate_d2 so evidence/ imports
from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import uuid4
import boto3
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from evidence.contracts import RawEvent
from evidence.provenance import sign_demo

role_arn, cfg_dir = sys.argv[1], Path(sys.argv[2])
REGION, GROUP, KEY_ID = 'us-east-1', '/aws/ecs/seir-d2/jwt', 'jwt.live-2026-12'
c = boto3.client('sts', region_name=REGION).assume_role(RoleArn=role_arn, RoleSessionName='d2-emitter')['Credentials']
logs = boto3.client('logs', region_name=REGION, aws_access_key_id=c['AccessKeyId'],
                    aws_secret_access_key=c['SecretAccessKey'], aws_session_token=c['SessionToken'])

key, rogue = Ed25519PrivateKey.generate(), Ed25519PrivateKey.generate()   # rogue = never enrolled
pub = base64.b64encode(key.public_key().public_bytes(encoding=serialization.Encoding.Raw,
                                                     format=serialization.PublicFormat.Raw)).decode()
incident, corr = uuid4(), uuid4()
now = datetime.now(timezone.utc).replace(microsecond=0)

def ev(n, etype, outcome, summary, when=None, source='jwt'):
    return RawEvent.model_validate_json(json.dumps({
        'event_id': str(uuid4()), 'incident_id': str(incident), 'correlation_id': str(corr), 'source': source,
        'event_type': etype, 'observed_at': (when or now + timedelta(seconds=n)).isoformat().replace('+00:00', 'Z'),
        'outcome': outcome, 'actor_ref': 'agent.ledger-observer', 'resource_ref': 'mcp.gateway',
        'summary': summary, 'evidence_ref': f'live/d2/jwt/{n:03d}', 'source_verified': False}))

ok1 = sign_demo(ev(1, 'token_verified', 'allow', 'Synthetic token accepted with read scope'), KEY_ID, key).model_dump_json()
ok2 = sign_demo(ev(2, 'token_rejected', 'deny', 'Synthetic token rejected wrong audience'), KEY_ID, key).model_dump_json()
t = json.loads(sign_demo(ev(3, 'token_verified', 'deny', 'Original signed summary'), KEY_ID, key).model_dump_json())
t['event']['outcome'] = 'allow'; tampered = json.dumps(t)
unsigned = json.dumps({'component': 'mcp_auth_proxy', 'correlation_id': str(corr), 'subject_present': True,
                       'method': 'tools/call', 'outcome': 'allow', 'reason_code': 'ok', 'duration_ms': 4})
unenrolled = sign_demo(ev(5, 'token_verified', 'allow', 'Signed by a key nobody enrolled'), KEY_ID, rogue).model_dump_json()
future = sign_demo(ev(7, 'token_verified', 'allow', 'Pre-dated into tomorrow', when=now + timedelta(days=1)), KEY_ID, key).model_dump_json()
spoof = sign_demo(ev(8, 'account_allowed', 'allow', 'OPA event signed with the jwt key', source='opa'), KEY_ID, key).model_dump_json()
lines = [('1 valid signed', ok1), ('2 valid signed', ok2), ('3 signed then outcome deny->allow', tampered),
         ('4 unsigned B3-style JSON', unsigned), ('5 signed by unenrolled key', unenrolled), ('6 replay duplicate of #1', ok1),
         ('7 future-dated +1 day', future), ('8 opa event under jwt key', spoof)]
del key, rogue   # private keys never leave this process

stream = f'jwt/emitter-{int(time.time())}'
logs.create_log_stream(logGroupName=GROUP, logStreamName=stream)
t0 = int(time.time() * 1000)
logs.put_log_events(logGroupName=GROUP, logStreamName=stream,
                    logEvents=[{'timestamp': t0 + i, 'message': m} for i, (_, m) in enumerate(lines)])
cfg_dir.mkdir(parents=True, exist_ok=True)
keys = [{'key_id': KEY_ID, 'source': 'jwt', 'public_key_b64': pub}]
(cfg_dir / 'operator-trust.json').write_text(json.dumps({'keys': keys, 'log_groups': [
    {'source': 'jwt', 'log_group': GROUP, 'stream_prefix': 'jwt/'}]}, indent=2) + '\n')
(cfg_dir / 'operator-trust-b3.json').write_text(json.dumps({'keys': keys, 'log_groups': [
    {'source': 'jwt', 'log_group': 'seir-m3-project04-b3-GatewayLogs-DgBlACyoo21J', 'stream_prefix': 'proxy/'}]}, indent=2) + '\n')
(cfg_dir / 'window.json').write_text(json.dumps({'start_ms': t0 - 60_000, 'end_ms': t0 + 120_000}) + '\n')
print(f'emitter: role session d2-emitter wrote {len(lines)} lines to {GROUP}/{stream}')
for label, _ in lines: print('   ', label)
print(f'   incident={incident} correlation={corr} key_id={KEY_ID} (public key only saved; private key discarded)')

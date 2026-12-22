"""Project 04 Gate B3: get an Entra access token as the test user and check it
against the B3 verifier (b2/identity.py) using Entra's real JWKS.

Run from project04_gate_b3 with its .venv active:
    python ~/Documents/Documents-MacBook-Pro/TheoWAF/class7/20261221/tools/p04-b3-entra-token-check.py

Prints claims only, never the token. Saves the token to ~/.seir/p04-b3-token.jwt
(mode 600) for the in-VPC positive test. It expires in about 60-90 minutes.
"""
import json
import os
import subprocess
import sys
from pathlib import Path

import jwt
import msal

sys.path.insert(0, os.getcwd())  # project04_gate_b3, for b2.identity
from b2.identity import JWTVerifier, AuthenticationFailed  # noqa: E402

TF_DIR = Path.home() / "Documents/Documents-MacBook-Pro/TheoWAF/class7/20261221/entra-b3"
out = json.loads(subprocess.run(["terraform", "output", "-json"], cwd=TF_DIR,
                                capture_output=True, text=True, check=True).stdout)
cfg = {k: v["value"] for k, v in out.items()}
tenant = cfg["mcp_issuer"].split("/")[3]

app = msal.PublicClientApplication(cfg["test_client_id"],
                                   authority=f"https://login.microsoftonline.com/{tenant}")
flow = app.initiate_device_flow(scopes=[cfg["token_scope"]])
if "user_code" not in flow:
    sys.exit(f"Device flow failed: {flow.get('error')}: {flow.get('error_description')}")
print("\n" + flow["message"])
print("Sign in as chewbacca@communitah.info (use a private browser window).\n")
result = app.acquire_token_by_device_flow(flow)
if "access_token" not in result:
    sys.exit(f"Token failed: {result.get('error')}: {result.get('error_description')}")
token = result["access_token"]

tok_file = Path.home() / ".seir/p04-b3-token.jwt"
tok_file.parent.mkdir(mode=0o700, exist_ok=True)
tok_file.write_text(token)
tok_file.chmod(0o600)
# Gate B4: keep the real Entra ID token too (audience = test client, not the API) for the live wrong-audience test.
if result.get("id_token"):
    id_file = tok_file.with_name("p04-b3-idtoken.jwt")
    id_file.write_text(result["id_token"])
    id_file.chmod(0o600)

claims = jwt.decode(token, options={"verify_signature": False})
header = jwt.get_unverified_header(token)
show = ["iss", "aud", "ver", "azp", "scp", "roles", "exp", "nbf", "iat"]
print("== Token header alg:", header.get("alg"))
print("== Claims (unverified view):")
for k in show:
    print(f"   {k}: {claims.get(k)}")
print(f"   sub present: {bool(claims.get('sub'))}  (value not shown)")

print("\n== B3 verifier with real Entra JWKS (correct audience):")
v = JWTVerifier(cfg["mcp_issuer"], cfg["mcp_audience"], cfg["mcp_jwks_url"])
p = v.verify(token)
print(f"   PASS  scopes={p.scopes} roles={p.roles} account_ids={p.account_ids} client_id={p.client_id}")

print("== B3 verifier with WRONG audience (must fail):")
try:
    JWTVerifier(cfg["mcp_issuer"], "api://some-other-api", cfg["mcp_jwks_url"]).verify(token)
    print("   UNEXPECTED: token accepted")
    sys.exit(1)
except AuthenticationFailed:
    print("   PASS  rejected (invalid_token)")

print(f"\nToken saved to {tok_file} (mode 600). ENTRA_TOKEN_CHECK_OK")

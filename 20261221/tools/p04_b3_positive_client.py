import json, os, ssl, httpx
U = os.environ["PRIVATE_MCP_URL"]; T = os.environ["MCP_TOKEN"]
ctx = ssl.create_default_context(cadata=os.environ["BANK_READ_CA_PEM"])
H = {"content-type": "application/json", "accept": "application/json, text/event-stream",
     "mcp-protocol-version": "2025-06-18"}
bad_sig = T[:-6] + ("AAAAAA" if not T.endswith("AAAAAA") else "BBBBBB")
cases = [
    ("initialize", T, {"method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "b3-positive", "version": "1"}}}, {200}),
    ("tools_list", T, {"method": "tools/list"}, {200}),
    ("summary_1001_allowed", T, {"method": "tools/call", "params": {"name": "get_account_summary", "arguments": {"account_id": 1001}}}, {200}),
    ("history_1001_allowed", T, {"method": "tools/call", "params": {"name": "get_transaction_history", "arguments": {"account_id": 1001, "limit": 2}}}, {200}),
    ("summary_1002_not_granted", T, {"method": "tools/call", "params": {"name": "get_account_summary", "arguments": {"account_id": 1002}}}, {403}),
    ("invented_write_tool", T, {"method": "tools/call", "params": {"name": "transfer_funds", "arguments": {"account_id": 1001}}}, {400, 403}),
    ("extra_sql_argument", T, {"method": "tools/call", "params": {"name": "get_account_summary", "arguments": {"account_id": 1001, "sql": "DELETE FROM accounts"}}}, {400}),
    ("tampered_signature", bad_sig, {"method": "tools/list"}, {401}),
]
results, ok = [], True
with httpx.Client(verify=ctx, follow_redirects=False, trust_env=False, timeout=15) as c:
    for i, (name, tok, body, want) in enumerate(cases, 1):
        r = c.post(U, json={"jsonrpc": "2.0", "id": i, **body}, headers={**H, "authorization": "Bearer " + tok})
        detail = ""
        if r.status_code == 200:
            j = r.json(); res = j.get("result", {})
            if name == "tools_list":
                detail = sorted(t["name"] for t in res.get("tools", []))
                if detail != ["get_account_summary", "get_transaction_history"]: ok = False
            elif name.startswith(("summary", "history")):
                detail = "isError=%s" % res.get("isError")
                if res.get("isError") or "error" in j: ok = False
        passed = r.status_code in want
        ok = ok and passed
        results.append({"case": name, "status": r.status_code, "expected": sorted(want), "pass": passed,
                        "correlation_id": r.headers.get("x-correlation-id"), "detail": detail})
for x in results:
    print(json.dumps(x))
if not ok:
    raise SystemExit("B3_POSITIVE_SMOKE_FAILED")
print("B3_POSITIVE_SMOKE_OK: Entra token allowed for account 1001 only; tools, policy and token checks enforced")

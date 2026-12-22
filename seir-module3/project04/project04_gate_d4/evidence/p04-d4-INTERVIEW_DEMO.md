# Five-minute demo script (no credentials on screen; blur the terminal prompt email)

**0:00–0:45 — Problem.** "A bank wants AI agents to investigate security incidents, but an agent must never gain transaction authority, even with a valid login. I built and attacked that on AWS with synthetic data."

**0:45–1:30 — Architecture** (show the D1/D3 mermaid diagrams):
- Entra ID access token → private ECS JWT proxy → OPA per-account policy → MCP gateway with read-only tools → TLS bank adapter → ledger RDS.
- Incidents: CrewAI specialists on Bedrock → LangGraph human-review workflow on a **separate** checkpoint RDS.
- Evidence: signed events → read-only CloudWatch collector → SHA-256 chain.

**1:30–2:30 — The attack, live evidence** (screenshot [p04-b4-02](../../project04_gate_b4/evidence/p04-b4-02-live-matrix-21-ok-1.png) ([2](../../project04_gate_b4/evidence/p04-b4-02-live-matrix-21-ok-2.png)) live matrix):
- "My test agent has a **valid** Entra token, but it is entitled only to its own account. It asks for account 9999. Authentication passes, OPA denies with a reason code, and the bank adapter logs nothing for that request."
- "With OPA stopped, it fails closed."
- Then run the D3 offline scenario: "Here's the same story as a signed, hash-chained evidence trail."

**2:30–3:20 — Verification and its limits** (D1 walkthrough steps 4 and 8):
- "Edit one record and verification fails."
- "But if I rewrite the deny and **regenerate the whole chain**, it verifies again. A hash chain proves consistency, not truth. That's why D2 adds per-source signatures and a read-only collector, and why the final digest needs an external anchor."

**3:20–4:15 — Durability** (C4 screenshot):
- "Eight separate ECS tasks, one Postgres checkpoint thread. The HIGH incident pauses for a human; a new task reads the same state; my rejection closes it; replay and reopen attempts are refused; zero financial actions."

**4:15–5:00 — Honest assessment** (D4 table):
- "Seven of eight controls have live artifacts awaiting review. Ledger integrity has none, so it says LIVE_EVIDENCE_MISSING."
- "I found and fixed about 30 lab-code bugs. The worst was an acceptance checker that passed a hand-typed evidence file. Next steps: signing emitters in every service, an authenticated reviewer, and an Object Lock anchor."

**Likely questions:**
- *What if OPA is down?* It fails closed. I proved it live in B4 (OPA-02/04).
- *Does Ed25519 prove AWS authenticity?* No. It proves possession of a key pinned in my registry. Provenance also needs protected keys bound to workloads, rotation and revocation, and an independently anchored digest.
- *Why compute severity in code, not by the model?* In C2 the live model invented timestamps and gave severities that didn't match its own findings. Anything that gates human review must be deterministic.
- *IAM-signed CloudWatch reads: aren't those authenticated?* They authenticate **my reader** to AWS, not who wrote each line. 53 genuine but unsigned B3 lines were rightly quarantined.

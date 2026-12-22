Hi Theo,

I've finished Project 04, Gates A1 through D4. Along the way I found bugs in the lab package that other students will probably hit. The full list, with links to the exact lines of each fix and one patch per gate against the current upstream commit (0d8ada2), is here:

https://github.com/jdpayne68/class-7-homework/tree/main/seir-module3/project04/lab-bug-fixes

Each fix comes with a test that fails on the original code (deploy and config items were confirmed live in AWS). The ones most worth fixing upstream:

1. D3 `scripts/check_live_evidence.py` returns PASS for forged evidence, including a hand-typed collection with no signatures, because it trusts the JSON file. I added a `--recollect` mode that re-reads CloudWatch and re-verifies every signature.
2. B3 `infra/b3.yaml`: ServiceRegistries set ContainerName/ContainerPort, which ECS rejects for A-record Cloud Map services, so the first deploy rolls back.
3. B3 `Dockerfile.opa`: `--log-level=warn` is not valid in OPA 1.10.1, so the gateway task crash-loops.
4. B3 `serve_proxy.py` / `serve_bank_tls.py` never configure logging, so no audit events reach CloudWatch.
5. B3 `b2/identity.py` can't read Entra v2 tokens (`scp`, no `account_ids` claim). I map `account.<n>` app roles.
6. C2 live CrewAI mode fails every run on strict validation. A model could also skip a specialist or set its own severity, and `model_copy` bypasses the report check.
7. C3: an invalid resume decision locks a case permanently, and a model rating HIGH evidence as LOW skips human review.
8. D2: the collector can't read any log group the lab stacks create (only `/aws/ecs/` allowed), and it accepts signed events dated years in the future or past.
9. D4: tests fail as shipped (missing `evidence_output/d3-offline-report.json`), and the assessment accepted evidence with the OPA deny flipped to allow.

Smaller items: PyYAML missing from B3/B4 requirements; `b4_verify_aws_readonly.sh` prints inbound rules as egress; C4 ships the unfixed C2/C3 code; D3 README points to an `INSTRUCTOR.md` that isn't in the package. Still open: the proxy correlation ID isn't passed into the MCP tools, so proxy and bank events can't be joined.

Stacks are still running per your "keep it running". The B3 classroom TLS certificates expire 2026-12-28, so let me know whether to rotate them or tear down (stacks only, ECR kept).

Happy to open a PR against SEIR-Foundations if that helps.

Thanks,
Jacques Payne

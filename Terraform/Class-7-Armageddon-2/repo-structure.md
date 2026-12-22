# Repository structure

```text
phase-1/
├── lab12/
│   ├── code/
│   ├── terraform/
│   ├── test-events/
│   └── evidence/
├── lab12a/
│   ├── code/
│   ├── terraform/
│   ├── test-events/
│   └── evidence/
└── lab12b/
    ├── code/
    ├── terraform/
    ├── layers/
    ├── scripts/
    ├── test-events/
    ├── evidence/
    └── sample-output/
```

Each lab contains a complete Terraform root. Active Terraform files are numbered in
execution-reading order with `00-`, `01-`, `02-`, and later prefixes. Only `.tf`
files use numeric prefixes.

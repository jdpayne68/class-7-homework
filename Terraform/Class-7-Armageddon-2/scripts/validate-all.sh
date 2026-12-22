#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

for lab in lab12 lab12a lab12b; do
  echo "== Validating ${lab} =="
  terraform -chdir="${ROOT}/phase-1/${lab}/terraform" fmt -check
  terraform -chdir="${ROOT}/phase-1/${lab}/terraform" init -backend=false
  terraform -chdir="${ROOT}/phase-1/${lab}/terraform" validate
  echo
done

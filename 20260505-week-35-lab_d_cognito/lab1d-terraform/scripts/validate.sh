#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform"

echo "==> Checking active Terraform files"
while IFS= read -r -d '' file; do
  terraform fmt -check "$file"
done < <(find "$TF_DIR" -maxdepth 1 -type f -name "*.tf" -print0 | sort -z)

echo "==> Initializing Terraform without a remote backend"
terraform -chdir="$TF_DIR" init -backend=false

echo "==> Validating Terraform"
terraform -chdir="$TF_DIR" validate

echo "==> Compiling Python files"
python3 -m py_compile \
  "$ROOT_DIR/lambda/python/lambda_function.py" \
  "$ROOT_DIR/scripts/create_test_user.py" \
  "$ROOT_DIR/scripts/authenticate_and_test.py"

if command -v node >/dev/null 2>&1; then
  echo "==> Checking Node.js syntax"
  node --check "$ROOT_DIR/lambda/node/index.js"
else
  echo "==> Node.js not found; skipping local Node.js syntax check"
fi

echo "==> Validation completed"

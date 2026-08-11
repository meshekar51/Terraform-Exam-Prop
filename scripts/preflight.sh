#!/usr/bin/env bash
# Verifies your toolchain before you waste an hour debugging the wrong thing.
set -uo pipefail

FAIL=0
ok()   { printf "  \033[32m✓\033[0m %s\n" "$1"; }
bad()  { printf "  \033[31m✗\033[0m %s\n" "$1"; FAIL=1; }
warn() { printf "  \033[33m!\033[0m %s\n" "$1"; }

echo "== toolchain =="
if command -v terraform >/dev/null; then
  TFV=$(terraform version -json 2>/dev/null | grep -o '"terraform_version":"[^"]*"' | cut -d'"' -f4)
  MAJ=${TFV%%.*}; REST=${TFV#*.}; MIN=${REST%%.*}
  if [ "$MAJ" -gt 1 ] || { [ "$MAJ" -eq 1 ] && [ "$MIN" -ge 12 ]; }; then
    ok "terraform $TFV"
  else
    bad "terraform $TFV — challenges 08 and 12 need >= 1.12.0"
  fi
else
  bad "terraform not on PATH"
fi

for t in aws jq git curl zip unzip; do
  command -v "$t" >/dev/null && ok "$t" || bad "$t not on PATH"
done

command -v sentinel >/dev/null && ok "sentinel (challenge 14)" || warn "sentinel absent — challenge 14 task 4"
command -v conftest >/dev/null && ok "conftest (challenge 14)" || warn "conftest absent — challenge 14 task 6"

echo
echo "== shell =="
if [ -n "${PSModulePath:-}" ]; then
  bad "PowerShell detected. The exam is Linux and -var quoting differs. Use WSL."
else
  ok "POSIX shell"
fi

echo
echo "== aws =="
if aws sts get-caller-identity >/dev/null 2>&1; then
  ARN=$(aws sts get-caller-identity --query Arn --output text)
  ok "authenticated as $ARN"
  ok "region ${AWS_REGION:-${AWS_DEFAULT_REGION:-unset}}"
  [ -z "${AWS_REGION:-}${AWS_DEFAULT_REGION:-}" ] && warn "no AWS_REGION exported"
else
  bad "aws sts get-caller-identity failed"
fi

echo
echo "== challenge variables =="
if [ -n "${TF_VAR_prefix:-}" ]; then
  if printf '%s' "$TF_VAR_prefix" | grep -Eq '^[a-z0-9][a-z0-9-]{2,15}$'; then
    ok "TF_VAR_prefix=$TF_VAR_prefix"
  else
    bad "TF_VAR_prefix must be 3-16 lowercase alphanumeric/hyphen chars"
  fi
else
  bad "TF_VAR_prefix not exported"
fi

echo
[ "$FAIL" -eq 0 ] && echo "Ready." || echo "Fix the ✗ items first."
exit $FAIL

#!/usr/bin/env bash
# Generic self-check. Run inside a challenge directory.
set -uo pipefail

echo "== fmt =="
terraform fmt -recursive -check -diff && echo "  clean" || echo "  NOT formatted"

echo
echo "== validate =="
terraform validate

echo
echo "== plan drift =="
terraform plan -detailed-exitcode -lock=false >/dev/null 2>&1
case $? in
  0) echo "  no changes (this is what most tasks want)" ;;
  1) echo "  ERROR — plan failed" ;;
  2) echo "  changes pending:"; terraform plan -no-color 2>/dev/null | tail -5 ;;
esac

echo
echo "== hardcoding scan =="
if grep -rnE '\b(vpc|subnet|sg|sgr|ami|i)-[0-9a-f]{8,}' --include='*.tf' . 2>/dev/null | grep -v 'imports.tf'; then
  echo "  ^ literal AWS IDs found outside imports.tf"
else
  echo "  no literal AWS IDs"
fi

echo
echo "== state summary =="
terraform state list 2>/dev/null | sed 's/^/  /' | head -50
echo "  total: $(terraform state list 2>/dev/null | wc -l)"

echo
echo "== count vs for_each =="
grep -rn '^\s*count\s*=' --include='*.tf' . 2>/dev/null | sed 's/^/  /' || echo "  no count meta-arguments"

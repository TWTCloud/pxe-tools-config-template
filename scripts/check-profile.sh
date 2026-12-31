#!/usr/bin/env bash
# Validate pxe-tools.json with the validator PXE Tools itself uses, at the
# committed HEAD (uncommitted changes are not seen, as on the server).
set -euo pipefail

validator_commit=7f4188171a2779d341275643a8d9c04b5a6a570b
validator_sha256=ed37308df1c39ef1347179f9539bd0451e1750ca0d1ea82015de612a99d4156a
validator_url="https://raw.githubusercontent.com/TWTCloud/twt-deploy/${validator_commit}/app/repository_scope.py"

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
curl --fail --silent --show-error --location --proto '=https' --max-time 30 \
  --output "$work/repository_scope.py" "$validator_url"
echo "${validator_sha256}  $work/repository_scope.py" | sha256sum --check --quiet -

python3 -I - "$work" "$PWD" "$@" <<'PY'
import argparse
import json
import subprocess
import sys

sys.path.insert(0, sys.argv[1])
from repository_scope import ScopeError, load_profile

parser = argparse.ArgumentParser(prog="bash scripts/check-profile.sh")
parser.add_argument("--syntax-check", action="store_true", help="check every mapped playbook with Ansible")
options = parser.parse_args(sys.argv[3:])

try:
    profile = load_profile(sys.argv[2], "pxe-tools.json")
except ScopeError as error:
    sys.exit(f"pxe-tools.json is invalid: {error}")
print(json.dumps({key: profile[key] for key in ("name", "presets_path", "playbooks")}, indent=2), flush=True)

if options.syntax_check:
    for playbook in dict.fromkeys(profile["playbooks"].values()):
        result = subprocess.run(["ansible-playbook", "--syntax-check", "--", playbook])
        if result.returncode:
            sys.exit(result.returncode)
PY

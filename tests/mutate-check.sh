#!/usr/bin/env bash
# Mutation control for the shmulvim > djinn bridge: every mutant must turn
# checks.djinn-tree red, and the unmutated control must be green first.
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
sys=${SYSTEM:-x86_64-linux}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

build() { (cd "$1" && nix build ".#checks.$sys.djinn-tree" --no-link >/dev/null 2>&1); }

copy() { rm -rf "$work/r"; mkdir "$work/r"; (cd "$here" && tar --exclude=.git -cf - .) | tar -xf - -C "$work/r"; }

copy
if ! build "$work/r"; then echo "FATAL: unmutated djinn-tree is not green; environment broken" >&2; exit 2; fi
echo "control: green"

bridge='lib.mkDefault (cfg.enable && cfg.djinn.enable)'
grep -qF "$bridge" "$here/home-manager.nix" || { echo "FATAL: bridge line not found" >&2; exit 2; }

survivors=0
run_mutant() { # name replacement
  copy
  M="$2" B="$bridge" perl -0pi -e 'BEGIN{$b=quotemeta $ENV{B}} s/$b/$ENV{M}/' "$work/r/home-manager.nix"
  if cmp -s "$here/home-manager.nix" "$work/r/home-manager.nix"; then echo "FATAL: mutant $1 did not change the file" >&2; exit 2; fi
  if build "$work/r"; then echo "SURVIVED: $1"; survivors=$((survivors+1)); else echo "killed: $1"; fi
}
run_mutant "a-drop-parent-enable" 'lib.mkDefault cfg.djinn.enable'
run_mutant "b-force-true" 'lib.mkForce true'
run_mutant "c-drop-child-switch" 'lib.mkDefault cfg.enable'
[ "$survivors" -eq 0 ] || { echo "$survivors mutant(s) survived" >&2; exit 1; }
echo "all mutants killed"

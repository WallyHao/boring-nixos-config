#!/usr/bin/env bash
# Validate recipes without building a closure, touching disks or starting a scrub.
set -euo pipefail
root=$(realpath "$(dirname "$0")/..")
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
cd "$root"
just --list >/dev/null
just --dry-run scrub >"$work/scrub" 2>&1
grep -Fq 'btrfs scrub start -B -r --limit 32M /persist' "$work/scrub"
grep -Fq 'findmnt --noheadings --output FSTYPE --mountpoint /persist' "$work/scrub"
grep -Fq 'Type scrub to confirm' "$work/scrub"
just --dry-run scrub-status >"$work/status" 2>&1
grep -Fq 'btrfs scrub status /persist' "$work/status"
just --dry-run diff >"$work/diff" 2>&1
grep -Fq 'nix build --no-write-lock-file --no-link --print-out-paths --option max-jobs 1 --option cores 1' "$work/diff"
grep -Fq 'nvd diff /run/current-system "$candidate"' "$work/diff"
grep -Fq 'nixpkgs#nvd --command nvd diff /run/current-system' "$work/diff"
if printf 'scrub\n' | just scrub >"$work/denied" 2>&1; then
    echo 'Noninteractive scrub unexpectedly succeeded' >&2
    exit 1
fi
grep -Fq 'Run scrub in an interactive terminal.' "$work/denied"
# A syntax regression must stop the fast gate before evaluation or tests.
mkdir "$work/invalid"
cp justfile "$work/invalid/"
printf 'this is not { valid Nix syntax\n' >"$work/invalid/flake.nix"
if (cd "$work/invalid" && just check) >"$work/invalid.log" 2>&1; then
    echo 'Invalid Nix expression unexpectedly passed' >&2
    exit 1
fi
grep -Fq 'syntax error' "$work/invalid.log"
printf '%s\n' 'Maintenance recipes: syntax failure and noninteractive scrub refusal verified.'

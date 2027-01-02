# Boring maintenance: no recipe activates a system generation or starts a timer.
set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

default:
    @just --list

# Fast, offline source checks and evaluation. Full repository: test install profiles too.
check:
    #!/usr/bin/env bash
    set -euo pipefail
    find . \( -path './.git' -o -path './secrets' -o -path './identities' \) -prune -o -type f \( -name '*.nix' -o -name '*.sh' -o -name '*.zsh' -o -name '.zshrc' -o -name '*.patch' \) -print0 | while IFS= read -r -d '' file; do
        case "$file" in
            *.nix) nix-instantiate --parse "$file" >/dev/null ;;
            *.sh) bash -n "$file" ;;
            *.zsh|*/.zshrc) zsh -f -n "$file" ;;
            *.patch) git apply --numstat "$file" >/dev/null ;;
        esac
    done
    if [[ -d .git || -f .git ]]; then
        # Unified patches have intentional space-prefixed blank context lines; parse them above.
        git diff --check -- . ':!secrets/**' ':!identities/**' ':(exclude,glob)**/*.patch'
        git diff --cached --check -- . ':!secrets/**' ':!identities/**' ':(exclude,glob)**/*.patch'
    fi
    just eval
    if [[ -f tests/install-profiles.sh ]]; then
        bash tests/install-profiles.sh --offline
        bash tests/maintenance.sh
    else
        printf '%s\n' 'Installed configuration: repository-only tests and Git history are not included.'
    fi

# Evaluate the single system in this flake without building or activating it.
eval:
    nix eval --offline --no-write-lock-file --raw .#nixosConfigurations --apply 'c: assert builtins.length (builtins.attrNames c) == 1; (builtins.head (builtins.attrValues c)).config.system.build.toplevel.drvPath'
    @printf '\n'

# Explicit full test suite (includes VM tests and can take considerable time/RAM).
test: check
    @test -f tests/desktop.nix || { printf '%s\n' 'Run the full test suite from the source repository.' >&2; exit 1; }
    nix flake check --offline --no-write-lock-file --option max-jobs 1 --option cores 1

# Build and compare the candidate closure. No activation or new boot entry.
diff:
    #!/usr/bin/env bash
    set -euo pipefail
    drv=$(nix eval --offline --no-write-lock-file --raw .#nixosConfigurations --apply 'c: assert builtins.length (builtins.attrNames c) == 1; (builtins.head (builtins.attrValues c)).config.system.build.toplevel.drvPath')
    candidate=$(nix build --no-write-lock-file --no-link --print-out-paths --option max-jobs 1 --option cores 1 "${drv}^out")
    if command -v nvd >/dev/null; then
        nvd diff /run/current-system "$candidate"
    else
        # Before the new generation is activated, use the system-pinned registry temporarily.
        nix shell --no-write-lock-file --option max-jobs 1 --option cores 1 nixpkgs#nvd --command nvd diff /run/current-system "$candidate"
    fi

# Read-only status of the one Btrfs pool, without scanning it.
scrub-status:
    @test "$(findmnt --noheadings --output FSTYPE --mountpoint /persist)" = btrfs || { printf '%s\n' '/persist is not a mounted Btrfs filesystem.' >&2; exit 1; }
    btrfs scrub status /persist

# Explicit, read-only integrity scan: no repairs, balance, timer, or auto-start.
scrub:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ -t 0 && -t 1 ]] || { printf '%s\n' 'Run scrub in an interactive terminal.' >&2; exit 1; }
    [[ "$(findmnt --noheadings --output FSTYPE --mountpoint /persist)" == btrfs ]] || { printf '%s\n' '/persist is not a mounted Btrfs filesystem.' >&2; exit 1; }
    printf '%s\n' 'This checks the whole Btrfs filesystem, with no repairs, at a 32 MiB/s limit per device.' 'Only proceed when plugged in, idle, and no training/build/backup is running.' 'Do not suspend, shut down or disconnect the disk during scrub (especially kernels older than 6.19).'
    read -r -p 'Type scrub to confirm, or Enter to cancel: ' answer
    [[ "$answer" == scrub ]] || { printf '%s\n' 'Cancelled.'; exit 0; }
    sudo -- nice -n 19 ionice -c 3 btrfs scrub start -B -r --limit 32M /persist

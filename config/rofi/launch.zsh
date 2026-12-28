# Enumerate executable names without evaluating any input as shell code.
emulate -L zsh
setopt extendedglob hashexecutablesonly
recent=${XDG_CACHE_HOME:-$HOME/.cache}/rofi/commands
typeset -aU names
typeset -a history_names
hash -f
if [[ -r $recent ]]; then
    while IFS= read -r name; do
        [[ $name == metacubexd || -n ${commands[$name]-} ]] && history_names+=("$name")
    done < "$recent"
fi
names=("${history_names[@]}" "${(@ok)commands}" metacubexd)
names=("${(@)names:#(\[|.*)}")
selection=$(print -rl -- "${names[@]}" | rofi -dmenu -i -p ❯) || exit 0
[[ -n $selection ]] || exit 0
if (( ${+commands[$selection]} )); then
    args=("$selection")
else
    args=("${(@Q)${(z)selection}}")
fi
name=$args[1]
[[ -n $name && $name != '[' ]] || exit 1
if [[ $name == metacubexd || -n ${commands[$name]-} ]]; then
    typeset -aU next
    next=("$name" "${history_names[@]}")
    (
        umask 077
        if mkdir -p -- "$recent:h" && tmp=$(mktemp "$recent.XXXXXX"); then
            print -rl -- "${(@)next[1,50]}" > "$tmp" && mv -f -- "$tmp" "$recent"
        fi
    )
fi
case $name in
    metacubexd) exec systemctl --user start --no-block metacubexd.service ;;
    btop|nmtui|nvim|omp|codex|codex-shared) exec footclient -- "${args[@]}" ;;
    *) exec -- "${args[@]}" ;;
esac

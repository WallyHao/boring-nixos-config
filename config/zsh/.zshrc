# Keep RSCode's X11 scaling local to the editor.
if [[ -n $BORING_RSCODE_WAYLAND ]]; then
  export WAYLAND_DISPLAY="$BORING_RSCODE_WAYLAND"
  unset BORING_RSCODE_WAYLAND GPUI_X11_SCALE_FACTOR
fi
[[ $TERM == dumb ]] && return
HISTFILE=${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history
HISTSIZE=12000
SAVEHIST=10000
(umask 077; mkdir -p "${HISTFILE:h}" "${XDG_CACHE_HOME:-$HOME/.cache}/zsh")
setopt share_history hist_ignore_all_dups hist_save_no_dups hist_ignore_space
setopt auto_cd interactive_comments
bindkey -e

autoload -Uz compinit
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump-$ZSH_VERSION"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
_boring_board() {
  local -a actions=(open codex omp link unlink current ls start status stop help)
  if [[ $words[1] == board && $CURRENT == 2 ]]; then
    compadd -- $actions
  elif [[ $CURRENT != 3 || $words[2] != (open|codex|omp|link|start|status|stop|-b|--board) ]]; then
    _files
    return
  fi
  compadd -- "${(@f)$(board ls -q)}"
}
compdef _boring_board board board-cli
setopt single_line_zle
PROMPT_EOL_MARK=''
# Keep room for input. Zsh counts terminal cells when truncating wide names.
autoload -Uz add-zsh-hook
_boring_prompt() {
  local -i budget=$(( COLUMNS / 2 ))
  (( budget > 56 )) && budget=56
  (( budget < 8 )) && budget=8
  local parent='' here=${(%):-%~}
  if [[ $here != / && $here != '~' ]]; then
    parent=${here%/*}/
    parent=${(V)parent}
    parent=${parent//\%/%%}
  fi
  PROMPT="%F{#@{base03}}%${budget}<…<${parent}%F{11}%B%1~%<<%b%f %(?.%f.%F{9})%(!.#.❯)%f "
}
add-zsh-hook precmd _boring_prompt
eval "$(direnv hook zsh)"
RPROMPT=''
export LESS='-RS'

export EDITOR=nvim
export BAT_THEME='ansi'
export EZA_COLORS="di=1;38;2;@{rgb.base0D}:ln=37:ex=32:da=90:uu=37:gu=37"
unalias l ls la ll lt 2>/dev/null
alias l=ll
alias ls='eza -T -L 1 --long --group-directories-first'
alias la='eza -T -L 1 -la --group-directories-first'
function ll lt {
  local depth=1
  [[ $0 == lt ]] && depth=5
  if [[ $1 == <-> ]]; then depth=$1; shift; fi
  eza -T -L "$depth" --group-directories-first "$@"
}
fo() {
  local file
  IFS= read -r -d "" file < <(fd -0 --type f --hidden --exclude .git | fzf --read0 --print0) || return
  xdg-open "${file:a}"
}

[[ -o zle && -t 0 ]] || return
export FZF_DEFAULT_OPTS='--height=45% --layout=reverse --border=sharp --info=inline --color=dark,fg:-1,bg:-1,fg+:#@{base05},bg+:#@{base02},hl:3,hl+:11,prompt:7,pointer:11,border:8'
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=plain --line-range=:150 -- {}'"
export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
eval "$(fzf --zsh)"
eval "$(zoxide init zsh)"
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
for plugin in autosuggestions highlighting; do
  file="${XDG_CONFIG_HOME:-$HOME/.config}/zsh/$plugin.zsh"
  [[ ! -r $file ]] || source "$file"
done
unset plugin file

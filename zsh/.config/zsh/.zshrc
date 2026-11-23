# zsh, hand-written, no framework.
#
# Bootstrap: ~/.zshenv contains one line,
#   export ZDOTDIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
# Uses: fzf + fzf-tab, zoxide, eza, bat, starship, zsh-autosuggestions,
# zsh-syntax-highlighting, wl-copy. Each one is optional: a missing tool only
# disables its own section.

# --- Environment -------------------------------------------------------------

export EDITOR=nvim VISUAL=nvim
export PAGER="less -R" LESS=-R
export BAT_THEME=ansi   # follow the terminal palette

# (N-/) keeps only directories that exist, so this list is safe on any machine.
typeset -U path
path=(
  ~/.local/bin(N-/)
  ~/.opencode/bin(N-/)
  ~/.local/opt/hadoop-*/{bin,sbin}(N-/)
  $path
  ~/.spicetify(N-/)
)
() {
  local hadoop=(~/.local/opt/hadoop-*(N-/[-1]))
  (( $#hadoop )) && export HADOOP_HOME=$hadoop HADOOP_CONF_DIR=$hadoop/etc/hadoop
}

# --- History: written after every command, not shared between open tabs ------

HISTFILE=${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history
[[ -d ${HISTFILE:h} ]] || mkdir -p ${HISTFILE:h}
HISTSIZE=50000 SAVEHIST=50000
setopt extended_history inc_append_history hist_ignore_all_dups hist_ignore_space
setopt hist_reduce_blanks hist_verify hist_save_by_copy hist_fcntl_lock
unsetopt share_history

# --- Shell behaviour ---------------------------------------------------------

setopt auto_cd interactive_comments no_beep

# --- Completion --------------------------------------------------------------

() {
  local cache=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
  [[ -d $cache ]] || mkdir -p $cache
  autoload -Uz compinit && compinit -d $cache/zcompdump
  zstyle ':completion:*' use-cache yes
  zstyle ':completion:*' cache-path $cache/zcompcache
}
[[ -n $LS_COLORS ]] || eval "$(dircolors -b)"
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*:descriptions' format '[%d]'   # group headers (fzf-tab uses them)
zstyle ':completion:*:git-checkout:*' sort false
zstyle ':completion:*' menu select                  # fallback when fzf-tab is absent

# --- Keys --------------------------------------------------------------------

bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search   '^[OA' up-line-or-beginning-search    # Up: history by typed prefix
bindkey '^[[B' down-line-or-beginning-search '^[OB' down-line-or-beginning-search
bindkey '^[[1;5C' forward-word  '^[[1;5D' backward-word                           # Ctrl-Right / Ctrl-Left
bindkey '^[[H' beginning-of-line '^[[F' end-of-line                               # Home / End
bindkey '^[[3;5~' kill-word                                                       # Ctrl-Delete
bindkey '^[[Z' reverse-menu-complete                                              # Shift-Tab
bindkey '^Z' undo                                                                 # Ctrl-Z

# --- Selection: the command line behaves like a text field -------------------
#
#   Shift+Left/Right/Up/Down, Shift+Home/End   select
#   Ctrl+Shift+Left/Right                      select by word
#   Ctrl+A                                     select the whole command
#   typing, pasting, Backspace, Delete         replace / remove the selection
#   Ctrl+Shift+C, Ctrl+Shift+X                 copy / cut to the system clipboard
#
# Ctrl+Shift+C/X arrive as the two escape sequences bound below; kitty.conf
# sends them only while $in_zle is set, i.e. while this prompt has the focus.

# select-<motion>: start a selection if there is none, then move.
_select-move() {
  (( REGION_ACTIVE )) || zle .set-mark-command
  zle .${WIDGET#select-}
}
() {
  local seq motion
  for seq motion in \
    '^[[1;2D' backward-char  '^[[1;2C' forward-char \
    '^[[1;2A' up-line        '^[[1;2B' down-line \
    '^[[1;2H' beginning-of-line '^[[1;2F' end-of-line \
    '^[[1;6D' backward-word  '^[[1;6C' forward-word
  do
    zle -N select-$motion _select-move
    bindkey $seq select-$motion
  done
}

_select-all() { MARK=0 CURSOR=$#BUFFER REGION_ACTIVE=1 }
zle -N select-all _select-all
bindkey '^A' select-all

# Typing or pasting over a selection replaces it; Backspace/Delete remove it.
_select-self-insert() { (( REGION_ACTIVE )) && zle .kill-region; zle .self-insert }
zle -N self-insert _select-self-insert

autoload -Uz bracketed-paste-url-magic   # quotes special characters in pasted URLs
_select-paste() { (( REGION_ACTIVE )) && zle .kill-region; bracketed-paste-url-magic "$@" }
zle -N bracketed-paste _select-paste

_select-delete() {
  if (( REGION_ACTIVE )); then zle .kill-region; else zle .${WIDGET#select-or-}; fi
}
zle -N select-or-backward-delete-char _select-delete
zle -N select-or-delete-char _select-delete
bindkey '^?' select-or-backward-delete-char '^[[3~' select-or-delete-char

_select-copy() {
  (( REGION_ACTIVE )) || return 0
  zle .copy-region-as-kill
  (( $+commands[wl-copy] )) && print -rn -- $CUTBUFFER | wl-copy
  REGION_ACTIVE=1   # keep the selection visible after copying
}
_select-cut() {
  (( REGION_ACTIVE )) || return 0
  zle .kill-region
  (( $+commands[wl-copy] )) && print -rn -- $CUTBUFFER | wl-copy
}
zle -N select-copy _select-copy
zle -N select-cut _select-cut
bindkey '^[[99;6u' select-copy '^[[120;6u' select-cut

# Any key that is not one of the select-* widgets ends the selection.
autoload -Uz add-zle-hook-widget add-zsh-hook
_select-end() { [[ $LASTWIDGET == select-* ]] || REGION_ACTIVE=0 }
add-zle-hook-widget line-pre-redraw _select-end

# Tell kitty when the prompt has the focus (see kitty.conf).
_in-zle-on()  { print -n '\e]1337;SetUserVar=in_zle=MQ==\a' }
_in-zle-off() { print -n '\e]1337;SetUserVar=in_zle\a' }
if [[ $TERM == xterm-kitty ]]; then
  add-zsh-hook precmd _in-zle-on
  add-zsh-hook preexec _in-zle-off
fi

# --- Aliases -----------------------------------------------------------------

alias ..='cd ..' ...='cd ../..'
alias grep='grep --color=auto'
if (( $+commands[eza] )); then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='ls -l --git' la='ls -la --git'
else
  alias ls='ls --color=auto' ll='ls -lh' la='ls -lAh'
fi

# --- Tab: completion in an fzf list (order matters from here on) -------------

export FZF_DEFAULT_OPTS="
  --height=45% --layout=reverse --border=rounded --info=inline-right
  --color=16,hl:cyan,hl+:cyan,pointer:magenta,marker:green,prompt:blue,info:bright-black,border:bright-black
  --bind=ctrl-/:toggle-preview"

# fzf's own keys: Ctrl+R history, Ctrl+T files, Alt+C cd into a directory below. Its completion
# takes Tab here, so fzf-tab (next) wraps it: Tab stays fzf-tab's, and `**<Tab>` still works.
(( $+commands[fzf] )) && source <(fzf --zsh)

() {
  local dir name
  for dir in /usr/share/zsh/plugins ${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins; do
    for name in $@; do
      [[ -r $dir/$name ]] && { source $dir/$name; return }
    done
  done
} fzf-tab-git/fzf-tab.plugin.zsh fzf-tab/fzf-tab.plugin.zsh   # after compinit, before the widgets below

zstyle ':fzf-tab:*' use-fzf-default-opts yes
zstyle ':fzf-tab:*' switch-group '<' '>'
zstyle ':fzf-tab:complete:(cd|ls|ll|la|eza):*' fzf-preview \
  'eza --tree --level=2 --color=always --icons=always $realpath'
zstyle ':fzf-tab:complete:(nvim|cat|bat|less|cp|mv|rm):*' fzf-preview \
  'if [[ -d $realpath ]]; then eza --tree --level=2 --color=always --icons=always $realpath; else bat --color=always --style=numbers --line-range=:300 $realpath; fi'

# --- Suggestions, prompt, highlighting ---------------------------------------

if [[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  ZSH_AUTOSUGGEST_STRATEGY=(history completion)
fi

(( $+commands[starship] )) && eval "$(starship init zsh)"

# z DIR jumps to the directory you visit most that matches; zi picks one in fzf. cd is unchanged.
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

# Must be sourced last.
if [[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi

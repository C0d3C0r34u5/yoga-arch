# yoga-arch colored prompt with Nerd Font icons.
# Ptyxis is configured system-wide to use JetBrainsMono Nerd Font Mono; other
# terminals need a Nerd Font selected to render the icons.
if [[ $- != *i* ]]; then
  return 0 2>/dev/null || exit 0
fi
if [[ -n "${_YOGA_PROMPT_LOADED:-}" ]]; then
  return 0 2>/dev/null || exit 0
fi
_YOGA_PROMPT_LOADED=1

_yoga_set_prompt() {
  local reset='\[\e[0m\]'
  local c_user='\[\e[1;32m\]' c_root='\[\e[1;31m\]' c_host='\[\e[1;34m\]'
  local c_dir='\[\e[1;33m\]' c_git='\[\e[1;35m\]' c_time='\[\e[1;36m\]'
  local c_cmd='\[\e[1;32m\]'
  local arch_icon='' folder_icon='' git_icon=''
  local clock_icon='' term_icon=''
  local uc="$c_user"
  [ "$EUID" -eq 0 ] && uc="$c_root"

  local gitbr=""
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    local branch
    branch=$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
    [ -n "$branch" ] && gitbr=" ${c_git}${git_icon} ${branch}${reset}"
  fi

  PS1="\n${uc}${arch_icon} \u${reset}@${c_host}\h${reset} ${c_dir}${folder_icon} \w${reset}${gitbr} ${c_time}${clock_icon} \t${reset}\n${c_cmd}${term_icon} \\\$ ${reset}"
}

if [[ "${PROMPT_COMMAND:-}" != *_yoga_set_prompt* ]]; then
  PROMPT_COMMAND="_yoga_set_prompt${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
fi
_yoga_set_prompt

# ls -> eza with Nerd Font icons (folder/file/document icons) when available
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto --group-directories-first --color=auto'
  alias ll='eza -lh --icons=auto --group-directories-first --color=auto'
  alias la='eza -lah --icons=auto --group-directories-first --color=auto'
  alias l='eza -1 --icons=auto --group-directories-first --color=auto'
fi

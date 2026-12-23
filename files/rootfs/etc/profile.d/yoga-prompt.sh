# Load yoga-arch fancy prompt for interactive bash login shells.
if [ -n "${BASH_VERSION:-}" ] && [ -r /etc/bash/yoga-prompt.bash ]; then
  . /etc/bash/yoga-prompt.bash
fi

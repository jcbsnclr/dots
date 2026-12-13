ANSI_RED="$(tput setaf 1)"
ANSI_GREEN="$(tput setaf 2)"
ANSI_REGULAR="$(tput sgr0)"

# Set OSC0 for the terminal title.
# Taken from vte.sh
__osc_prompt_command() {
  local pwd
  case "$PWD" in
    "$HOME")   pwd='~' ;;
    "$HOME"/*) pwd="~/${PWD#"$HOME"/}" ;;
    *)         pwd=$PWD ;;
  esac
  printf '\033]0;%s@%s:%s\a' "${USER}" "${HOSTNAME%%.*}" "$pwd"
}

ps1_prompt_colour() {
  [ "$USER" = "root" ] && printf '%s' "$ANSI_RED" || printf '%s' "$ANSI_GREEN"
}

ps1_prompt_char() {
  [ "$USER" = "root" ] && echo "#" || echo "\$"
}

export PS1='\[$(__osc_prompt_command)\]\[$(ps1_prompt_colour)\][\u@\h \w]\[$ANSI_REGULAR\] $(ps1_prompt_char) '

# A tmux server or long-lived shell can keep a dead DBUS_SESSION_BUS_ADDRESS
# after the GUI session restarts. Prefer a live bus that owns the Secret
# Service, otherwise any live session bus, so gpg/pinentry and libsecret
# clients can find KeePassXC again.
if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] && command -v gdbus >/dev/null 2>&1; then
  __dbus_secrets() {
    DBUS_SESSION_BUS_ADDRESS=$1 gdbus call --session \
      --dest org.freedesktop.DBus \
      --object-path /org/freedesktop/DBus \
      --method org.freedesktop.DBus.GetNameOwner org.freedesktop.secrets \
      >/dev/null 2>&1
  }

  __dbus_alive() {
    DBUS_SESSION_BUS_ADDRESS=$1 gdbus call --session \
      --dest org.freedesktop.DBus \
      --object-path /org/freedesktop/DBus \
      --method org.freedesktop.DBus.Peer.Ping \
      >/dev/null 2>&1
  }

  if ! __dbus_secrets "$DBUS_SESSION_BUS_ADDRESS"; then
    __dbus_addr=
    __dbus_candidates=
    if [ -n "${XDG_RUNTIME_DIR:-}" ]; then
      __dbus_candidates="$XDG_RUNTIME_DIR/bus $XDG_RUNTIME_DIR/dbus-*"
    fi
    __dbus_candidates="$__dbus_candidates /tmp/dbus-*"

    for __dbus_sock in $__dbus_candidates; do
      [ -S "$__dbus_sock" ] && [ -O "$__dbus_sock" ] || continue
      __dbus_addr="unix:path=$__dbus_sock"
      __dbus_secrets "$__dbus_addr" && break
      __dbus_addr=
    done

    if [ -z "$__dbus_addr" ] && ! __dbus_alive "$DBUS_SESSION_BUS_ADDRESS"; then
      for __dbus_sock in $__dbus_candidates; do
        [ -S "$__dbus_sock" ] && [ -O "$__dbus_sock" ] || continue
        __dbus_addr="unix:path=$__dbus_sock"
        __dbus_alive "$__dbus_addr" && break
        __dbus_addr=
      done
    fi

    if [ -n "$__dbus_addr" ]; then
      export DBUS_SESSION_BUS_ADDRESS="$__dbus_addr"
    fi
    unset __dbus_addr __dbus_candidates __dbus_sock
  fi
  unset -f __dbus_secrets __dbus_alive
fi

# local sessions prefer the KeePassXC unlock proxy, then the real agent.
# A socket file can outlive its process, so probe it with a bare connect
# (never an agent request: the proxy treats REQUEST_IDENTITIES with no keys
# as "unlock KeePassXC" and would pop the database dialog on every shell).
# ssh sessions keep their forwarded agent and never raise an unlock dialog
# on this machine's screen.
if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -z "${SSH_CONNECTION:-}" ]; then
  _proxy="$XDG_RUNTIME_DIR/keepass-ssh.sock"
  _real="$XDG_RUNTIME_DIR/keepass-ssh-real.sock"

  __sock_listens() {
    [ -S "$1" ] || return 1
    if command -v nc >/dev/null 2>&1 && nc -h 2>&1 | grep -q -- '-U'; then
      nc -U -z -w 1 "$1" >/dev/null 2>&1
    elif command -v python3 >/dev/null 2>&1; then
      python3 -c 'import socket,sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(1)
s.connect(sys.argv[1])' "$1" >/dev/null 2>&1
    else
      # No probe available; trust the socket file.
      return 0
    fi
  }

  if __sock_listens "$_proxy"; then
    export SSH_AUTH_SOCK="$_proxy"
  elif __sock_listens "$_real"; then
    export SSH_AUTH_SOCK="$_real"
  elif [ "${SSH_AUTH_SOCK:-}" = "$_proxy" ] ||
       [ "${SSH_AUTH_SOCK:-}" = "$_real" ]; then
    # inherited from labwc, but the process behind it is gone
    unset SSH_AUTH_SOCK
  fi
  unset _proxy _real
  unset -f __sock_listens
fi

export EDITOR=hx
export BROWSER=firefox

# export GTK_THEME=Adwaita:dark
# export QT_STYLE_OVERRIDE=Adwaita-Dark

export PAGER=less
export MANPAGER=batman

export GRIM_DEFAULT_DIR="$HOME/media/pictures/screenshots"

# power management aliases
alias reboot="loginctl reboot"
alias poweroff="loginctl poweroff"
alias zzz="loginctl hibernate"

# misc
alias monrl="outputs all"

# interactive and verbose aliases
alias cp="cp -iv"
alias rm="rm -iv"
alias mkdir="mkdir -v"
alias mv="mv -iv"
alias dfree="df -h"
alias etree="eza --tree --long ."
alias pg="pgrep"
alias nb="newsboat"
alias chx="chmod +x"
alias chux="chmod u+x"

alias ex="dtrx"
alias fm="pcmanfm-qt"

# package management
alias aup="doas apk upgrade -Ui"
alias add="doas apk add -i"
alias del="doas apk del -i"

if command -v flatpak >/dev/null 2>&1; then
  alias fp-add="doas flatpak install --system"
  alias fp-del="doas flatpak uninstall --system"
  alias fp-upd="doas flatpak update --system"
  alias fp-run="flatpak run"
fi

# navigation
alias aports='cd "$HOME/aports"'
alias src='cd "$HOME/src"'
alias down='cd "$HOME/net/down"'
alias docs='cd "$HOME/docs"'
alias pictures='cd "$HOME/media/pictures"'
alias videos='cd "$HOME/media/videos"'
alias music='cd "$HOME/media/music"'
alias dots='cd "$HOME/dots"'

alias ..="cd .."
alias ..2="cd ../.."
alias ..3="cd ../../.."

# aliases for doas
alias hxas="doas hx"
alias rmas="doas rm -iv"
alias cpas="doas cp -iv"
alias mvas="doas mv -iv"
alias mkdiras="doas mkdir -v"
alias chownas="doas chown"
alias chmodas="doas chmod"
alias chxas="doas chmod +x"
alias chuxas="doas chmod u+x"

# generic aliases
alias lsa="ls -lsah"

# git aliases
alias gbr="git branch"
alias gps="git push"
alias gpl="git pull"
alias gcm="git commit"
alias gst="git status"
alias gdf="git diff"
alias gad="git add"
alias grm="git rm"
alias gck="git checkout"
alias glg="git log"

alias gls="eza --long --git --git-ignore ."
alias gtree="eza --tree --git --git-ignore --long --no-user -a ."

alias mj='make -j$(nproc)'

# service management aliases
alias rc-add="doas rc-update add"
alias rc-del="doas rc-update del"
alias rc-st="rc-status"
alias sv="doas rc-service"

alias urc-add="rc-update add --user"
alias urc-del="rc-update del --user"
alias urc-st="rc-status --user"
alias usv="rc-service --user"

alias vpn-on="mullvad connect"
alias vpn-off="mullvad disconnect"

# launch gui
alias gui="labwc-run"

alias msc="meson compile -C build/"
alias mst="meson test -C build/"
alias mss="meson setup build/"

if command -v jack_oscrolloscope >/dev/null 2>&1; then
  alias os="jack_oscrolloscope -d 0.1 -s -f 100"
fi

alias oracle="opencode"

# only point helix at the local build when it is actually present
if [ -d "$HOME/src/helix/runtime" ]; then
  export HELIX_RUNTIME="$HOME/src/helix/runtime"
fi

alias mvd='mullvad'

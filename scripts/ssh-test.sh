#!/usr/bin/env bash
# A disposable sshd on localhost for the tunnel tests (CONN-05), run as the
# current user with keys made under .local/ssh. Nothing in ~/.ssh is read or
# written: the client is given its own config with `ssh -F`.
# usage: scripts/ssh-test.sh start|stop|status
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOCAL="$ROOT/.local"; DIR="$LOCAL/ssh"; PORT="${SSHTEST_PORT:-54331}"

SSHD="${SSHD:-$(command -v sshd || echo /usr/sbin/sshd)}"
if [ ! -x "$SSHD" ]; then
  SSHD="$LOCAL/sshroot/usr/sbin/sshd"
  if [ ! -x "$SSHD" ]; then
    mkdir -p "$LOCAL/sshdl"
    (cd "$LOCAL/sshdl" && apt-get download openssh-server >/dev/null
     for f in *.deb; do dpkg -x "$f" "$LOCAL/sshroot"; done)
  fi
fi

running() { [ -f "$DIR/sshd.pid" ] && kill -0 "$(cat "$DIR/sshd.pid")" 2>/dev/null; }

case "${1:-start}" in
  start)
    if [ ! -f "$DIR/done" ]; then
      rm -rf "$DIR"; mkdir -p "$DIR"; chmod 700 "$DIR"
      ssh-keygen -q -t ed25519 -N '' -C dbx-test-host -f "$DIR/host_key"
      ssh-keygen -q -t ed25519 -N '' -C dbx-test-user -f "$DIR/user_key"
      cp "$DIR/user_key.pub" "$DIR/authorized_keys"
      echo "[127.0.0.1]:$PORT $(cut -d' ' -f1,2 "$DIR/host_key.pub")" > "$DIR/known_hosts"
      : > "$DIR/no_hosts"
      cat > "$DIR/sshd_config" <<EOF
Port $PORT
ListenAddress 127.0.0.1
HostKey $DIR/host_key
PidFile $DIR/sshd.pid
AuthorizedKeysFile $DIR/authorized_keys
AuthenticationMethods publickey
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
UsePAM no
StrictModes no
AllowTcpForwarding local
PermitOpen 127.0.0.1:* localhost:*
# Names every forwarded connection in the log.
LogLevel DEBUG1
EOF
      # `testbox` is reached directly, `behind` through it (a jump host), and
      # `stranger` is testbox with a host key nobody has seen.
      cat > "$DIR/config" <<EOF
Host testbox behind stranger
  HostName 127.0.0.1
  Port $PORT
  User $(id -un)
Host behind
  ProxyJump testbox
Host stranger
  UserKnownHostsFile $DIR/no_hosts
Host *
  IdentityFile $DIR/user_key
  IdentitiesOnly yes
  IdentityAgent none
  UserKnownHostsFile $DIR/known_hosts
  GlobalKnownHostsFile /dev/null
  StrictHostKeyChecking yes
  UpdateHostKeys no
EOF
      touch "$DIR/done"
    fi
    if ! running; then
      "$SSHD" -f "$DIR/sshd_config" -E "$DIR/sshd.log"
      for _ in $(seq 50); do running && break; sleep 0.1; done
      running || { echo "sshd did not start; see $DIR/sshd.log" >&2; exit 1; }
    fi
    echo "sshd ready on 127.0.0.1:$PORT (ssh -F $DIR/config testbox)" ;;
  stop) if running; then kill "$(cat "$DIR/sshd.pid")"; fi ;;
  status) running && echo running || { echo stopped; exit 3; } ;;
  *) echo "usage: $0 start|stop|status" >&2; exit 2 ;;
esac

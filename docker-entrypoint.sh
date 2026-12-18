#!/bin/sh
set -eu

if [ "$#" -eq 0 ] || [ "${1#-}" != "$1" ]; then
  set -- /usr/bin/lavinmq -b 0.0.0.0 --default-user-only-loopback=false "$@"
fi

if [ "$1" != "/usr/bin/lavinmq" ] && [ "$1" != "lavinmq" ]; then
  exec "$@"
fi

die() {
  echo "docker-entrypoint: $*" >&2
  exit 1
}

GUEST_PASSWORD_HASH='+pHuxkR9fCyrrwXjOD4BP4XbzO3l8LJr8YkThMgJ0yVHFRE+'
data_dir=${LAVINMQ_DATADIR:-/var/lib/lavinmq}

LAVINMQ_DEFAULT_USER=${LAVINMQ_DEFAULT_USER:-admin}
export LAVINMQ_DEFAULT_USER

if [ -n "${LAVINMQ_DEFAULT_PASS_FILE:-}" ]; then
  [ -z "${LAVINMQ_DEFAULT_PASS:-}" ] || die "set LAVINMQ_DEFAULT_PASS or LAVINMQ_DEFAULT_PASS_FILE, not both"
  [ -r "$LAVINMQ_DEFAULT_PASS_FILE" ] || die "cannot read $LAVINMQ_DEFAULT_PASS_FILE"
  LAVINMQ_DEFAULT_PASS=$(cat "$LAVINMQ_DEFAULT_PASS_FILE")
  [ -n "$LAVINMQ_DEFAULT_PASS" ] || die "$LAVINMQ_DEFAULT_PASS_FILE is empty"
fi

[ "${LAVINMQ_DEFAULT_PASS:-}" != "guest" ] || die "refusing to use 'guest' as the default password"
[ "${LAVINMQ_DEFAULT_PASSWORD:-}" != "$GUEST_PASSWORD_HASH" ] || die "refusing to use the guest password hash"

if [ -z "${LAVINMQ_DEFAULT_PASS:-}" ] && [ -z "${LAVINMQ_DEFAULT_PASSWORD:-}" ] && [ ! -f "$data_dir/users.json" ]; then
  LAVINMQ_DEFAULT_PASS=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)
  [ "${#LAVINMQ_DEFAULT_PASS}" -eq 32 ] || die "failed to generate a password"
  mkdir -p "$data_dir"
  (umask 077 && printf '%s\n' "$LAVINMQ_DEFAULT_PASS" >"$data_dir/default_password")
  echo "docker-entrypoint: generated password for user '$LAVINMQ_DEFAULT_USER': $LAVINMQ_DEFAULT_PASS" >&2
  echo "docker-entrypoint: also saved to $data_dir/default_password" >&2
fi

if [ -n "${LAVINMQ_DEFAULT_PASS:-}" ]; then
  LAVINMQ_DEFAULT_PASSWORD=$(/usr/bin/lavinmqctl hash_password "$LAVINMQ_DEFAULT_PASS")
  export LAVINMQ_DEFAULT_PASSWORD
fi
unset LAVINMQ_DEFAULT_PASS

if [ -z "${LAVINMQ_DEFAULT_VHOST:-}" ] || [ "$LAVINMQ_DEFAULT_VHOST" = "/" ]; then
  exec "$@"
fi

lavinmq_pid=""

cleanup() {
  trap - EXIT INT TERM
  if [ -n "$lavinmq_pid" ]; then
    kill -TERM "$lavinmq_pid" 2>/dev/null || true
    wait "$lavinmq_pid" 2>/dev/null || true
  fi
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

"$@" &
lavinmq_pid=$!

until /usr/bin/lavinmqctl status >/dev/null 2>&1; do
  if ! kill -0 "$lavinmq_pid" 2>/dev/null; then
    wait "$lavinmq_pid" 2>/dev/null || true
    exit 1
  fi
  sleep 1
done

/usr/bin/lavinmqctl add_vhost "$LAVINMQ_DEFAULT_VHOST"
/usr/bin/lavinmqctl --vhost "$LAVINMQ_DEFAULT_VHOST" set_permissions \
  "$LAVINMQ_DEFAULT_USER" '.*' '.*' '.*'

status=0
wait "$lavinmq_pid" || status=$?
cleanup
exit "$status"

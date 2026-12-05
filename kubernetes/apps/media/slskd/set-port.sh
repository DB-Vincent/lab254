#!/bin/sh
# Called by gluetun's VPN_PORT_FORWARDING_UP_COMMAND once PIA has handed us a
# forwarded port. Point slskd's Soulseek listener at that port so peers can
# reach us directly (search responses, browsing, transfers).
#
# slskd supports changing soulseek.listenPort at runtime via the options API;
# the Soulseek server is updated automatically and no reconnect is needed.
#
# Usage: set-port.sh [forwarded-port]
# With no argument, reads the port gluetun wrote to its status file.
# shellcheck shell=sh
set -eu

status_file="${VPN_PORT_FORWARDING_STATUS_FILE:-/tmp/gluetun/forwarded_port}"

if [ -n "${1:-}" ]; then
  port="$1"
elif [ -r "$status_file" ]; then
  port="$(tr -d '[:space:]' < "$status_file")"
else
  echo "set-port: no forwarded port argument and ${status_file} is unreadable" >&2
  exit 1
fi

if [ -z "$port" ]; then
  echo "set-port: forwarded port is empty" >&2
  exit 1
fi

: "${SLSKD_API_KEY:?SLSKD_API_KEY is not set}"
endpoint="http://127.0.0.1:5030/api/v0/options"

echo "set-port: asking slskd to listen on port ${port}"

attempt=1
while [ "$attempt" -le 60 ]; do
  if wget -q -O /dev/null \
      --header="Content-Type: application/json" \
      --header="X-API-Key: ${SLSKD_API_KEY}" \
      --method=PATCH \
      --body-data="{\"soulseek\":{\"listenPort\":${port}}}" \
      "${endpoint}"; then
    echo "set-port: slskd listen port is now ${port}"
    exit 0
  fi
  echo "set-port: attempt ${attempt} failed (slskd not ready yet?)" >&2
  attempt=$((attempt + 1))
  sleep 2
done

echo "set-port: giving up after ${attempt} attempts" >&2
exit 1

#!/bin/bash
# shellcheck source=scripts/functions.sh
source "/home/steam/server/functions.sh"

MODS_DIR="/home/steam/server-files/ConanSandbox/Mods"

rcon_command() {
  rcon --address "127.0.0.1:${RCON_PORT}" --password "${RCON_PASSWORD}" "$1"
}

mods_have_updates() {
  for MOD_ID in ${MODS//,/ }; do
    LATEST=$(get_mod_time_updated "$MOD_ID")
    INSTALLED=$(cat "$MODS_DIR/$MOD_ID/.updated")
    if [ -n "$LATEST" ] && [ "$LATEST" != "$INSTALLED" ]; then
      return 0
    fi
  done
  return 1
}

server_is_empty() {
  PLAYERS=$(rcon_command "listplayers") || return 1
  ! echo "$PLAYERS" | grep -qE '^ *[0-9]+ *\|'
}

restart_server() {
  LogAction "Restarting server: $1"
  shutdown_server
  exit 0
}

while true; do
  sleep 600

  if [ "${MOD_UPDATE_RESTART}" = "true" ] && mods_have_updates; then
    for MINUTES in $(seq "${RESTART_WARNING_MINUTES}" -1 1); do
      rcon_command "broadcast Server restarting in $MINUTES minute(s) for a mod update"
      sleep 60
    done
    restart_server "mod update"
  fi

  if [ "${RESTART_INTERVAL_HOURS}" -gt 0 ] && [ "$SECONDS" -ge $((RESTART_INTERVAL_HOURS * 3600)) ] && server_is_empty; then
    restart_server "scheduled restart"
  fi
done

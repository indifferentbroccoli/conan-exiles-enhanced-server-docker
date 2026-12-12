#!/bin/bash

#================
# Log Definitions
#================
export LINE='\n'
export RESET='\033[0m'
export WhiteText='\033[0;37m'

# Bold
export RedBoldText='\033[1;31m'
export GreenBoldText='\033[1;32m'
export YellowBoldText='\033[1;33m'
export CyanBoldText='\033[1;36m'
#================
# End Log Definitions
#================

LogInfo() {
  Log "$1" "$WhiteText"
}
LogWarn() {
  Log "$1" "$YellowBoldText"
}
LogError() {
  Log "$1" "$RedBoldText"
}
LogSuccess() {
  Log "$1" "$GreenBoldText"
}
LogAction() {
  Log "$1" "$CyanBoldText" "====" "===="
}
Log() {
  local message="$1"
  local color="$2"
  local prefix="$3"
  local suffix="$4"
  printf "$color%s$RESET$LINE" "$prefix$message$suffix"
}

set_ini_value() {
  crudini --set "$1" "$2" "$3" "$4"
}

install() {
  LogInfo "Installing Conan Exiles Enhanced Dedicated Server"

  local os="linux"
  if [ "${WINE}" = "true" ]; then
    os="windows"
  fi

  /depotdownloader/DepotDownloader \
    -app 443030 \
    -os "$os" \
    -cellid 0 \
    -dir /home/steam/server-files \
    -validate

  LogSuccess "Server install complete"
}

get_mod_time_updated() {
  curl -s -d "itemcount=1&publishedfileids[0]=$1" \
    https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/ \
    | grep -o '"time_updated":[0-9]*' | cut -d: -f2
}

# Attempt to shutdown the server gracefully
# Returns 0 if it is shutdown
# Returns 1 if it is not able to be shutdown
shutdown_server() {
  local return_val=0
  LogAction "Attempting graceful server shutdown"

  local pid
  pid=$(pgrep -f "ConanSandboxServer-(Linux|Win64)-Shipping")

  if [ -n "$pid" ]; then
    kill -SIGTERM "$pid"

    local count=0
    while [ $count -lt 30 ] && kill -0 "$pid" 2>/dev/null; do
      sleep 1
      count=$((count + 1))
    done

    if kill -0 "$pid" 2>/dev/null; then
      LogWarn "Server did not shutdown gracefully, forcing shutdown"
      return_val=1
    else
      LogSuccess "Server shutdown gracefully"
    fi
  else
    LogWarn "Server process not found"
    return_val=1
  fi

  return "$return_val"
}

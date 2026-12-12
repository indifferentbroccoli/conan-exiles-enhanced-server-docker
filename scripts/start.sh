#!/bin/bash
# shellcheck source=scripts/functions.sh
source "/home/steam/server/functions.sh"

SERVER_FILES="/home/steam/server-files"

cd "$SERVER_FILES" || exit

LogAction "Starting Conan Exiles Enhanced Dedicated Server"

PORT="${PORT:-7777}"
QUERY_PORT="${QUERY_PORT:-27015}"
RCON_PORT="${RCON_PORT:-25575}"
MAX_PLAYERS="${MAX_PLAYERS:-40}"
SERVER_NAME="${SERVER_NAME:-Conan Exiles Enhanced Server}"
SERVER_PASSWORD="${SERVER_PASSWORD:-}"
RCON_PASSWORD="${RCON_PASSWORD:-}"

ADMIN_PASSWORD="${ADMIN_PASSWORD:-}"
MODS="${MODS:-}"
MAP="${MAP:-/Game/Maps/ConanSandbox/ConanSandbox}"

STEAM_APP_ID=440900
export SteamAppId="$STEAM_APP_ID"
export SteamGameId="$STEAM_APP_ID"
echo "$STEAM_APP_ID" > "$SERVER_FILES/steam_appid.txt"
mkdir -p "$SERVER_FILES/ConanSandbox/Binaries/Linux"
echo "$STEAM_APP_ID" > "$SERVER_FILES/ConanSandbox/Binaries/Linux/steam_appid.txt"

mkdir -p /home/steam/.steam/sdk64
ln -sf "$SERVER_FILES/linux64/steamclient.so" /home/steam/.steam/sdk64/steamclient.so

LINUX_CONFIG="$SERVER_FILES/ConanSandbox/Saved/Config/LinuxServer"
WINDOWS_CONFIG="$SERVER_FILES/ConanSandbox/Saved/Config/WindowsServer"
mkdir -p "$LINUX_CONFIG" "$WINDOWS_CONFIG"
cp -u -p "$LINUX_CONFIG"/*.ini "$WINDOWS_CONFIG"/ 2>/dev/null
cp -u -p "$WINDOWS_CONFIG"/*.ini "$LINUX_CONFIG"/ 2>/dev/null

if [ "${WINE}" = "true" ]; then
    CONFIG_DIR="$WINDOWS_CONFIG"
else
    CONFIG_DIR="$LINUX_CONFIG"
fi

cat > "$CONFIG_DIR/Game.ini" << EOF
[RconPlugin]
RconEnabled=1
RconPassword=${RCON_PASSWORD}
RconPort=${RCON_PORT}
EOF

if [ -n "${ADMIN_PASSWORD}" ]; then
    set_ini_value "$CONFIG_DIR/ServerSettings.ini" "ServerSettings" "AdminPassword" "${ADMIN_PASSWORD}"
fi

if [ -n "${MODS}" ]; then
    LogAction "Installing mods"
    MODS_DIR="$SERVER_FILES/ConanSandbox/Mods"
    mkdir -p "$MODS_DIR"
    : > "$MODS_DIR/modlist.txt"
    IFS=',' read -ra MOD_IDS <<< "${MODS}"
    for MOD_ID in "${MOD_IDS[@]}"; do
        MOD_ID="${MOD_ID// /}"
        UPDATED=$(get_mod_time_updated "$MOD_ID")
        if [ -n "$UPDATED" ] && [ "$UPDATED" = "$(cat "$MODS_DIR/$MOD_ID/.updated" 2>/dev/null)" ]; then
            LogInfo "Mod $MOD_ID is up to date."
        else
            LogInfo "Downloading mod $MOD_ID..."
            /depotdownloader/DepotDownloader -app 440900 -pubfile "$MOD_ID" -dir "$MODS_DIR/$MOD_ID" -validate > /dev/null 2>&1 \
                && echo "$UPDATED" > "$MODS_DIR/$MOD_ID/.updated" \
                && LogInfo "Mod $MOD_ID installed."
        fi
        find "$MODS_DIR/$MOD_ID" -name "*.pak" | while IFS= read -r PAK_FILE; do
            echo "*${MOD_ID}\\$(basename "$PAK_FILE")" >> "$MODS_DIR/modlist.txt"
        done
    done
fi

if [ "${WINE}" = "true" ]; then
    EXEC="$SERVER_FILES/ConanSandbox/Binaries/Win64/ConanSandboxServer-Win64-Shipping.exe"
else
    EXEC="$SERVER_FILES/ConanSandboxServer.sh"
fi

if [ ! -f "$EXEC" ]; then
    LogError "Could not find server executable at: $EXEC"
    exit 1
fi

LogInfo "Server starting on port ${PORT}, query port ${QUERY_PORT}, map ${MAP}"

ARGS=(
    "${MAP}"
    "-port=${PORT}"
    "-queryport=${QUERY_PORT}"
    "-MaxPlayers=${MAX_PLAYERS}"
    "-ServerName=${SERVER_NAME}"
    -server
    -log
)

if [ -n "${SERVER_PASSWORD}" ]; then
    ARGS+=("-ServerPassword=${SERVER_PASSWORD}")
fi

/home/steam/server/watchdog.sh &

if [ "${WINE}" = "true" ]; then
    export WINEPREFIX=/home/steam/.wine WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml=" DISPLAY=:99
    Xvfb :99 &
    exec wine "$EXEC" "${ARGS[@]}"
fi

chmod +x "$EXEC"
exec "$EXEC" "${ARGS[@]}"

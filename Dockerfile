# BUILD THE SERVER IMAGE
FROM --platform=linux/amd64 debian:bookworm-slim

ARG WINE=false

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    unzip \
    procps \
    libicu-dev \
    libssl3 \
    libcurl4 \
    gettext-base \
    crudini \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Install .NET 8 runtime (required for DepotDownloader)
RUN curl -sL https://dot.net/v1/dotnet-install.sh -o /tmp/dotnet-install.sh && \
    chmod +x /tmp/dotnet-install.sh && \
    /tmp/dotnet-install.sh --channel 8.0 --runtime dotnet --install-dir /usr/share/dotnet && \
    ln -s /usr/share/dotnet/dotnet /usr/bin/dotnet && \
    rm /tmp/dotnet-install.sh

RUN if [ "$WINE" = "true" ]; then \
    dpkg --add-architecture i386 && \
    apt-get update && apt-get install -y --no-install-recommends gnupg xvfb && \
    curl -fsSL https://dl.winehq.org/wine-builds/winehq.key | gpg --dearmor -o /usr/share/keyrings/winehq-archive.key && \
    echo "deb [arch=amd64,i386 signed-by=/usr/share/keyrings/winehq-archive.key] https://dl.winehq.org/wine-builds/debian/ bookworm main" \
        > /etc/apt/sources.list.d/winehq.list && \
    apt-get update && apt-get install -y --install-recommends winehq-stable && \
    apt-get clean && rm -rf /var/lib/apt/lists/* && \
    mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix; \
    fi

# Download rcon-cli
ARG RCON_CLI_VERSION=0.10.3
RUN curl -sL \
    "https://github.com/gorcon/rcon-cli/releases/download/v${RCON_CLI_VERSION}/rcon-${RCON_CLI_VERSION}-amd64_linux.tar.gz" \
    | tar -xz --strip-components=1 -C /usr/local/bin "rcon-${RCON_CLI_VERSION}-amd64_linux/rcon"

# Download DepotDownloader
ARG DEPOT_DOWNLOADER_VERSION=3.4.0
RUN curl -sL \
    "https://github.com/SteamRE/DepotDownloader/releases/download/DepotDownloader_${DEPOT_DOWNLOADER_VERSION}/DepotDownloader-linux-x64.zip" \
    -o /tmp/dd.zip && \
    mkdir -p /depotdownloader && \
    unzip /tmp/dd.zip -d /depotdownloader && \
    chmod +x /depotdownloader/DepotDownloader && \
    rm /tmp/dd.zip

RUN useradd -m -s /bin/bash steam

ENV HOME=/home/steam \
    WINE=${WINE} \
    PORT=7777 \
    QUERY_PORT=27015 \
    RCON_PORT=25575 \
    UPDATE_ON_START=true \
    MAX_PLAYERS=40 \
    SERVER_NAME="Conan Exiles Enhanced Server" \
    SERVER_PASSWORD="" \
    RCON_PASSWORD="" \
    ADMIN_PASSWORD="" \
    MODS="" \
    MAP="/Game/Maps/ConanSandbox/ConanSandbox" \
    MOD_UPDATE_RESTART=false \
    RESTART_WARNING_MINUTES=5 \
    RESTART_INTERVAL_HOURS=0

COPY ./scripts /home/steam/server/

COPY branding /branding

RUN mkdir -p /home/steam/server-files && \
    chmod +x /home/steam/server/*.sh

WORKDIR /home/steam/server

HEALTHCHECK --start-period=5m \
            CMD pgrep -f "ConanSandboxServer-(Linux|Win64)-Shipping" > /dev/null || exit 1

ENTRYPOINT ["/home/steam/server/init.sh"]

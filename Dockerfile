# Nimbus :: custom liquid-glass cloud desktop
# base: linuxserver webtop (fedora + KDE Plasma, ships kasmVNC on :3000)
FROM lscr.io/linuxserver/webtop:fedora-kde

LABEL maintainer="nimbus"
LABEL org.opencontainers.image.title="Nimbus"
LABEL org.opencontainers.image.description="Liquid-glass cloud desktop streamed in the browser via kasmVNC."

ENV TITLE="Nimbus"
ENV NIMBUS_HOME=/config
ENV NIMBUS_SHARE=/opt/nimbus

# ---------- system deps ----------
# - ImageMagick: procedural wallpaper generation
# - flatpak: for Vinegar/Sober (Roblox) + Firefox etc.
# - git/curl/unzip/wget: theme installers
# - xdg-user-dirs: KDE wants these to place Desktop/Pictures correctly
# - kde-settings + plasma-workspace bits are already in the base image
RUN set -eux; \
    dnf install -y --setopt=install_weak_deps=False \
        ImageMagick \
        flatpak \
        xdg-user-dirs \
        xdg-desktop-portal \
        xdg-desktop-portal-kde \
        git \
        curl \
        wget \
        unzip \
        jq \
        sassc \
        glib2-devel \
        gtk-murrine-engine \
        gnome-themes-extra \
        papirus-icon-theme \
    ; \
    dnf clean all; \
    rm -rf /var/cache/dnf /tmp/* /var/tmp/*

# ---------- flathub ----------
# Registering the remote at build time means first-boot just does `flatpak install`.
RUN flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true

# ---------- WhiteSur + Sweet themes (baked into the image) ----------
# Pulled once at build; the init script symlinks them into /config on boot.
RUN set -eux; \
    mkdir -p ${NIMBUS_SHARE}/themes; \
    git clone --depth=1 https://github.com/vinceliuice/WhiteSur-kde.git /tmp/WhiteSur-kde; \
    git clone --depth=1 https://github.com/vinceliuice/WhiteSur-icon-theme.git /tmp/WhiteSur-icons; \
    git clone --depth=1 https://github.com/EliverLara/Sweet.git /tmp/Sweet-kde; \
    mkdir -p /usr/share/plasma/look-and-feel /usr/share/aurorae/themes /usr/share/color-schemes /usr/share/Kvantum /usr/share/icons; \
    cd /tmp/WhiteSur-kde && ./install.sh -d /usr/share || true; \
    cd /tmp/WhiteSur-icons && ./install.sh -d /usr/share/icons || true; \
    cp -r /tmp/Sweet-kde/* /usr/share/ 2>/dev/null || true; \
    rm -rf /tmp/WhiteSur-kde /tmp/WhiteSur-icons /tmp/Sweet-kde

# ---------- nimbus payload ----------
COPY root/ /

RUN chmod +x \
    /opt/nimbus/bin/generate-wallpaper.sh \
    /opt/nimbus/bin/apply-theme.sh \
    /custom-cont-init.d/10-nimbus-init.sh

# kasmVNC already listens on 3000 (HTTP) / 3001 (HTTPS) in the base image.
EXPOSE 3000 3001

# inherit the base ENTRYPOINT/CMD (s6-overlay) — nothing to override

FROM lscr.io/linuxserver/webtop:debian-xfce@sha256:a7c5bbc1e58740703f8cd317eaa3a2b019d611f9c99520c7928752a36ec48531 AS apps
LABEL org.opencontainers.image.title="cage" org.opencontainers.image.description="Private XFCE desktop"
SHELL ["/bin/bash", "-eo", "pipefail", "-c"]
COPY install-packages /opt/cage/install-packages
RUN --mount=type=cache,target=/var/cache/apt/archives,sharing=locked bash /opt/cage/install-packages

FROM apps AS desktop
COPY assets/ /opt/cage/assets/
COPY --chmod=755 desktop-init /custom-cont-init.d/50-cage
COPY --chmod=755 launch session-init /opt/cage/
COPY client.js gtk.css /opt/cage/
COPY managed.json /etc/opt/chrome/policies/managed/cage.json
COPY managed.json /etc/chromium/policies/managed/cage.json
RUN chmod 0755 /opt/cage/assets && chmod 0644 /opt/cage/assets/* /opt/cage/client.js /opt/cage/gtk.css && \
    chmod 0644 /etc/{opt/chrome,chromium}/policies/managed/cage.json && \
    cp -a /usr/share/selkies/web /opt/cage/web && \
    cd /opt/cage/web && cp ../assets/icon*.png ../assets/favicon.ico ../client.js . && \
    sed -i -E 's!<title>[^<]*</title>!<title>cage</title><script src="client.js"></script>!' index.html && \
    grep -q 'client.js' index.html && \
    jq '.name="cage" | .short_name="cage" | .theme_color="#24151f" | .background_color="#120f18" | .icons+=[{"src":"icon.png","sizes":"192x192","type":"image/png"}]' /usr/share/selkies/web/manifest.json > manifest.json && \
    ln -s /opt/cage/launch /usr/local/bin/cage-browser && \
    install -d -o abc -g abc /workspace/{Desktop,Downloads,shared,code} /skills
ENV BROWSER=/usr/local/bin/cage-browser

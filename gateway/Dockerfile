FROM ghcr.io/sagernet/sing-box@sha256:b9ae4fd0fc4fee5ee15d660ee6f7d9d1fa9865a18ce6012377e62e39482ce3fa
RUN apk add --no-cache jq
COPY --chmod=755 guard connect /opt/cage/
COPY policy.json /opt/cage/
ENTRYPOINT ["/opt/cage/guard"]

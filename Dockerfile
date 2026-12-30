# The Arpanet Zoo (https://github.com/aap/arpanet-zoo) in one container.
# Simulators are compiled here; the hosts' disks are downloaded on first start.
FROM debian:trixie-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl gcc g++ git iproute2 less libc6-dev libpcre2-dev \
        libpng-dev libuv1-dev make openssh-server perl pkg-config procps python3 rsync \
        telnet tmux tzdata unzip xz-utils zlib1g-dev \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 1000 --shell /bin/bash --password '*' zoo \
    && rm -f /etc/ssh/ssh_host_* \
    && install -d -o zoo -g zoo /opt/arpanet-zoo /data /opt/seed

ENV LANG=C.UTF-8 \
    ARPA_RUN=/data \
    ARPA_LINKS=/data/config/links.local.json \
    PATH=/opt/arpanet-zoo:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

USER zoo
WORKDIR /opt/arpanet-zoo

# Upstream commit; to upgrade, change it (or pass --build-arg) and rebuild.
ARG ZOO_REF=815faf599408d18f0537c88c264e0b21e38f895c
COPY patches /tmp/patches
RUN git init -q . \
    && git fetch -q --depth 1 https://github.com/aap/arpanet-zoo "$ZOO_REF" \
    && git checkout -q --detach FETCH_HEAD \
    && git apply /tmp/patches/*.patch \
    && ln -s /data/config/network.local.json network.local.json \
    && ln -s /data run \
    && ln -s /opt/arpanet-zoo ~/arpanet-zoo

# Built at /data, where it will run (paths get compiled in), then set aside:
# at run time /data is a volume, which the entrypoint fills from /opt/seed.
# arpa build carries on without DPS8M if that fails, so check the programs.
RUN ./arpa build \
    && ./arpa build --check \
    && for p in ka10-simh/BIN/pdp10-ka ka10-simh/BIN/pdp10-kl open-simh/BIN/h316 \
                open-simh/BIN/pdp11 linux-ncp/src/ncpd; do \
           test -x "/data/ext/$p" || { echo "not built: $p" >&2; exit 1; }; \
       done \
    && find /data/ext/dps8m -name dps8 -type f -perm -u+x | grep -q . \
    && mv /data/ext /opt/seed/ext \
    && find /data -mindepth 1 -delete \
    && echo "$(date -u +%Y%m%dT%H%M%SZ)-$ZOO_REF" > /opt/seed/id

COPY --chmod=755 entrypoint.sh healthcheck.py /usr/local/bin/

EXPOSE 18000 2022
HEALTHCHECK --interval=60s --timeout=10s --start-period=20m --retries=3 \
    CMD ["python3", "-I", "/usr/local/bin/healthcheck.py"]
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

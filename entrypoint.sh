#!/bin/bash
# Fill the volume, fetch missing disks, bring the network up, serve the web
# page. On SIGTERM halt every system properly: a killed ITS or TENEX can
# leave its disk packs inconsistent.
set -u
log() { echo "$(date '+%F %T') zoo: $*"; }

web=
job=
stopping=
shutdown() {
    [ -n "$stopping" ] && return
    stopping=1
    # A start or download still in progress must not race with the halt.
    if [ -n "$job" ] && kill -TERM "$job" 2>/dev/null; then
        wait "$job" 2>/dev/null
    fi
    log "halting all systems (can take a few minutes)"
    arpa down all || log "arpa down reported a problem, see above"
    [ -n "$web" ] && kill "$web" 2>/dev/null
    log "stopped"
    exit 0
}
trap shutdown TERM INT

# Run in the background and wait, so that a signal is handled at once.
run() {
    local rc
    "$@" &
    job=$!
    wait "$job"; rc=$?
    job=
    return "$rc"
}

mkdir -p /data/config || { log "/data is not writable by uid $(id -u)"; exit 1; }

# New volume or new image: copy the programs. Nothing is deleted, because the
# TENEX disk packs live inside this tree.
if ! cmp -s /opt/seed/id /data/seed-id; then
    log "copying simulators into the volume"
    run rsync -a /opt/seed/ext/ /data/ext/ || { log "copy failed"; exit 1; }
    cp /opt/seed/id /data/seed-id
fi

# ILLINOIS's disk gets the generated host table written onto it, so that must
# exist before the first fetch.
run arpa gen || log "arpa gen reported a problem, see above"

log "fetching disk images that are not installed yet (about 300 MB the first time)"
run arpa images fetch || log "some images are missing; restart the container to try again"

if [ "${ZOO_AUTOSTART:-1}" = 1 ]; then
    log "starting the network"
    run arpa up all || log "some nodes did not start, see above"
fi

# For the PiDP connection scripts (compose.pidp.yaml): key-only ssh as the
# unprivileged user zoo. Its sessions need this container's settings.
if [ "${ZOO_SSH:-0}" = 1 ]; then
    dir=/data/config/ssh
    mkdir -p -m 700 "$dir"
    [ -f "$dir/host_ed25519" ] || ssh-keygen -q -t ed25519 -N '' -f "$dir/host_ed25519"
    cat > "$dir/sshd_config" <<EOF
Port 2022
HostKey $dir/host_ed25519
PidFile none
AuthorizedKeysFile /keys/authorized_keys
# /keys is a read-only mount, so its owner on the host does not matter
StrictModes no
AuthenticationMethods publickey
PasswordAuthentication no
KbdInteractiveAuthentication no
UsePAM no
AllowUsers zoo
DisableForwarding yes
Subsystem sftp internal-sftp
SetEnv ARPA_RUN=$ARPA_RUN ARPA_LINKS=$ARPA_LINKS ARPA_IMP_ADDRESS=${ARPA_IMP_ADDRESS:-} TZ=${TZ:-UTC} LANG=$LANG PATH=$PATH
EOF
    log "starting sshd on port 2022"
    /usr/sbin/sshd -D -e -f "$dir/sshd_config" &
fi

arpa web --bind 0.0.0.0 --port 18000 &
web=$!
wait "$web"
rc=$?
log "web server ended ($rc)"
arpa down all
exit 1

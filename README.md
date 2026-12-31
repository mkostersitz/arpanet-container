# arpanet-container

[Run your own Arpanet](https://obsolescence.dev/arpanet_run.html) in Docker:
the [Arpanet Zoo](https://github.com/aap/arpanet-zoo) by aap, with systems from
Oscar Vermeulen's reconstruction. Simulated IMPs carry ITS, TENEX, TOPS-20,
WAITS, Multics, Unix V6 and more, with a control room in the browser.

## Run

    cp .env.example .env          # set BIND_IP to the server's LAN address
    docker compose up -d --build
    docker compose logs -f        # the first start downloads about 300 MB of disks

Then open `http://BIND_IP:18000/`.

**There is no password.** Anyone who can reach the port can type on the
consoles and halt machines. Do not forward it to the internet.

## Use

    docker compose exec arpanet arpa status
    docker compose exec arpanet arpa telnet mit-ai        # ^] leaves
    docker compose exec arpanet arpa telnet bbn-tenex     # LOGIN GUEST SECRET 1
    docker compose exec arpanet arpa telnet illinois      # guest / guest
    docker compose exec arpanet arpa profiles             # other layouts

`compose.yaml` has commented-out ports for the hosts' terminal lines.

## Stop

    docker compose stop

This halts every system properly before the container exits. Do not use
`docker kill`: a killed ITS can damage its disks. Run it before rebooting the
server too, because systemd gives Docker only 90 seconds by default.

## Data and upgrades

Disks, logs and settings are in the `data` volume; `docker compose down -v`
deletes them. Local overrides go in `/data/config/network.local.json`.

To upgrade, change `ZOO_REF` in the `Dockerfile` to a newer upstream commit and
run `docker compose up -d --build`. Programs are replaced, disks are kept.

## Real machines: PiDP-10 and PiDP-11

A PiDP can take the place of one of the simulated hosts. Its connection script
logs in to the zoo by ssh, and its simulator then talks UDP to the IMP. Both are
off by default. To turn them on:

1. In `.env`, set `BIND_IP` to the server's LAN address and uncomment
   `COMPOSE_FILE`.
2. Put each Pi's public key, one per line, in `keys/authorized_keys`. Changes
   take effect at once. A key gives full control of the container.
3. `docker compose up -d`

On each Pi, give it a fixed IP address, then create a key
(`ssh-keygen -t ed25519`) and add this to `~/.ssh/config`:

    Host zoo
        HostName 192.168.1.10
        Port 2022
        User zoo

Check that `ssh zoo arpa status` works without a password. Then run
`pidp10-2-zoo.sh mit-ai` or `pidp11-2-zoo.sh illinois`: the ssh login is `zoo`
and the directory is the default. `--undo` gives the host back to the zoo.

Published UDP ports cover the hosts those scripts support in the default
profile. Another profile may use other ports: see `arpa list`.

`patches/` has two small changes to the zoo that this needs.

## Not covered

Joining somebody else's zoo, or splitting one zoo over several machines.

## Licence

The files in this repository are under the [MIT licence](LICENSE). It does not
cover the Arpanet Zoo, the simulators or the historic systems and disk images,
which the build and the first start download from their own sources, nor the
lines of zoo code quoted in `patches/`.

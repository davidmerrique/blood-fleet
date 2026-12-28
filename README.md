# BloodFleet

BloodFleet is a Docker Compose stack manager written in [Blood](https://blood-lang.org/). It reads Compose projects from disk, compares running images with registry digests and shows container health, resource use and logs in a read-only dashboard.

The native executable runs the gateway, outbound collectors and CLI. The dashboard uses [blood-web](https://github.com/anomalyco/blood-web) for server rendering and WebAssembly for interaction. The browser runtime and WebAuthn bridge use JavaScript. Passkey verification uses OpenSSL.

![Read-only overview of synthetic Compose stacks](docs/dashboard.png)

## Try it locally

Use Blood 0.0.25, Clang and LLD with `wasm-ld` on the path. The quick start creates a temporary workspace and starts the read-only development observer on loopback. An empty workspace shows an empty dashboard. Open [the local observer](http://127.0.0.1:18781) and press Ctrl+C in the terminal to stop it.

```sh
blood pkg fetch
blood check --frozen
blood lint --frozen
blood test --frozen
sh build.sh

work=$(mktemp -d)
BLOOD_FLEET_AGENT_TOKEN=$(openssl rand -hex 32) ./blood-fleet observe \
  --repo "$work" --db "$work/trial.db" --port 18781
```

Run `./blood-fleet verify` in a second terminal to check the observer's assets, health and access restrictions. The development observer has no interactive login. Keep it on loopback. Use `gateway` for authenticated access.

## Dashboard

All screenshots use synthetic data. Select a host, search by stack or image, or expand a row to see individual services. Logs are fetched on demand and can contain sensitive data.

![Service details and resource history](docs/stack.png)

The Updates tab shows the running and upstream digests, the last successful check and whether a stack is eligible for nightly updates. A pending or failed lookup leaves the result unknown.

![Image comparison with example registry data](docs/updates.png)

<details>
<summary>Release notes, mobile layout and sign-in</summary>

![Release notes for a sample documentation service](docs/releases-modal.png)

<img src="docs/mobile.png" width="390" alt="Mobile overview with host filters">

![Passkey sign-in](docs/signin.png)
</details>

## Layout and CLI

This version uses a fixed reference topology of one primary node and three workers. The example inventory and mount policy are intentionally opinionated. Review `model.blood` and the deployment templates before using them on another layout.

| Node | Project directory in the Git checkout | Required mount |
| --- | --- | --- |
| `primary` | `stacks/` | `/mnt/shared` |
| `worker-a` | `stacks-worker-a/` | None |
| `worker-b` | `stacks-worker-b/` | None |
| `worker-c` | `stacks-worker-c/` | `/mnt/archive` |

Each project has its own directory with a Compose file. The primary defaults to `/srv/compose`. The worker collectors read `/opt/stacks/agents` and `/opt/stacks/<node>`. Their project names must match their directories.

```sh
./blood-fleet status --repo /srv/compose
./blood-fleet lint --repo /srv/compose
./blood-fleet check --repo /srv/compose --host primary
./blood-fleet update --repo /srv/compose --host primary --stack docs
./blood-fleet history --host primary
```

The CLI defaults to observation. Start, stop and restart require `BLOOD_FLEET_MODE=operate` or `manage` plus `--apply`. Sync, update and rollback require `manage` plus `--apply`. Updates record image digests in the SQLite journal before changing a project. Rolling back an image cannot undo a database migration. Maintain separate backups of application data.

## Deploy the observer

The optional Linux systemd and Ansible examples target x86-64, Docker Compose v2 and a Proxmox host with `pct`. The gateway runs as an unprivileged user. Each collector needs Docker access and its own credential. The observer installer leaves the management and update timers disabled.

1. Build on Linux with `sh build.sh && sh deploy/package.sh` or cross-build on macOS with Homebrew LLVM, LLD and uv using `sh deploy/cross-linux.sh`. Verify the archive against a trusted checksum and extract it into a separate directory.
2. Create an Ansible inventory **outside this repository** with SSH aliases `primary` and `hypervisor`. Set `worker_a_id`, `worker_b_id`, `worker_c_id` and `blood_fleet_domain` in private inventory variables. Use distinct numeric guest IDs and a lowercase HTTPS hostname without a scheme, port or path. The service hostnames must match the node names above. The trial also checks the hypervisor hostname.
3. Configure a local reverse proxy on the primary to terminate HTTPS for that hostname and forward to `127.0.0.1:18780`. Preserve the Host header, limit request bodies to 2 MB and restrict access to your trusted network. Workers need outbound HTTPS access to the gateway. The dashboard and collectors share the hostname installed in `/etc/blood-fleet-domain`. The `BLOOD_FLEET_DOMAIN` override is useful for local tests.
4. From the extracted archive, check the inventory and prerequisites before applying the playbook. Use `-e stage_only=true` to stage the release without switching active services.

```sh
ansible-playbook -i "$INVENTORY" deploy/observe/install.yml --check
ansible-playbook -i "$INVENTORY" deploy/observe/install.yml
```

For a temporary read-only trial use `deploy/trial.yml` with the same inventory and check mode first. It starts an isolated loopback observer and cleans up its temporary units and files.

**First setup** — Restrict access to the gateway to your own device until you register. Open the HTTPS dashboard and choose **Register your passkey**. Anyone with access to an unclaimed dashboard can become its owner. Once a passkey is saved, setup closes and the page switches to sign-in. Keep the gateway state directory persistent.

**Replacing a passkey** — On the primary, run `runuser -u blood-fleet -- /opt/blood-fleet/current/blood-fleet enroll` privately. Open the single-use link within five minutes. A successful registration replaces the owner passkey and invalidates existing sessions. Sessions expire after 12 hours. Keep the link, credentials and state out of Git, screenshots and logs.

The gateway reports degraded health at `/healthz` when a report is more than 35 seconds old, a required mount is missing or inspection fails. A node appears disconnected after 90 seconds.

## Optional operations

- **Management.** The development `manager` and `agent` commands can change containers. Never expose the management API. The coordinator units in `deploy/manage` use a lock, require an enable marker and check for conflicting jobs. Review their schedules, mounts, paths and notification configuration before enabling them.
- **Arcane migration.** The optional `arcane plan` checks dedicated SSH aliases named `blood-fleet-<node>`. Review the expected Compose projects, data paths and recovery procedure in `retirement.blood`. Retirement and restoration require an explicit backup ID, management mode and `--apply`. Test recovery on disposable copies before any migration.
- **Release updates.** Disabled by default. The Linux workflow builds and tests tagged releases. Public releases include a checksum and GitHub attestation. Configure a trusted `owner/repository` in the root-owned `/etc/blood-fleet/update-repository` on each node and verify the initial installation independently. A recent GitHub CLI with attestation support is required. Run `blood-fleet self-update` to check the public channel. Only after reviewing the systemd units, opt in with `sh deploy/public/enable.sh --enable-public-updates` as root from the extracted archive. Failed health checks restore the previous release and quarantine the candidate. Disable with `systemctl disable --now blood-fleet-update.timer`.

Keep private inventory, real hostnames, webhook URLs, registry credentials and user data outside source control. Use example domains and synthetic data in contributions.

## License

BloodFleet is licensed under the [MIT License](LICENSE). See [third-party notices](THIRD-PARTY-NOTICES.md) for Blood, blood-web and their dependencies.

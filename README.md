# BloodFleet

BloodFleet is a Docker Compose stack manager written in [Blood](https://blood-lang.org/). It reads Compose projects from disk, compares running images with registry digests and shows container health, resource use and logs in a dashboard that is read-only by default.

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

Use a modern browser with native dialog invoker commands, popovers and CSS scopes. The interface follows your system light or dark appearance.

All screenshots use synthetic data. Select a host, search by stack or image, or expand a row to see individual services. Logs are fetched on demand and can contain sensitive data.

![Service details and resource history](docs/stack.png)

Choose **Updates available** to filter the overview or the Updates tab by changed services. The count compares running and registry digests, even when both images use the same tag. **Check now** asks online collectors to refresh their comparisons one image at a time. **Refresh** reloads the dashboard. Pending or failed lookups remain unknown.

**Release notes** shows the latest GitHub release when a repository is known. The release may differ from the tag’s contents. With a file-enabled worker, expand a stack or use the Updates tab and select a service.

- **Pull** downloads and verifies the image after confirmation. Running containers keep their existing images. The update stays listed until the service runs the new image.
- **Pull & update** also runs Compose for the selected service without starting dependencies. It waits for health checks and verifies the running digest. Expect a brief interruption. If the tag moved since review, the downloaded image may be cached but BloodFleet stops before running Compose.

Both actions leave project files unchanged. They require one running container for the service, a matching Compose image and a successful comparison. Local builds and digest pins are excluded. Review data backups and upgrade instructions before updating stateful services.

![Filtered overview with an expanded service in light mode](docs/image-actions.png)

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

## Scoped web updates

Expand an enabled stack and choose **Change tag**. Enter a tag or choose **Use latest**, then **Review changes**. Compose resolves the proposed images without pulling or changing running containers. **Apply** is a separate confirmation. It pulls the affected images first, saves the original files under the worker's private state directory and runs Compose with health waiting. A missing tag leaves the files unchanged. If startup fails, inspect the stack before restoring anything. A file backup cannot undo a database migration.

![Review of linked image changes using sample data](docs/tag-review.png)

The optional worker supports one named project or every reported project on its host. Each project needs a single Compose file. Tag changes require an existing local `.env`. For example, two images using `${APP_VERSION:-stable}` and `${APP_VERSION:-stable}-gpu` can share a plain `APP_VERSION=v3` assignment. Tags must change together and preserve repository names and variant suffixes. Digest pins, build targets, overrides, stale previews and changes to other Compose fields are rejected in tag mode.

1. Register the owner first. Use a dedicated trusted host and a locally managed project outside Git sync. Generate a fresh 32-byte random hex token for this worker. Keep the same root-only policy file on the worker and gateway, separate from all observer credentials. Its single line has four space-separated fields, for example `docs APP_VERSION tags <token>`. Replace the placeholder. Keys must end in `_TAG` or `_VERSION`.
2. On the worker install the policy at `/etc/blood-fleet/editor` and the optional `deploy/manage/blood-fleet-editor.service`. Its default project path is `/opt/stacks/docs` for that example. In a systemd drop-in grant `ReadWritePaths=/opt/stacks/docs` under `[Service]` for the selected directory only. Verify the required mount, hostname, Compose support and private registry access before starting the unit.
3. On the gateway load the matching policy with a systemd service drop-in such as `LoadCredential=editor-worker-a:/etc/blood-fleet/editor-worker-a` under `[Service]`. Reload systemd, restart the gateway and start the editor worker. It polls outbound over HTTPS. Stop it and remove the policy on both ends to revoke access. Reviews expire after five minutes. An interrupted update needs a manual status check.
4. For full editing, provision a separate worker credential per host and install its matching copy on the gateway. Use the following formats with a real token in place of the placeholder. Grant the worker write access only to the project and environment directories you intend to manage.

| Policy line | Access |
| --- | --- |
| `docs _ files <token>` | Edit files for the docs project |
| `* _ files <token>` | Edit files for all reported projects on the host, including future ones |
| `* docs:APP_VERSION files <token>` | Edit all projects and keep the docs tag shortcut |

**Treat Compose editing as Docker administrator access.** Only enable this for a trusted owner on a private network. The browser receives the Compose text. Keep credentials out of YAML. The environment editor masks single-line assignments with `<unchanged>`. Preserve the placeholder to keep the value. Replace it to set a new value or delete the assignment to remove it. Keep masked comments in their original order. Multiline values and Docker control variables are unsupported.

![Editing Compose and masked environment values using example data](docs/editor.png)

Expand a project and choose **Edit files**. A missing local `.env` is created with private permissions only when you apply a nonempty draft. To edit an existing external environment file, set `BLOOD_FLEET_ENV_DIR` on the worker to a trusted absolute directory. The matching `<project>.env` must be referenced by the Compose file. Editing stops if both local and external sources exist.

**Review changes** validates the draft with Compose. Each host handles one draft at a time. Opening a different project invalidates the previous draft. **Apply** checks the original files again, fetches missing images, saves backups and runs Compose. File edits keep existing local images. Use **Pull & update** to refresh a floating tag.

## Automatic updates

Select **Manual** or **Auto** in the Policy column, or expand a stack and choose **Auto-update**. Toggle that stack, set the daily time in the host’s local time zone, then **Review changes** and **Save schedule**. Review lists every affected stack. Changing the time affects all automatic stacks on that host. Saving a past time waits for the next day. The Updates tab shows the last outcome or current stage. Manual pulls and edits show live progress in their dialogs.

![Reviewing a stack's daily schedule with example data](docs/schedule.png)

Automation is off by default. It requires the host-wide file worker and trusted local configuration. For an installation with project directories under `/opt/stacks` and a systemd worker:

1. Back up the existing update list and scheduler. Review and stop any conflicting updater before switching ownership. The worker refuses scheduled dispatch while `stacks-update.timer` is active.
2. Create `/opt/stacks/auto-update.txt` with the header `# BloodFleet daily 03:00 -` followed by one opted-in project name per line. An empty list keeps projects manual. Protect the file like the Compose directory. The last header field is managed by the worker to prevent an immediate run after an edit.
3. Install [stacks-update.service](deploy/manage/stacks-update.service) as an on-demand unit. Review existing units with that name before installation. Keep the timer disabled. Set `BLOOD_FLEET_AUTOMATION=/var/lib/blood-fleet-editor` on both the editor and the collector. The editor requires write access to the stack directory. Apply the same external environment directory settings to the update service as to the editor.
4. Run `blood-fleet scheduled --repo /opt` on the host for a read-only rehearsal. Reload systemd and restart the collector and worker. Check the policy, time and status in the dashboard. To stop dispatch, remove the automation setting from both units and restart them. Check for an active update before restoring any previous scheduler.

The worker checks its local clock even when the gateway is unreachable. It claims each local day before starting the service, so a restarted worker will not retry a failed or interrupted run that day. The service compares digests, saves rollback metadata, pulls changed services sequentially with rate-limit backoff, verifies downloaded digests, runs Compose only for those services and verifies health and running digests. Projects must use registry images with one running container per updated service. Local builds are unsupported and immutable image references are skipped. Check the service log and data backups if a deployment fails. There is no automatic database rollback.

## Optional operations

- **Management.** The development `manager` and `agent` commands can change containers. Never expose the management API. The coordinator units in `deploy/manage` use a lock, require an enable marker and check for conflicting jobs. Review their schedules, mounts, paths and notification configuration before enabling them.
- **Arcane migration.** The optional `arcane plan` checks dedicated SSH aliases named `blood-fleet-<node>`. Review the expected Compose projects, data paths and recovery procedure in `retirement.blood`. Retirement and restoration require an explicit backup ID, management mode and `--apply`. Test recovery on disposable copies before any migration.
- **Release updates.** Disabled by default. The Linux workflow builds and tests tagged releases. Public releases include a checksum and GitHub attestation. Configure a trusted `owner/repository` in the root-owned `/etc/blood-fleet/update-repository` on each node and verify the initial installation independently. A recent GitHub CLI with attestation support is required. Run `blood-fleet self-update` to check the public channel. Only after reviewing the systemd units, opt in with `sh deploy/public/enable.sh --enable-public-updates` as root from the extracted archive. Failed health checks restore the previous release and quarantine the candidate. Disable with `systemctl disable --now blood-fleet-update.timer`.

Keep private inventory, real hostnames, webhook URLs, registry credentials and user data outside source control. Use example domains and synthetic data in contributions.

## License

BloodFleet is licensed under the [MIT License](LICENSE). See [third-party notices](THIRD-PARTY-NOTICES.md) for Blood, blood-web and their dependencies.

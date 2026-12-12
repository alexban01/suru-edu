# OPNsense privilege matrix

The privilege matrix for the OPNsense driver (`scripts/platforms/opnsense.sh`),
maintained with that driver, in the same layout as the
[pfSense matrix](./privilege-matrix-pfsense.md). It lists every router-side
account SURU uses, the channel each one uses, and the commands and API
endpoints the driver calls today. A driver change that adds a privileged
command or an API endpoint adds its row here in the same change.

The OPNsense driver is still being brought to parity with pfSense, so this
matrix describes the driver as it is and grows with it. The setup steps for
each account are in [PREREQUISITES.md](./PREREQUISITES.md#opnsense-prerequisites).

---

## 1. Accounts

| Account | Channel | Purpose |
|---|---|---|
| deploy account (`ROUTER_SSH_USER`) | SSH, key-only, login shell `/bin/sh`, member of `admins` | the Tier 1 deploy (`_platform_deploy`); its commands are listed in section 2 |
| API user | native API, key+secret (`OPNSENSE_API_KEY`, `OPNSENSE_API_SECRET`) | health check, post-deploy validation, Suricata rule reload, log reads; endpoints in section 3 |
| operator admin | GUI | bootstrap only: creates the two accounts above, sets sudo, the SSH settings and the GUI certificate |

Rules for every account:

- Dedicated: never shared with a person or with another account's channel.
- Key-only SSH. Root login and password login stay off (**System > Settings >
  Administration > Secure Shell**: Root Login and Authentication Method).
- API keys are rotated regularly. A new key is issued from **System > Access >
  Users > [API user] > API keys**, and the old one deleted.

---

## 2. Deploy account: need, command, sudo

OPNsense's sudo setting (**System > Settings > Administration > Authentication**,
Sudo **No password**) grants `%wheel ALL=(ALL) NOPASSWD: ALL`, and members of
`admins` are in `wheel`. There is no per-command allow-list as on pfSense yet. The "sudo" column says whether the driver
prefixes the command with `sudo` today (only when `ROUTER_SSH_USER` is not
`root`).

| # | Need | Command on the router | sudo | Where |
|---|---|---|---|---|
| O1 | staging directory | `mkdir -p /tmp/suru-staging`; `scp` of appliers into it | no | `_platform_deploy` |
| O2 | encrypted config backup | `chmod 600` of the staged passphrase; `mkdir -p`, `chmod 700` of `/root/suru-backups`; `php backup-encrypt.php` | yes (except the passphrase `chmod`) | `_opn_backup` |
| O3 | revert (ERR trap) | `test -r` of the backup; `php backup-restore.php`; `configctl syslog restart`, `configctl ids restart` | php: yes; configctl: no | `_opn_revert` |
| O4 | unbound local zones | `php unbound-localzones-apply.php`; `rm -f` of the staged applier | yes | `opnsense/unbound-localzones-apply.php` |
| O5 | Zeek site file and activation | `scp` to `/usr/local/share/zeek/site/local.zeek`; `zeekctl deploy` | no | `_platform_deploy` |
| O6 | syslog-ng drop-in | `scp` to `/usr/local/etc/syslog-ng.conf.d/suru.conf`; `configctl syslog restart` | no | `_platform_deploy` |
| O7 | Suricata restart | `configctl ids restart`, or `service suricata onerestart` as a fallback | no | `_platform_deploy` |
| O8 | XML state check (warn-only) | `php` reading `/conf/config.xml` from stdin | no | post-deploy verify in `_platform_deploy` |

Rows O3 and O5–O8 run without `sudo`. On OPNsense 26.7 `configctl` works
without root (`/var/run/configd.socket` is mode `0666`), and the deploy
account can read `/conf/config.xml` (`wwwonly:wheel`, `0640`) because it is in
`wheel`. The `scp` targets are a different story: `/usr/local/etc/syslog-ng.conf.d`
is `root:wheel` `0755`, so the account cannot write there without `sudo`. The PR
that implements each stage fixes this and updates its row.

### 2a. Root-equivalent by construction

**The deploy account is root-equivalent on OPNsense.** OPNsense's sudo setting
grants `ALL`, and the appliers are uploaded into a staging directory the
account owns and run as `sudo php <applier>`. Whoever holds the deploy key can
run anything as root. Protecting the key (dedicated account, `from=`
restriction on the authorized key line) is the control.

---

## 3. API user: endpoints

All calls go to `OPNSENSE_API_URL` (default `https://${ROUTER_HOST}/api`) with
HTTP Basic auth (`lib/api.sh`, `_api_opnsense_request`). In **System > Access >
Users > [API user] > Effective Privileges**, grant the privileges in the last
column and nothing else. Never grant **All pages** (`page-all`). The mapping
comes from the `ACL.xml` files on an OPNsense 26.7 router.

| # | Need | Method and endpoint | Where | Privilege |
|---|---|---|---|---|
| A1 | API health check | `GET /ids/service/status` | `api_health` | Services: Intrusion Detection (`page-services-ids`) |
| A2 | post-deploy validation | `GET /syslog/service/status`, `GET /ids/service/status`, `GET /zeek/service/status` | `api_validate_deployment`, `api_service_status` | System: Settings: Logging (`page-diagnostics-logs-settings-targets`) and Services: Intrusion Detection; nothing for Zeek |
| A3 | Suricata rule reload | `POST /ids/service/reload` | `api_reload_suricata_rules` | Services: Intrusion Detection |
| A4 | read the system log on failure | `GET /diagnostics/log/core/system` | `api_fetch_errors` | Diagnostics: Logs: System (`page-diagnostics-logs-system`) |

A1 assumes the api-health fix (issue #8). `/zeek/service/status` (A2) has no
OPNsense endpoint while Zeek is not installed, so that check fails until
Zeek support lands.

---

## 4. Maintenance

- A driver change that adds or removes a root-run command, or calls a new API
  endpoint, updates section 2 or 3 in the same change.
- Re-check the account settings after an OPNsense major upgrade: the sudo,
  Secure Shell and API key pages have moved between releases.

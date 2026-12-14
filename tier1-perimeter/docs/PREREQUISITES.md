# SURU Tier 1 — pfSense Prerequisites

OPNsense routers: see [OPNsense prerequisites](#opnsense-prerequisites) below.

These steps must be completed **once** in the pfSense GUI before running
`make deploy` for the first time. They are manual by design — Netgate does
not expose package installation or sudo configuration via unauthenticated SSH.

---

## 1. Create the deploy SSH user

**System > User Manager > Add**

| Field | Value |
|---|---|
| Username | `done` (or your chosen deploy user) |
| Password | strong password or leave blank if key-only |
| Groups | `admins` |
| Effective Privileges | `User - System: Shell account access` |
| Authorized SSH Keys | paste the public key from `~/.ssh/id_ed25519.pub` (or the key set in `.env` as `ROUTER_SSH_KEY`) |

> **Why `admins` group?**  
> pfSense's default `admins` group is already configured by the sudo package
> as the target for privilege delegation. Adding the deploy user to `admins`
> means the sudo rule created in Step 3 works without naming the user explicitly.

---

## 2. Install the sudo package

Netgate's official mechanism for non-root SSH users to run administrative
commands. Reference: <https://docs.netgate.com/pfsense/en/latest/packages/sudo.html>

**System > Package Manager > Available Packages**

Search for **sudo** → click **Install** → confirm.

---

## 3. Configure the sudo rule

**System > sudo > Add**

| Field | Value | Notes |
|---|---|---|
| User/Group | Group: `admins` | Covers all members of admins group |
| Run As | User: `root` | Elevate to root |
| No Password | **Checked** | **Mandatory** — deploy script is non-interactive (no TTY, no prompt) |
| Commands | `ALL` | Full admin access for the deploy user |

Click **Save**.

> **Security note:** `NOPASSWD ALL` for the `admins` group is Netgate's own
> documented example for automation use cases. The deploy user's SSH access
> is already restricted to key-only authentication, which limits the attack
> surface. If a narrower command set is preferred, the pfSense driver names
> every root-run binary by full path: replace `ALL` with the 14-path allow-list
> in [the pfSense privilege matrix](./privilege-matrix-pfsense.md) section 2a, and
> set `SURU_SKIP_API_INSTALL=true` (pfREST installation needs `pkg-static`,
> which is not on that list).

---

## 4. Verify SSH key authentication

Ensure `SSHd Key Only` is set to **Public Key Only**:  
**System > Advanced > Admin Access > SSHd Key Only**

---

## 5. Smoke-test from your local machine

```bash
ssh -i <ROUTER_SSH_KEY> <ROUTER_SSH_USER>@<ROUTER_HOST> 'sudo id'
# Expected output: uid=0(root) gid=0(wheel) groups=0(wheel),...
```

If this returns `uid=0(root)` without a password prompt, the prerequisites
are complete and `make deploy` will succeed.

---

## 6. Certificates (first deploy only)

Generate the mTLS certificate bundle before deploying:

```bash
make gen-certs
```

This creates the CA, client cert, and key under `certs/` (excluded from git
via `.gitignore`). The `deploy.sh` script copies these to the router during
`platform_deploy`.

---

## Summary checklist

- [ ] Deploy user created in System > User Manager, added to `admins` group
- [ ] `User - System: Shell account access` privilege assigned
- [ ] SSH public key uploaded to the user account
- [ ] `sudo` package installed via System > Package Manager
- [ ] sudo rule: Group `admins`, Run As `root`, **No Password checked**, Commands ALL
- [ ] SSHd Key Only set to Public Key Only
- [ ] Smoke-test: `ssh ... 'sudo id'` returns `uid=0(root)` with no prompt
- [ ] `make gen-certs` run at least once

---

# OPNsense prerequisites

Tested on OPNsense 26.7. Do these steps **once** in the OPNsense GUI before the
first `make deploy PLATFORM=opnsense`. OPNsense ships `sudo` in the base
system, so there is no package to install. The accounts and the commands the
driver runs are listed in [the OPNsense privilege matrix](./privilege-matrix-opnsense.md).

## O1. Create the deploy SSH user

**System > Access > Users > Add**

| Field | Value |
|---|---|
| Username | your deploy user (set it in `.env` as `ROUTER_SSH_USER`) |
| Login shell | `/bin/sh`. The driver's remote commands are written for `sh`. The default, `/usr/sbin/nologin`, refuses SSH. |
| Group membership | `admins` |
| Authorized keys | the public key that matches `ROUTER_SSH_KEY` in `.env` |

## O2. Enable SSH, key-only

**System > Settings > Administration > Secure Shell**

| Field | Value |
|---|---|
| Secure Shell Server | **Enable Secure Shell** checked |
| Root Login | **Permit root user login** unchecked (the deploy uses its own user) |
| Authentication Method | **Permit password login** unchecked (key-only) |

A user can log in over SSH once it has a login shell (O1) and an authorized
key.

## O3. Passwordless sudo

**System > Settings > Administration > Authentication**

| Field | Value | Notes |
|---|---|---|
| Sudo | **No password** | **Mandatory**: the deploy is non-interactive (no TTY, no prompt) |
| group (second row under Sudo) | `wheel` (the default) | OPNsense makes members of `admins` part of `wheel`, so no extra group is needed |

This writes `%wheel ALL=(ALL) NOPASSWD: ALL` to `/usr/local/etc/sudoers.d/opnsense`.

## O4. API key (post-deploy validation)

**System > Access > Users > [API user] > API keys > +** downloads a file
holding the key and the secret. Put them in `.env` as `OPNSENSE_API_KEY` and
`OPNSENSE_API_SECRET`. OPNsense's API only supports key+secret, so leave
`API_AUTH_MODE=api_key`.

Use a dedicated API user, not the deploy user. Under **Effective Privileges**,
give it only the privileges listed in section 3 of the privilege matrix
(**Services: Intrusion Detection**, **System: Settings: Logging** and
**Diagnostics: Logs: System**), never
**All pages**.

## O5. GUI certificate trusted by the core VM

The API runs on the GUI's HTTPS listener and `API_TLS_VERIFY` defaults to
`yes`, so the core VM must trust the GUI certificate under the name in
`ROUTER_HOST`. When `ROUTER_HOST` is an IP address, the certificate needs that
IP as a **subjectAltName** (IP SAN). A CN alone fails verification.

1. **System > Trust > Authorities > Add**: create an internal CA.
2. **System > Trust > Certificates > Add**: a server certificate signed by that
   CA, with `ROUTER_HOST` (IP or DNS name) as an Alternative Name.
3. **System > Settings > Administration > SSL Certificate**: select it, then
   **Save**.
4. Export the CA certificate (**System > Trust > Authorities**, download) and
   trust it on the core VM:

   ```bash
   sudo cp opnsense-ca.crt /usr/local/share/ca-certificates/opnsense-ca.crt
   sudo update-ca-certificates
   ```

Avoid `API_TLS_VERIFY=no`: it accepts any certificate.

## O6. Smoke tests

```bash
ssh -i <ROUTER_SSH_KEY> <ROUTER_SSH_USER>@<ROUTER_HOST> 'sudo -n id'
# Expected: uid=0(root) ... with no password prompt
make api-health PLATFORM=opnsense
```

## O7. If SSH suddenly times out: sshguard lockout

Repeated failed logins (for example a wrong key while setting up) make
OPNsense's sshguard block the source address, and SSH then times out. Check
and clear the block from the GUI: **Firewall > Diagnostics > Aliases**, select
`sshlockout`, remove the core VM's address or flush the table. From the router
console (option 8, shell) you can do the same thing with:

```sh
pfctl -t sshlockout -T show
pfctl -t sshlockout -T flush
```

## OPNsense checklist

- [ ] Deploy user: login shell `/bin/sh`, in `admins`, SSH public key added
- [ ] Secure Shell enabled, root login and password login unchecked
- [ ] Sudo **No password** (group `wheel`, which includes `admins`)
- [ ] Dedicated API user with a key+secret in `.env` and the section 3 privileges
- [ ] GUI certificate with `ROUTER_HOST` as SAN, its CA trusted on the core VM
- [ ] `ssh ... 'sudo -n id'` returns `uid=0(root)`, and `make api-health PLATFORM=opnsense` passes
- [ ] `make gen-certs` run at least once (same as pfSense, section 6)

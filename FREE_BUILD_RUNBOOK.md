# FREE_BUILD_RUNBOOK — building Blackbox on your own machines, €0

**Status: 2026-12-26 — owner approved the PREPARATION phase. No compilation
has been started.** This runbook replaces the paid-cloud path: nothing here
costs money, no cloud account is needed, and
[OWNER_BUILD_RUNBOOK.md](docs/implementation/OWNER_BUILD_RUNBOOK.md) stays in
the repo untouched for reference only. All new tooling is additive; every
existing script, workflow and source file is unchanged.

**Revision 2026-12-28 — fleet reality updated (§11):** the fleet is now ~25
mixed machines, ~18 of them **Windows 10/11 PCs** — the WSL2 path is now
planned and scripted, the cross-platform matrix (Linux/Android/Windows/
macOS/iOS) is stated, and the time estimates are consolidated. Everything in
§0–§10 (main-host ranking, security model, decision gate) remains in force.

---

## 0. Scope of this phase — do / do not

| Do now | Do NOT yet |
|---|---|
| Prepare the main host script-side (`prepare_own_host.sh`) | Start any Chromium compilation |
| Audit all 26 machines (`diagnose_host.sh`) | Claim any build result |
| Identify + rank the strongest machine from audit data | Wire the low-RAM GN args into `bootstrap.sh` |
| Install the self-hosted runner with owner approval gate | Spend money, open ports, or store credentials |

The build itself starts **only after** you review the audit results and approve
the selected main machine (§9).

## 1. The fleet, assessed honestly

26 machines: Intel Core i5 8th gen (4 cores / 8 threads), 8 GB RAM, 500 GB SSD.

| Resource | Blackbox needs (documented in [BUILD_INFRASTRUCTURE.md](docs/implementation/BUILD_INFRASTRUCTURE.md)) | One fleet machine | Verdict |
|---|---|---|---|
| Disk | 150 GB min, 250+ GB NVMe comfortable | 500 GB SSD | **OK** — fits the checkout + build with margin |
| CPU | 8 vCPU min (slow), 16+ comfortable | 4C/8T | **Slow but workable** — first build takes days, not hours |
| RAM | 32 GB min (linker thrashes below), 64 GB comfortable | **8 GB** | **THE bottleneck.** See below |
| Network | tens of GB checkout transfer | audit measures it | verify per machine |

**The 8 GB problem, stated plainly:** linking a full Chromium binary peaks at
20–40 GB of memory. On 8 GB this is only survivable with (a) a large SSD-backed
swapfile, (b) the low-RAM GN configuration (`is_component_build=true`,
`symbol_level=0` — many small links instead of one huge one), and (c) reduced
parallelism (`-j 4–8`). Consequences, honestly:

* First build on one machine: **~1–2 days** of wall time, mostly swap-bound.
* Even then the link step **may still OOM**. This is a real risk until the
  audit + a first fetch-only run prove the configuration on real hardware.
* Mitigations in reserve, applied only after you approve them: add one RAM
  stick to the main host (cheapest fix, €0 if spares exist), or distribute
  compile across the fleet (§7 — helps compile, not link).

Nothing here is guessed as *working*: the audit phase exists precisely to
measure before committing days of build time.

## 2. Identifying the strongest machine (main build host)

The ranking is done from real audit data, not model numbers. Run
`diagnose_host.sh` on every machine (§4), then rank by:

1. **Free disk ≥ 400 GB** on the disk that hosts `/` — headroom over the
   150–250 GB checkout+build.
2. **Disk type: NVMe > SATA SSD > HDD** (HDD-only machines are disqualified
   from main-host duty — swap would be the bottleneck).
3. **CPU**: highest sustained multi-core (8 threads on every i5-8xxx; clocks
   differ slightly by model — `cpu_max_mhz` from the audit).
4. **Network**: wired Ethernet preferred; Chromium sync moves ~60–90 GB.
5. **Power stability**: the machine that can stay on 24/7 in a room where
   nobody trips the plug.
6. **RAM**: all 8 GB today — if any machine ever got a RAM upgrade, it wins
   instantly.

## 3. Prepare the main host — exact commands

One-time, on the machine you pick (Ubuntu 24.04 LTS desktop or server;
download: <https://ubuntu.com/download/desktop> — install with "Erase disk and
install Ubuntu" is fine):

```bash
# 1. clone the repo (or just fetch the two scripts with curl)
git clone https://github.com/Muhammad-Whiz/blackbox.git
cd blackbox

# 2. install build deps + 48 GB swap + never-sleep tuning
sudo bash tools/host/prepare_own_host.sh

# 3. verify the machine with your own eyes
bash tools/host/diagnose_host.sh
```

What `prepare_own_host.sh` does, in order: installs the exact dependency set
`build/bootstrap.sh` expects; creates `/swapfile` (48 GB default, persisted in
`/etc/fstab`); writes `/etc/sysctl.d/99-blackbox-build.conf` (swappiness 90 —
prefer swapping over OOM-killing the compiler); masks `sleep/suspend/
hibernate`; disables lid-close suspend on laptops. It is idempotent — re-run
anytime.

## 4. Audit all 26 machines

Per machine (any machine, no root needed):

```bash
git clone https://github.com/Muhammad-Whiz/blackbox.git
cd blackbox && bash tools/host/diagnose_host.sh
```

Reports print on screen and save `hardware-audit/<hostname>.json`.

Automated path (preferred): install the runner with the `audit-node` label
(§5) on as many machines as you want audited, then from GitHub:
**Actions → Own-hardware audit → Run workflow** (one run per machine —
each picks an idle runner with that label) and approve it. Each run uploads
its JSON as an artifact; paste or upload the JSONs to me and I produce the
ranking table + main-host recommendation.

## 5. Give the assistant controlled access — the security model

**You never hand over ownership, SSH keys, or passwords.** The mechanism is a
GitHub Actions **self-hosted runner**: a small agent installed on your machine
that makes *outbound* HTTPS connections to GitHub, pulls a job only when one
is approved, and reports logs back to GitHub.

* Docs — what a self-hosted runner is:
  <https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners>
* Docs — adding one (the token comes from this page):
  <https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/adding-self-hosted-runners>

Three security gates, in order:

1. **Outbound only.** The runner dials GitHub; nothing listens on your
   machine. No router/ports/firewall changes, nothing exposed to the internet.
2. **Manual approval on every run.** All own-hardware workflows target the
   protected environment `own-hardware`. Enable it once:
   **Settings → Environments → New environment → `own-hardware` → add
   yourself as a required reviewer** (docs:
   <https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment>).
   After that, every run waits at **"Waiting"** until *you* click
   Review → Approve. No approval, no execution — including commands I send.
3. **Auditable + revocable.** Every command is one workflow run with a
   permanent log; remove the runner and access is gone instantly
   (`sudo /opt/blackbox-runner/svc.sh uninstall && sudo userdel -r
   blackbox-runner`).

Install (from the repo clone on the machine):

```bash
# GitHub repo → Settings → Actions → Runners → New self-hosted runner →
# copy the token shown there (expires in 1 h), then:
sudo bash tools/host/setup_selfhosted_runner.sh \
     --repo Muhammad-Whiz/blackbox \
     --token <PASTE-REGISTRATION-TOKEN>
```

The script creates a no-sudo user `blackbox-runner`, downloads the pinned
runner release, registers it with labels `chromium-build, audit-node,
own-hardware` (matching the existing `.github/workflows/chromium-build.yml`
expectation), and installs it as a **systemd service that auto-starts on
boot**.

## 6. Keeping the PCs on — hands-free operation

Prepared for you by the scripts; two BIOS knobs and one habit are yours:

| What | How | Who does it |
|---|---|---|
| Runner starts at boot | systemd service (`svc.sh install`) | done by script |
| PC never sleeps mid-build | `systemctl mask suspend.target …`, lid switch ignored | done by script |
| PC turns on after a power cut | BIOS/UEFI → "Restore AC Power Loss" = **Power On** (sometimes "AC Back" / "After Power Failure") | you, once, in BIOS |
| Optional: turn on remotely | Wake-on-LAN (BIOS enable + `wakeonlan` from another machine) | optional |
| Stable transfer for 60–90 GB syncs | Use wired Ethernet for the main host | you |

After that: the machine being powered is the only requirement — I dispatch
work from GitHub, you approve runs, the runner does the rest. No terminal
interaction needed on your side for the routine loop.

## 7. Worker fleet (phase 2 — only after the first green build)

26 identical machines is a textbook distributed-compile fleet. Plan (not
active now): `icecc`/Icecream distributes clang compile jobs from the main
host to worker machines; identical Ubuntu versions and toolchains make their
output bit-compatible with local compilation. Honest limits: it accelerates
**compilation only** — the link step stays local and remains the bottleneck —
and it needs the workers on the same LAN. Each worker needs only
`prepare_own_host.sh`-style deps + the icecc daemon; exact commands will be
added here as a reviewed commit when we get there.

## 8. Free cloud resources — what is and isn't used

* **GitHub-hosted runners cannot build Chromium** (4 vCPU / 16 GB / ~30 GB —
  documented in [BUILD_INFRASTRUCTURE.md](docs/implementation/BUILD_INFRASTRUCTURE.md));
  they remain in use only for the existing fast CI (syntax, patch round-trip,
  SBOM, Rust tests).
* **Self-hosted runners are free and unlimited on private repos** — this is
  the load-bearing fact for the whole plan. The repo stays **private**; nothing
  is made public to earn Actions minutes.
* Oracle Cloud Always Free (4 OCPU ARM / 24 GB / 200 GB) is a possible aux
  worker later — ARM binaries can't link an x64 Chromium, so at best it hosts
  depot_tools caches or tooling. Not needed for the first build; considered
  only after the main host is proven.

## 9. Decision gate — what happens after the audit

1. You paste (or upload as artifacts) the `hardware-audit/*.json` results.
2. I rank the fleet per §2 and recommend the main host with reasons.
3. You approve the machine. Only then, as a reviewed commit: wire the
   low-RAM args (`build/gn_args/blackbox-lowram.gn`, already staged in the
   repo) into the bootstrap path if the audit confirms 8 GB RAM.
4. First run is **staged, never a full compile**: the existing
   `chromium-build.yml` "skip_ninja" input gives fetch + sync + patch-apply +
   `gn gen` without compiling; `bootstrap.sh` additionally supports
   `BLACKBOX_STOP_AFTER_SHA_VERIFY=1` for an even shorter rehearsal that stops
   right after the pinned-revision SHA check (steps 1–5 of the owner directive).
   Either mode proves depot_tools, the pin verification and the patch pipeline
   on real hardware before hours of compilation.
5. Only after that run is green do you approve the actual compile.

## 10. Honest risks

* **Link may OOM even with swap** on 8 GB — mitigations staged (§1), but not
  proven until a real build; the audit decides.
* **First build is slow** (days, not hours) on a 4C machine — swap-bound.
* **Runner registration token expires in 1 h** — regenerate if install stalls.
* **Laptops**: lid-close suspend is disabled by script, but a dead battery
  still powers the machine off — keep it plugged.
* **Disk near-full**: 500 GB is enough, but the audit's free-space number is
  the authoritative one; machines below 400 GB free are workers, not hosts.

## 11. Revision 2026-12-28 — Windows PCs in the fleet: WSL2, cross-platform, time

Owner-reported reality: **~25 machines total — ~18 Windows 10/11 PCs
(mostly 8 GB RAM) plus the previously reported Linux machines** (one 8 GB
Ubuntu-based, ~7 Linux Lite 4 GB). [FLEET_PLAN.md](docs/implementation/FLEET_PLAN.md)
answered the Linux Lite question (worker/test roles only); this section adds
the Windows machines.

### 11.1 Can we build on Windows via WSL? Yes — with honest caveats

WSL2 runs a real Ubuntu 24.04 userland, so the standard Linux toolchain and
`build/bootstrap.sh` work inside it. Requirements and caveats, stated plainly:

* **WSL2 only** (not WSL1): Windows 10 build ≥ 19044 or Windows 11. The new
  Windows audit script reports each PC's build number.
* Builds must live in the Linux filesystem (the WSL ext4 disk), **never**
  under `/mnt/c` — that path is ~10x slower.
* RAM is shared with the Windows host: `.wslconfig` (written by the setup
  script) caps WSL at 6 GB on an 8 GB host + 8 GB swap.
* Expect ~10–25% slower builds than native Linux on the same hardware.
* For the ONE main host, native Ubuntu still beats WSL2. WSL2 is the right
  zero-wipe answer: no Windows installation is lost.

New scripted tools (additive, nothing existing modified):

| Script | Machine | What it does |
|---|---|---|
| `tools/host/audit_fleet.ps1` | every Windows PC | CPU/RAM/disk type+free space/Windows build/GPU/WSL status → report on Desktop |
| `tools/host/setup_wsl_worker.ps1` | strongest Windows PC (admin) | enables WSL2, installs Ubuntu 24.04, writes tuned `.wslconfig`, one reboot if needed, idempotent |
| `tools/host/audit_fleet.sh` | Linux machines (optional) | like `diagnose_host.sh` + Linux Lite Ubuntu-base mapping, WSL detection, readiness verdict |

Audit commands:

```powershell
# every Windows PC (PowerShell, no admin needed):
powershell -ExecutionPolicy Bypass -File audit_fleet.ps1
# then on the PC chosen for the WSL path (admin PowerShell):
powershell -ExecutionPolicy Bypass -File setup_wsl_worker.ps1
```

### 11.2 Fleet roles with the Windows machines included

| Machines | Role |
|---|---|
| 1 × strongest 8 GB machine | **Main build host** — native Ubuntu 24.04 (recommended) or WSL2 Ubuntu 24.04; carries the runner with label `chromium-build` |
| 1–2 × strongest 8 GB Windows PCs | **Windows-target builders** (Milestone 2): Chromium for Windows must be built *on Windows* with free Visual Studio 2022 Community + Windows SDK; each needs ~120 GB free disk |
| ~16 × remaining 8 GB Windows PCs | **Reserve** — optional phase-2 compile-worker experiment (same caveats as §7: helps compile, never link; identical toolchains required) |
| ~7 × 4 GB (Linux Lite or Windows) | **Test devices only** — cannot compile; will run the finished browser for testing |

### 11.3 Cross-platform matrix — what this fleet can and cannot build

| Target | Free on this fleet? | How |
|---|---|---|
| Linux x64 | **Yes — Milestone 1** | main host, `build/bootstrap.sh` (§3, §9) |
| Android arm64 APK | **Yes — right after M1** | same Linux host, cross-compiled: `gn gen out/Android --args='target_os="android" target_cpu="arm64" is_debug=false symbol_level=0 v8_symbol_level=0'` then `autoninja -C out/Android chrome_public_apk`; NDK downloads automatically |
| Windows x64 | **Yes — Milestone 2** | natively on a Windows PC (VS 2022 Community + Win SDK, both free); cannot be produced from WSL/Linux |
| macOS | **No — hard blocker** | Chromium's macOS build requires a real Mac with Xcode; Apple's license forbids macOS on non-Apple hardware and no supported Linux cross-compile exists |
| iOS | **No — same blocker** | iOS builds also require macOS + Xcode |

If a used Mac ever joins the fleet, macOS/iOS open up; nothing free substitutes
for it.

### 11.4 Consolidated time estimates (honest, for 8 GB hardware)

| Step | Unattended? | Realistic time |
|---|---|---|
| Audit ~25 machines (2 min each, you) | no | one evening |
| Main host OS setup (Ubuntu install or WSL2) | mostly | 1–2 h + reboot |
| Runner attach (§5) | no | ~15 min |
| Build deps + toolchain download | **yes** | 1–2 h |
| Source fetch `--no-history` (~40–60 GB) | **yes** | 2–6 h (bandwidth-bound) |
| **First Linux build** | **yes — overnight** | **16–30 h (1–2 nights)** |
| First Android APK after that | **yes** | +3–6 h |
| First Windows EXE (M2, separate PC, incl. VS/SDK download) | **yes** | 1–2 days |
| Incremental builds after the first | **yes** | 5–40 min |

**Bottom line: ~3–5 elapsed days to a working Linux browser**, mostly
unattended overnight runs; the Windows target adds ~2–3 days in parallel.
The audit's CPU model refines these numbers before anything starts.

### 11.5 Speed, features, and new technology — the honest plan

* **Build speed** is already engineered for this hardware: pinned tag,
  `--no-history` fetch, `symbol_level=1`/`blink_symbol_level=0`/
  `v8_symbol_level=0` (no ThinLTO in dev builds), swap + swappiness tuning by
  `prepare_own_host.sh`, strongest CPU as main host. Worker distribution stays
  a phase-2 experiment (§7) — never promised.
* **Browser speed** for release candidates comes later from
  `is_official_build=true` (PGO + ThinLTO): slower builds, faster binary.
  Every performance number goes into PERFORMANCE_BASELINE.md **only as
  measured** — none are invented.
* **Feature richness** keeps the existing Blackbox layer untouched; four
  candidate technologies are staged for after the first green build, each with
  an honest novelty check against Brave/Vivaldi/Edge before any "first" claim:
  1. **Local-only AI assistant** — on-device model (WebGPU/ONNX class), zero
     data leaves the machine, works offline; the repo's AI-adapter layer is the
     integration point.
  2. **Session Time Machine** — continuous snapshots of full browsing state
     with point-in-time restore; most browsers only save/restore the last
     session manually.
  3. **Zero-knowledge sync on your own hardware** — the sync server runs on
     your own PC, end-to-end encrypted, no vendor cloud.
  4. **Privacy HUD** — live per-site tracker/fingerprint counter with
     per-domain rules; the signals already exist in Chromium, the work is
     surfacing + policy UI.
* `chromium-build.yml` timeout raised 360 → 2880 min (48 h): the 6 h default
  would kill a first cold build on 8 GB mid-link.

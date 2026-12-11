# Roadmap: firmware-accurate virtual GL.iNet routers and Comets

Status: proposed 2026-12-11. Basis: dissection of five real vendor images, a run
of the extracted userlands under `qemu-aarch64`, and the existing 55-model
firmware catalogue. Anything marked *(verified)* was executed, not assumed.

## 1. Where the repository is now

Seven tracked files, one commit. `README.md` promises three emulation modes, a
`configs/` tree, and `docs/01-getting-started.md`; none of them exist. The three
scripts assume a firmware path passed by hand, call `binwalk` and hope, and the
QEMU script boots `-M virt` with a rootfs that was never built for it. It is a
good skeleton and an honest one about its audience — classroom labs — but it
has no firmware model, no version handling, and nothing that can fail.

## 2. What "emulate" can actually mean here *(verified)*

Three tiers, and only two of them are achievable. This matters because the
tempting promise — "boot the real Flint 3 firmware" — is not one QEMU can keep.

| Tier | What runs | Fidelity | Cost | Verdict |
|---|---|---|---|---|
| **T1 userland** | The vendor's own `/bin`, `/sbin`, `/usr` under `qemu-user` | UCI, config logic, shell tooling, vendor binaries, firmware-version differences | ~40 MB RAM, seconds to start | **Build it.** Proven below. |
| **T2 system** | Generic aarch64 kernel (OpenWrt `armsr/armv8`) + the vendor userland overlaid | Real netfilter, `tc`, bridges, VLANs, routing; not vendor WiFi drivers | ~512 MB RAM, ~40 s to console | **Build it.** It is the only tier where the QoS/firewall work can be tested. |
| **T3 device-faithful** | The vendor kernel + DTB on a model of the actual SoC | Everything | — | **Not possible.** QEMU has no MT7986, IPQ5332 or RK3566 machine. Record it as a non-goal. |

Evidence for T1, run today on this host:

- `be6500-4.9.2.bin` → FIT-style DTB, UBI at `0x1a4`, 256 KiB erase blocks,
  volumes `wifi_fw` (36 blocks), `kernel` (15), `ubi_rootfs` (353),
  `rootfs_data` (5). `ubi_rootfs` is SquashFS 4.0/xz, 89.6 MB, extracting to
  364 MB of OpenWrt 23.05-SNAPSHOT `ipq53xx/generic`, `aarch64_cortex-a53`.
  `busybox` and `uci` both answer under `qemu-aarch64 -L`.
- `glkvm-RM1PE-1.10.3.img` → `RKFW` header, `RKAF` table at `0x6e226`, SquashFS
  at `0x2e8ba26`, Buildroot 2024.02 (`rm10-1.10.0beta2`), aarch64 **glibc**
  (not musl). `busybox` and `/bin/sh` run under `qemu-aarch64 -L`.
- Catalogue (`gl-firmware-mirror/catalog/index.json`): 55 models, 536 versions,
  693 files, every file carrying `sha256`, `size` and a `fw.gl-inet.com` URL.
  Flint 2 has 25 versions, Slate 7 13, Flint 3 12, Comet 11, Comet Pro 10,
  Comet PoE 7.
Evidence for T2, run today (same host, `docker run --rm debian:trixie-slim`):

- `openwrt-24.10.4-armsr-armv8-generic-ext4-combined-efi.img` boots on
  `qemu-system-aarch64 -M virt -cpu cortex-a53` with EDK2 (`QEMU_EFI.fd`),
  reaches `Linux version 6.6.110` and `Please press Enter to activate this
  console` in about 40 s, mounts its rootfs r/w on `vda2`, and brings up
  `br-lan` over a virtio NIC with `8021q` VLAN support loaded. That is exactly
  the substrate the QoS and VLAN tests need.

- T1 needs **no root and no binfmt registration**: `proot -R <rootfs> -q
  qemu-aarch64-static` runs the vendor tree in a container and answers
  `/etc/glversion` (4.9.2) and `uci get`. Verified today inside
  `debian:trixie-slim`.
- A fourth format exists: `e5800-4.10.3.zip` is an Android-style OTA —
  `system.new.dat` (576 MB sparse), `system.transfer.list`, `boot.img`, modem
  images. Any unpacker that assumes squashfs will fail on it, so the format
  dispatch has to be explicit.

### Firmware format families (the unpacker must dispatch, not guess)

| Family | Example | Layout | Extract with |
|---|---|---|---|
| `fit-ubi` | `be6500-4.9.2.bin` (also Flint 2/3/4, Slate 7, Beryl 7) | DTB wrapper, UBI at `0x1a4`, 256 KiB PEBs, volumes `wifi_fw`/`kernel`/`ubi_rootfs`/`rootfs_data` | `fit.py` + `ubi.py` |
| `rkaf` | `glkvm-RM1PE-1.10.3.img` | `RKFW` header, `RKAF` entry table, SquashFS embedded at a computed offset | `rockchip.py` |
| `android-ota` | `e5800-4.10.3.zip` | `system.new.dat` (sparse) + `system.transfer.list` + `boot.img` | sparse-to-raw + loop/ext4 |
| `sysupgrade` | older models in the catalogue | tar or `uImage` + squashfs | tar / `uImage` header |

Only the first three are confirmed against files on disk today; the fourth is
what the catalogue's older `.tar` entries look like and gets its own fixture
before that code is trusted.

## 3. Architecture

Python 3.11 CLI (`vrl`), standard library only, optional Docker. Shell stops
being the engine and becomes the teaching surface (`docs/labs/*.sh`), because
UBI assembly and FIT parsing in POSIX sh is how the current scripts got fragile.

```
virtual-router/
├── vrl/
│   ├── catalog.py        # read the mirror index; query model/version
│   ├── fetch.py          # download to cache, verify sha256, resume
│   ├── unpack/
│   │   ├── fit.py        # DTB wrapper -> subimage offsets (no dtc needed)
│   │   ├── ubi.py        # assemble UBI volumes (PEB walk, LEB order)
│   │   ├── rockchip.py   # RKFW/RKAF -> squashfs offset
│   │   └── squashfs.py   # extract via unsquashfs, or pure-python reader
│   ├── image.py          # build a layered disk: read-only base + writable overlay
│   ├── runtime/
│   │   ├── usermode.py   # T1: qemu-user chroot, per-instance /etc overlay
│   │   ├── system.py     # T2: qemu-system-aarch64, armsr kernel, virtio
│   │   └── net.py        # netns + veth/tap topology, VLAN tags
│   └── profiles/         # one YAML per model: console, ifaces, quirks, checks
├── tests/                # unit tests for parsers + end-to-end lab tests
├── docs/                 # getting-started, modes, labs, limits
└── instances/            # git-ignored runtime state
```

### Profile schema (per model, not per version)

```yaml
model: mt6000            # catalogue code
name: GL-MT6000 Flint 2
soc: mt7986
arch: aarch64
firmware:
  format: fit-ubi       # fit-ubi | rkaf | ubi-only | tar
  rootfs_volume: ubi_rootfs
  kernel_volume: kernel
console: ttyS0
interfaces:             # names the vendor firmware actually uses
  - {name: wan, default: eth0, role: wan}
  - {name: lan1..lan4, role: lan, bridge: br-lan}
labels: [flint2, mt7986, filogic]
checks:                 # golden assertions, see §6
  version_file: /etc/glversion
  web_port: 80
```

### Version handling

Firmware is data, never a repo artifact. `instances/<name>/firmware.json`
pins model, version, filename and sha256; the bytes live in a shared cache
(`~/.cache/vrl/images`) and are re-verified on every start. Switching versions
is a first-class operation:

```
vrl switch lab1 --fw 4.10.3        # reuses the instance's /etc overlay
vrl switch lab1 --fw 4.10.3 --clean # factory defaults
vrl diff lab1 lab2 --path /etc/config/firewall
```

The overlay is a directory, not a disk image, so `switch` is a copy and the old
config stays as `overlay.bak`. That is also what makes "did the firmware change
break this?" a one-command question.

## 4. Milestones

Each milestone ends with something runnable and a test that fails when it
breaks. No milestone is "documentation only" except M0.

**M0 — Foundations (1 day).** `vrl` package skeleton, profile schema, catalogue
reader, `vrl doctor` (docker, qemu-user, unsquashfs, disk space). CI with ruff +
pytest. Delete or redirect the README claims that do not exist yet.

**M1 — Firmware pipeline (3–4 days).** `fetch` (sha256, cache, `--offline`),
`fit.py`, `ubi.py`, `rockchip.py`, `vrl unpack <image>` producing a rootfs tree
plus a manifest (`format`, volumes, arch, release, sizes). Acceptance: all five
cached images unpack on a clean host with no `binwalk`, no `dtc`, no root; a
corrupted image fails with a specific message.

**M2 — T1 runtime (3 days).** `vrl create/start/shell/stop` on top of
`qemu-user` + a writable overlay; static `qemu-aarch64` fetched and cached;
`vrl exec <instance> -- uci show`. Acceptance: two instances of different models
run side by side, config written in one survives `stop`/`start`, and a change is
invisible to the other.

**M3 — T2 runtime (5 days).** Boot OpenWrt `armsr/armv8` under
`qemu-system-aarch64 -M virt` (EDK2 + combined-efi image, as proven above),
overlay the vendor userland onto it, virtio NICs, serial console, SSH. Two
networking backends: QEMU user-mode `-netdev user` for rootless classroom
instances, and `tap` + `lab0` bridge when `CAP_NET_ADMIN` is available. Acceptance: `nft list ruleset` returns the vendor ruleset,
`tc qdisc show` shows the QoS script's tree, and the GL web UI answers on the
instance's port. This is the tier the QoS and firewall work needs.

**M4 — Networking lab (4 days).** Per-instance netns, a `lab0` bridge, a client
container, VLAN-tagged links, NAT check, packet capture hooks. Acceptance: a
client on `br-iot` cannot reach `br-lan` under the vendor firewall; flipping to
permissive lets it through; `tcpdump` on the tap shows the tagged frames.

**M5 — Firmware matrix (4 days).** `vrl matrix` runs the golden checks across
a model × version grid (e.g. Flint 2 4.8.x → 4.11.x), stores results as JSON,
and prints a difference table. Acceptance: the matrix reproduces a known
behaviour change between two real versions, and one deliberately broken profile
makes it fail.

**M6 — Comets (3 days).** RKAF profile, Buildroot userland, control-plane tests
for `glkvm-cloud` (pairing, rtty, OTA staging) against T1/T2. Non-goal: video,
USB and `/dev/video*` emulation.

**M7 — Classroom packaging (3 days).** `docs/01-getting-started.md` that matches
reality, three lab exercises with expected outputs, a `docker compose` fleet
runner, and a single `make demo`.

Rough total: 26 working days. M1 and M2 are the ones worth starting this week;
everything else is cheaper once a profile can be trusted to unpack and boot.

## 5. Testing

- **Parser tests** are golden-file tests: five real images, expected volume
  table and offsets checked in as JSON (hashes only, never the images).
- **Runtime smoke** per profile: starts, `/etc/glversion` matches the requested
  version, busybox answers, `uci show` parses.
- **Behaviour tests** per model family: firewall default policy, QoS class
  names, DHCP ranges — the things that drift between firmware versions.
- **CI**: unit + T1 in GitHub Actions on x86_64 runners (qemu-user is fast);
  T2 nightly, because a full kernel boot per matrix cell is minutes, not
  seconds. Images come from the local mirror in CI, not from `fw.gl-inet.com`,
  so a vendor outage cannot redden a build.

## 6. Risks and non-goals

| Risk | Mitigation |
|---|---|
| Vendor kernels cannot boot on QEMU `virt` | T3 is a declared non-goal; T2 documents exactly what it cannot show (WiFi radios, hardware offload, NPU) |
| Firmware licence forbids redistribution | Images are fetched by hash into a local cache; the repo ships profiles and hashes only |
| Buildroot/glibc vs OpenWrt/musl differences bite | Per-family runtime quirks in the profile; T1 picks the interpreter from the rootfs, not from a guess |
| QEMU TCG is slow | T1 for breadth, T2 for depth; KVM only for x86 guests |
| Catalogue goes stale | `vrl catalog refresh` against the mirror's worker; timestamp shown in `vrl doctor` |

## 7. First slice (this week)

1. `vrl unpack` for FIT+UBI and RKAF, with the two parsers ported from today's
   probes and unit-tested against the five cached images.
2. `vrl create --model mt6000 --fw 4.11.0` → T1 instance with an overlay.
3. A test that asserts the instance reports `4.11.0` and that `switch` back to
   `4.9.4` keeps `/etc/config/network` intact.
4. `docs/limits.md` stating plainly what emulation does and does not reproduce —
   the page that stops the next person expecting a working WiFi driver.
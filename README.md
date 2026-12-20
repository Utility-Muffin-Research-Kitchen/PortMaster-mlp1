# PortMaster-mlp1

Leaf first-party optional app for managing PortMaster on the Miniloong Pocket 1.

This repo builds a small manager `.pak`. Users should install it through Pak Rat;
it is not intended to be part of the base Leaf SD release.

Current scope:

- MLP1 only.
- Stable upstream PortMaster only.
- Small online manager package.
- Upstream PortMaster, runtime bundles, armhf compatibility packs, and native
  helper tools are downloaded, generated, or published as release assets, not
  committed to git.

## Build

```sh
make native
make source-fixtures
make preference-fixtures
make multi-source-fixtures
make artwork-fixtures
make move-fixtures
make autoinstall-fixtures
make xylem-guard-smoke
make package-platform PLATFORM=mlp1
make dist-pakrat
```

The MLP1 package is assembled at:

```text
build/mlp1/package/PortMaster.pak
```

The Pak Rat-ready archive is assembled at:

```text
build/mlp1/PortMaster.mlp1.pak.zip
```

## Local Pak Rat Test

PortMaster should be exercised through a local Pak Rat feed before it is added
to the production Leaf store catalog:

```sh
make local-pakrat-feed
make pakrat-local-smoke
make update-failure-fixtures
```

`make local-pakrat-feed` writes a local-only catalog and artifacts under:

```text
build/local-pakrat-feed
```

`make pakrat-local-smoke` serves that feed on a temporary localhost port, asks
the Leaf launcher's Pak Rat helper to install `org.umrk.portmaster` into a temp SD root,
and verifies the installed pak. When the generated UI runtime artifact exists,
the staged test package's runtime lock is rewritten to the local feed too.
`make update-failure-fixtures` exercises the manager-owned GUI update failure
paths against a temporary SD/userdata root.

PortMaster is Pak Rat-owned. Leaf 0.14 (its `release/0.14` branch) exposes
`make stage-app APP=PortMaster-mlp1 DEVICE=mlp1` only for explicit developer
and acceptance staging (Leaf 1.x on xylem uses PortMaster-xylem instead).
PortMaster must remain absent from default
`STAGE_APPS`, release ZIPs, and `managed_apps`. Install, update, adoption, and
uninstall testing must still go through a Pak Rat catalog.

## Manager UI

The on-device manager is state-driven:

- `Launch PortMaster` is always the first row.
- If PortMaster is not launchable, the launch row stays visible but disabled
  with a short reason such as `Not installed` or `Setup needed`.
- `Install PortMaster` is shown only before the managed upstream GUI exists.
  That action performs the full user setup: upstream PortMaster install,
  managed UI runtime install when needed, Leaf patches, compatibility assets,
  artwork sync, and launcher rescan.
- `Repair PortMaster` is shown once PortMaster is installed. It is the recovery
  path for missing runtime, stale/missing manifest, missing Leaf patches, or
  compatibility asset drift. It also scans the installed ports on every card
  whose scan is stale, including scans made with an older scanner ruleset.
- `Update PortMaster` appears only when the manager has found a newer compatible
  stable GUI release.
- `Controller Layout` remains a normal user setting.
- `Default Install Card` opens a two-row source picker. Primary and Secondary
  remain visible; an unavailable card is disabled with its mount reason.
  The saved logical id controls only genuinely new installs.
- `Manage Ports` shows `Move packages` and lists authoritative installed packages across both available
  cards, including every launcher owned by a multi-launcher package. Selecting
  a safe package offers the other card as its destination. Manual launchers,
  shared ownership, incomplete/unsafe metadata, duplicate packages, and
  case-folded destination collisions remain visible but cannot be moved.
- `Troubleshooting` contains the detailed health check, manual update check,
  artwork refresh, pending-move recovery, logs, and paths. Managed refresh
  updates only wrapper-owned
  output whose digest still matches the provenance manifest. The separately
  confirmed Replace All action can overwrite untracked or user-modified
  artwork.

Game runtimes and armhf compatibility are not main-menu choices. Upstream
PortMaster manages game runtimes from inside its GUI; Leaf's armhf, SDL,
EGL/GLES, helper-tool, and wrapper compatibility is refreshed automatically
during install, repair, launch, and post-exit repair.

## Runtime Layout

The manager uses Leaf's runtime env contract:

```text
$USERDATA_PATH/portmaster
$ROMS_PATH/PORTS
$IMAGES_PATH/PORTS
```

On MLP1 it also resolves the aligned `SDCARD_PATHS`, `ROMS_PATHS`, and
`IMAGES_PATHS` lists into the logical `primary` and `secondary_sd` slots.
Configured-but-unmounted Secondary remains identifiable but is never scanned:
Linux availability requires an exact `/proc/self/mountinfo` mountpoint match,
not merely the stock mountpoint directory. Source state is re-resolved before
manager launch and each artwork action.

The wrapper exports the selected source as `HM_PORTS_DIR`/`HM_SCRIPTS_DIR` and
all available sources as `HM_PORTS_READ_DIRS`/`HM_SCRIPTS_READ_DIRS`.
PortMaster exposes its existing autoinstaller at
`$HM_PORTS_DIR/autoinstall`, which is the selected card's visible
`Roms/PORTS/autoinstall` directory. Copy PortMaster-format port ZIPs there
without extracting them, choose the same card under **Default Install Card**,
and open PortMaster. Successful ZIPs are removed and failed ZIPs remain for
retry. A public `PortMaster.zip` is left untouched because GUI updates must use
the manager-owned **Update PortMaster** action.

A port copied into `Roms/PORTS` as a plain folder and launch script, without
going through PortMaster, is patched on its first launch instead. Before each
port starts, `scripts/prepare-port-runtime.sh` checks whether the launch script
sources `control.txt` but lacks Leaf's `LEAF_PM_PORT_ENV=1` marker. If so, it
runs `launch.sh --refresh-stale-port-wrappers`, which applies the same Leaf
compatibility pass as a PortMaster install to every card whose port tree
changed since the last scan. Its log goes to
`/tmp/leaf-portmaster-launch-scan/portmaster-mlp1.log` so the manager's own log
is kept. `LEAF_PM_PATCH_ON_LAUNCH=0` turns this off. This patches the launch
script and binaries for Leaf; it does not register the port with PortMaster.

The pinned HarbourMaster overlay merges that inventory and tags each installed
record with its owning logical source. New installs use the selected source;
updates and uninstalls rebind to the existing package's owner. Duplicate
packages are conflicts, and last-known records from an unavailable card block
accidental duplicate installs. Each mutation rechecks the source mount,
device, content-filesystem identity, and volume fingerprint captured at
manager launch.

Generated launcher artwork provenance is stored beside the output:

```text
$IMAGES_PATH/PORTS/.portmaster-artwork.json
```

The resolver associates each launcher with its installed HarbourMaster
package, prefers that launcher's `gameinfo.xml` cover mapping, and uses the
shared `images_pm` screenshot cache only as a fallback. It rejects unsafe,
ambiguous, symlinked, or package-external artwork paths.

Managed PortMaster state lives under:

```text
$USERDATA_PATH/portmaster/PortMaster
$USERDATA_PATH/portmaster/runtime
$USERDATA_PATH/portmaster/compat
$USERDATA_PATH/portmaster/.leaf
```

The Default Install Card preference is stored in
`$USERDATA_PATH/portmaster/.leaf/preferences.json`; the advisory union
inventory is stored beside it as `installed-inventory.json`. Both remain on
Primary. If saved Secondary is unavailable, launch asks whether to use Primary
for that session and never rewrites the preference.

Cross-card package moves keep their durable state under:

```text
$USERDATA_PATH/portmaster/.leaf/moves/<operation_id>.json
```

The move unit is the complete HarbourMaster package, not one launcher. The
manager capability-probes the launcher, acquires its suspend inhibitor, revalidates
both filesystem identities, rejects symlinks/special files and FAT
case-collisions, checks per-filesystem free space, copies to hidden adjacent
staging, and reads every file back through SHA-256. It then reserves and
atomically relocates every launcher row through `relocate-games-v1`, publishes
data/artwork before launcher scripts, quarantines the complete source, and
waits for the launcher's reconciliation scan before deleting quarantine or the
journal. An interrupted committed move rolls forward on startup or through
`Troubleshooting > Recover Package Moves`; an unavailable or replaced card
leaves the journal pending without deleting either side.

Only package-owned `Roms/PORTS` content, launcher artwork, and the matching
artwork-provenance entries move. PortMaster control data, downloads, runtimes,
saves/configuration, the launcher database/socket, and Leaf system payloads stay
Primary-owned.

Diagnostic CLI equivalents are:

```sh
portmaster-mlp1 --ports-text
portmaster-mlp1 --move-capability
portmaster-mlp1 --move-port primary <package-slug> secondary_sd
portmaster-mlp1 --recover-port-moves
```

The manager also stores the global controller-layout preference there. Nintendo
is the default. Creating `$USERDATA_PATH/portmaster/x360` selects the X360
face-button layout; creating `$USERDATA_PATH/portmaster/nintendo` selects the
Nintendo layout. The app's Controller Layout screen manages those markers and
applies the selected SDL mapping to installed port launch scripts. The
PortMaster GUI itself uses a fixed GUI-only mapping with A/B swapped for the
MLP1 face-button labels; the global layout setting does not affect the GUI.

The `runtime` directory is for the Python runtime needed by upstream
PortMaster's Python UI on stock MLP1 firmware. It is installed from the
lock-pinned generated release asset or from an externally staged archive; the
repo does not vendor that binary payload. The UI currently uses stock MLP1 SDL
libraries from `/usr/lib` because the bundled `pysdl2-dll` SDL stack segfaulted
during device smoke testing.

Installed port scripts also source the Leaf PortMaster hook from upstream
`control.txt`. When the managed Python runtime exists, that hook creates a
temporary `/tmp/leaf-portmaster-python/python3` shim so PortMaster helper calls
such as `harbourmaster runtime_check` can download and verify game runtimes
without exporting Python runtime variables into every launched game. It also
puts a `/tmp/leaf-portmaster-display/fbset` first on `PATH` that reports the
display Leaf shows (`DISPLAY_WIDTH` x `DISPLAY_HEIGHT`) instead of the MLP1
panel's portrait 720x960, for ports that size themselves from `fbset`; see
`docs/compatibility.md`.

The same hook prepends `$USERDATA_PATH/portmaster/compat/tools/aarch64/bin` to
`PATH`. The MLP1 pak source-builds and bundles pinned aarch64 helpers there so
port patch scripts can use common tools without writing to the stock rootfs.

Stock MLP1 mounts the supported SD card as FAT32/vfat for this PortMaster
path. Single files at or above 4 GiB are not supported on that filesystem. The
manager preflights known-size GUI/runtime downloads, classifies FAT32-size and
free-space write failures, and appends those details under
`$USERDATA_PATH/portmaster/.leaf/logs/`; it does not install filesystem support
or persistent helpers into the stock OS/eMMC. The scanner also records
installed port files larger than 3.5 GiB for the doctor report.

On launch it sources:

```text
$SDCARD_PATH/.system/leaf/platforms/$PLATFORM/launcher/env.sh
```

when present. `SDCARD_PATH` may be supplied by the Leaf launcher, inferred from the
pak's own `Apps/<platform>/PortMaster.pak` location, or resolved from a single
Leaf-marked SD mount. If the SD root cannot be resolved unambiguously, launch
fails instead of guessing a mount path.

Useful smoke commands from a staged pak:

```sh
./launch.sh --ui-state-text
./launch.sh --doctor-text
./launch.sh --doctor-cfw-text
LEAF_PM_DOCTOR_MOUNT_TEST=1 ./launch.sh --doctor-cfw-text
LEAF_PM_DOCTOR_LOOP_STRESS=1 ./launch.sh --doctor-cfw-text
./launch.sh --install-portmaster
./launch.sh --repatch-portmaster
./launch.sh --check-portmaster-update
./launch.sh --check-portmaster-update-cached
./launch.sh --update-portmaster
./launch.sh --install-ui-runtime
./launch.sh --install-armhf-compat
./launch.sh --install-runtime-archive /path/to/portmaster-runtime.7z
./launch.sh --launch-portmaster
./launch.sh --install-source
./launch.sh --set-install-source primary
./launch.sh --set-install-source secondary_sd
./launch.sh --sync-port-artwork
./launch.sh --refresh-port-artwork
./launch.sh --replace-port-artwork
```

`--ui-state-text` prints the same top-level row model used by the GUI. It is
useful for ADB checks that need to prove menu state without launching SDL.

The host-side compatibility matrix writes report artifacts to SD userdata only:

```sh
make smoke-matrix
LEAF_PM_SMOKE_LOOP_STRESS=1 make smoke-matrix
LEAF_PM_SMOKE_PORTS=2048,SDLPoP make smoke-matrix
LEAF_PM_SMOKE_INTERACTIVE=1 LEAF_PM_SMOKE_PORTS=Duck-Dodge make smoke-matrix
```

Reports are published on the device at:

```text
$USERDATA_PATH/portmaster/.leaf/smoke/latest.tsv
$USERDATA_PATH/portmaster/.leaf/smoke/latest.json
$USERDATA_PATH/portmaster/.leaf/smoke/logs/
```

The matrix is passive by default: it runs the CFW doctor, checks runtime/tool
fixtures, validates representative installed port scripts and required files,
and records existing port log tails. It does not launch games automatically.
If `PortMaster.pak` is not installed, the harness exits as skipped before
loading or writing any PortMaster-specific device path.

## PortMaster GUI Updates

Leaf disables upstream PortMaster GUI self-update prompts during managed
launches with `LEAF_PM_DISABLE_SELF_UPDATE=1`. This does not use upstream
`--no-check`, so normal HarbourMaster source/catalog refreshes still run inside
the GUI.

When the wrapper starts and PortMaster setup is ready, the manager performs a
cached/due stable metadata check before showing the menu. Fresh cached results
are used immediately; due network checks use a short startup timeout so a slow
or captive network does not block the wrapper. If a newer compatible stable GUI
release is available, the manager alerts the user. Choosing `Later` suppresses
the modal for that same upstream version, while the `Update PortMaster` row
remains available as an explicit action.

The troubleshooting screen also exposes a manual `Check For Updates` action,
and CLI users can run `--check-portmaster-update`. Explicit checks bypass the
declined-version prompt suppression because the user asked for them. If an
update is accepted, the manager downloads `PortMaster.zip`, verifies the
upstream MD5, records a SHA-256 in the Leaf manifest, applies the Leaf patch set
in staging, backs up the current install, and promotes the patched tree. If
promotion succeeds but a post-promote step fails, the manager restores the
previous install before returning an error. Set
`LEAF_PM_ALLOW_UPSTREAM_SELF_UPDATE=1` only for developer debugging of the raw
upstream path.

Before promotion, the staged tree is structurally validated for the expected
Leaf markers in `PortMaster.sh`, `pugwash`, `control.txt`, `device_info.txt`,
HarbourMaster `hardware.py`, and the Leaf union-inventory overlay.

Manager-owned update state lives at:

```text
$USERDATA_PATH/portmaster/.leaf/gui-update-state.json
```

Update attempts are appended to:

```text
$USERDATA_PATH/portmaster/.leaf/logs/update.log
```

Successful checks are cached for 24 hours. Use
`LEAF_PM_FORCE_UPDATE_CHECK=1` to force a fresh metadata poll, or
`LEAF_PM_SKIP_UPDATE_CHECK=1` to skip the manager-owned startup check.
Failed candidates are suppressed for the same upstream version only while the
manager version and Leaf patch-set fingerprint are unchanged.

## UI Runtime Work

The PortMaster UI runtime is separate from PortMaster game runtimes and is
installed automatically by the manager's install/repair flows when needed. The
repo can fetch locked PyPI inputs used while building or experimenting with the
runtime:

```sh
make fetch-ui-runtime-sources
INCLUDE_OPTIONAL=1 make fetch-ui-runtime-sources
```

The production CPython runtime is built from locked source inputs:

```sh
make build-ui-runtime-cpython
```

Output:

```text
build/ui-runtime/cpython/portmaster-mlp1-ui-runtime-python310-aarch64-cpython-3.10.16.zip
build/ui-runtime/cpython/portmaster-mlp1-ui-runtime-python310-aarch64-cpython-3.10.16.json
```

For comparison smoke testing, a reference runtime zip can be built from the
known working Spruce CPython runtime plus locked PyPI wheels:

```sh
make build-ui-runtime-reference
```

Output:

```text
build/ui-runtime/reference/portmaster-mlp1-ui-runtime-python310-aarch64-reference.zip
build/ui-runtime/reference/portmaster-mlp1-ui-runtime-python310-aarch64-reference.json
```

That reference artifact is not a production Leaf supply-chain artifact. It is a
bridge for device testing while the CPython source/toolchain build is brought
up.

The intended production runtime is built from the locked CPython source tarball
inside the MLP1 toolchain container, then overlaid with the locked PyPI SDL
wheel:

```sh
make build-ui-runtime-cpython
```

Output:

```text
build/ui-runtime/cpython/portmaster-mlp1-ui-runtime-python310-aarch64-cpython-3.10.16.zip
build/ui-runtime/cpython/portmaster-mlp1-ui-runtime-python310-aarch64-cpython-3.10.16.json
```

## Armhf Compatibility Pack

Armhf support is automatic in the manager UI. Users do not install it from a
separate menu row. A clean Install PortMaster setup downloads the hash-locked
compatibility release asset, validates its embedded manifest, and installs it
atomically. Repair repeats that process when the pack is missing, damaged, or
outdated; launch is held in `Setup needed` until the locked pack is current.
Launch and post-exit flows then refresh the generated compatibility files and
port wrappers as needed.

The armhf compatibility pack is generated from Debian armhf packages in Docker,
plus a pinned Rockchip Mali 32-bit userspace blob for GLES ports. Package/file
provenance and Mali license metadata are written to the generated manifest:

```sh
make build-armhf-compat
```

Output:

```text
build/armhf-compat/portmaster-mlp1-armhf-compat-bookworm-mali-g13p0-box86-sdl2gl4es-20261113.zip
build/armhf-compat/portmaster-mlp1-armhf-compat-bookworm-mali-g13p0-box86-sdl2gl4es-20261113.json
```

The zip installs under:

```text
$USERDATA_PATH/portmaster/compat/armhf
```

It includes `bin/leaf-armhf-run`, which runs dynamic armhf programs through the
packaged loader and library path without writing to the stock rootfs. It also
includes a managed current `bin/box86`; wrapped port-bundled `box86` binaries
prefer this managed copy when present.

The generated Leaf hook and armhf executable wrappers default SDL's GLES loader
to `SDL_VIDEO_GL_DRIVER=libGLESv2.so`. This lets gmloader ports locate the
Rockchip Mali GLES library on MLP1 without per-port launch-script edits.

The pack's `libSDL2-2.0.so.0` is not Debian's. The build compiles the same
upstream release (2.26.5, source pinned by SHA-256) GLES-only, with Wayland,
KMSDRM and X11 like Debian's, and replaces Debian's library with it. Debian
builds SDL with desktop OpenGL, so a GL context created with SDL's defaults
asks for desktop GL 2.1; the Mali stack has no desktop GL and returns an
OpenGL ES 1.1 context, which has no shaders. gl4es ports (box86 games that load
gl4es as SDL's GL library) then fail to create shaders. A GLES-only SDL
defaults to an OpenGL ES 2.0 context, as handheld firmware does. The build
checks the generated `SDL_config.h` and records the source, CMake options and
binary hash under `sdl2` in the pack manifest; the Zlib license is installed
under `licenses/sdl2/`.

The build also applies `compat/sdl2/patches/`, which works around three gl4es
problems that appear when gl4es is SDL's GL library and SDL owns the EGL
context (gl4es is written around its own GLX layer). Without them Super Meat
Boy plays with sound but a black screen:

- gl4es reads the screen size once, when it loads and before any context
  exists, so it believes the window is 0x0, and `glBlitFramebuffer` onto the
  screen draws nothing. SDL registers gl4es's `set_getmainfbsize` callback and
  reports the current EGL surface size.
- gl4es keeps one cached copy of GL state for the whole process. A game that
  deletes its only context and creates a new one (Super Meat Boy does at
  startup) gets a context that no longer matches that cache, and nothing
  draws. SDL keeps that context alive and hands it back on the next create
  when the new request matches it (same config or one that serves it, same
  version, profile and flags, no sharing, no other live context); otherwise it
  destroys it and creates a fresh context as before.
- gl4es unbinds `GL_ARRAY_BUFFER` before its own blit draw only when an index
  buffer is bound too, so the blit quad is read from the game's vertex buffer.
  SDL's `glBlitFramebuffer`/`glBlitFramebufferEXT` from `SDL_GL_GetProcAddress`
  unbind it around gl4es's blit and restore it.

These apply only when the GL library exports `set_getmainfbsize` (gl4es), and
the port log then shows `Leaf: gl4es workarounds on`. Set
`LEAF_PM_GL4ES_SDL_FIXES=0` before launch to turn them off.

The Mali stack is the armhf `libmali-bifrost-g52-g13p0-wayland-gbm` deb from
the `home:amazingfate:libmali-rockchip` OBS repository, pinned by package
URL, size, and SHA-256 in `scripts/build-armhf-compat-pack.sh`. The generated
pack includes the upstream Debian copyright file under `licenses/mali/`; that
file contains the Arm Mali userspace driver EULA and redistribution notice
requirements.

That OBS repository is the only source of this armhf package. Upstream
`tsukumijima/libmali-rockchip` GitHub releases ship only arm64 debs, and the
raw armhf blobs in its older tags are not byte-identical to the packaged
`libmali.so.1.9.0`. OBS rebuilds the package in place, under the same version
and file name, whenever Debian Testing moves. A rebuild recompiles the
open-source `libmali-hook.so.1.9.0` and the GL wrapper libraries under `mali/`,
so the deb and hook hashes change while the proprietary Arm driver does not,
and the build stops at the deb hash check. To re-pin after that:

1. Download the deb from `MALI_DEB_URL` and extract it with `dpkg-deb -x`.
2. Check that `usr/lib/arm-linux-gnueabihf/libmali.so.1.9.0` still matches
   `MALI_BLOB_SHA256` and `MALI_BLOB_SIZE`, and that the copyright file still
   matches `MALI_COPYRIGHT_SHA256`. They identify the `g13p0-01eac0` driver
   that Leaf's kernel GPU driver needs, and its EULA. If either one changed,
   stop: that is a different driver or license, not a rebuild.
3. Check that the hook and the `mali/` wrappers export the same dynamic symbols
   as the previous deb (`readelf --dyn-syms`), and that none needs a `GLIBC_`
   version newer than Bookworm's 2.36 (`readelf -V`). Debian Testing is ahead
   of Bookworm, so a later rebuild can raise that floor.
4. Update `MALI_DEB_SHA256`, `MALI_DEB_SIZE`, `MALI_HOOK_SHA256`, and the
   re-pin date in the script comment.

Re-pinning changes the build, not what devices install. Clean installs and
repairs download the release asset named in `locks/armhf-compat.lock.json`,
and that lock's `mali` block keeps the deb and hook hashes the published asset
was built from. Before you publish a pack built from a re-pinned deb, give it a
new `VERSION`, repeat the tier 2 GLES device smoke, and update the lock.
Devices compare only the version string to decide whether their pack is
current, so a rebuilt pack under the old version never reaches devices that
already have one.

The build keeps each verified deb at `.cache/mali/<sha256>.deb` and uses it
before downloading, so a checkout that has built once keeps building after OBS
rebuilds the package. `make clean` leaves the cache alone. To check that OBS
still serves the pinned deb, delete the cached file and build again.

Before PortMaster launch, the manager runs the scanner for each available SD
source whose port-tree stamp or scan artifacts are stale. After the upstream
GUI exits, it scans only the source or sources whose port tree changed:

```text
scripts/scan-and-fix-port-elfs.sh
```

That scanner calls `scripts/write-leaf-runtime-hook.sh` to refresh
`$USERDATA_PATH/portmaster/PortMaster/leaf-armhf-env.sh`, ensures upstream
`control.txt` sources it, and records installed armhf port ELFs in
source-specific artifacts:

```text
$USERDATA_PATH/portmaster/.leaf/armhf-scan.primary.json
$USERDATA_PATH/portmaster/.leaf/armhf-scan.primary.tsv
$USERDATA_PATH/portmaster/.leaf/armhf-scan.primary.manifest
$USERDATA_PATH/portmaster/.leaf/armhf-scan.secondary_sd.json
$USERDATA_PATH/portmaster/.leaf/armhf-scan.secondary_sd.tsv
$USERDATA_PATH/portmaster/.leaf/armhf-scan.secondary_sd.manifest
```

The unsuffixed paths remain a latest-scan mirror for Doctor and support
bundles:

```text
$USERDATA_PATH/portmaster/.leaf/armhf-scan.json
$USERDATA_PATH/portmaster/.leaf/armhf-scan.tsv
$USERDATA_PATH/portmaster/.leaf/armhf-scan.manifest
```

Normal launch uses a fast scan: installed `.sh` launchers plus likely binary
and library locations are checked, while large asset trees are skipped. The
scanner keeps an incremental manifest keyed by its internal `RULESET_VERSION`,
scan mode, compatibility-pack availability, SDL shim availability, and
`Roms/PORTS` path; unchanged files are skipped on warm runs. Manifest v2 also
records generic SDL2 fullscreen tags, so replacing only a port binary can still
invalidate the related script decision. Set
`LEAF_PM_SCAN_NO_CACHE=1` to ignore the old manifest and write a fresh one, or
set `LEAF_PM_FULL_PORT_SCAN=1` when running
`scripts/scan-and-fix-port-elfs.sh` manually to force the older exhaustive walk
of every file under `Roms/PORTS` without reading or writing the manifest. The
wrapper also stores a cheap top-level `Roms/PORTS` stamp per source so repeated
PortMaster open/close cycles skip port repair, artwork sync, and launcher rescan when no
ports changed. The stamp includes the scanner's `RULESET_VERSION`, so after a
Pak update that bumps it, every source reads as stale once: the next PortMaster
launch or Repair scans installed ports again with the new rules. Bump
`RULESET_VERSION` whenever a scanner change should reach ports that are already
installed.

## Native Compatibility Tools

The MLP1 package builds a small aarch64 native tool payload with the MLP1
Buildroot toolchain:

```sh
make build-aarch64-tools
```

Output:

```text
build/mlp1/compat/tools/aarch64/bin/rsync
build/mlp1/compat/tools/aarch64/bin/zip
build/mlp1/compat/tools/aarch64/manifest.json
```

The payload currently includes:

- `rsync` 3.2.7, built from locked upstream source with bundled zlib and popt,
  ACL/xattr/iconv/compression extras disabled, and only the device libc as a
  runtime dependency.
- `zip` 3.0, built from locked Info-ZIP source with only the device libc as a
  runtime dependency.

Install and repair copy these tools to:

```text
$USERDATA_PATH/portmaster/compat/tools/aarch64/bin
```

The pak carries tool licenses under `LICENSES/rsync/` and `LICENSES/zip/`.

Dynamic armhf executables that require `/lib/ld-linux-armhf.so.3` are moved to
`.leaf-armhf/` beside the original file and replaced with a shell wrapper that
executes them through `bin/leaf-armhf-run`. Armhf shared objects, such as
libretro cores, are reported but not rewritten.

Installed `.sh` launchers are also patched with a small SD environment block so
upstream PortMaster scripts resolve `XDG_DATA_HOME`, `PORTMASTER_CONTROLFOLDER`,
and common quoted or unquoted `GAMEDIR=/$directory/ports/...` or
`PORTDIR=/$directory/ports` paths to the active SD-managed PortMaster tree
instead of `/roms/ports` on the stock rootfs.

Libretro-style PortMaster launchers, such as 2048, are normalized in the same
pass. Upstream scripts usually hardcode firmware-specific RetroArch locations
like `/usr/bin/retroarch`; the scanner rewrites those `retroarch -L ...` launch
lines to `leaf_pm_run_retroarch -L ...`, which uses Leaf's SD-managed
`$LEAF_PM_RETROARCH_BIN` and config path.

The same scan patches installed aarch64 Godot 4.3 shell launchers with a
Leaf-only Wayland block. MLP1 already has Leaf's Weston compositor running, so
patched Godot scripts bypass PortMaster's nested Westonpack launch path and run
directly against the active Wayland display. When present, the EGL/GLES
compatibility shim is prepended only for that direct Godot command so armhf and
non-Godot ports do not inherit the aarch64 graphics shim. Direct Godot launches
keep the stock Mali userspace that matches Leaf's running compositor by default;
set `LEAF_PM_GODOT_USE_MALI_COMPAT=1` for an explicit diagnostic opt-in to the
SD-installed aarch64 Mali bundle. The scanner also guards Westonpack cleanup
calls for those Godot launchers, because cleaning up a nested compositor that
was never started can disturb Leaf's real Wayland runtime.

Godot 4.2.2 PortMaster launchers are upgraded to the upstream `godot_4.3`
runtime before that direct Wayland path runs, because the 4.2.2 aarch64 runtime
only advertises X11/headless display drivers. Set
`LEAF_PM_GODOT_422_WAYLAND_UPGRADE=0` to keep the original runtime for a
specific diagnostic launch.

The scanner also handles direct Godot/SDL2 launchers such as Songo #5. Those
ports do not call Westonpack, so the scanner wraps their direct
`"$GAMEDIR/runtime/$runtime" --main-pack ...` command with the same SD-managed
Mali/EGL/Wayland environment. If the port did not already specify a window mode
or resolution, the helper adds `--resolution 960x720`; it deliberately avoids
`-f`, which uses the MLP1's native portrait KMS framebuffer and mangles
landscape content.

Generic SDL2 fullscreen is handled separately from Godot. The scanner tags
installed aarch64 and armhf port ELFs that link `libSDL2-2.0.so`, then injects a
script-wide `LEAF_PM_SDL2_FULLSCREEN_ENV=1` block into the owning launcher. The
generated hook preloads `compat/sdl2/aarch64/leaf-sdl2-fullscreen.so` for native
aarch64 games and passes the armhf shim through `LEAF_PM_ARMHF_PRELOAD` for
`leaf-armhf-run`. This covers ports such as SDLPoP whose final game command is
inside a pipeline rather than a simple regex-friendly launch line. Opt out with
`LEAF_PM_SDL_FORCE_FULLSCREEN=0`, with
`$USERDATA_PATH/portmaster/sdl2-fullscreen-optout.txt`, or with the repo-side
opt-out list for known special cases such as Ship of Harkinian.

Ren'Py launchers are also routed into the aarch64 SDL2 fullscreen shim when they
mount a `renpy_*.squashfs` runtime and run `startRENPY`, since the runtime ELF is
not visible to the installed-port scan until launch time.

Neverball-family launchers get a data-layout compatibility pass when older
Neverball/Neverputt binaries expect material textures in `data/mtrl` but the port
ships them in `data/textures/mtrl`. The scanner creates a copy alias rather than
a symlink so the result remains valid on FAT32 SD cards.

Love/Loxel projects that request a window from `Project.width`/`Project.height`
also get a display-fit pass. The scanner leaves the game world resolution alone
and clamps only the Love window to the active Leaf display, so wide projects can
letterbox instead of being cropped on the right edge.

The scanner also owns narrow runtime compatibility rules for installed launch
scripts. One native-display rule targets Gothic/Machismo launchers on Leaf.
When `compat/drm/aarch64/leaf-drm-rotate.so` is installed, the generated hook can
opt those launchers into Vulkan during Leaf's direct-DRM handoff. The launcher marks
that handoff with `JAWAKA_DIRECT_DRM=1`, so the hook preloads the DRM ioctl
rotation shim without trying to stop Leaf/Weston from inside the child port
script. Manual adb runs can still force the path with
`LEAF_PM_GOTHIC_MACHISMO_VULKAN_ROTATE=1`. The shim makes the Mali
`VK_KHR_display` path see a `960x720` landscape mode, rotates each present
through RGA into the real `720x960` scanout, and stores all state in
per-process/tmp kernel objects. The hook prefers the SD-installed g29 Mali
compat directory as its Vulkan stack when its generated `rk_vk_g29.json` is
present, so the packaged path does not depend on stock ICD metadata or a
reboot-cleared `/tmp` test directory. Without the launcher handoff, explicit manual
opt-in, or the installed shim, the scanner block falls back to
`GOTHIC_BACKEND=gles`.

The generated block does not depend on `CFW_NAME`, because direct launcher port
launches and source-built local installs may not inherit the PortMaster GUI
environment. It forwards `GOTHIC_BACKEND`, `LD_PRELOAD`, `LEAF_DRM_ROTATE`,
`SDL_VIDEODRIVER`, `VK_ICD_FILENAMES`, and `VK_LOADER_LAYERS_DISABLE` through
the final `env` launcher so `sudo`-based setups do not scrub the Vulkan
direct-display configuration.

Love 11.5 launchers receive a generic runtime-library normalization block. If a
port runs a bundled `love` binary but ships only part of the Love library set,
the scanner appends upstream PortMaster's SD-installed
`runtimes/love_11.5/libs.aarch64` directory to `LD_LIBRARY_PATH`, after any
port-local library path. This lets ports keep their own bundled libraries while
falling back to the hash-pinned upstream Love runtime for libraries such as
`libmodplug.so.1`.

Java Westonpack launchers receive a runtime-family normalization block. This
includes Java 17 ports such as Shattered Pixel Dungeon and older Java 8/JDK8
ports. They continue to use Westonpack's nested
Weston/Xwayland/Crusty/gl4es bridge, but the hook clears inherited
`SDL_VIDEODRIVER` and points Java2D at SD-installed PortMaster/Leaf fonts
through `JAVA_TOOL_OPTIONS`. This covers LWJGL Java ports that otherwise fail
before creating a GL context, crash in Crusty's native backend setup, or hit
Java 8's `No fonts found` fatal error. On MLP1, the same hook also treats
Crusty's SDL host as a direct-DRM path: it sets `CRUSTY_RESOLUTION` from the
Leaf display size, preloads the packaged DRM rotate shim through
`WRAPPED_PRELOAD`, and temporarily stops host Weston unless the launcher already
performed the direct-DRM handoff. Existing Java 8 launcher markers and
`LEAF_PM_JAVA8_*` overrides remain supported.

SDL3 games that draw through the firmware's SDL2 (aurora ports such as
Dusklight and Super Smash Bros. Melee, which bundle bmdhacks' SDL3 with an
`sdl2` video backend and set `SDL_VIDEODRIVER=sdl2`) render with GLES, and the
MLP1's stock `g13p0` Mali faults on them, which shows as blocky, overlapping
squares. `mod_Leaf.txt` wraps PortMaster's `pm_platform_helper`, which ports
call right before starting the game, so the hook can run them on Leaf's g29
Mali with Weston stopped: SDL2 draws through kmsdrm and the DRM rotate shim
turns the panel landscape. Dusklight then renders without faults at its full
30 fps. Weston comes back when the port exits. The hook skips this while HDMI
is connected, and `LEAF_PM_SDL3_ON_SDL2_DIRECT_DRM=0` turns it off. See
`docs/compatibility.md` for the measurements.

Whenever the hook stops Weston or Leaf for a direct-DRM port, it restarts them
with a boot-like environment rather than the port's, so a port's preloads and
Mali driver never leak into the compositor or launcher.

MLP1 stock ships a 64-bit `g13p0` Mali userspace blob that can fault under some
Godot 4 content and is too old for the Gothic/Machismo Vulkan rotation path.
`make package-mlp1` therefore builds a small aarch64 Mali compat bundle from the
pinned JeffyCN `libmali-next` `libmali-bifrost-g52-g29p1.so` blob. Install/repair
copies `libmali.so.1`, `rk_vk_g29.json`, and `manifest.json` to SD user data and
removes stale g24 compat files from earlier installs. The Godot hook only uses
that directory when `LEAF_PM_GODOT_USE_MALI_COMPAT=1` is set; the
Gothic/Machismo Vulkan rotation hook uses it for direct-display Vulkan
launches.

`make package-mlp1` also builds `compat/drm/aarch64/leaf-drm-rotate.so`. That
shim links only libc and resolves `librga.so.2` dynamically inside the target
process, so it does not add a persistent system dependency or modify stock
graphics files.

It also builds `compat/port/aarch64/leaf-port-shim.so` and, through a Debian
armhf cross compiler (`make build-armhf-port-shim`),
`compat/port/v8l/leaf-port-shim.so`. The hook preloads both through one
`compat/port/$PLATFORM/leaf-port-shim.so` path. The shim lets ports set
`SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS` themselves although Leaf's launcher
already exports it, and keeps ports from writing the PWM rumble motor directly;
see `docs/compatibility.md`.

After the post-exit scan, the manager sends the Leaf launcher a non-fatal
`scan-library` IPC request through `jawaka-platformctl` so newly installed
PortMaster `.sh` launchers appear in the Ports list without restarting the
launcher stack.

## Spruce Binary Closure

Spruce's PortMaster package is tracked as an inventory plus an explicit closure
report:

```sh
scripts/inventory-spruce-portmaster.sh
make spruce-bin-closure
```

The closure report lives at:

```text
docs/generated/spruce-portmaster-bin-closure.tsv
```

The generator fails if any Spruce-provided row is unresolved. Dynamic 32-bit
PortMaster game-port compatibility is tracked separately from this report.

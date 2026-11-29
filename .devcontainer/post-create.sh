#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Runs once after the dev container is created. Reports what the container and
# the host can actually support, and warms up the Gradle wrapper.
#
# What it no longer does, and why: the Android SDK, the emulator and the Tier 2
# system image are in the image now (Dockerfile), not installed into a volume
# here; and the ownership/group repair it used to do is the job of
# `sudo host-access` (postStartCommand), which the shared build image provides.
# builder has no other sudo, so nothing here may need it.
#
# Idempotent and non-fatal past the toolchain check: a warning here must not
# leave VS Code reporting a broken container.

set -euo pipefail

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\n\033[1;33m!!  %s\033[0m\n' "$*"; }

log "Toolchain"
java -version
echo "ANDROID_HOME=${ANDROID_HOME}"
# Informational only, so a failure warns instead of failing the container. It
# has failed once, on a first start, while other containers were using the
# shared ~/.android volume (sdkmanager keeps its own CLI in there); a re-run
# passed. `sed -n`, not `head`: head stops reading early, and under pipefail
# the writer's SIGPIPE would fail the script.
if ! sdkmanager --list_installed 2>/dev/null | sed -n '/Installed packages/,$p'; then
  warn "sdkmanager --list_installed failed; re-run it by hand. The SDK itself is in the image."
fi
adb version | sed -n 1p

# --- Virtualisation report ------------------------------------------------------
# Fail loudly rather than silently degrading to a software-rendered emulator that
# nobody can wait for. postStartCommand (`sudo host-access`) runs before this and
# puts builder into the group that owns /dev/kvm; a shell started before that
# does not have the group yet, so the check reads the device's mode and group.
log "Hardware virtualisation (Tier 2, emulator inside this container)"
if [[ -e /dev/kvm ]]; then
  kvm_gid="$(stat -c '%g' /dev/kvm)"
  if id -G | tr ' ' '\n' | grep -qx "${kvm_gid}" || [[ -r /dev/kvm && -w /dev/kvm ]]; then
    echo "/dev/kvm (gid ${kvm_gid}) is accessible — in-container emulator should work."
    echo "Expect a nested-virtualisation warning and reduced speed; that is normal in WSL2."
  else
    warn "/dev/kvm exists but $(id -un) is not in its group (gid ${kvm_gid}) yet."
    echo "  Open a new terminal (host-access changed the groups after this shell started),"
    echo "  or run 'sudo host-access' and then open one."
  fi
else
  warn "/dev/kvm is not present in this container. Tier 2 (in-container emulator) is unavailable."
  echo "  Requires: Windows 11, nestedVirtualization=true in %USERPROFILE%\\.wslconfig,"
  echo "  Docker Engine inside the WSL2 distro (not Docker Desktop), and"
  echo "  \"runArgs\": [\"--device=/dev/kvm\"] in devcontainer.json."
  echo "  Tier 1 (./gradlew test) and Tier 3 (emulator on the Windows host) are unaffected."
fi

# --- GitHub CLI -----------------------------------------------------------------
log "GitHub CLI"
gh --version | sed -n 1p
if [[ -n "${GH_TOKEN:-}" || -n "${GITHUB_TOKEN:-}" ]]; then
  echo "GH_TOKEN/GITHUB_TOKEN is set in the environment."
elif gh auth status >/dev/null 2>&1; then
  echo "Authenticated."
else
  echo "Not authenticated. Only needed for gh inside the container; 'gh auth login' if so."
fi

# --- Gradle warm-up -------------------------------------------------------------
# Non-fatal on purpose. A failed warm-up must not fail the whole postCreateCommand
# — everything above it has already succeeded, and the wrapper can be retried by
# hand.
if [[ -x ./gradlew ]]; then
  log "Gradle wrapper warm-up"
  if ! ./gradlew --version; then
    warn "Gradle wrapper download failed — the container is otherwise fine."
    echo "  On an IPv6-only network this is expected and not fixable from here:"
    echo "  services.gradle.org redirects to downloads.gradle-dn.com, which has no"
    echo "  AAAA record, so the distribution zip is unreachable over IPv6."
    echo "  Maven Central and dl.google.com are dual-stack, so once the wrapper's"
    echo "  distribution is cached in ~/.gradle (the shared gradle-cache volume),"
    echo "  builds work again. Re-run ./gradlew from a network with IPv4."
  fi
fi

log "Dev container ready"

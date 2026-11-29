# SPDX-License-Identifier: GPL-3.0-or-later
#
# Podsilo development container: the shared Android build image plus what only
# this repository uses.
#
# The toolchain - JDK 21, the Android SDK (platforms 37.x, build-tools 37.0.0,
# platform-tools), the emulator, git, gh, the Docker CLI with Compose, Node.js -
# comes from ghcr.io/drehtuer/android-emulator, built in the BuildContainers
# repository and shared with the other Android apps
# (https://github.com/drehtuer/BuildContainers). CI builds in
# ghcr.io/drehtuer/android, which is exactly the layers that image starts from,
# so a red CI build reproduces here. Renovate moves both digests together.
#
# The user is `builder` (uid 1001 in the image; the devcontainer CLI remaps it to
# the host user at start). builder has no general sudo: `sudo host-access` (run by
# postStartCommand) is the one root command, and it joins the groups of the
# host's /dev/kvm and Docker socket. Anything else this container needs belongs
# in this file, not in an `apt-get` inside a running container.
#
# What this layer adds, and why it is not in the shared image (no other
# repository uses it):
#
#   - yamllint, shellcheck, asciidoctor: the three linters ci.yml runs before
#     Gradle. CI runs them on an ubuntu-26.04 runner from the same archive this
#     image comes from (ubuntu:26.04), so the versions agree - a linter that
#     disagrees with the container is worse than none.
#   - kramdown-asciidoc, Antora, asciidoctor-kroki: the documentation site
#     (antora-playbook.yml), same pins as .github/workflows/docs.yml.
#   - python3 + python3-yaml, for checking YAML by hand.
#   - The Android 35 Google APIs system image for the Tier 2 emulator
#     (scripts/emulator-start.sh). The shared image carries API 37 ATD, which
#     strips system apps the device tests may rely on (DocumentsUI for SAF);
#     moving to it is an open question, not a given (backlog.adoc).

FROM ghcr.io/drehtuer/android-emulator:latest@sha256:9e4f412aa633464b6cb3165778ccfc694fb5bc95ea8b63da641120c4ab90dd0d

USER root

ARG DEBIAN_FRONTEND=noninteractive

# PINNED TO 0.18.x ON PURPOSE, and do not let a bump past 1.0 through: 1.x
# targets Asciidoctor.js 3, while Antora 3.1 bundles 2.x, so the two load fine
# and then fail at render time with `block.$!= is not a function` - an error that
# names neither the extension nor the version. Keep all three in step with
# .github/workflows/docs.yml.
ARG ANTORA_VERSION=3.1.10
ARG ASCIIDOCTOR_KROKI_VERSION=0.18.1
ARG KRAMDOWN_ASCIIDOC_VERSION=2.1.1

ARG SYSTEM_IMAGE="system-images;android-35;google_apis;x86_64"

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      asciidoctor \
      python3 \
      python3-yaml \
      shellcheck \
      yamllint \
 && rm -rf /var/lib/apt/lists/* \
 && gem install --no-document "kramdown-asciidoc:${KRAMDOWN_ASCIIDOC_VERSION}" \
 && npm install -g --ignore-scripts --no-fund --no-audit \
      "antora@${ANTORA_VERSION}" "asciidoctor-kroki@${ASCIIDOCTOR_KROKI_VERSION}" \
 && npm cache clean --force \
 # One RUN for all of it, so the permissions are set in the same layer as the
 # files (a later chgrp would store the image twice); group `toolchain` so
 # builder keeps write access after the UID remap.
 && sdkmanager --install "${SYSTEM_IMAGE}" > /dev/null \
 && rm -rf /root/.android /tmp/* \
 && chgrp -R toolchain "${ANDROID_HOME}/system-images" \
 && chmod -R g+rwX "${ANDROID_HOME}/system-images"

USER builder

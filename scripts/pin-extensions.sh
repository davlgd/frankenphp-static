#!/usr/bin/env bash
# Fetch extensions at their pinned commit and make craft.yml use them.
# Usage: scripts/pin-extensions.sh <list> <craft.yml> <archives-dir> <archives-dir-in-container>
set -euo pipefail

list="${1:?list}" craft="${2:?craft.yml}" archives="${3:?archives dir}" mount="${4:?container dir}"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

urls="  custom-url:"
while read -r name repository commit version; do
	[[ -z "${name}" || "${name}" == "#"* ]] && continue
	echo "ext-${name} ${version} (${commit})"
	src="${tmp}/ext-${name}"
	git init -q "${src}"
	git -C "${src}" fetch -q --depth 1 "https://github.com/${repository}.git" "${commit}"
	git -C "${src}" -c advice.detachedHead=false checkout -q FETCH_HEAD
	# GitHub archives leave submodules out, and xlswriter needs its own
	git -C "${src}" submodule --quiet update --init --recursive --depth 1
	archive="ext-${name}-${version}-${commit:0:8}.tar.gz"
	tar -czf "${archives}/${archive}" --exclude .git -C "${tmp}" "ext-${name}"
	urls+=$'\n'"    - \"ext-${name}:file://${mount}/${archive}\""
	sed -i.orig "/^ *- \"ext-${name}:/d" "${craft}"
done <"${list}"

if grep -E '^ *- "ext-' "${craft}"; then
	echo "The upstream craft.yml overrides extensions missing from ${list}" >&2
	exit 1
fi
grep -qx 'download-options:' "${craft}" || { echo "No download-options in craft.yml" >&2; exit 1; }
while IFS= read -r line || [ -n "${line}" ]; do
	printf '%s\n' "${line}"
	[ "${line}" != "download-options:" ] || printf '%s\n' "${urls}"
done <"${craft}" >"${tmp}/craft.yml"
cp "${tmp}/craft.yml" "${craft}"
rm -f "${craft}.orig"

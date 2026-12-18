#!/usr/bin/env bash
# Build a mostly static (glibc) linux/amd64 FrankenPHP binary for one PHP version.
# Usage: scripts/build.sh <php-version>     Requires: docker, git, curl
set -euo pipefail

php_version="${1:?usage: build.sh <php-version>}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=versions.env
source "${root}/versions.env"

src="${root}/work/frankenphp"
out="${root}/output"
rm -rf "${root}/work"
mkdir -p "${root}/work/downloads" "${out}"

echo "::group::Fetch pinned sources"
git clone --quiet --depth 1 --branch "v${FRANKENPHP_VERSION}" https://github.com/php/frankenphp.git "${src}"
commit="$(git -C "${src}" rev-parse HEAD)"
if [ "${commit}" != "${FRANKENPHP_COMMIT}" ]; then
	echo "v${FRANKENPHP_VERSION} points to ${commit}, expected ${FRANKENPHP_COMMIT}" >&2
	exit 1
fi

amqp="ext-amqp:v${AMQP_VERSION}:https://github.com/php-amqp/php-amqp.git"
sed -i.orig "s|\"ext-amqp:[^\"]*\"|\"${amqp}\"|" "${src}/craft.yml"
rm "${src}/craft.yml.orig"
if ! grep -qF "\"${amqp}\"" "${src}/craft.yml"; then
	echo "No ext-amqp source to replace in the upstream craft.yml" >&2
	exit 1
fi

# build-static.sh fetches a moving nightly unless dist/spc already exists
archive="${root}/work/spc.tar.gz"
curl -fsSL --retry 5 -o "${archive}" \
	"https://github.com/crazywhalecc/static-php-cli/releases/download/${SPC_VERSION}/spc-linux-x86_64.tar.gz"
echo "${SPC_SHA256}  ${archive}" | sha256sum --check
tar -xzf "${archive}" -C "${root}/work" spc
chmod +x "${root}/work/spc"
echo "::endgroup::"

echo "::group::Build the toolchain image"
docker buildx build --load --platform linux/amd64 \
	--build-context "${BUILDER_IMAGE}=docker-image://${BUILDER_IMAGE%:*}@${BUILDER_DIGEST}" \
	--build-arg "FRANKENPHP_VERSION=${FRANKENPHP_VERSION}" \
	--build-arg LIBC=gnu \
	--tag frankenphp-static-builder:local \
	--file "${src}/static-builder.Dockerfile" "${src}"
echo "::endgroup::"

docker run --rm --platform linux/amd64 --ulimit nofile=8192:8192 \
	-v "${out}:/output" \
	-v "${root}/work/spc:/go/src/app/dist/spc:ro" \
	-v "${root}/work/downloads:/go/src/app/dist/downloads" \
	-e OUTPUT_DIR=/output \
	-e SPC_LOGS_DIR=/output/log \
	-e "PHP_VERSION=${php_version}" \
	-e GITHUB_TOKEN \
	frankenphp-static-builder:local

name="frankenphp-${FRANKENPHP_VERSION}-php${php_version}-linux-x86_64-gnu"
mv "${out}/frankenphp-linux-x86_64" "${out}/${name}"

# Exact version and hash of every source static-php-cli resolved for this build
cp "${root}/work/downloads/.cache.json" "${out}/${name}.sources.json"

# Expected extensions, for scripts/test.sh (build-static.sh adds ffi on glibc)
sed -n 's/^extensions: "\(.*\)"$/\1,ffi/p' "${src}/craft.yml" >"${out}/extensions.txt"

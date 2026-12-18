# frankenphp-static

Builds [FrankenPHP](https://frankenphp.dev) for GNU/Linux amd64 from a pinned release, with one binary per PHP version. PHP, Caddy, the extensions and their libraries are linked statically; the host only needs glibc 2.28 or later and `libgcc_s`. It does not run on musl systems such as Alpine.

The build reuses the upstream [`static-builder.Dockerfile`](https://github.com/php/frankenphp/blob/main/static-builder.Dockerfile) and `build-static.sh`, with the default extensions and Caddy modules. The only change is the source of some PHP extensions, see below.

## Versions

Everything pinned lives in [`versions.env`](versions.env): FrankenPHP (tag and commit), PHP, static-php-cli (version and checksum) and the builder image digest.

Upstream builds several PHP extensions from development branches. Here they are pinned to a commit in [`extensions/`](extensions), one list per PHP version: published releases wherever one builds, and for PHP 8.6 a fixed commit (`-dev`) for the extensions whose fixes are not released yet. When such a release comes out, update its line with the commit of the tag.

The rest is resolved at build time: Go, xcaddy, the Caddy modules, the libraries and the other PHP extensions. Two builds are therefore not identical; each release ships a `.sources.json` per binary listing the sources static-php-cli used.

## Build and release

```console
gh workflow run build.yml                  # build and test only
gh workflow run build.yml -f tag=v1.14.2   # then create the release if every build passes
```

The tag is the FrankenPHP version, with a numeric suffix (`v1.14.2-2`) to release again for a new PHP version.

On a Linux amd64 host with Docker: `scripts/build.sh 8.6.1`, the binary lands in `output/`.

## Use

```console
gh release download v1.14.2-2 -p '*php8.6.1*' -p SHA256SUMS
sha256sum --check --ignore-missing SHA256SUMS
chmod +x frankenphp-*
./frankenphp-1.14.2-php8.6.1-linux-x86_64-gnu php-server --root public/
```

PHP looks for CA certificates in `/etc/ssl/cert.pem` and `/etc/ssl/certs`. On RHEL 8 and derivatives, outgoing HTTPS fails until you set `SSL_CERT_FILE=/etc/pki/tls/certs/ca-bundle.crt`.

## Deploy on Clever Cloud

[`examples/clever-cloud`](examples/clever-cloud) runs on the [Linux runtime](https://www.clever.cloud/developers/doc/deploy/applications/linux/): mise installs the binary from the GitHub release, and its `run` task starts FrankenPHP on `$PORT`. Copy the folder to its own git repository, then:

```console
clever create --type linux my-frankenphp-app
clever deploy
```

Change `asset_pattern` in `mise.toml` to select another PHP version.

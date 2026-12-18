# frankenphp-static

Builds [FrankenPHP](https://frankenphp.dev) for GNU/Linux amd64 from a pinned release, with one binary per PHP version. PHP, Caddy, the extensions and their libraries are linked statically; only glibc (2.28 or later) is required on the host. It does not run on musl systems such as Alpine.

The build reuses the upstream [`static-builder.Dockerfile`](https://github.com/php/frankenphp/blob/main/static-builder.Dockerfile) and `build-static.sh` unmodified, with the default extensions and Caddy modules.

## Versions

Everything pinned lives in [`versions.env`](versions.env): FrankenPHP (tag and commit), PHP, static-php-cli (version and checksum) and the builder image digest. Some libraries and PHP extensions are still resolved by static-php-cli at build time, so two builds are not bit-for-bit identical.

## Build and release

```console
gh workflow run build.yml                  # build and test only
gh workflow run build.yml -f tag=v1.14.2   # then create the release if every build passes
```

The tag is the FrankenPHP version, with a numeric suffix (`v1.14.2-2`) to release again for a new PHP version.

On a Linux amd64 host with Docker: `scripts/build.sh 8.6.1`, the binary lands in `output/`.

## Use

```console
gh release download v1.14.2 -p '*php8.6.1*' -p SHA256SUMS
sha256sum --check --ignore-missing SHA256SUMS
chmod +x frankenphp-*
./frankenphp-1.14.2-php8.6.1-linux-x86_64-gnu php-server --root public/
```

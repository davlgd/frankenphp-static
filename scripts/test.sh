#!/usr/bin/env bash
# Check that a built binary runs, has every expected extension and serves PHP.
# Usage: scripts/test.sh <binary> <frankenphp-version> <php-version> <extensions-file>
set -euo pipefail

bin="$(realpath "${1:?binary}")"
frankenphp_version="${2:?FrankenPHP version}"
php_version="${3:?PHP version}"
extensions="$(cat "${4:?extensions file}")"
port=8089

tmp="$(mktemp -d)"
server=""
cleanup() {
	[ -z "${server}" ] || kill "${server}" 2>/dev/null || true
	rm -rf "${tmp}"
}
trap cleanup EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

version="$("${bin}" version)"
echo "${version}"
[[ "${version}" == "FrankenPHP v${frankenphp_version} PHP ${php_version} Caddy "* ]] || fail "unexpected version"

modules="$("${bin}" list-modules)"
for module in frankenphp http.encoders.br http.handlers.mercure http.handlers.vulcain; do
	grep -qxF "${module}" <<<"${modules}" || fail "missing Caddy module ${module}"
done
echo "ok: Caddy modules"

cat >"${tmp}/cli.php" <<'PHP'
<?php
[, $version, $list] = $argv;
$missing = [];
foreach (explode(',', $list) as $ext) {
    $ok = match ($ext) {
        'mbregex' => function_exists('mb_ereg'),
        'password-argon2' => in_array('argon2id', password_algos(), true),
        'opcache' => extension_loaded('Zend OPcache'),
        default => extension_loaded($ext),
    };
    $ok || $missing[] = $ext;
}
if ($missing || PHP_VERSION !== $version || !PHP_ZTS) {
    echo 'PHP ', PHP_VERSION, ' zts=', (int) PHP_ZTS, ' missing: ', implode(',', $missing), "\n";
    exit(1);
}
echo 'ok: PHP ', PHP_VERSION, ' ZTS, ', count(explode(',', $list)), " extensions\n";
PHP
[ -n "${extensions}" ] || fail "empty extension list"
"${bin}" php-cli "${tmp}/cli.php" "${php_version}" "${extensions}" || fail "PHP check"

cat >"${tmp}/ffi.php" <<'PHP'
<?php
exit(FFI::cdef('int abs(int);', 'libc.so.6')->abs(-42) === 42 ? 0 : 1);
PHP
"${bin}" php-cli "${tmp}/ffi.php" || fail "FFI call"
echo "ok: FFI call"

mkdir "${tmp}/www"
cat >"${tmp}/www/index.php" <<'PHP'
<?php
$db = new PDO('sqlite::memory:');
echo PHP_SAPI, ' ', PHP_VERSION, ' ', $db->query('SELECT 6*7')->fetchColumn(), ' ', $_GET['q'] ?? '';
PHP
"${bin}" php-server --root "${tmp}/www" --listen "127.0.0.1:${port}" >"${tmp}/server.log" 2>&1 &
server=$!
body="$(curl -fsS --retry 20 --retry-delay 1 --retry-connrefused "http://127.0.0.1:${port}/?q=hello")" || {
	cat "${tmp}/server.log" >&2
	fail "HTTP request"
}
[ "${body}" = "frankenphp ${php_version} 42 hello" ] || fail "unexpected HTTP body: ${body}"
echo "ok: HTTP (${body})"

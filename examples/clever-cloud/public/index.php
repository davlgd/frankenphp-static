<?php
header('Content-Type: application/json');

$curl = curl_init('https://www.php.net/releases/index.php?json&version=8.6');
curl_setopt_array($curl, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 10]);
$https = curl_exec($curl) !== false ? 'ok' : curl_error($curl);

echo json_encode([
    'php' => PHP_VERSION,
    'sapi' => PHP_SAPI,
    'zts' => (bool) PHP_ZTS,
    'server' => $_SERVER['SERVER_SOFTWARE'] ?? null,
    'sqlite' => (new PDO('sqlite::memory:'))->query('SELECT 6*7')->fetchColumn(),
    'amqp' => phpversion('amqp'),
    'redis' => phpversion('redis'),
    'https_curl' => $https,
    'https_stream' => @file_get_contents('https://www.php.net/releases/index.php?json&version=8.6') !== false ? 'ok' : 'failed',
    'opcache' => (bool) (opcache_get_status(false)['opcache_enabled'] ?? false),
    'extensions' => count(get_loaded_extensions()),
], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES), "\n";

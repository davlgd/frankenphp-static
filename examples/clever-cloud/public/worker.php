<?php
$count = 0;
$handler = static function () use (&$count): void {
    header('Content-Type: application/json');
    echo json_encode(['worker' => true, 'php' => PHP_VERSION, 'requests_in_this_worker' => ++$count]), "\n";
};
while (frankenphp_handle_request($handler)) {
    gc_collect_cycles();
}

<?php
require __DIR__ . '/../../src/Database.php';

header('Content-Type: application/json');
header('Cache-Control: no-store');
try {
    database()->query('SELECT 1 FROM contactos LIMIT 0');
    echo '{"ok":true}';
} catch (Throwable $e) {
    http_response_code(503);
    echo '{"ok":false}';
}

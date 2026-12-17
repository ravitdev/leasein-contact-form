<?php
declare(strict_types=1);

require __DIR__ . '/../src/Database.php';

try {
    database()->exec(file_get_contents(__DIR__ . '/schema.sql'));
    echo "Tabla contactos disponible.\n";
} catch (Throwable $e) {
    fwrite(STDERR, "Error al inicializar contactos. Revisa la conexión y los permisos.\n");
    exit(1);
}

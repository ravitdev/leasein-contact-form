<?php
declare(strict_types=1);

function database(): PDO
{
    $dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4',
        getenv('MYSQLHOST'), getenv('MYSQLPORT'), getenv('MYSQLDATABASE'));

    return new PDO($dsn, getenv('MYSQLUSER'), getenv('MYSQLPASSWORD'), [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_EMULATE_PREPARES => false,
        PDO::ATTR_TIMEOUT => 5,
    ]);
}

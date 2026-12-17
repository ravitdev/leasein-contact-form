<?php
declare(strict_types=1);

require '/var/www/src/Database.php';

function check(bool $ok, string $case): void
{
    if (!$ok) {
        throw new RuntimeException("Falló: $case");
    }
    echo "OK $case\n";
}

function request(string $case, int $status, array|string $data, string $method = 'POST'): void
{
    $context = stream_context_create(['http' => [
        'method' => $method,
        'header' => 'Content-Type: application/json',
        'content' => is_array($data) ? json_encode($data) : $data,
        'ignore_errors' => true,
        'timeout' => 8,
    ]]);
    $response = file_get_contents('http://127.0.0.1:8080/api/contacto.php', false, $context);
    $body = json_decode($response, true, 32, JSON_THROW_ON_ERROR);
    check(str_contains($http_response_header[0], " $status ")
        && $body['ok'] === ($status === 201)
        && isset($body['message'], $body['errors']), $case);
}

$db = database();
$token = bin2hex(random_bytes(8));
$email = "test-$token@example.com";
$longEmail = str_repeat('a', 64) . '@' . str_repeat('b', 63) . '.' . str_repeat('c', 63)
    . '.' . str_repeat('d', 33) . $token . '.example.com';
$valid = ['nombre' => "  María O'Neil ", 'email' => $email, 'mensaje' => "  👋 '); DROP TABLE contactos; --  "];
try {
    request('método', 405, '', 'GET');
    request('JSON inválido', 400, '{');
    request('estructura', 422, '[]');
    request('faltantes', 422, '{}');
    foreach (['nombre' => 100, 'email' => 254, 'mensaje' => 2000] as $key => $limit) {
        foreach (['', " \t　", [], 42, false, null, str_repeat('x', $limit + 1)] as $value) {
            request("$key inválido (" . gettype($value) . ")", 422, [$key => $value] + $valid);
        }
    }
    request('correo inválido', 422, ['email' => 'a@b'] + $valid);
    request('honeypot', 422, ['website' => 'bot'] + $valid);
    request('Unicode y SQL como texto', 201, $valid);
    request('correo repetido', 201, $valid);
    $query = $db->prepare('SELECT nombre, mensaje, fecha_envio FROM contactos WHERE email = ?');
    $query->execute([$email]);
    $rows = $query->fetchAll();
    check(count($rows) === 2 && $rows[0]['nombre'] === trim($valid['nombre'])
        && $rows[0]['mensaje'] === trim($valid['mensaje'])
        && strtotime($rows[0]['fecha_envio']) !== false, 'persistencia, normalización y fecha');

    check(strlen($longEmail) === 254, 'longitud de correo de prueba');
    request('límites inclusivos', 201, [
        'nombre' => str_repeat('ñ', 100),
        'email' => $longEmail,
        'mensaje' => str_repeat('👋', 2000),
    ]);
    $query->execute([$longEmail]);
    check($query->fetch()['mensaje'] === str_repeat('👋', 2000), 'mensaje íntegro');
} finally {
    $db->prepare('DELETE FROM contactos WHERE email IN (?, ?)')->execute([$email, $longEmail]);
}

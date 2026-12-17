<?php
declare(strict_types=1);

require __DIR__ . '/../../src/Database.php';
require __DIR__ . '/../../src/ContactValidator.php';

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function respond(int $status, string $message, array $errors = []): never
{
    http_response_code($status);
    echo json_encode(['ok' => $status === 201, 'message' => $message, 'errors' => (object) $errors]);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Allow: POST');
    respond(405, 'Método no permitido.');
}

try {
    $input = json_decode(file_get_contents('php://input'), false, 32, JSON_THROW_ON_ERROR);
} catch (JsonException $e) {
    respond(400, 'JSON inválido.');
}

if (!is_object($input) || (property_exists($input, 'website') && $input->website !== '')) {
    respond(422, 'Solicitud inválida.');
}

[$contact, $errors] = validateContact($input);
if ($errors) {
    respond(422, 'Revisa los campos indicados.', $errors);
}

try {
    $statement = database()->prepare(
        'INSERT INTO contactos (nombre, email, mensaje) VALUES (:nombre, :email, :mensaje)'
    );
    $statement->execute($contact);
    respond(201, 'Gracias por contactarnos');
} catch (Throwable $e) {
    error_log('No se pudo guardar el contacto. Código: ' . $e->getCode());
    respond(500, 'No se pudo guardar tu mensaje. Inténtalo más tarde.');
}

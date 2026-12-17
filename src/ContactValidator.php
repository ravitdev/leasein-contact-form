<?php
declare(strict_types=1);

function validateContact(object $input): array
{
    $contact = [];
    $errors = [];
    foreach (['nombre' => 100, 'email' => 254, 'mensaje' => 2000] as $field => $limit) {
        $value = $input->$field ?? '';
        if (!is_string($value)) {
            $errors[$field] = 'Introduce texto en este campo.';
            continue;
        }

        $value = preg_replace('/^[\s\x{FEFF}]+|[\s\x{FEFF}]+$/u', '', $value);
        if ($value === '') {
            $errors[$field] = 'Completa este campo.';
        } elseif (mb_strlen($value, 'UTF-8') > $limit) {
            $errors[$field] = "Usa hasta $limit caracteres.";
        } elseif ($field === 'email' && !filter_var($value, FILTER_VALIDATE_EMAIL)) {
            $errors[$field] = 'Introduce un correo electrónico válido.';
        }
        $contact[$field] = $value;
    }
    return [$contact, $errors];
}

<?php
// Uso exclusivo de setup.ps1 y setup.sh dentro de un contenedor sin red.
declare(strict_types=1);

function fail(string $message): never
{
    fwrite(STDERR, $message . PHP_EOL);
    exit(1);
}

if (($argv[1] ?? '') === 'check') {
    // La configuración resuelta viaja por stdin y nunca se imprime.
    $config = json_decode(stream_get_contents(STDIN), true);
    $app = $config['services']['app']['environment'] ?? [];
    $db = $config['services']['db'] ?? [];
    $port = $config['services']['app']['ports'][0] ?? [];
    if (($port['host_ip'] ?? '') !== '127.0.0.1' || ($port['target'] ?? 0) !== 8080
        || (string) ($port['published'] ?? '') !== $argv[3]) {
        fail('El puerto publicado no coincide. Revisa APP_PORT en .env y en tu terminal.');
    }
    if (($app['MYSQLHOST'] ?? '') !== 'db' || ($app['MYSQLPORT'] ?? '') !== '3306'
        || ($db['image'] ?? '') !== 'mysql:8.4'
        || ($config['volumes']['mysql_data']['name'] ?? '') !== $argv[2]
        || isset($config['volumes']['mysql_data']['external'])
        || isset($config['volumes']['mysql_data']['driver_opts'])
        || !array_filter($db['volumes'] ?? [], fn($v) => $v['type'] === 'volume'
            && $v['source'] === 'mysql_data' && $v['target'] === '/var/lib/mysql')) {
        fail('Se esperaba el servicio db y su volumen local. Revisa compose.yaml.');
    }
    exit;
}

umask(0077);
$existing = file_exists('.env');
if (is_link('.env') || ($existing && !is_file('.env'))) {
    fail('Usa un archivo .env local normal, sin enlaces.');
}

$source = $existing ? '.env' : '.env.example';
$text = file_get_contents($source);
if ($text === false || !mb_check_encoding($text, 'UTF-8')) {
    fail('Revisa los permisos y la codificación UTF-8 de ' . $source);
}

// No ejecutar el archivo como código ni interpretar expansiones de Compose.
$lines = explode("\n", preg_replace('/^\xEF\xBB\xBF/', '', $text));
$values = $positions = [];
foreach ($lines as $i => $line) {
    $line = trim($line);
    if ($line === '' || str_starts_with($line, '#')) {
        continue;
    }
    if (!preg_match('/^(MYSQL_DATABASE|MYSQL_USER|MYSQL_PASSWORD|MYSQL_ROOT_PASSWORD|APP_PORT)\s*=\s*(.*)$/D', $line, $match)
        || isset($positions[$match[1]])) {
        fail('Revisa .env. Usa las cinco claves de .env.example sin duplicados ni variables externas.');
    }
    [, $key, $value] = $match;
    $value = preg_replace('/\s+#.*$/', '', $value);
    if (in_array($value, ['""', "''"], true)) {
        $value = '';
    }
    $positions[$key] = $i;
    $values[$key] = $value;
}

$defaults = ['MYSQL_DATABASE' => 'leasein', 'MYSQL_USER' => 'contact_app',
    'MYSQL_PASSWORD' => '', 'MYSQL_ROOT_PASSWORD' => ''];
$missing = array_filter($defaults, fn($v, $key) => ($values[$key] ?? '') === '', ARRAY_FILTER_USE_BOTH);
if ($missing && ($argv[1] ?? '') !== 'new') {
    fail('Ya existe un volumen MySQL. Recupera el .env original con su base, usuario y ambas contraseñas antes de continuar.');
}

$port = $argv[2] ?? '';
if ($port === '') {
    $port = $values['APP_PORT'] ?? '';
}
if ($port === '') {
    $port = '8081';
}
if (!preg_match('/^[1-9][0-9]{0,4}$/D', $port) || (int) $port > 65535) {
    fail('APP_PORT debe ser un puerto entre 1 y 65535.');
}

foreach ($missing as $key => $default) {
    $values[$key] = $default !== '' ? $default : bin2hex(random_bytes(32));
    $lines[$positions[$key] ?? count($lines)] = $key . '=' . $values[$key];
}
foreach (['MYSQL_DATABASE', 'MYSQL_USER'] as $key) {
    if (!preg_match('/^[a-zA-Z0-9_-]+$/D', $values[$key])) {
        fail('Usa nombres simples de base y usuario en .env, como en .env.example.');
    }
}
if ($values['MYSQL_USER'] === 'root' || $values['MYSQL_PASSWORD'] === $values['MYSQL_ROOT_PASSWORD']) {
    fail('Usa un usuario distinto de root y dos contraseñas diferentes en .env.');
}

if (!$existing || $missing) {
    $eol = str_contains($text, "\r\n") ? "\r\n" : "\n";
    $output = implode($eol, array_map(fn($line) => rtrim($line, "\r"), $lines));
    $tmp = '.env.setup-' . bin2hex(random_bytes(8));
    if (file_put_contents($tmp, $output) !== strlen($output)
        || ($existing ? file_get_contents('.env') !== $text : file_exists('.env'))
        || !rename($tmp, '.env')) {
        @unlink($tmp);
        fail('No se pudo guardar .env. Comprueba permisos y evita instalaciones simultáneas.');
    }
}
echo $port, PHP_EOL;

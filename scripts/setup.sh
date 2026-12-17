#!/usr/bin/env bash
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
root=$PWD

fail() { printf 'Error: %s\n' "$1" >&2; exit 1; }

echo '[1/6] Verificando Docker y los archivos locales...'
command -v docker >/dev/null || fail 'Instala Docker con Compose y vuelve a intentarlo.'
[[ -z ${DOCKER_HOST:-} ]] || fail 'Quita DOCKER_HOST y selecciona un contexto local.'
case $(docker context inspect --format '{{.Endpoints.docker.Host}}' 2>/dev/null) in
    unix://*|npipe://*) ;;
    *) fail 'Selecciona un contexto Docker local.' ;;
esac
[[ $(docker info --format '{{.OSType}}' 2>/dev/null) == linux ]] ||
    fail 'Inicia Docker con contenedores Linux.'
docker compose version >/dev/null 2>&1 &&
    [[ $(docker compose up --help) == *--wait-timeout* ]] &&
    [[ $(docker compose config --help) == *--format* ]] ||
    fail 'Actualiza Docker Compose para usar --wait-timeout y config --format.'
for file in compose.yaml Dockerfile .env.example docker/site.conf database/{schema.sql,init.php} \
    src/{Database,ContactValidator}.php public/{index.html,api/{health,contacto}.php,js/contact.js,css/{contact,page}.css} scripts/local-env.php; do
    [[ -r $file ]] || fail "Falta $file o no se puede leer. Revisa la clonación."
done

echo '[2/6] Comprobando el proyecto y su volumen MySQL...'
for key in MYSQL_DATABASE MYSQL_USER MYSQL_PASSWORD MYSQL_ROOT_PASSWORD MYSQLHOST MYSQLPORT MYSQLUSER MYSQLPASSWORD MYSQLDATABASE COMPOSE_FILE COMPOSE_ENV_FILES; do
    [[ -z ${!key+x} ]] || fail "Quita $key del entorno de la terminal y usa el .env local."
done
project=${COMPOSE_PROJECT_NAME:-$(printf '%s' "${root##*/}" | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -cd 'a-z0-9_-' | sed 's/^[-_]*//')}
[[ $project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || fail 'Define COMPOSE_PROJECT_NAME con un nombre local válido.'
compose=(docker compose -p "$project" -f compose.yaml --env-file .env)
label=com.docker.compose.project
dirs=$(docker ps -a --filter "label=$label=$project" --format '{{.Label "com.docker.compose.project.working_dir"}}') ||
    fail 'No se pudieron verificar los contenedores locales.'
while IFS= read -r dir; do
    [[ -z $dir || $dir == "$root" ]] || fail 'Otro directorio usa este proyecto. Elige otro COMPOSE_PROJECT_NAME.'
done <<< "$dirs"
volume=${project}_mysql_data
volumes=$(docker volume ls --format '{{.Name}}') || fail 'No se pudieron verificar los volúmenes.'
state=new
if grep -Fxq "$volume" <<< "$volumes"; then
    state=existing
    [[ $(docker volume inspect --format '{{index .Labels "com.docker.compose.project"}}' "$volume") == "$project" ]] ||
        fail 'El volumen existente no pertenece al proyecto. Revisa su origen.'
fi

echo '[3/6] Preparando .env y validando la configuración...'
helper=(docker run --rm -i --network none --user "$(id -u):$(id -g)" -v "$root:/work" -w /work
    php:8.4-apache php -d display_errors=0 -d log_errors=0 scripts/local-env.php)
port=$("${helper[@]}" "$state" "${APP_PORT:-}" </dev/null) ||
    fail 'Revisa .env, los permisos del directorio y el acceso a la imagen de PHP.'
"${compose[@]}" config --format json 2>/dev/null | "${helper[@]}" check "$volume" "$port" ||
    fail 'Configuración local inválida. Revisa compose.yaml y .env.'

echo '[4/6] Construyendo la imagen web...'
"${compose[@]}" build app >/dev/null 2>&1 ||
    fail 'No se pudo construir app. Revisa la conexión y ejecuta docker compose build app.'
echo '[5/6] Iniciando los servicios y esperando a MySQL...'
"${compose[@]}" up -d --wait --wait-timeout 120 >/dev/null 2>&1 ||
    fail "Revisa el puerto $port, las credenciales y docker compose logs app db."
"${compose[@]}" exec -T app php database/init.php >/dev/null 2>&1 ||
    fail 'No se pudo inicializar contactos. Revisa los permisos y las credenciales originales.'

echo '[6/6] Comprobando Apache, PHP y el formulario...'
# Bash incluye sockets TCP. No se necesita curl en el equipo anfitrión.
check_page() (
    exec 3<>"/dev/tcp/127.0.0.1/$port" || exit 1
    printf 'GET %s HTTP/1.0\r\nHost: localhost\r\nConnection: close\r\n\r\n' "$1" >&3 || exit 1
    IFS= read -r -t 3 status <&3 && [[ $status == HTTP/*' 200 '* ]] || exit 1
    response=''
    IFS= read -r -d '' -t 3 response <&3 || [[ $? == 1 ]] || exit 1
    body=${response#*$'\r\n\r\n'}
    if [[ $1 == / ]]; then
        [[ $body == *'<form class="leasein-contact"'* ]]
    else
        [[ $body == '{"ok":true}' ]]
    fi
)
for attempt in 1 2 3 4 5; do
    if check_page /api/health.php 2>/dev/null && check_page / 2>/dev/null; then break; fi
    [[ $attempt != 5 ]] || fail 'Falló la comprobación HTTP. Revisa docker compose logs app db.'
    sleep 1
done

echo 'Instalación completada correctamente.'
echo "Formulario: http://localhost:$port/"
echo "Healthcheck: http://localhost:$port/api/health.php"
echo 'Detener: docker compose down'
echo 'Iniciar: docker compose up -d --wait'

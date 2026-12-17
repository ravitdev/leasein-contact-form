# Leasein Contact Form

**[Abrir el formulario en producción](https://leasein-contact-form.up.railway.app/)** · [Consultar el healthcheck público](https://leasein-contact-form.up.railway.app/api/health.php)

La aplicación se desplegó y validó en Railway. Se comprobaron manualmente el healthcheck, el envío del formulario y el registro de los contactos en la base de datos MySQL de producción.

Formulario de contacto responsive que simula un bloque HTML reutilizable de Elementor. Su objetivo es recibir consultas, validarlas en el navegador y en PHP y guardarlas en MySQL. La aplicación funciona de forma independiente de WordPress y Elementor.

## Inicio rápido con Docker

Necesitas Git y Docker Desktop con contenedores Linux o Docker Engine con Docker Compose. Inicia el motor local y comprueba que Compose admita `up --wait-timeout` y `config --format json`. La primera instalación requiere acceso a Internet. Docker proporciona PHP, Apache y MySQL.

### Windows PowerShell 5.1 o PowerShell 7

```powershell
git clone https://github.com/ravitdev/leasein-contact-form.git
cd leasein-contact-form
.\scripts\setup.ps1
```

Si la política de ejecución bloquea el script, revisa su contenido y, si tu equipo lo permite, ejecútalo en un proceso temporal. El siguiente comando no cambia la política permanente.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\setup.ps1
```

### Linux o macOS con Bash

```bash
git clone https://github.com/ravitdev/leasein-contact-form.git
cd leasein-contact-form
bash scripts/setup.sh
```

### Qué esperar

El instalador crea `.env` en la raíz a partir de `.env.example`. Un contenedor temporal sin red utiliza `random_bytes(32)` de PHP para generar dos contraseñas locales distintas de 64 caracteres hexadecimales. El instalador valida Compose, construye la aplicación, espera a MySQL, asegura que exista la tabla y comprueba ambas páginas sin enviar contactos.

Al ver **Instalación completada correctamente**, abre el [formulario](http://localhost:8081/) o el [healthcheck](http://localhost:8081/api/health.php). El segundo debe responder con HTTP 200 y `{"ok":true}`. Si necesitas otro puerto, cambia `APP_PORT` en `.env` y repite el script. También puedes copiar la plantilla y configurar solo el puerto antes del primer inicio.

**Conserva el archivo `.env` junto con el volumen MySQL y mantenlo privado.** Puedes repetir el script con los servicios activos o detenidos. Conserva la configuración completa y solo rellena valores ausentes en una instalación sin volumen previo. Si ya existe el volumen y faltan credenciales, recupera el archivo original antes de continuar. Generar contraseñas nuevas no cambia las cuentas de MySQL.

Para el uso diario, desde la raíz del proyecto, ejecuta `docker compose down` para detener y retirar los contenedores conservando los datos, y `docker compose up -d --wait` para volver a iniciarlos.

## Funcionalidades

- Tarjeta centrada con nombre, email y mensaje obligatorios, etiquetas visibles y navegación por teclado.
- Validación al enviar, foco en el primer error y mensajes asociados a cada campo que se actualizan al corregirlo.
- Contador Unicode y ayuda flotante «No compartas datos sensibles» al escribir o pegar en el mensaje.
- Envío asíncrono con bloqueo de envíos simultáneos. Los errores conservan el contenido. La confirmación en verde y el reinicio de los campos requieren que la API confirme la inserción.
- Registro de varias consultas por correo, con fecha generada por MySQL.

## Instalación manual paso a paso

### 1. Comprobar los requisitos

Esta alternativa permite configurar las credenciales manualmente. Con los requisitos del inicio rápido instalados, comprueba que los siguientes comandos respondan.

```sh
git --version
docker info
docker compose version
```

Usa una versión moderna de Compose que admita `--wait` y `docker compose cp`. El entorno local se verificó con Compose 5.8.1.

### 2. Clonar la rama principal

```sh
git clone --branch main https://github.com/ravitdev/leasein-contact-form.git
cd leasein-contact-form
```

Ejecuta los comandos restantes desde esta carpeta, donde se encuentra `compose.yaml`.

### 3. Crear y configurar el archivo de entorno

En una clonación nueva, elige el comando de tu sistema. Si ya tienes un `.env` configurado, consérvalo.

**Windows PowerShell**

```powershell
Copy-Item .env.example .env
```

**Linux y macOS**

```sh
cp .env.example .env
```

Abre `.env` con un editor de texto. Genera dos contraseñas aleatorias distintas con un gestor de contraseñas, por ejemplo de 32 caracteres alfanuméricos cada una. Pega cada valor después del signo `=` de la variable correspondiente. Guarda el archivo con el nombre exacto `.env` y mantenlo fuera de Git.

| Variable local | Valor de la plantilla | Uso |
| --- | --- | --- |
| `MYSQL_DATABASE` | `leasein` | Base de datos que MySQL crea al iniciar el volumen. |
| `MYSQL_USER` | `contact_app` | Usuario que utiliza PHP para acceder a la base. |
| `MYSQL_PASSWORD` | Vacío, obligatorio | Contraseña del usuario de la aplicación. |
| `MYSQL_ROOT_PASSWORD` | Vacío, obligatorio | Contraseña administrativa que solo recibe el servicio `db`. |
| `APP_PORT` | `8081` | Puerto de la aplicación en el equipo local. Cámbialo si está ocupado. |

### 4. Construir e iniciar los servicios

```sh
docker compose config --quiet
docker compose up -d --build --wait
docker compose ps
```

El primer comando valida la configuración sin imprimir los secretos. El segundo construye la imagen web, inicia MySQL y espera a que acepte conexiones antes de iniciar Apache. En la salida de `ps` comprueba que `app` esté en ejecución y `db` figure como `healthy`.

| Recurso | URL con el puerto predeterminado | Resultado esperado |
| --- | --- | --- |
| Formulario | [http://localhost:8081/](http://localhost:8081/) | Tarjeta «Contáctanos» |
| Healthcheck | [http://localhost:8081/api/health.php](http://localhost:8081/api/health.php) | HTTP 200 y `{"ok":true}` si PHP puede consultar `contactos` |

Si cambiaste `APP_PORT`, sustituye `8081` en ambas direcciones. El healthcheck devuelve HTTP 503 y `{"ok":false}` si falla la consulta.

### 5. Verificar la persistencia en MySQL

Abre el cliente MySQL dentro del contenedor. El siguiente comando sirve en PowerShell y en Bash. Introduce el valor de `MYSQL_PASSWORD` cuando el cliente lo solicite.

```sh
docker compose exec db sh -c 'mysql -u "$MYSQL_USER" -p "$MYSQL_DATABASE"'
```

En el indicador `mysql>` ejecuta esta consulta de solo lectura.

```sql
SELECT COUNT(*) AS total, MAX(fecha_envio) AS ultimo_envio
FROM contactos;
```

Anota el total, envía un contacto de prueba con `maria@example.com` y espera «Gracias por contactarnos». Repite la consulta. Si nadie más ha enviado el formulario, el total habrá aumentado en uno y verás la fecha del último registro. Escribe `exit` para cerrar el cliente.

## Operación y persistencia

| Tarea | Comando |
| --- | --- |
| Ver las últimas 100 líneas de logs | `docker compose logs --tail=100 app db` |
| Seguir los logs hasta pulsar Ctrl+C | `docker compose logs -f app db` |
| Detener los contenedores sin eliminarlos | `docker compose stop` |
| Volver a iniciarlos | `docker compose start` |
| Reiniciar ambos servicios | `docker compose restart` |
| Aplicar cambios de configuración | `docker compose up -d --wait` |
| Reconstruir tras editar el código y arrancar | `docker compose up -d --build --wait` |
| Retirar los contenedores y la red conservando el volumen | `docker compose down` |

El código se copia dentro de la imagen durante la construcción. Reiniciar por sí solo no incorpora cambios en los archivos. MySQL guarda sus datos en el volumen nombrado `mysql_data`, montado en `/var/lib/mysql`. Al volver a ejecutar `docker compose up` con el mismo nombre de proyecto, Compose reutiliza ese volumen. **Evita `docker compose down -v` si quieres conservar los contactos**, ya que elimina el volumen.

La imagen de MySQL aplica `database/schema.sql` y crea el usuario y la base solo al inicializar un volumen vacío. Cambiar las credenciales en `.env` posteriormente no modifica las cuentas existentes. El script `docker compose exec app php database/init.php` crea la tabla si falta y conserva las filas. Los cambios futuros a columnas existentes necesitarán migraciones.

### Solución de problemas

| Síntoma | Qué revisar |
| --- | --- |
| Docker no responde o falta `--wait` | Inicia el motor de contenedores Linux y comprueba las versiones de Docker y Compose. |
| El instalador detecta otra configuración | Usa un contexto Docker local y las claves de `.env.example`. Quita de la sesión las variables de MySQL o Railway que puedan interferir. Si otra copia usa el mismo proyecto, elige una carpeta con un nombre distinto para la instalación nueva. |
| Compose indica que falta una variable | Comprueba que `.env` esté junto a `compose.yaml`, sin extensión adicional y con ambas contraseñas completas. Repite `docker compose config --quiet`. |
| El puerto está ocupado | Ajusta `APP_PORT` en `.env`, ejecuta `docker compose up -d --wait` y utiliza el nuevo puerto. |
| MySQL aparece como `unhealthy` o responde `Access denied` | Consulta `docker compose logs db`. Si reutilizas un volumen, comprueba que las credenciales correspondan a las cuentas originales. |
| El diagnóstico devuelve 503 | Revisa `docker compose ps` y los logs de ambos servicios. Si la conexión funciona y falta la tabla, ejecuta el script de inicialización indicado arriba. |
| El navegador muestra una versión anterior | Reconstruye la imagen y recarga la página sin caché. |

## Tecnologías y arquitectura

| Capa | Tecnologías |
| --- | --- |
| Interfaz | HTML5, CSS3 y JavaScript nativo con Fetch API |
| Servidor | PHP 8.4 con PDO MySQL y mbstring, Apache HTTP Server 2.4 (imagen `php:8.4-apache`) |
| Persistencia | MySQL 8.4 LTS, InnoDB y `utf8mb4` |
| Entorno | Docker con contenedores Linux y Docker Compose |

El navegador envía JSON al servicio `app`. Apache sirve únicamente `public/` y PHP valida los campos antes de ejecutar una consulta preparada contra `db` por la red interna. Compose asigna `MYSQLHOST=db` y `MYSQLPORT=3306` y traduce las variables locales de base, usuario y contraseña a `MYSQLDATABASE`, `MYSQLUSER` y `MYSQLPASSWORD`. Solo se publica el puerto web en `127.0.0.1`.

| Ruta | Responsabilidad |
| --- | --- |
| `public/index.html` | Página de ejemplo y marcado del bloque. |
| `public/css/contact.css`, `public/js/contact.js` | Estilos y comportamiento de cada formulario. |
| `public/css/page.css` | Presentación de la página anfitriona. |
| `public/api/contacto.php`, `public/api/health.php` | Registro de contactos y comprobación de disponibilidad. |
| `src/ContactValidator.php`, `src/Database.php` | Validación del servidor y conexión PDO. |
| `database/schema.sql`, `database/init.php` | Definición e inicialización idempotente de la tabla. |
| `Dockerfile`, `docker/site.conf`, `compose.yaml` | Imagen de la aplicación, configuración de Apache y servicios locales. |
| `scripts/setup.ps1`, `scripts/setup.sh`, `scripts/local-env.php` | Instalación local y comprobaciones compartidas de credenciales y configuración dentro de Docker. |
| `tests/api.php` | Pruebas de integración HTTP y MySQL. |

La tabla `contactos` contiene `id` BIGINT UNSIGNED autoincremental como clave primaria, `nombre` VARCHAR(100), `email` VARCHAR(254), `mensaje` TEXT y `fecha_envio` TIMESTAMP con valor predeterminado CURRENT_TIMESTAMP. Todos los campos son obligatorios y el correo admite repeticiones.

## Contrato de la API

Envía `POST /api/contacto.php` con `Content-Type: application/json` y un objeto como el siguiente.

```json
{
  "nombre": "María José",
  "email": "maria@example.com",
  "mensaje": "Me interesa conocer las opciones de alquiler."
}
```

Los tres valores deben ser cadenas obligatorias. Tras quitar espacios exteriores, los límites son 100, 254 y 2000 puntos de código Unicode, respectivamente. PHP comprueba el correo con `FILTER_VALIDATE_EMAIL`. El campo opcional `website` debe estar vacío si se envía.

El contador muestra en tiempo real los puntos de código Unicode del mensaje normalizado. Al igual que la validación y el envío, ignora los espacios y saltos de línea de los extremos y cuenta los interiores. Si se supera el límite, el formulario permite corregir el mensaje sin recortar el texto escrito o pegado.

| HTTP | Resultado |
| --- | --- |
| 201 | Inserción confirmada |
| 400 | JSON mal formado |
| 405 | Método distinto de POST, con cabecera Allow |
| 422 | Objeto o campos inválidos, o trampa antispam activada |
| 500 | Fallo interno al guardar |

La respuesta contiene siempre `ok`, `message` y `errors`. Ejemplos de éxito y de correo incorrecto

```json
{"ok":true,"message":"Gracias por contactarnos","errors":{}}
```

```json
{"ok":false,"message":"Revisa los campos indicados.","errors":{"email":"Introduce un correo electrónico válido."}}
```

## Reutilización como bloque HTML de Elementor y accesibilidad

Copia el elemento `<form class="leasein-contact" ...>` completo en el contenedor de destino, por ejemplo un widget HTML que permita este marcado. Carga `contact.css` y `contact.js` una vez con el script diferido y los formularios presentes al iniciar. Omite la cabecera y `page.css`. Puedes cambiar el título a `h2` según la jerarquía. Mantén las clases internas, los atributos `name` y `data-limit` y ajusta `action` al endpoint del mismo origen. La página anfitriona necesita acceso al backend PHP y MySQL.

Cada instancia enlaza sus etiquetas, errores, ayuda y contador de forma independiente. El primer envío activa la validación y enfoca el primer error. Los errores se actualizan al editar y tienen texto además del color. La ayuda aparece al escribir o pegar y desaparece tras 3,5 segundos o al salir del campo. Durante el envío se bloquean los cambios y el doble envío. Solo una respuesta 201 con `ok: true` limpia el formulario.

## Pruebas automatizadas y revisión manual

Con Compose activo, ejecuta estas pruebas solo en desarrollo. Usan PHP dentro de la app, realizan solicitudes HTTP reales y consultan MySQL. Generan correos aleatorios de prueba y retiran sus filas al finalizar.

```sh
docker compose cp tests/api.php app:/tmp/api.php
docker compose exec -T app php /tmp/api.php
```

Cubren método, JSON, campos ausentes, tipos, blancos, correo, límites, honeypot, apóstrofes, texto SQL, emojis, registros repetidos, normalización, fecha e integridad del mensaje.

Para revisar la interfaz en escritorio y móvil, navega con Tab, envía vacío, corrige los errores y pega texto en Mensaje. Comprueba que la ayuda quede fuera del área de escritura. Con red lenta intenta enviar dos veces y comprueba una sola solicitud en la pestaña de red. Sin conexión deben mantenerse los campos. Al recuperar la conexión, un envío válido debe reiniciar el contador y mostrar la confirmación.

## Guía para desplegar en Railway desde `main`

1. En un proyecto de Railway crea un servicio [MySQL](https://docs.railway.com/databases/mysql) con almacenamiento persistente. Verifica la versión 8.4 y espera a que esté disponible. Mantén la conexión privada.
2. Conecta el repositorio a un servicio de aplicación. Selecciona `main` como rama de origen. Usa la raíz del repositorio y el Dockerfile incluido.
3. En **Variables** de la aplicación añade estas referencias. Sustituye `MySQL` si tu servicio tiene otro nombre.

```dotenv
MYSQLHOST=${{MySQL.MYSQLHOST}}
MYSQLPORT=${{MySQL.MYSQLPORT}}
MYSQLDATABASE=${{MySQL.MYSQLDATABASE}}
MYSQLUSER=${{MySQL.MYSQLUSER}}
MYSQLPASSWORD=${{MySQL.MYSQLPASSWORD}}
```

4. En el servicio de aplicación abre **Settings → Deploy → Pre-deploy Command**. Introduce `php /var/www/database/init.php` y guarda el cambio. El usuario necesita permiso para crear la tabla, insertar y consultar. El [comando previo](https://docs.railway.com/deployments/pre-deploy-command) utiliza las mismas variables que la API y devuelve un código distinto de cero si falla. La construcción de la imagen no accede a la base.
5. Conserva el comando de inicio de la imagen. Railway proporciona `PORT` y Apache usa `0.0.0.0` con ese valor o 8080 por defecto. Define **Healthcheck Path** como `/api/health.php`. Aplica los cambios y revisa los registros.
6. En **Settings → Networking** genera un dominio para la aplicación. Comprueba el diagnóstico y realiza un envío de prueba por HTTPS.

## Seguridad y limitaciones

Las consultas preparadas nativas separan el SQL de los datos. La validación se repite en PHP. El cliente recibe errores genéricos de infraestructura. Las credenciales quedan fuera de Git y de la imagen. El servicio web local solo recibe las variables de conexión de la aplicación. No hay listado público de contactos.

El honeypot es una barrera básica. Antes de exponer el formulario a tráfico significativo, configura límites de solicitudes y define acceso, retención y copias de seguridad de los datos. Se requiere JavaScript. Si se pierde la respuesta después de guardar, reintentar puede crear otra fila. El proyecto no incluye envío de correos, plugin de WordPress ni inicialización automática de widgets añadidos después de cargar la página.

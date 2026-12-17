# Leasein Contact Form

Formulario de contacto en una tarjeta centrada. Simula un bloque HTML reutilizable de Elementor y guarda cada consulta en MySQL. Funciona de forma independiente de WordPress y Elementor. El desarrollo completo está en la rama `feature/contact-form`.

## Ejecución local

Se necesitan Git, Docker con Compose v2 y el motor de contenedores Linux activo. Desde PowerShell, en una carpeta nueva, ejecuta

```powershell
git clone --branch feature/contact-form https://github.com/ravitdev/leasein-contact-form.git
cd leasein-contact-form
Copy-Item .env.example .env
```

En Bash usa `cp .env.example .env` para el último paso. Edita `.env` y asigna valores aleatorios distintos a `MYSQL_PASSWORD` y `MYSQL_ROOT_PASSWORD`. Compose exige ambos. Conserva `MYSQL_DATABASE=leasein` y `MYSQL_USER=contact_app` o cámbialos antes del primer arranque. Si el puerto está ocupado, cambia `APP_PORT=8081`.

```sh
docker compose up -d --build --wait
docker compose ps
```

Abre [el formulario](http://localhost:8081/) y [el diagnóstico](http://localhost:8081/api/health.php). El diagnóstico devuelve HTTP 200 y `{"ok":true}` si puede consultar la tabla, o 503 si falla. Para diagnosticar el arranque usa `docker compose logs app db`.

La imagen incluye los archivos del proyecto. Repite el comando de construcción al editarlos. `docker compose down` conserva el volumen. La opción `-v` eliminaría los datos.

## Estructura y funcionamiento

- `public/index.html`, `css/contact.css` y `js/contact.js` implementan el bloque en HTML5, CSS3 y JavaScript puro con Fetch. `css/page.css` solo presenta la página de ejemplo.
- `public/api/contacto.php` valida la solicitud con `src/ContactValidator.php` y usa la conexión PDO de `src/Database.php`. Apache sirve exclusivamente `public/`.
- `Dockerfile` usa PHP 8.4 con Apache, PDO MySQL y mbstring. `docker/site.conf` y `PORT` permiten escuchar en todas las interfaces del contenedor. Compose publica la app solo en la interfaz local y espera el healthcheck de MySQL 8.4 LTS.
- `database/schema.sql` crea `contactos` en InnoDB con utf8mb4. Contiene `id` BIGINT UNSIGNED autoincremental, `nombre` VARCHAR(100), `email` VARCHAR(254), `mensaje` TEXT y `fecha_envio` TIMESTAMP asignado por MySQL. El mismo correo puede aparecer varias veces.

MySQL inicializa la base, el usuario y el esquema al crear el volumen `mysql_data`. Cambiar las credenciales en el archivo después de ese momento no modifica las cuentas existentes. Para crear la tabla si falta, ejecuta `docker compose exec app php database/init.php`. El script es idempotente y conserva las filas. Los cambios futuros a columnas existentes necesitarán migraciones.

## Contrato HTTP

Envía `POST /api/contacto.php` con `Content-Type: application/json` y un objeto como el siguiente.

```json
{
  "nombre": "María José",
  "email": "maria@example.com",
  "mensaje": "Me interesa conocer las opciones de alquiler."
}
```

Los tres valores deben ser cadenas obligatorias. Tras quitar espacios exteriores, los límites son 100, 254 y 2000 puntos de código Unicode, respectivamente. El contador refleja el texto en edición antes del recorte. Permite corregir excesos sin truncar el texto pegado. PHP comprueba el correo con `FILTER_VALIDATE_EMAIL`. El campo opcional `website` debe estar vacío si se envía.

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

## Reutilización y accesibilidad

Copia el elemento `<form class="leasein-contact" ...>` completo en el contenedor de destino, por ejemplo un widget HTML que permita este marcado. Carga `contact.css` y `contact.js` una vez con el script diferido y los formularios presentes al iniciar. Omite la cabecera y `page.css`. Puedes cambiar el título a `h2` según la jerarquía. Mantén las clases internas, los atributos `name` y `data-limit` y ajusta `action` al endpoint del mismo origen. La página anfitriona necesita acceso al backend PHP y MySQL.

Cada instancia enlaza sus etiquetas, errores, ayuda y contador de forma independiente. El primer envío activa la validación y enfoca el primer error. Los errores se actualizan al editar y tienen texto además del color. La ayuda aparece al escribir o pegar y desaparece tras 3,5 segundos o al salir del campo. Durante el envío se bloquean los cambios y el doble envío. Solo una respuesta 201 con `ok: true` limpia el formulario.

## Pruebas

Con Compose activo, ejecuta estas pruebas solo en desarrollo. Usan PHP dentro de la app, realizan solicitudes HTTP reales y consultan MySQL. Generan correos aleatorios de prueba y retiran sus filas al finalizar.

```sh
docker compose cp tests/api.php app:/tmp/api.php
docker compose exec -T app php /tmp/api.php
```

Cubren método, JSON, campos ausentes, tipos, blancos, correo, límites, honeypot, apóstrofes, texto SQL, emojis, registros repetidos, normalización, fecha e integridad del mensaje.

Para revisar la interfaz en escritorio y móvil, navega con Tab, envía vacío, corrige los errores y pega texto en Mensaje. Comprueba que la ayuda quede fuera del área de escritura. Con red lenta intenta enviar dos veces y comprueba una sola solicitud en la pestaña de red. Sin conexión deben mantenerse los campos. Al recuperar la conexión, un envío válido debe reiniciar el contador y mostrar la confirmación.

## Despliegue manual en Railway

1. En un proyecto de Railway crea un servicio [MySQL](https://docs.railway.com/databases/mysql) con almacenamiento persistente. Verifica la versión 8.4 y espera a que esté disponible. Mantén la conexión privada.
2. Conecta el repositorio a un servicio de aplicación. Selecciona `feature/contact-form` en la configuración del código fuente mientras `main` solo contenga la documentación inicial. Usa la raíz del repositorio y el Dockerfile incluido.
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

## Seguridad y alcance

Las consultas preparadas nativas separan el SQL de los datos. La validación se repite en PHP. El cliente recibe errores genéricos de infraestructura. Las credenciales quedan fuera de Git y de la imagen. El servicio web local solo recibe las variables de conexión de la aplicación. No hay listado público de contactos.

El honeypot es una barrera básica. Antes de exponer el formulario a tráfico significativo, configura límites de solicitudes y define acceso, retención y copias de seguridad de los datos. Se requiere JavaScript. Si se pierde la respuesta después de guardar, reintentar puede crear otra fila. El proyecto no incluye envío de correos, plugin de WordPress ni inicialización automática de widgets añadidos después de cargar la página.

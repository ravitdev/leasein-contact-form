# Compatible con Windows PowerShell 5.1 y PowerShell 7.
$ErrorActionPreference = 'Stop'
if (Test-Path Variable:PSNativeCommandUseErrorActionPreference) {
    $PSNativeCommandUseErrorActionPreference = $false
}

function Invoke-LocalDocker {
    param([string[]]$Arguments, [string]$Failure)
    # Windows PowerShell trata también los avisos de stderr como errores.
    $ErrorActionPreference = 'Continue'
    $output = & docker @Arguments 2>$null
    if ($LASTEXITCODE -ne 0) { throw $Failure }
    return $output
}

function Test-LocalContact([string]$BaseUrl) {
    try {
        $options = @{ UseBasicParsing = $true; TimeoutSec = 4; MaximumRedirection = 0 }
        $health = Invoke-WebRequest "$BaseUrl/api/health.php" @options
        $page = Invoke-WebRequest "$BaseUrl/" @options
        return ($health.StatusCode -eq 200 -and $health.Content.Trim() -ceq '{"ok":true}' -and
            $page.StatusCode -eq 200 -and $page.Content.Contains('<form class="leasein-contact"'))
    } catch { return $false }
}

Push-Location -LiteralPath (Join-Path $PSScriptRoot '..')
try {
    Write-Host '[1/6] Verificando Docker y los archivos locales...'
    $root = (Get-Location).Path
    if (!(Get-Command docker -ErrorAction SilentlyContinue)) { throw 'Instala Docker Desktop con Compose.' }
    $engine = Invoke-LocalDocker @('context','inspect','--format','{{.Endpoints.docker.Host}}') 'Revisa el contexto Docker.'
    if ($env:DOCKER_HOST -or $engine -notlike 'npipe://*') { throw 'Selecciona el contexto local de Docker Desktop y quita DOCKER_HOST.' }
    $os = Invoke-LocalDocker @('info','--format','{{.OSType}}') 'Inicia Docker Desktop.'
    if ($os -ne 'linux') { throw 'Selecciona contenedores Linux en Docker Desktop.' }
    $upgrade = 'Actualiza Docker Compose para usar --wait-timeout y config --format.'
    Invoke-LocalDocker @('compose','version') $upgrade | Out-Null
    $upHelp = Invoke-LocalDocker @('compose','up','--help') $upgrade
    $configHelp = Invoke-LocalDocker @('compose','config','--help') $upgrade
    if (!($upHelp -match '--wait-timeout') -or !($configHelp -match '--format')) { throw $upgrade }
    foreach ($file in @('compose.yaml','Dockerfile','.env.example','docker/site.conf','database/schema.sql',
        'database/init.php','src/Database.php','src/ContactValidator.php','public/index.html','public/api/health.php',
        'public/api/contacto.php','public/js/contact.js','public/css/contact.css','public/css/page.css','scripts/local-env.php')) {
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Falta $file. Revisa la clonación." }
    }

    Write-Host '[2/6] Comprobando el proyecto y su volumen MySQL...'
    foreach ($key in @('MYSQL_DATABASE','MYSQL_USER','MYSQL_PASSWORD','MYSQL_ROOT_PASSWORD','MYSQLHOST',
        'MYSQLPORT','MYSQLUSER','MYSQLPASSWORD','MYSQLDATABASE','COMPOSE_FILE','COMPOSE_ENV_FILES')) {
        if (Test-Path "Env:$key") { throw "Quita $key del entorno de la terminal y usa el .env local." }
    }
    $project = $env:COMPOSE_PROJECT_NAME
    if (!$project) { $project = ((Split-Path $root -Leaf).ToLowerInvariant() -replace '[^a-z0-9_-]', '') -replace '^[-_]+', '' }
    if ($project -cnotmatch '^[a-z0-9][a-z0-9_-]*$') { throw 'Define COMPOSE_PROJECT_NAME con un nombre local válido.' }
    $compose = @('compose','-p',$project,'-f','compose.yaml','--env-file','.env')
    $label = 'com.docker.compose.project'
    $ids = Invoke-LocalDocker @('ps','-aq','--filter',"label=$label=$project") 'No se pudieron revisar los contenedores.'
    foreach ($id in $ids) {
        $labels = Invoke-LocalDocker @('inspect','--format','{{json .Config.Labels}}',$id) 'Revisa los contenedores.' | ConvertFrom-Json
        if ($labels."$label.working_dir" -ne $root) { throw 'Otro directorio usa este proyecto. Elige otro COMPOSE_PROJECT_NAME.' }
    }
    $volume = "$project" + '_mysql_data'
    $volumes = Invoke-LocalDocker @('volume','ls','--format','{{.Name}}') 'No se pudieron verificar los volúmenes.'
    $state = 'new'
    if ($volumes -contains $volume) {
        $state = 'existing'
        $labels = Invoke-LocalDocker @('volume','inspect','--format','{{json .Labels}}',$volume) 'Revisa el volumen.' | ConvertFrom-Json
        if ($labels.$label -ne $project) { throw 'El volumen existente no pertenece al proyecto. Revisa su origen.' }
    }

    Write-Host '[3/6] Preparando .env y validando la configuración...'
    $helper = @('run','--rm','-i','--network','none','-v',"${root}:/work",'-w','/work',
        'php:8.4-apache','php','-d','display_errors=0','-d','log_errors=0','scripts/local-env.php')
    $port = & docker @helper $state $env:APP_PORT
    if ($LASTEXITCODE -ne 0 -or $port -notmatch '^[0-9]+$') { throw 'Revisa .env, los permisos y el acceso a la imagen de PHP.' }
    $config = Invoke-LocalDocker ($compose + @('config','--format','json')) 'Revisa compose.yaml y .env.'
    $config | & docker @helper check $volume $port
    if ($LASTEXITCODE -ne 0) { throw 'La configuración local no es segura. Revisa compose.yaml.' }

    Write-Host '[4/6] Construyendo la imagen web...'
    Invoke-LocalDocker ($compose + @('build','app')) 'Revisa tu conexión y ejecuta docker compose build app.' | Out-Null
    Write-Host '[5/6] Iniciando los servicios y esperando a MySQL...'
    Invoke-LocalDocker ($compose + @('up','-d','--wait','--wait-timeout','120')) "Revisa el puerto $port, las credenciales y docker compose logs app db." | Out-Null
    Invoke-LocalDocker ($compose + @('exec','-T','app','php','database/init.php')) 'Revisa las credenciales y permisos para inicializar contactos.' | Out-Null

    Write-Host '[6/6] Comprobando Apache, PHP y el formulario...'
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        if (Test-LocalContact "http://127.0.0.1:$port") { break }
        if ($attempt -eq 5) { throw 'Falló la comprobación HTTP. Revisa docker compose logs app db.' }
        Start-Sleep -Seconds 1
    }
    Write-Host 'Instalación completada correctamente.'
    Write-Host "Formulario: http://localhost:$port/"
    Write-Host "Healthcheck: http://localhost:$port/api/health.php"
    Write-Host 'Detener: docker compose down'
    Write-Host 'Iniciar: docker compose up -d --wait'
} catch {
    [Console]::Error.WriteLine("Error: $($_.Exception.Message)")
    exit 1
} finally {
    Pop-Location
}

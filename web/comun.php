<?php
// =========================================================
// FUNCIONES COMUNES DEL PANEL WEB
// =========================================================
// Todas las paginas empiezan con: require_once "comun.php";
// (archivo solo PHP: sin etiqueta de cierre al final, para no enviar espacios
//  antes de la cabecera de la sesion)

require_once "config.php";

date_default_timezone_set("Europe/Madrid");

// ---------------------------------------------------------
// Sesion: cookie que JavaScript no puede leer (httponly), que solo
// viaja por HTTPS o localhost (secure) y que no se envia desde
// otras webs (samesite). Los datos se guardan en el servidor.
// ---------------------------------------------------------
session_set_cookie_params([
    "httponly" => true,
    "secure"   => true,
    "samesite" => "Strict",
]);
session_start();

// Convierte un texto en HTML seguro (evita que se ejecute codigo)
function e($texto)
{
    return htmlspecialchars((string)$texto, ENT_QUOTES, "UTF-8");
}

// ---------------------------------------------------------
// Sin sesion: las paginas vuelven al login; las peticiones AJAX
// (posiciones.php) reciben el codigo 401 para que JavaScript
// lleve al usuario al login.
// ---------------------------------------------------------
function salir_al_login($parametro)
{
    if (basename($_SERVER["SCRIPT_NAME"]) == "posiciones.php") {
        http_response_code(401);
        exit;
    }
    header("Location: login.php" . $parametro);
    exit;
}

// ---------------------------------------------------------
// Conexion a PostgreSQL con un usuario y contrasena.
// ERRMODE_EXCEPTION: cualquier error de la BD lanza una excepcion.
// ---------------------------------------------------------
function conectar_con($usuario, $clave)
{
    $dsn = "pgsql:host=" . BD_HOST . ";port=" . BD_PUERTO . ";dbname=" . BD_NOMBRE;
    return new PDO($dsn, $usuario, $clave, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
}

// ---------------------------------------------------------
// Exige sesion iniciada y no caducada; si no, vuelve al login.
// Devuelve la conexion con el usuario de la sesion.
// ---------------------------------------------------------
function requerir_sesion($renovar = true)
{
    if (!isset($_SESSION["usuario"])) {
        salir_al_login("");
    }
    if (time() - $_SESSION["ultima_actividad"] > SESION_MINUTOS * 60) {
        session_unset();
        session_destroy();
        salir_al_login("?caducada=1");
    }
    // La actualizacion automatica del mapa no cuenta como actividad:
    // si el usuario deja el panel abierto, la sesion caduca igual
    if ($renovar) {
        $_SESSION["ultima_actividad"] = time();
    }

    try {
        return conectar_con($_SESSION["usuario"], $_SESSION["clave"]);
    } catch (PDOException $ex) {
        die("No se puede conectar con la base de datos.");
    }
}

function requerir_escritura()
{
    // Solo lectura (consulta1): las paginas de alta vuelven al panel (paso 7)
    if (!empty($_SESSION["solo_lectura"])) {
        header("Location: index.php");
        exit;
    }
}


// ---------------------------------------------------------
// Token CSRF: numero aleatorio que va oculto en cada formulario.
// Si un formulario llega sin el token correcto, no se procesa
// (evita que otra web envie el formulario en nombre del usuario).
// ---------------------------------------------------------
function token_csrf()
{
    if (!isset($_SESSION["csrf"])) {
        $_SESSION["csrf"] = bin2hex(random_bytes(32));
    }
    return $_SESSION["csrf"];
}

function csrf_valido()
{
    return isset($_POST["csrf"], $_SESSION["csrf"])
        && hash_equals($_SESSION["csrf"], $_POST["csrf"]);
}

// ---------------------------------------------------------
// Mensaje claro para un error de la base de datos.
// Nunca se muestra el error tecnico completo.
// ---------------------------------------------------------
function mensaje_error_bd($ex)
{
    $codigo = $ex->getCode();
    if ($codigo == "23505") {
        return "Ya existe un registro con ese dato (por ejemplo, el NIF).";
    }
    if ($codigo == "23514" || $codigo == "22001") {
        return "Algún dato no tiene el formato correcto.";
    }
    if ($codigo == "P0001") {
        // Mensaje de RAISE EXCEPTION de nuestras rutinas: es texto propio
        $texto = $ex->errorInfo[2] ?? "";
        $texto = preg_replace('/^ERROR:\s*/', '', $texto);
        $texto = strtok($texto, "\n");
        return $texto;
    }
    if ($codigo == "42501") {
        return "No tienes permiso para esta operación.";
    }
    return "No se pudo completar la operación.";
}

// Formato de numeros y fechas
function euros($n)
{
    return number_format((float)$n, 2, ",", ".") . " €";
}

function fecha_corta($f)
{
    return $f ? date("d/m H:i", strtotime($f)) : "";
}

// Texto y clase CSS de cada estado (mismos colores en todo el panel)
function etiqueta_estado($estado)
{
    $textos = [
        "registrado" => "registrado",
        "en_reparto" => "en reparto",
        "entregado"  => "entregado",
        "incidencia" => "incidencia",
        "devuelto"   => "devuelto",
    ];
    $texto = $textos[$estado] ?? $estado;
    return '<span class="et ' . e($estado) . '">' . e($texto) . '</span>';
}

// ---------------------------------------------------------
// Cabecera comun: menu lateral y titulo de la pagina
// ---------------------------------------------------------
function cabecera($titulo, $activo)
{
    $menu = [
        "index.php"     => ["▣", "Panel"],
        "cliente.php"   => ["＋", "Nuevo cliente"],
        "envio.php"     => ["＋", "Nuevo envío"],
        "buscar.php"    => ["⌕", "Buscar envío"],
        "buscar_cliente.php" => ["☷", "Clientes"],
        "hoja_ruta.php" => ["☰", "Hoja de ruta"],
    ];
    // Solo lectura (consulta1): sin las opciones de alta (paso 7)
    if (!empty($_SESSION["solo_lectura"])) {
        unset($menu["cliente.php"], $menu["envio.php"]);
    }

    ?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title><?= e($titulo) ?> · LogiTrack</title>
    <link rel="stylesheet" href="estilos.css">
    <link rel="icon" href="logo.svg">
</head>
<body>
<div class="app">
    <aside class="lateral">
        <div class="marca"><img src="logo.svg" alt="" class="logo">LogiTrack</div>
        <div class="sub">Panel de operaciones</div>
        <nav class="menu">
            <?php foreach ($menu as $pagina => $opcion): ?>
                <a href="<?= $pagina ?>" class="<?= $pagina == $activo ? "activo" : "" ?>">
                    <span class="i"><?= $opcion[0] ?></span><?= $opcion[1] ?>
                </a>
            <?php endforeach; ?>
        </nav>
    </aside>
    <main class="principal">
        <div class="cab">
            <h1><?= e($titulo) ?></h1>
            <div class="usuario"><?= e($_SESSION["usuario"]) ?> · <a class="boton" href="logout.php">Salir</a></div>
        </div>
    <?php
}

function pie()
{
    ?>
    </main>
</div>
</body>
</html>
    <?php
}

// ---------------------------------------------------------
// Campo de formulario: etiqueta, valor ya escrito, ayuda o error.
// Si el campo tiene error, se marca en rojo y se muestra el motivo.
// ---------------------------------------------------------
function campo($nombre, $etiqueta, $valores, $errores, $ayuda = "", $clase = "", $tipo = "text")
{
    $valor = $valores[$nombre] ?? "";
    $error = $errores[$nombre] ?? "";
    ?>
    <div class="<?= $clase ?> <?= $error ? "err" : "" ?>">
        <label for="<?= $nombre ?>"><?= e($etiqueta) ?></label>
        <input type="<?= $tipo ?>" id="<?= $nombre ?>" name="<?= $nombre ?>" value="<?= e($valor) ?>">
        <?php if ($error || $ayuda): ?>
            <div class="ayuda"><?= e($error ?: $ayuda) ?></div>
        <?php endif; ?>
    </div>
    <?php
}

// Patrones de los dominios del apartado 5 (la base de datos
// vuelve a comprobarlos: esta validacion solo da mensajes claros)
const PATRON_NIF = '/^(([0-9]{8}|[XYZ][0-9]{7})[A-Z]|[ABCDEFGHJNPQRSUVW][0-9]{7}[0-9A-J])$/';
const PATRON_TELEFONO = '/^[6-9][0-9]{8}$/';
const PATRON_CP = '/^(0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}$/';

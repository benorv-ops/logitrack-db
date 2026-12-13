<?php
// =========================================================
// NUEVO ENVIO (RW10)
// =========================================================
/*
 POST formulario (+ token CSRF)
        │
 ¿Datos validos en PHP? ── (No) ──► mismo formulario con los errores
        │
 SELECT * FROM registrar_envio_panel(...)   (14_panel_web.sql)
        │   └─► registrar_envio (apartado 8): cliente y servicio activos,
        │       importe por tarifa, codigo, bulto; triggers de cifrado,
        │       historial y auditoria
        │
 ¿La BD lo acepta? ── (No) ──► ❌ mensaje (por ejemplo, "No existe un
        │                       cliente activo con NIF ...")
       (Si)
        ▼
 ✅ Codigo de seguimiento e importe
*/
require_once "comun.php";

$bd = requerir_sesion();
requerir_escritura();

// Servicios activos para la lista (el nocturno no aparece)
$servicios = $bd->query("SELECT codigo, nombre, plazo_horas
                         FROM logitrack.v_panel_servicios_activos
                         ORDER BY plazo_horas")->fetchAll();
$codigos_servicio = array_column($servicios, "codigo");

$campos = ["nif", "servicio", "nombre", "telefono", "direccion", "codigo_postal", "ciudad", "peso", "descripcion"];
$valores = ["nif" => strtoupper(trim($_GET["nif"] ?? "")), "servicio" => "EST"];
$errores = [];
$mensaje = "";
$resultado = null;

if ($_SERVER["REQUEST_METHOD"] == "POST") {
    foreach ($campos as $c) {
        $valores[$c] = trim($_POST[$c] ?? "");
    }
    $valores["nif"] = strtoupper($valores["nif"]);
    $valores["fragil"] = isset($_POST["fragil"]);
    // Se admite la coma decimal: 3,20 ──► 3.20
    $peso = str_replace(",", ".", $valores["peso"]);

    // ---------- Validacion en PHP ----------
    if (!preg_match(PATRON_NIF, $valores["nif"])) {
        $errores["nif"] = "NIF, NIE o CIF no válido";
    }
    if (!in_array($valores["servicio"], $codigos_servicio, true)) {
        $errores["servicio"] = "Elige un servicio de la lista";
    }
    if ($valores["nombre"] === "" || strlen($valores["nombre"]) > 100) {
        $errores["nombre"] = "Obligatorio (máximo 100 caracteres)";
    }
    // Obligatorio: desde el apartado 10 el telefono cifrado es NOT NULL
    if (!preg_match(PATRON_TELEFONO, $valores["telefono"])) {
        $errores["telefono"] = "9 cifras, empieza por 6, 7, 8 o 9";
    }
    if ($valores["direccion"] === "" || strlen($valores["direccion"]) > 150) {
        $errores["direccion"] = "Obligatoria (máximo 150 caracteres)";
    }
    if (!preg_match(PATRON_CP, $valores["codigo_postal"])) {
        $errores["codigo_postal"] = "5 cifras; empieza por 01 a 52 (provincia)";
    }
    if ($valores["ciudad"] === "" || strlen($valores["ciudad"]) > 80) {
        $errores["ciudad"] = "Obligatoria (máximo 80 caracteres)";
    }
    if (!is_numeric($peso) || $peso <= 0 || $peso > 30) {
        $errores["peso"] = "Mayor que 0 y como máximo 30";
    }
    if (strlen($valores["descripcion"]) > 150) {
        $errores["descripcion"] = "Máximo 150 caracteres";
    }

    if (!csrf_valido()) {
        $mensaje = "El formulario ha caducado. Vuelve a enviarlo.";
    } elseif (!$errores) {
        $sql = "SELECT * FROM logitrack.registrar_envio_panel(
                    :nif, :servicio, :nombre, :telefono, :direccion,
                    :codigo_postal, :ciudad, :peso, :descripcion, :fragil)";
        try {
            $consulta = $bd->prepare($sql);
            $consulta->bindValue(":nif", $valores["nif"]);
            $consulta->bindValue(":servicio", $valores["servicio"]);
            $consulta->bindValue(":nombre", $valores["nombre"]);
            $consulta->bindValue(":telefono", $valores["telefono"]);
            $consulta->bindValue(":direccion", $valores["direccion"]);
            $consulta->bindValue(":codigo_postal", $valores["codigo_postal"]);
            $consulta->bindValue(":ciudad", $valores["ciudad"]);
            $consulta->bindValue(":peso", $peso);
            $consulta->bindValue(":descripcion", $valores["descripcion"] === "" ? null : $valores["descripcion"]);
            $consulta->bindValue(":fragil", $valores["fragil"], PDO::PARAM_BOOL);
            $consulta->execute();
            $resultado = $consulta->fetch();
        } catch (PDOException $ex) {
            $mensaje = mensaje_error_bd($ex);
        }
    }
}

// Nombre del servicio elegido, para la pantalla de resultado
$nombre_servicio = "";
foreach ($servicios as $s) {
    if ($s["codigo"] === ($valores["servicio"] ?? "")) {
        $nombre_servicio = $s["nombre"] . " (" . $s["plazo_horas"] . " h)";
    }
}

cabecera("Nuevo envío", "envio.php");

if ($resultado): ?>
    <div class="tarjeta resultado">
        <div class="ok">✓</div>
        <h2>Envío registrado</h2>
        <div class="resumen">
            <b>Código</b> <?= e($resultado["codigo"]) ?><br>
            <b>Servicio</b> <?= e($nombre_servicio) ?><br>
            <b>Importe</b> <?= e(euros($resultado["importe"])) ?><br>
            <b>Estado</b> <?= etiqueta_estado("registrado") ?><br>
            <b>Destinatario</b> <?= e($valores["nombre"]) ?> · <?= e($valores["ciudad"]) ?>
        </div>
        <div class="botones">
            <a class="boton" href="justificante.php?codigo=<?= e(urlencode($resultado["codigo"])) ?>">Justificante</a>
            <a class="boton" href="etiquetas.php?codigo=<?= e(urlencode($resultado["codigo"])) ?>">Etiquetas</a>
            <a class="boton sec" href="index.php">Ver en el panel</a>
            <a class="boton sec" href="envio.php">Registrar otro envío</a>
        </div>
    </div>
<?php else: ?>
    <?php if ($mensaje): ?>
        <div class="error-mensaje">✗ <?= e($mensaje) ?></div>
    <?php endif; ?>
    <form method="post" action="envio.php" class="formulario">
        <input type="hidden" name="csrf" value="<?= e(token_csrf()) ?>">
        <h2>Remitente</h2>
        <div class="rej">
            <?php campo("nif", "NIF del cliente *", $valores, $errores, "Cliente activo"); ?>
            <div class="<?= isset($errores["servicio"]) ? "err" : "" ?>">
                <label for="servicio">Servicio *</label>
                <select id="servicio" name="servicio">
                    <?php foreach ($servicios as $s): ?>
                        <option value="<?= e($s["codigo"]) ?>" <?= ($valores["servicio"] ?? "") === $s["codigo"] ? "selected" : "" ?>>
                            <?= e($s["nombre"]) ?> (<?= (int)$s["plazo_horas"] ?> h)</option>
                    <?php endforeach; ?>
                </select>
                <div class="ayuda">Solo servicios activos</div>
            </div>
        </div>
        <h2>Destinatario</h2>
        <div class="rej">
            <?php campo("nombre", "Nombre *", $valores, $errores, "", "ancho"); ?>
            <?php campo("telefono", "Teléfono *", $valores, $errores, "Se guarda cifrado"); ?>
            <div></div>
            <?php campo("direccion", "Dirección *", $valores, $errores, "", "ancho"); ?>
            <?php campo("codigo_postal", "Código postal *", $valores, $errores, "5 cifras"); ?>
            <?php campo("ciudad", "Ciudad *", $valores, $errores); ?>
        </div>
        <h2>Paquete</h2>
        <div class="rej">
            <?php campo("peso", "Peso (kg) *", $valores, $errores, "Mayor que 0 y como máximo 30"); ?>
            <?php campo("descripcion", "Descripción", $valores, $errores, "Opcional"); ?>
        </div>
        <label class="check"><input type="checkbox" name="fragil" <?= !empty($valores["fragil"]) ? "checked" : "" ?>> Frágil</label>
        <button type="submit" class="boton">Registrar envío</button>
        <div class="oblig">* obligatorio · el código y el importe los calcula la base de datos</div>
    </form>
<?php endif;

pie();

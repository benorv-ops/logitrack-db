<?php
// =========================================================
// NUEVO CLIENTE (RW09)
// =========================================================
/*
 POST formulario (+ token CSRF)
        │
 ¿Token valido? ── (No) ──► ❌ "Formulario caducado"
        │
 ¿Datos validos en PHP? ── (No) ──► mismo formulario con los errores
        │                            (los datos escritos se conservan)
 INSERT preparado en clientes (operador1)
        │
 ¿La BD lo acepta? ── (No) ──► ❌ mensaje claro (NIF repetido, formato...)
        │                      dominios y UNIQUE (apartado 5)
       (Si)
        ▼
 ✅ Cliente registrado ──► auditoria: usuario operador1 (apartado 11)
*/
require_once "comun.php";

$bd =requerir_sesion();
requerir_escritura();

$campos = ["nif", "tipo_cliente", "nombre", "telefono", "email", "direccion", "codigo_postal", "ciudad"];
$valores = [];
$errores = [];
$mensaje = "";
$guardado = false;

if ($_SERVER["REQUEST_METHOD"] == "POST") {
    foreach ($campos as $c) {
        $valores[$c] = trim($_POST[$c] ?? "");
    }
    $valores["nif"] = strtoupper($valores["nif"]);

    // ---------- Validacion en PHP ----------
    if (!preg_match(PATRON_NIF, $valores["nif"])) {
        $errores["nif"] = "NIF, NIE o CIF no válido";
    }
    if (!in_array($valores["tipo_cliente"], ["empresa", "particular"], true)) {
        $errores["tipo_cliente"] = "Elige empresa o particular";
    }
    if ($valores["nombre"] === "" || strlen($valores["nombre"]) > 100) {
        $errores["nombre"] = "Obligatorio (máximo 100 caracteres)";
    }
    if (!preg_match(PATRON_TELEFONO, $valores["telefono"])) {
        $errores["telefono"] = "9 cifras, empieza por 6, 7, 8 o 9";
    }
    if ($valores["email"] !== "" && !filter_var($valores["email"], FILTER_VALIDATE_EMAIL)) {
        $errores["email"] = "Email no válido";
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

    if (!csrf_valido()) {
        $mensaje = "El formulario ha caducado. Vuelve a enviarlo.";
    } elseif (!$errores) {
        // ---------- INSERT con consulta preparada ----------
        // Los datos viajan aparte del SQL: nunca se ejecutan como codigo
        $sql = "INSERT INTO logitrack.clientes
                    (nif, nombre, tipo_cliente, telefono, email, direccion, codigo_postal, ciudad)
                VALUES (:nif, :nombre, :tipo_cliente, :telefono, :email, :direccion, :codigo_postal, :ciudad)";
        try {
            $consulta = $bd->prepare($sql);
            $consulta->execute([
                ":nif" => $valores["nif"],
                ":nombre" => $valores["nombre"],
                ":tipo_cliente" => $valores["tipo_cliente"],
                ":telefono" => $valores["telefono"],
                ":email" => $valores["email"] === "" ? null : $valores["email"],
                ":direccion" => $valores["direccion"],
                ":codigo_postal" => $valores["codigo_postal"],
                ":ciudad" => $valores["ciudad"],
            ]);
            $guardado = true;
        } catch (PDOException $ex) {
            if ($ex->getCode() == "23505") {
                $errores["nif"] = "Ya existe un cliente con este NIF";
            } else {
                $mensaje = mensaje_error_bd($ex);
            }
        }
    }
}

cabecera("Nuevo cliente", "cliente.php");

if ($guardado): ?>
    <div class="tarjeta resultado">
        <div class="ok">✓</div>
        <h2>Cliente registrado</h2>
        <div class="resumen">
            <b>NIF</b> <?= e($valores["nif"]) ?><br>
            <b>Nombre</b> <?= e($valores["nombre"]) ?><br>
            <b>Tipo</b> <?= e($valores["tipo_cliente"]) ?><br>
            <b>Ciudad</b> <?= e($valores["ciudad"]) ?>
        </div>
        <div class="botones">
            <a class="boton" href="envio.php?nif=<?= e(urlencode($valores["nif"])) ?>">Registrar un envío para este cliente</a>
            <a class="boton sec" href="cliente.php">Nuevo cliente</a>
        </div>
    </div>
<?php else: ?>
    <?php if ($mensaje): ?>
        <div class="error-mensaje">✗ <?= e($mensaje) ?></div>
    <?php endif; ?>
    <form method="post" action="cliente.php" class="formulario">
        <input type="hidden" name="csrf" value="<?= e(token_csrf()) ?>">
        <h2>Datos del cliente</h2>
        <div class="rej">
            <?php campo("nif", "NIF *", $valores, $errores, "NIF, NIE o CIF"); ?>
            <div class="<?= isset($errores["tipo_cliente"]) ? "err" : "" ?>">
                <label for="tipo_cliente">Tipo de cliente *</label>
                <select id="tipo_cliente" name="tipo_cliente">
                    <?php foreach (["empresa", "particular"] as $t): ?>
                        <option value="<?= $t ?>" <?= ($valores["tipo_cliente"] ?? "") === $t ? "selected" : "" ?>><?= $t ?></option>
                    <?php endforeach; ?>
                </select>
            </div>
            <?php campo("nombre", "Nombre o razón social *", $valores, $errores, "", "ancho"); ?>
            <?php campo("telefono", "Teléfono *", $valores, $errores, "9 cifras, empieza por 6, 7, 8 o 9"); ?>
            <?php campo("email", "Email", $valores, $errores, "Opcional", "", "email"); ?>
            <?php campo("direccion", "Dirección *", $valores, $errores, "", "ancho"); ?>
            <?php campo("codigo_postal", "Código postal *", $valores, $errores, "5 cifras"); ?>
            <?php campo("ciudad", "Ciudad *", $valores, $errores); ?>
        </div>
        <button type="submit" class="boton">Registrar cliente</button>
        <div class="oblig">* obligatorio · los datos se conservan si hay un error</div>
    </form>
<?php endif;

pie();

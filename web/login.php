<?php
// =========================================================
// LOGIN: el usuario entra con su usuario de PostgreSQL
// =========================================================
/*
 POST usuario + contrasena (+ token CSRF)
        │
 ¿Token valido? ── (No) ──► ❌ "Formulario caducado"
        │
 ¿Conecta a PostgreSQL con esos datos? ── (No) ──► ❌ mensaje generico
        │
 ¿Es miembro de rol_operador o de rol_consulta? ── (No) ──► ❌ mensaje generico
        │
 ✅ Nuevo identificador de sesion + datos en la sesion ──► index.php
*/
require_once "comun.php";

if (isset($_SESSION["usuario"])) {
    header("Location: index.php");
    exit;
}

$error = "";
$usuario = "";

if ($_SERVER["REQUEST_METHOD"] == "POST") {
    $usuario = trim($_POST["usuario"] ?? "");
    $clave = $_POST["clave"] ?? "";

    if (!csrf_valido()) {
        $error = "El formulario ha caducado. Vuelve a intentarlo.";
    } elseif ($usuario === "" || $clave === "") {
        $error = "Usuario o contraseña incorrectos.";
    } else {
        try {
            $bd = conectar_con($usuario, $clave);

            // Entran rol_operador (todo) y rol_consulta (solo lectura, paso 7)
            $sql = "SELECT pg_has_role(current_user, :operador, 'MEMBER') AS operador,
                           pg_has_role(current_user, :consulta, 'MEMBER') AS consulta";
            $consulta = $bd->prepare($sql);
            $consulta->execute([":operador" => ROL_PANEL, ":consulta" => ROL_CONSULTA]);
            $fila = $consulta->fetch();

            if ($fila["operador"] || $fila["consulta"]) {
                // Nuevo identificador de sesion: evita reutilizar uno anterior
                session_regenerate_id(true);
                $_SESSION["usuario"] = $usuario;
                $_SESSION["clave"] = $clave;
                $_SESSION["ultima_actividad"] = time();
                // Solo lectura si no es operador (consulta1)
                $_SESSION["solo_lectura"] = !$fila["operador"];
                header("Location: index.php");
                exit;
            }
            // Mismo mensaje que con una contrasena erronea:
            // no se revela que el usuario existe
            $error = "Usuario o contraseña incorrectos.";
        } catch (PDOException $ex) {
            $error = "Usuario o contraseña incorrectos.";
        }
    }
}

if (isset($_GET["caducada"])) {
    $error = "La sesión ha caducado por inactividad. Vuelve a entrar.";
}
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Acceso · LogiTrack</title>
    <link rel="stylesheet" href="estilos.css">
    <link rel="icon" href="logo.svg">
</head>
<body>
<div class="login">
    <form method="post" action="login.php">
        <div class="cabl">
            <svg width="46" height="46" viewBox="0 0 46 46"><path d="M23 4c-7.7 0-14 6-14 13.6C9 28 23 42 23 42s14-14 14-24.4C37 10 30.7 4 23 4z" fill="#17365d"/><circle cx="23" cy="17.5" r="6" fill="none" stroke="#fff" stroke-width="3"/><circle cx="23" cy="17.5" r="1.8" fill="#fff"/></svg>
            <div class="n">LogiTrack</div>
            <div class="s">Panel de operaciones · Acceso</div>
        </div>

        <?php if ($error): ?>
            <div class="error-mensaje">✗ <?= e($error) ?></div>
        <?php endif; ?>

        <input type="hidden" name="csrf" value="<?= e(token_csrf()) ?>">

        <label for="usuario">Usuario</label>
        <input type="text" id="usuario" name="usuario" value="<?= e($usuario) ?>" maxlength="63" required autofocus>

        <label for="clave">Contraseña</label>
        <input type="password" id="clave" name="clave" required>

        <button type="submit" class="boton">Entrar</button>
        <div class="pie">La sesión se cierra tras <?= SESION_MINUTOS ?> minutos sin actividad</div>
    </form>
</div>
</body>
</html>

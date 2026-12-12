<?php
// =========================================================
// BUSCAR ENVIO: detalle por codigo de seguimiento (V01)
// =========================================================
require_once "comun.php";

$bd = requerir_sesion();

$codigo = strtoupper(trim($_GET["codigo"] ?? ""));
$envio = null;
$buscado = $codigo !== "";
// Formato de dom_codigo_seguimiento: 5 cifras, 1 letra y 5 cifras
$formato_ok = preg_match('/^[0-9]{5}[A-Z][0-9]{5}$/', $codigo) === 1;

// Solo se consulta si el codigo tiene el formato correcto
if ($buscado && $formato_ok) {
    $consulta = $bd->prepare("SELECT * FROM logitrack.v_seguimiento_envios WHERE codigo_seguimiento = :codigo");
    $consulta->execute([":codigo" => $codigo]);
    $envio = $consulta->fetch();
}

cabecera("Buscar envío", "buscar.php");
?>
<form method="get" action="buscar.php" class="buscador">
    <input type="text" name="codigo" value="<?= e($codigo) ?>" placeholder="Código de seguimiento, por ejemplo 08905A00030" maxlength="11">
    <button type="submit" class="boton">Buscar</button>
</form>

<?php if ($envio): ?>
    <div class="tarjeta resultado" style="text-align:left">
        <h2 style="margin-top:0">Envío <?= e($envio["codigo_seguimiento"]) ?></h2>
        <div class="resumen">
            <b>Estado</b> <?= etiqueta_estado($envio["estado"]) ?><br>
            <b>Cliente</b> <?= e($envio["cliente"]) ?><br>
            <b>Servicio</b> <?= e($envio["servicio"]) ?><br>
            <b>Destinatario</b> <?= e($envio["destinatario_nombre"]) ?><br>
            <b>Dirección</b> <?= e($envio["destinatario_direccion"]) ?>, <?= e($envio["destinatario_ciudad"]) ?><br>
            <b>Registro</b> <?= e(fecha_corta($envio["fecha_registro"])) ?><br>
            <b>Entrega</b> <?= $envio["fecha_entrega"] ? e(fecha_corta($envio["fecha_entrega"])) : "pendiente" ?><br>
            <b>Bultos</b> <?= (int)$envio["total_bultos"] ?> · <?= e(number_format((float)$envio["peso_total_kg"], 2, ",", ".")) ?> kg
        </div>
        <div class="botones">
            <a class="boton" href="justificante.php?codigo=<?= e(urlencode($envio["codigo_seguimiento"])) ?>">Justificante</a>
            <a class="boton" href="etiquetas.php?codigo=<?= e(urlencode($envio["codigo_seguimiento"])) ?>">Etiquetas</a>
            <a class="boton sec" href="index.php">Volver al panel</a>
        </div>
    </div>
<?php elseif ($buscado && !$formato_ok): ?>
    <div class="error-mensaje">✗ Formato no válido: 5 cifras, 1 letra y 5 cifras (por ejemplo 08905A00030).</div>
<?php elseif ($buscado): ?>
    <div class="error-mensaje">✗ No existe ningún envío con el código <?= e($codigo) ?>.</div>
<?php endif;

pie();

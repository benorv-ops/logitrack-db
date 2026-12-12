<?php
// =========================================================
// JUSTIFICANTE DE RECOGIDA (RF15): dos ejemplares en una A4
// =========================================================
/*
 GET justificante.php?codigo=08905A00031
        │
 ¿Sesion valida? ── (No) ──► login.php
        │
 ¿Formato del codigo correcto? ── (No) ──► ❌ "Codigo no valido"
        │
 SELECT ... FROM v_panel_justificante WHERE codigo = :codigo
        │
 ¿Existe el envio? ── (No) ──► ❌ "No existe ningun envio..."
        │
 ✅ Vista previa: ejemplar del cliente + linea de corte + ejemplar de LogiTrack
    [Imprimir] ──► window.print() ──► dialogo del navegador
*/
require_once "comun.php";

$bd = requerir_sesion();

$codigo = strtoupper(trim($_GET["codigo"] ?? ""));
$envio = null;
$error = "";

// Solo se consulta si el codigo tiene el formato correcto
if (preg_match('/^[0-9]{5}[A-Z][0-9]{5}$/', $codigo) !== 1) {
    $error = "Código de seguimiento no válido.";
} else {
    $consulta = $bd->prepare("SELECT * FROM logitrack.v_panel_justificante
                              WHERE codigo_seguimiento = :codigo");
    $consulta->execute([":codigo" => $codigo]);
    $envio = $consulta->fetch();
    if (!$envio) {
        $error = "No existe ningún envío con el código " . $codigo . ".";
    }
}

// ---------------------------------------------------------
// Un ejemplar del justificante. Se llama dos veces:
// uno para el cliente y otro para LogiTrack.
// ---------------------------------------------------------
function ejemplar($envio, $para)
{
    ?>
    <section class="justificante">
        <div class="doc-cab">
            <div>
                <img src="logo.svg" alt="" class="doc-logo"><b>LogiTrack Mensajería</b><br>
                <small>Local de L'Hospitalet de Llobregat</small>
            </div>
            <div class="doc-titulo">
                JUSTIFICANTE DE RECOGIDA<br>
                <small>Ejemplar para <?= e($para) ?></small>
            </div>
        </div>
        <div class="doc-codigo">
            <svg class="barras"></svg>
            <div>Fecha: <?= e(date("d/m/Y H:i", strtotime($envio["fecha_registro"]))) ?></div>
        </div>
        <div class="doc-dos">
            <div>
                <b>REMITENTE</b><br>
                <?= e($envio["cliente"]) ?><br>
                NIF <?= e($envio["nif"]) ?>
            </div>
            <div>
                <b>DESTINATARIO</b><br>
                <?= e($envio["destinatario_nombre"]) ?><br>
                <?= e($envio["destinatario_direccion"]) ?><br>
                <?= e($envio["destinatario_codigo_postal"]) ?> <?= e($envio["destinatario_ciudad"]) ?>
            </div>
        </div>
        <div class="doc-datos">
            Servicio: <b><?= e($envio["servicio"]) ?> (<?= (int)$envio["plazo_horas"] ?> h)</b> ·
            Bultos: <b><?= (int)$envio["total_bultos"] ?></b> ·
            Peso total: <b><?= e(number_format((float)$envio["peso_total_kg"], 2, ",", ".")) ?> kg</b> ·
            Importe: <b><?= e(euros($envio["importe"])) ?></b>
        </div>
        <p class="doc-nota">Para cualquier consulta sobre su envío, indique este código de seguimiento.</p>
    </section>
    <?php
}
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Justificante · LogiTrack</title>
    <link rel="stylesheet" href="documentos.css">
    <!-- Papel A4 sin margen de pagina: asi el navegador no imprime
         encabezados ni pies (fecha, titulo, URL). El margen de 10 mm
         lo pone la propia hoja (.hoja en documentos.css). -->
    <style>@page { size: A4; margin: 0; }</style>
</head>
<body class="doc-a4">

<!-- Barra de la vista previa: no se imprime -->
<div class="barra-doc">
    <?php if ($envio): ?>
        <button onclick="window.print()">Imprimir</button>
    <?php endif; ?>
    <a href="buscar.php?codigo=<?= e(urlencode($codigo)) ?>">Volver</a>
</div>

<?php if ($error): ?>
    <p class="doc-error">✗ <?= e($error) ?></p>
<?php else: ?>
    <div class="hoja">
        <?php ejemplar($envio, "el cliente"); ?>
        <div class="corte">✂ - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -</div>
        <?php ejemplar($envio, "LogiTrack"); ?>
    </div>

    <!-- Codigo de barras CODE128 en los dos ejemplares -->
    <script src="jsbarcode/JsBarcode.all.min.js"></script>
    <script>
        JsBarcode(".barras", <?= json_encode($envio["codigo_seguimiento"]) ?>, { format: "CODE128", height: 45, fontSize: 14 });
    </script>
<?php endif; ?>

</body>
</html>

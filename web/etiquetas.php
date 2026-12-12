<?php
// =========================================================
// ETIQUETAS DE TRANSPORTE (RF16, RN13): una por bulto
// =========================================================
/*
 GET etiquetas.php?codigo=08905A00031
        │
 ¿Sesion valida? ── (No) ──► login.php
        │
 ¿Formato del codigo correcto? ── (No) ──► ❌ "Codigo no valido"
        │
 SELECT ... FROM v_panel_etiquetas WHERE codigo = :codigo ORDER BY numero_bulto
        │
 ¿Tiene bultos? ── (No) ──► ❌ "No existe ningun envio..."
        │
 ✅ Una etiqueta de 100 x 150 mm por bulto (codigo-bulto: 08905A00031-01)
    [Imprimir] ──► window.print() ──► una pegatina por hoja
*/
require_once "comun.php";

$bd = requerir_sesion();

$codigo = strtoupper(trim($_GET["codigo"] ?? ""));
$bultos = [];
$error = "";

// Solo se consulta si el codigo tiene el formato correcto
if (preg_match('/^[0-9]{5}[A-Z][0-9]{5}$/', $codigo) !== 1) {
    $error = "Código de seguimiento no válido.";
} else {
    $consulta = $bd->prepare("SELECT * FROM logitrack.v_panel_etiquetas
                              WHERE codigo_seguimiento = :codigo
                              ORDER BY numero_bulto");
    $consulta->execute([":codigo" => $codigo]);
    $bultos = $consulta->fetchAll();
    if (!$bultos) {
        $error = "No existe ningún envío con el código " . $codigo . ".";
    }
}
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Etiquetas · LogiTrack</title>
    <link rel="stylesheet" href="documentos.css">
    <!-- Papel del tamano de la pegatina, sin margen: sin encabezados ni pies -->
    <style>@page { size: 100mm 150mm; margin: 0; }</style>
</head>
<body class="doc-etiquetas">

<!-- Barra de la vista previa: no se imprime -->
<div class="barra-doc">
    <?php if ($bultos): ?>
        <button onclick="window.print()">Imprimir</button>
    <?php endif; ?>
    <a href="buscar.php?codigo=<?= e(urlencode($codigo)) ?>">Volver</a>
</div>

<?php if ($error): ?>
    <p class="doc-error">✗ <?= e($error) ?></p>
<?php else: ?>
    <?php foreach ($bultos as $b): ?>
        <section class="etiqueta">
            <!-- Banda del servicio: fondo negro, se ve de un vistazo -->
            <div class="et-banda">
                <span><img src="logo.svg" alt="" class="et-logo">LOGITRACK</span>
                <span><?= e($b["servicio"]) ?> <?= (int)$b["plazo_horas"] ?> h</span>
            </div>

            <!-- Remitente: a quien se devuelve si no se puede entregar -->
            <div class="et-de">
                <b>DE:</b> <?= e($b["cliente"]) ?><br>
                Registro <?= e(date("d/m/Y", strtotime($b["fecha_registro"]))) ?>
            </div>

            <!-- Destinatario: el codigo postal, grande, para clasificar -->
            <div class="et-para">
                <div class="et-rotulo">PARA:</div>
                <div class="et-nombre"><?= e($b["destinatario_nombre"]) ?></div>
                <div><?= e($b["destinatario_direccion"]) ?></div>
                <div class="et-destino">
                    <span class="et-cp"><?= e($b["destinatario_codigo_postal"]) ?></span>
                    <span class="et-ciudad"><?= e($b["destinatario_ciudad"]) ?></span>
                </div>
            </div>

            <!-- Codigo de barras del bulto (lo dibuja JsBarcode) -->
            <div class="et-barras">
                <svg class="barras" data-codigo="<?= e($b["codigo_bulto"]) ?>"></svg>
            </div>

            <!-- Bulto y peso en recuadros grandes -->
            <div class="et-datos">
                <div><small>BULTO</small><?= (int)$b["numero_bulto"] ?>/<?= (int)$b["total_bultos"] ?></div>
                <div><small>PESO</small><?= e(number_format((float)$b["peso_kg"], 2, ",", ".")) ?> kg</div>
            </div>

            <?php if ($b["fragil"]): ?>
                <div class="et-fragil">⚠ FRÁGIL · MANIPULAR CON CUIDADO</div>
            <?php endif; ?>
        </section>
    <?php endforeach; ?>

    <!-- Codigo de barras CODE128: cada etiqueta con su codigo de bulto -->
    <script src="jsbarcode/JsBarcode.all.min.js"></script>
    <script>
        document.querySelectorAll(".barras").forEach(function (svg) {
            JsBarcode(svg, svg.dataset.codigo, { format: "CODE128", width: 2, height: 110, fontSize: 18, margin: 0 });
        });
    </script>
<?php endif; ?>

</body>
</html>

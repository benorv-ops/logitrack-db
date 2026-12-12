<?php
// =========================================================
// HOJA DE RUTA: entregas de una ruta en orden (V02)
// =========================================================
require_once "comun.php";

$bd = requerir_sesion();

// Rutas con entregas, para la lista (de la mas reciente a la mas antigua)
$rutas = $bd->query("SELECT DISTINCT ruta_id, fecha, repartidor
                     FROM logitrack.v_hoja_ruta
                     ORDER BY fecha DESC, ruta_id DESC")->fetchAll();

$ruta = (int)($_GET["ruta"] ?? 0);
$entregas = [];
if ($ruta > 0) {
    $consulta = $bd->prepare("SELECT orden_entrega, codigo_seguimiento, destinatario_nombre,
                                     destinatario_direccion, destinatario_ciudad, estado
                              FROM logitrack.v_hoja_ruta
                              WHERE ruta_id = :ruta
                              ORDER BY orden_entrega");
    $consulta->execute([":ruta" => $ruta]);
    $entregas = $consulta->fetchAll();
}

cabecera("Hoja de ruta", "hoja_ruta.php");
?>
<form method="get" action="hoja_ruta.php" class="buscador">
    <select name="ruta" onchange="this.form.submit()">
        <option value="">Elige una ruta</option>
        <?php foreach ($rutas as $r): ?>
            <option value="<?= (int)$r["ruta_id"] ?>" <?= $r["ruta_id"] == $ruta ? "selected" : "" ?>>
                Ruta <?= (int)$r["ruta_id"] ?> · <?= e(date("d/m/Y", strtotime($r["fecha"]))) ?> · <?= e($r["repartidor"]) ?></option>
        <?php endforeach; ?>
    </select>
</form>

<?php if ($ruta > 0): ?>
    <div class="tarjeta">
        <h2>Entregas de la ruta <?= $ruta ?></h2>
        <div class="tabla-env">
            <table>
                <tr><th>Orden</th><th>Código</th><th>Destinatario</th><th class="solo-pc">Dirección</th><th class="solo-pc">Estado</th></tr>
                <?php foreach ($entregas as $f): ?>
                    <tr>
                        <td><?= (int)$f["orden_entrega"] ?></td>
                        <td><a href="buscar.php?codigo=<?= e($f["codigo_seguimiento"]) ?>"><?= e($f["codigo_seguimiento"]) ?></a>
                            <span class="solo-movil"><br><?= etiqueta_estado($f["estado"]) ?></span></td>
                        <td><?= e($f["destinatario_nombre"]) ?>
                            <span class="solo-movil"><br><?= e($f["destinatario_direccion"]) ?>, <?= e($f["destinatario_ciudad"]) ?></span></td>
                        <td class="solo-pc"><?= e($f["destinatario_direccion"]) ?>, <?= e($f["destinatario_ciudad"]) ?></td>
                        <td class="solo-pc"><?= etiqueta_estado($f["estado"]) ?></td>
                    </tr>
                <?php endforeach; ?>
                <?php if (!$entregas): ?>
                    <tr><td colspan="5" class="vacio">Esta ruta no tiene entregas.</td></tr>
                <?php endif; ?>
            </table>
        </div>
    </div>
<?php endif;

pie();

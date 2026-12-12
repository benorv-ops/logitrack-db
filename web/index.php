<?php
// =========================================================
// PANEL PRINCIPAL
// =========================================================
/*
 Indicadores ──────────► v_panel_indicadores (se actualizan cada 15 s)
 Seguimiento ──────────► panel.js + posiciones.php (cada 15 s)
 Envios por servicio ──► v_panel_servicios (grafico circular)
 Ultimos envios ───────► v_panel_ultimos_envios (+ filtro por estado)
*/
require_once "comun.php";

$bd = requerir_sesion();

// ---------- Indicadores ----------
$ind = $bd->query("SELECT * FROM logitrack.v_panel_indicadores")->fetch();
$alerta = $ind["incidencias_abiertas"] > 0 ? "alerta" : "";

// ---------- Envios por servicio (grafico circular) ----------
// Solo los servicios con envios, de mayor a menor
$servicios = $bd->query("SELECT servicio, envios
                         FROM logitrack.v_panel_servicios
                         WHERE envios > 0
                         ORDER BY envios DESC")->fetchAll();
$colores = ["#DB2777", "#F59E0B", "#14B8A6", "#84CC16", "#6366F1"];
$total = 0;
foreach ($servicios as $s) {
    $total += $s["envios"];
}
// conic-gradient: cada servicio ocupa su porcentaje del circulo
$tramos = [];
$acumulado = 0;
foreach ($servicios as $i => $s) {
    $desde = $total ? $acumulado / $total * 100 : 0;
    $acumulado += $s["envios"];
    $hasta = $total ? $acumulado / $total * 100 : 0;
    $tramos[] = $colores[$i % count($colores)] . " " . round($desde, 2) . "% " . round($hasta, 2) . "%";
}

// ---------- Ultimos envios con filtro ----------
// Solo se acepta un estado de la lista: nada de lo que llega por
// la URL se mete en el SQL (y ademas va como parametro preparado)
$estados = ["registrado", "en_reparto", "entregado", "incidencia", "devuelto"];
$estado = $_GET["estado"] ?? "";
if (!in_array($estado, $estados, true)) {
    $estado = "";
}

$sql = "SELECT codigo_seguimiento, servicio, estado, destinatario_ciudad, fecha_registro
        FROM logitrack.v_panel_ultimos_envios";
if ($estado !== "") {
    $sql .= " WHERE estado = :estado";
}
$sql .= " ORDER BY fecha_registro DESC LIMIT 10";
$consulta = $bd->prepare($sql);
$consulta->execute($estado !== "" ? [":estado" => $estado] : []);
$envios = $consulta->fetchAll();

cabecera("Panel de control", "index.php");
?>
<!-- Leaflet 1.9.4 copiado en el propio servidor (licencia BSD-2: leaflet/LICENSE) -->
<link rel="stylesheet" href="leaflet/leaflet.css">

<div class="indicadores">
    <div class="tarjeta ind ind-reg"><div class="t">Registrados</div>
        <div class="n" id="n-registrados" data-valor="<?= (int)$ind["registrados"] ?>">0</div>
        <div class="p">pendientes de salir</div></div>
    <div class="tarjeta ind ind-rep"><div class="t">En reparto</div>
        <div class="n" id="n-reparto" data-valor="<?= (int)$ind["en_reparto"] ?>">0</div>
        <div class="p">en rutas en curso</div></div>
    <div class="tarjeta ind ind-ent"><div class="t">Entregados</div>
        <div class="n" id="n-entregados" data-valor="<?= (int)$ind["entregados"] ?>">0</div>
        <div class="p">con fecha de entrega</div></div>
    <div class="tarjeta ind ind-inc <?= $alerta ?>" id="tarjeta-incidencias"><div class="t">⚠ Incidencias abiertas</div>
        <div class="n" id="n-incidencias" data-valor="<?= (int)$ind["incidencias_abiertas"] ?>">0</div>
        <div class="p">sin resolver</div></div>
</div>

<div class="tarjeta">
    <div class="seg-cab">
        <h2>Seguimiento de repartidores</h2>
        <span class="refresco">⟳ se actualiza cada 15 s</span>
    </div>
    <div class="seg">
        <div id="lista-rutas"><div class="vacio">Cargando rutas...</div></div>
        <div id="mapa"></div>
    </div>
</div>

<div class="abajo">
    <div class="tarjeta">
        <h2>Envíos por servicio</h2>
        <div class="donut" style="background: conic-gradient(<?= e(implode(", ", $tramos)) ?>)">
            <div class="centro"><b><?= $total ?></b><span>envíos</span></div>
        </div>
        <div class="ley">
            <?php foreach ($servicios as $i => $s): ?>
                <div><i style="background: <?= $colores[$i % count($colores)] ?>"></i><?= e($s["servicio"]) ?>
                    <b><?= (int)$s["envios"] ?> · <?= round($s["envios"] * 100 / $total) ?> %</b></div>
            <?php endforeach; ?>
        </div>
        <div class="nota">Los servicios sin envíos no aparecen.</div>
    </div>

    <div class="tarjeta">
        <div class="seg-cab">
            <h2>Últimos envíos</h2>
            <form method="get" action="index.php">
                <select name="estado" onchange="this.form.submit()">
                    <option value="">Todos los estados</option>
                    <?php foreach ($estados as $est): ?>
                        <option value="<?= $est ?>" <?= $est === $estado ? "selected" : "" ?>><?= str_replace("_", " ", $est) ?></option>
                    <?php endforeach; ?>
                </select>
            </form>
        </div>
        <div class="leyenda-estados">
            <?php foreach ($estados as $est): ?>
                <?= etiqueta_estado($est) ?>
            <?php endforeach; ?>
        </div>
        <div class="tabla-env">
            <table>
                <tr><th>Código</th><th class="solo-pc">Servicio</th><th>Estado</th><th>Destino</th><th class="solo-pc">Registro</th></tr>
                <?php foreach ($envios as $f): ?>
                    <tr>
                        <td><a href="buscar.php?codigo=<?= e($f["codigo_seguimiento"]) ?>"><?= e($f["codigo_seguimiento"]) ?></a>
                            <span class="solo-movil"><br><?= e($f["servicio"]) ?> · <?= e(fecha_corta($f["fecha_registro"])) ?></span></td>
                        <td class="solo-pc"><?= e($f["servicio"]) ?></td>
                        <td><?= etiqueta_estado($f["estado"]) ?></td>
                        <td><?= e($f["destinatario_ciudad"]) ?></td>
                        <td class="solo-pc"><?= e(fecha_corta($f["fecha_registro"])) ?></td>
                    </tr>
                <?php endforeach; ?>
                <?php if (!$envios): ?>
                    <tr><td colspan="5" class="vacio">No hay envíos en ese estado.</td></tr>
                <?php endif; ?>
            </table>
        </div>
    </div>
</div>

<script src="leaflet/leaflet.js"></script>
<script src="panel.js"></script>
<?php
pie();

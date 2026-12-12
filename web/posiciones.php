<?php
// =========================================================
// POSICIONES: datos del mapa e indicadores en JSON
// La pide panel.js al cargar el panel y despues cada 15 s.
// =========================================================
/*
 ¿Sesion valida? ── (No) ──► 401 ──► panel.js lleva al login
        │
       (Si)
        ▼
 v_panel_indicadores ──► 4 cifras
 v_panel_rutas ────────► rutas en curso (avance, velocidad, cortes...)
 v_panel_recorrido ────► recorrido planificado de cada ruta
 v_panel_posiciones ───► recorrido hecho de cada ruta
        │
        ▼
 JSON
*/
require_once "comun.php";

// false: la actualizacion automatica no alarga la sesion
$bd = requerir_sesion(false);

$datos = [];

$datos["indicadores"] = $bd->query("SELECT * FROM logitrack.v_panel_indicadores")->fetch();

$datos["rutas"] = $bd->query("SELECT * FROM logitrack.v_panel_rutas ORDER BY ruta_id")->fetchAll();

// Recorrido planificado: lista de [latitud, longitud] por ruta
$datos["recorrido"] = [];
$sql = "SELECT ruta_id, latitud, longitud
        FROM logitrack.v_panel_recorrido
        ORDER BY ruta_id, numero_punto_recorrido";
foreach ($bd->query($sql) as $fila) {
    $datos["recorrido"][$fila["ruta_id"]][] = [(float)$fila["latitud"], (float)$fila["longitud"]];
}

// Recorrido hecho: lista de [latitud, longitud] por ruta
$datos["posiciones"] = [];
$sql = "SELECT ruta_id, latitud, longitud
        FROM logitrack.v_panel_posiciones
        ORDER BY ruta_id, fecha_hora";
foreach ($bd->query($sql) as $fila) {
    $datos["posiciones"][$fila["ruta_id"]][] = [(float)$fila["latitud"], (float)$fila["longitud"]];
}

header("Content-Type: application/json; charset=utf-8");
echo json_encode($datos);

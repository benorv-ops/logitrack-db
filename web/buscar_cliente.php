<?php
// =========================================================
// CLIENTES (RF01): listado paginado con buscador
// =========================================================
/*
 GET buscar_cliente.php?q=tienda&pagina=1
        │
 ¿Sesion valida? ── (No) ──► login.php
        │
 ¿Hay texto de busqueda?
   ├── No ──► todos los clientes activos
   └── Si ──► ¿Entre 3 y 50 caracteres? ── (No) ──► ❌ aviso
                 │
                 └──► solo los que coinciden: nif o nombre ILIKE %texto%
        │
 COUNT(*) ──► total de clientes ──► numero de paginas (20 por pagina)
        │
 SELECT ... ORDER BY nombre LIMIT 20 OFFSET (pagina - 1) * 20
        │
 ✅ Tabla: el nombre de cada cliente es un enlace ──► envio.php?nif=...
    + enlaces Anterior / Siguiente (conservan la busqueda)
*/
require_once "comun.php";

$bd = requerir_sesion();

const POR_PAGINA = 20;

$q = trim($_GET["q"] ?? "");
$pagina = (int)($_GET["pagina"] ?? 1);   // (int): cualquier texto pasa a numero
$clientes = [];
$total = 0;
$paginas = 1;
$error = "";

// Entre 3 y 50 caracteres (/u cuenta letras, no bytes: la ñ es 1 letra)
if ($q !== "" && preg_match('/^.{3,50}$/u', $q) !== 1) {
    $error = "Escribe entre 3 y 50 caracteres.";
} else {
    // Filtro solo si se ha buscado algo. Los comodines % los pone PHP.
    $filtro = "";
    $parametros = [];
    if ($q !== "") {
        $filtro = "WHERE nif ILIKE :patron OR nombre ILIKE :patron";
        $parametros[":patron"] = "%" . $q . "%";
    }

    // 1. Total de clientes, para saber cuantas paginas hay
    $consulta = $bd->prepare("SELECT COUNT(*) AS total FROM logitrack.v_panel_clientes " . $filtro);
    $consulta->execute($parametros);
    $total = (int)$consulta->fetch()["total"];
    $paginas = max(1, (int)ceil($total / POR_PAGINA));

    // La pagina pedida siempre entre 1 y la ultima
    $pagina = min(max($pagina, 1), $paginas);

    // 2. Solo las filas de esta pagina
    $consulta = $bd->prepare("SELECT * FROM logitrack.v_panel_clientes " . $filtro . "
                              ORDER BY nombre
                              LIMIT " . POR_PAGINA . " OFFSET :saltar");
    foreach ($parametros as $nombre => $valor) {
        $consulta->bindValue($nombre, $valor);
    }
    $consulta->bindValue(":saltar", ($pagina - 1) * POR_PAGINA, PDO::PARAM_INT);
    $consulta->execute();
    $clientes = $consulta->fetchAll();
}

// Enlace a otra pagina conservando la busqueda
function enlace_pagina($q, $numero)
{
    return "buscar_cliente.php?q=" . urlencode($q) . "&pagina=" . $numero;
}

cabecera("Clientes", "buscar_cliente.php");
?>
<form method="get" action="buscar_cliente.php" class="buscador">
    <input type="text" name="q" value="<?= e($q) ?>" placeholder="NIF o parte del nombre, por ejemplo tienda" maxlength="50">
    <button type="submit" class="boton">Buscar</button>
</form>

<?php if ($error): ?>
    <div class="error-mensaje">✗ <?= e($error) ?></div>
<?php elseif ($total == 0): ?>
    <div class="error-mensaje">✗ Ningún cliente activo coincide con «<?= e($q) ?>».</div>
<?php else: ?>
    <div class="tarjeta">
        <h2>
            <?= $q === "" ? "Clientes activos" : "Clientes que coinciden con «" . e($q) . "»" ?>:
            <?= $total ?>
        </h2>
        <p class="ayuda">Pulsa el nombre de un cliente para registrarle un envío.</p>
        <div class="tabla-env">
            <table>
                <tr><th>NIF</th><th>Nombre</th><th class="solo-pc">Tipo</th><th class="solo-pc">Ciudad</th><th>Envíos</th></tr>
                <?php foreach ($clientes as $c): ?>
                    <tr>
                        <td><?= e($c["nif"]) ?></td>
                        <td><a href="envio.php?nif=<?= e(urlencode($c["nif"])) ?>"><?= e($c["nombre"]) ?></a>
                            <span class="solo-movil"><br><?= e($c["tipo_cliente"]) ?> · <?= e($c["ciudad"]) ?></span></td>
                        <td class="solo-pc"><?= e($c["tipo_cliente"]) ?></td>
                        <td class="solo-pc"><?= e($c["ciudad"]) ?></td>
                        <td><?= (int)$c["total_envios"] ?></td>
                    </tr>
                <?php endforeach; ?>
            </table>
        </div>

        <?php if ($paginas > 1): ?>
            <div class="paginacion">
                <?php if ($pagina > 1): ?>
                    <a class="boton sec" href="<?= e(enlace_pagina($q, $pagina - 1)) ?>">◄ Anterior</a>
                <?php endif; ?>
                <span>Página <?= $pagina ?> de <?= $paginas ?></span>
                <?php if ($pagina < $paginas): ?>
                    <a class="boton sec" href="<?= e(enlace_pagina($q, $pagina + 1)) ?>">Siguiente ►</a>
                <?php endif; ?>
            </div>
        <?php endif; ?>
    </div>
<?php endif;

pie();

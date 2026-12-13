<?php
// =========================================================
// CONFIGURACION DEL PANEL WEB
// PROYECTO: LogiTrack-DB
// =========================================================
// No contiene ninguna contrasena: cada usuario escribe la suya en
// el login y PHP se conecta a PostgreSQL con ella (operador1).

define("BD_HOST", "db");     // servicio db de Compose (red interna)
define("BD_PUERTO", "5432");
define("BD_NOMBRE", "logitrack_db");
define("ROL_PANEL", "rol_operador"); // acceso completo: consultas y altas
define("ROL_CONSULTA", "rol_consulta"); // solo lectura (paso 7)
define("SESION_MINUTOS", 15);        // la sesion caduca sin actividad

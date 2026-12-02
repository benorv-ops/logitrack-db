-- importar_rutas.sql (version Docker)
-- Importa los puntos de las rutas 8 y 9 desde staging_puntos_recorrido
-- con el procedimiento del script 05 (version sin validacion).
-- En UBUCLI eran dos llamadas manuales despues del 05 (Guia, paso 5).
-- Debe ejecutarse ANTES del 12, que sustituye el procedimiento.
-- Lo ejecuta dba, conectado a logitrack_db.
-- Resultado esperado: Ruta 8: 262 puntos importados
--                     Ruta 9: 93 puntos importados

\set ON_ERROR_STOP on

CALL logitrack.importar_puntos_recorrido(8);
CALL logitrack.importar_puntos_recorrido(9);

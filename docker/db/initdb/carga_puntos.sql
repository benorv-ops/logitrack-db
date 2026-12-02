-- carga_puntos.sql (version Docker)
-- Carga los puntos GPS del CSV en logitrack.staging_puntos_recorrido.
-- En UBUCLI era una orden \copy manual entre el 02 y el 03 (evidencia ev_13_01).
-- Cambios respecto al original: ruta absoluta dentro del contenedor
-- y ENCODING 'UTF8' para no depender de la codificacion del cliente.
-- Lo ejecuta dba, conectado a logitrack_db. Resultado esperado: COPY 355.

\set ON_ERROR_STOP on

\copy logitrack.staging_puntos_recorrido (ruta_id, numero_punto_recorrido, latitud, longitud) FROM '/logitrack/sql/puntos_recorrido.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

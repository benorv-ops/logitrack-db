-- =========================================================
-- IMPORTACION Y EXPORTACION
-- PROYECTO: LogiTrack-DB (apartado 13)
-- =========================================================

-- Requisito: haber ejecutado antes los scripts 00 a 11 en orden.
-- Se ejecuta una sola vez (CREATE TABLE staging_clientes), como dba,
-- conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Crea la tabla staging de clientes y sustituye importar_puntos_recorrido
-- (05_programacion.sql) por una version con validacion completa.
-- No repetir despues 05_programacion.sql: devolveria la version antigua.
-- Las importaciones y exportaciones se hacen a mano, por pasos
-- (ver PROCEDIMIENTOS al final).
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta donde estan
-- el script y los CSV (forma usada en este proyecto, apartado 13):
--   psql -h localhost -U dba -d logitrack_db -f 12_importacion.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 12_importacion.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 12_importacion.sql

-- Se detiene en el primer error
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8. En Windows, psql usa por defecto
-- la codificacion WIN1252 y algunos caracteres de los comentarios
-- (los que van dentro de las funciones) darian error.
SET client_encoding = 'UTF8';

-- Los objetos se crean como rol_propietario (apartado 9)
SET ROLE rol_propietario;


-- =========================================================
-- 1. TABLA STAGING DE CLIENTES
-- =========================================================
-- Todo se recibe como texto: un valor incorrecto se carga igualmente
-- para poder detectarlo y explicarlo, sin bloquear la carga del archivo.
-- numero_fila identifica cada linea del CSV en el informe de errores.

CREATE TABLE logitrack.staging_clientes (
    numero_fila    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nif            TEXT,
    nombre         TEXT,
    tipo_cliente   TEXT,
    telefono       TEXT,
    email          TEXT,
    direccion      TEXT,
    codigo_postal  TEXT,
    ciudad         TEXT
);


-- =========================================================
-- 2. IMPORTACION DE PUNTOS DE RECORRIDO (VALIDACION COMPLETA)
-- =========================================================

/*
R3. importar_puntos_recorrido(p_ruta_id)  (sustituye a la version del apartado 8)
Necesidad: pasar los puntos de una ruta de staging a puntos_recorrido
solo si TODOS son correctos.

Por que todo o nada: los puntos forman una secuencia. Si se rechazara solo
el punto 3, la ruta quedaria con un hueco y la simulacion, que busca el
punto siguiente (COUNT + 1), se quedaria parada en el 3.

 CALL importar_puntos_recorrido(ruta)
                 │
                 ▼
 ¿Existe la ruta? ─────────────────── (No) ──► ❌ error
 ¿Ya tiene puntos? ────────────────── (Si) ──► ❌ error
 ¿Hay filas de la ruta en staging? ── (No) ──► ❌ error
 V1 ¿Campos vacios? ───────────────── (Si) ──► ❌ error
 V2 ¿Formato incorrecto? ──────────── (Si) ──► ❌ error
 V3 ¿Fuera de la zona de reparto? ─── (Si) ──► ❌ error
 V4 ¿Numero de punto repetido? ────── (Si) ──► ❌ error
 V5 ¿Huecos en la numeracion? ─────── (Si) ──► ❌ error
                 │
               (todo correcto)
                 ▼
 INSERT de todos los puntos ──► ✅ "Ruta X: N puntos importados"

Cada mensaje de error indica la consulta de validacion (V1 a V5) que
muestra las filas afectadas (PROCEDIMIENTOS, al final del script).
Zona de reparto: latitud 41.20 a 41.60 y longitud 1.90 a 2.40
(area metropolitana de Barcelona).
*/

CREATE OR REPLACE PROCEDURE logitrack.importar_puntos_recorrido(
    p_ruta_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_existentes INTEGER;
    v_total INTEGER;
    v_errores INTEGER;
    v_maximo INTEGER;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM logitrack.rutas WHERE ruta_id = p_ruta_id) THEN
        RAISE EXCEPTION 'No existe la ruta %', p_ruta_id;
    END IF;

    SELECT COUNT(*) INTO v_existentes
    FROM logitrack.puntos_recorrido
    WHERE ruta_id = p_ruta_id;

    IF v_existentes > 0 THEN
        RAISE EXCEPTION 'La ruta % ya tiene % puntos cargados', p_ruta_id, v_existentes;
    END IF;

    SELECT COUNT(*) INTO v_total
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT;

    IF v_total = 0 THEN
        RAISE EXCEPTION 'No hay puntos de la ruta % en staging', p_ruta_id;
    END IF;

    -- V1. Campos vacios
    SELECT COUNT(*) INTO v_errores
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT
      AND (   numero_punto_recorrido IS NULL OR btrim(numero_punto_recorrido) = ''
           OR latitud IS NULL OR btrim(latitud) = ''
           OR longitud IS NULL OR btrim(longitud) = '');

    IF v_errores > 0 THEN
        RAISE EXCEPTION 'Ruta %: % filas con campos vacios (ver V1)', p_ruta_id, v_errores;
    END IF;

    -- V2. Formato incorrecto
    SELECT COUNT(*) INTO v_errores
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT
      AND (   btrim(numero_punto_recorrido) !~ '^[0-9]+$'
           OR btrim(latitud) !~ '^-?[0-9]+(\.[0-9]+)?$'
           OR btrim(longitud) !~ '^-?[0-9]+(\.[0-9]+)?$');

    IF v_errores > 0 THEN
        RAISE EXCEPTION 'Ruta %: % filas con formato incorrecto (ver V2)', p_ruta_id, v_errores;
    END IF;

    -- V3. Fuera de la zona de reparto (el formato ya es correcto)
    SELECT COUNT(*) INTO v_errores
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT
      AND (   btrim(latitud)::NUMERIC NOT BETWEEN 41.20 AND 41.60
           OR btrim(longitud)::NUMERIC NOT BETWEEN 1.90 AND 2.40);

    IF v_errores > 0 THEN
        RAISE EXCEPTION 'Ruta %: % puntos fuera de la zona de reparto (ver V3)', p_ruta_id, v_errores;
    END IF;

    -- V4. Numero de punto repetido
    SELECT COUNT(*) INTO v_errores
    FROM (SELECT btrim(numero_punto_recorrido)
          FROM logitrack.staging_puntos_recorrido
          WHERE btrim(ruta_id) = p_ruta_id::TEXT
          GROUP BY btrim(numero_punto_recorrido)
          HAVING COUNT(*) > 1) d;

    IF v_errores > 0 THEN
        RAISE EXCEPTION 'Ruta %: % numeros de punto repetidos (ver V4)', p_ruta_id, v_errores;
    END IF;

    -- V5. Huecos: sin repetidos, la numeracion es 1..N si el maximo es N
    SELECT MAX(btrim(numero_punto_recorrido)::INTEGER) INTO v_maximo
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT;

    IF v_maximo <> v_total THEN
        RAISE EXCEPTION 'Ruta %: numeracion con huecos, % puntos y el ultimo es el % (ver V5)', p_ruta_id, v_total, v_maximo;
    END IF;

    INSERT INTO logitrack.puntos_recorrido (ruta_id, numero_punto_recorrido, latitud, longitud)
    SELECT p_ruta_id,
           btrim(numero_punto_recorrido)::INTEGER,
           btrim(latitud)::NUMERIC,
           btrim(longitud)::NUMERIC
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT;

    RAISE NOTICE 'Ruta %: % puntos importados', p_ruta_id, v_total;
END;
$$;

RESET ROLE;


-- =========================================================
-- PROCEDIMIENTOS (se ejecutan a mano, por pasos)
-- A y B como dba; C como direccion1; D como trafico1.
-- \copy lee y escribe los archivos en el equipo donde se ejecuta
-- psql: abrir psql desde la carpeta donde estan los CSV.
-- =========================================================

-- ---------------------------------------------------------
-- A. PUNTOS DE RECORRIDO CON ERRORES (ruta 10, sin puntos)
-- ---------------------------------------------------------

-- A1. Vaciar staging (puede contener una carga anterior)
-- TRUNCATE logitrack.staging_puntos_recorrido RESTART IDENTITY;

-- A2. Cargar el archivo
-- \copy logitrack.staging_puntos_recorrido (ruta_id, numero_punto_recorrido, latitud, longitud) FROM 'puntos_con_errores.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

/*
A3. Consultas de validacion (una por tipo de error)
Alias:
s = staging_puntos_recorrido
*/

-- V1. Campos vacios
-- SELECT s.*
-- FROM logitrack.staging_puntos_recorrido s
-- WHERE s.ruta_id = '10'
--   AND (   s.numero_punto_recorrido IS NULL OR btrim(s.numero_punto_recorrido) = ''
--        OR s.latitud IS NULL OR btrim(s.latitud) = ''
--        OR s.longitud IS NULL OR btrim(s.longitud) = '');

-- V2. Formato incorrecto (decimal con coma, letras...)
-- SELECT s.*
-- FROM logitrack.staging_puntos_recorrido s
-- WHERE s.ruta_id = '10'
--   AND (   btrim(s.numero_punto_recorrido) !~ '^[0-9]+$'
--        OR btrim(s.latitud) !~ '^-?[0-9]+(\.[0-9]+)?$'
--        OR btrim(s.longitud) !~ '^-?[0-9]+(\.[0-9]+)?$');

-- V3. Fuera de la zona de reparto (solo filas con formato correcto)
-- SELECT s.*
-- FROM logitrack.staging_puntos_recorrido s
-- WHERE s.ruta_id = '10'
--   AND btrim(s.latitud) ~ '^-?[0-9]+(\.[0-9]+)?$'
--   AND btrim(s.longitud) ~ '^-?[0-9]+(\.[0-9]+)?$'
--   AND (   btrim(s.latitud)::NUMERIC NOT BETWEEN 41.20 AND 41.60
--        OR btrim(s.longitud)::NUMERIC NOT BETWEEN 1.90 AND 2.40);

-- V4. Numero de punto repetido
-- SELECT s.numero_punto_recorrido, COUNT(*)
-- FROM logitrack.staging_puntos_recorrido s
-- WHERE s.ruta_id = '10'
-- GROUP BY s.numero_punto_recorrido
-- HAVING COUNT(*) > 1;

-- V5. Huecos en la numeracion (el ultimo numero debe ser igual al numero de puntos distintos)
-- SELECT COUNT(DISTINCT btrim(s.numero_punto_recorrido)) AS puntos_distintos,
--        MAX(btrim(s.numero_punto_recorrido)::INTEGER) AS ultimo_numero
-- FROM logitrack.staging_puntos_recorrido s
-- WHERE s.ruta_id = '10'
--   AND btrim(s.numero_punto_recorrido) ~ '^[0-9]+$';

-- A4. Intentar la importacion: se rechaza la ruta entera (todo o nada)
-- CALL logitrack.importar_puntos_recorrido(10);

-- A5. Vaciar staging
-- TRUNCATE logitrack.staging_puntos_recorrido RESTART IDENTITY;


-- ---------------------------------------------------------
-- B. CLIENTES NUEVOS (se insertan solo los validos)
-- ---------------------------------------------------------
-- Cada cliente es independiente: un error rechaza ese cliente
-- y el resto se importa (modelo del ejercicio de clase).

-- B1. Vaciar staging y cargar el archivo
-- TRUNCATE logitrack.staging_clientes RESTART IDENTITY;
-- \copy logitrack.staging_clientes (nif, nombre, tipo_cliente, telefono, email, direccion, codigo_postal, ciudad) FROM 'clientes_nuevos.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

/*
B2. Consultas de validacion (los patrones son los de los dominios del apartado 5)
Alias:
s = staging_clientes
c = clientes
*/

-- C1. Campos obligatorios vacios (el email es opcional)
-- SELECT s.*
-- FROM logitrack.staging_clientes s
-- WHERE s.nif IS NULL OR btrim(s.nif) = ''
--    OR s.nombre IS NULL OR btrim(s.nombre) = ''
--    OR s.tipo_cliente IS NULL OR btrim(s.tipo_cliente) = ''
--    OR s.telefono IS NULL OR btrim(s.telefono) = ''
--    OR s.direccion IS NULL OR btrim(s.direccion) = ''
--    OR s.codigo_postal IS NULL OR btrim(s.codigo_postal) = ''
--    OR s.ciudad IS NULL OR btrim(s.ciudad) = '';

-- C2. Formato incorrecto de NIF, telefono, codigo postal o email
-- SELECT s.*
-- FROM logitrack.staging_clientes s
-- WHERE upper(btrim(s.nif)) !~ '^(([0-9]{8}|[XYZ][0-9]{7})[A-Z]|[ABCDEFGHJNPQRSUVW][0-9]{7}[0-9A-J])$'
--    OR btrim(s.telefono) !~ '^[6-9][0-9]{8}$'
--    OR btrim(s.codigo_postal) !~ '^(0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}$'
--    OR (btrim(s.email) <> '' AND btrim(s.email) !~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$');

-- C3. Tipo de cliente no permitido
-- SELECT s.*
-- FROM logitrack.staging_clientes s
-- WHERE lower(btrim(s.tipo_cliente)) NOT IN ('empresa', 'particular');

-- C4. NIF repetido dentro del archivo
-- SELECT upper(btrim(s.nif)) AS nif, COUNT(*)
-- FROM logitrack.staging_clientes s
-- GROUP BY upper(btrim(s.nif))
-- HAVING COUNT(*) > 1;

-- C5. NIF que ya existe en clientes
-- SELECT s.*
-- FROM logitrack.staging_clientes s
-- JOIN logitrack.clientes c ON c.nif = upper(btrim(s.nif));

-- B3. Ver que filas son validas ANTES de insertar:
--     ejecutar el SELECT de B4 sin la primera linea (INSERT INTO ...)
-- B4. Insertar solo las validas
-- INSERT INTO logitrack.clientes (nif, nombre, tipo_cliente, telefono, email, direccion, codigo_postal, ciudad)
-- SELECT upper(btrim(s.nif)) AS nif, btrim(s.nombre) AS nombre, lower(btrim(s.tipo_cliente)) AS tipo_cliente,
--        btrim(s.telefono) AS telefono, NULLIF(btrim(s.email), '') AS email, btrim(s.direccion) AS direccion,
--        btrim(s.codigo_postal) AS codigo_postal, btrim(s.ciudad) AS ciudad
-- FROM logitrack.staging_clientes s
-- WHERE btrim(s.nombre) <> ''
--   AND btrim(s.direccion) <> ''
--   AND btrim(s.ciudad) <> ''
--   AND upper(btrim(s.nif)) ~ '^(([0-9]{8}|[XYZ][0-9]{7})[A-Z]|[ABCDEFGHJNPQRSUVW][0-9]{7}[0-9A-J])$'
--   AND btrim(s.telefono) ~ '^[6-9][0-9]{8}$'
--   AND btrim(s.codigo_postal) ~ '^(0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}$'
--   AND (s.email IS NULL OR btrim(s.email) = '' OR btrim(s.email) ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$')
--   AND lower(btrim(s.tipo_cliente)) IN ('empresa', 'particular')
--   AND upper(btrim(s.nif)) NOT IN (SELECT upper(btrim(s2.nif))
--                                   FROM logitrack.staging_clientes s2
--                                   GROUP BY upper(btrim(s2.nif))
--                                   HAVING COUNT(*) > 1)
--   AND NOT EXISTS (SELECT 1 FROM logitrack.clientes c
--                   WHERE c.nif = upper(btrim(s.nif)));

-- B5. Verificar: los clientes nuevos aparecen; los rechazados no
-- SELECT c.cliente_id, c.nif, c.nombre, c.tipo_cliente, c.ciudad
-- FROM logitrack.clientes c
-- ORDER BY c.cliente_id DESC
-- LIMIT 5;

-- B6. Vaciar staging (contiene datos personales)
-- TRUNCATE logitrack.staging_clientes RESTART IDENTITY;


-- ---------------------------------------------------------
-- C. EXPORTACION (direccion1, sin datos personales)
-- ---------------------------------------------------------
-- \copy (SELECT ts.nombre AS servicio, e.estado, COUNT(*) AS envios, SUM(e.importe) AS importe FROM logitrack.envios e JOIN logitrack.tipos_servicio ts ON ts.tipo_servicio_id = e.tipo_servicio_id GROUP BY ts.nombre, e.estado ORDER BY ts.nombre, e.estado) TO 'resumen_servicios.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')


-- ---------------------------------------------------------
-- D. COPY Y \copy (trafico1)
-- ---------------------------------------------------------
-- COPY escribe el archivo en el SERVIDOR, como el usuario de Linux postgres:
-- solo lo puede usar un superusuario o un rol con pg_write_server_files.
-- COPY (SELECT ruta_id, estado_ruta FROM logitrack.rutas) TO '/tmp/rutas.csv' WITH (FORMAT csv, HEADER true);   -- denegado
--
-- \copy lo ejecuta psql en el CLIENTE: el archivo queda en la maquina
-- y la carpeta del usuario que ejecuta psql, con sus propios permisos.
-- \copy (SELECT ruta_id, estado_ruta FROM logitrack.rutas) TO 'rutas.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')   -- permitido

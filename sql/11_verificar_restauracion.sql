-- =========================================================
-- VERIFICACION DE UNA RESTAURACION
-- PROYECTO: LogiTrack-DB (apartado 12.6)
-- =========================================================

-- Se ejecuta en el propio servidor como postgres, que lee todo el
-- catalogo y todas las tablas sin depender de los permisos del
-- apartado 9, y sin contrasena (autenticacion peer). Por eso no se
-- ejecuta desde Windows ni desde pgAdmin.
--
-- Se ejecuta dos veces y se comparan las salidas: una en la base de
-- datos original y otra en la restaurada. postgres no puede leer la
-- carpeta personal del usuario: antes se copia el script a /tmp.
--   cp 11_verificar_restauracion.sql /tmp/
--   sudo -u postgres psql -d logitrack_db -f /tmp/11_verificar_restauracion.sql
--   sudo -u postgres psql -d logitrack_db_restaurada -f /tmp/11_verificar_restauracion.sql
--
-- Solo lee: puede repetirse.
-- V3 cuenta las 16 tablas que existian en el apartado 12. No incluye
-- staging_clientes (apartado 13), que se vacia despues de cada
-- importacion y no contiene datos que verificar.

-- Se detiene en el primer error
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8. En Windows, psql usa por defecto
-- la codificacion WIN1252 y algunos caracteres de los comentarios
-- darian error al enviarse al servidor.
SET client_encoding = 'UTF8';


/*
V1. Propiedades de la base de datos
pg_dump no las copia: se comparan para detectar las diferencias.
• dueno
• permisos (CONNECT quitado a PUBLIC en el apartado 9)
• search_path de la base de datos

Alias:
d = pg_database
s = pg_db_role_setting
*/

SELECT d.datname,
       pg_get_userbyid(d.datdba) AS dueno,
       d.datacl AS permisos,
       s.setconfig AS configuracion
FROM pg_database d
LEFT JOIN pg_db_role_setting s ON s.setdatabase = d.oid AND s.setrole = 0
WHERE d.datname = current_database();


/*
V2. Estructura: objetos por tipo y esquema

 [ Catalogo de PostgreSQL ]
                 │
                 ▼
 Tablas, vistas, indices, funciones, triggers y restricciones
 de los esquemas logitrack, audi y seguridad
                 │
                 ▼
 Una fila por tipo de objeto y esquema, con su numero

Alias:
t  = information_schema.tables
i  = pg_indexes
p  = pg_proc
n  = pg_namespace
tg = pg_trigger
cl = pg_class
c  = pg_constraint
*/

SELECT 'tablas' AS objeto, t.table_schema AS esquema, COUNT(*) AS total
FROM information_schema.tables t
WHERE t.table_schema IN ('logitrack', 'audi', 'seguridad')
  AND t.table_type = 'BASE TABLE'
GROUP BY t.table_schema
UNION ALL
SELECT 'vistas', t.table_schema, COUNT(*)
FROM information_schema.tables t
WHERE t.table_schema IN ('logitrack', 'audi', 'seguridad')
  AND t.table_type = 'VIEW'
GROUP BY t.table_schema
UNION ALL
SELECT 'indices', i.schemaname, COUNT(*)
FROM pg_indexes i
WHERE i.schemaname IN ('logitrack', 'audi', 'seguridad')
GROUP BY i.schemaname
UNION ALL
SELECT 'funciones y procedimientos', n.nspname, COUNT(*)
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('logitrack', 'audi', 'seguridad')
GROUP BY n.nspname
UNION ALL
SELECT 'triggers', n.nspname, COUNT(*)
FROM pg_trigger tg
JOIN pg_class cl ON cl.oid = tg.tgrelid
JOIN pg_namespace n ON n.oid = cl.relnamespace
WHERE n.nspname IN ('logitrack', 'audi', 'seguridad')
  AND NOT tg.tgisinternal
GROUP BY n.nspname
UNION ALL
SELECT 'restricciones', n.nspname, COUNT(*)
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN ('logitrack', 'audi', 'seguridad')
GROUP BY n.nspname
ORDER BY 1, 2;


/*
V3. Datos: numero de filas de cada tabla

 Un COUNT(*) por tabla, unidos con UNION ALL
                 │
                 ▼
 Una fila por tabla con su numero de filas
 (los totales deben coincidir en las dos bases de datos)
*/

SELECT 'audi.auditoria_operaciones' AS tabla, COUNT(*) AS filas FROM audi.auditoria_operaciones
UNION ALL SELECT 'logitrack.clientes', COUNT(*) FROM logitrack.clientes
UNION ALL SELECT 'logitrack.envios', COUNT(*) FROM logitrack.envios
UNION ALL SELECT 'logitrack.historial_estados', COUNT(*) FROM logitrack.historial_estados
UNION ALL SELECT 'logitrack.incidencias', COUNT(*) FROM logitrack.incidencias
UNION ALL SELECT 'logitrack.paquetes', COUNT(*) FROM logitrack.paquetes
UNION ALL SELECT 'logitrack.posiciones_gps', COUNT(*) FROM logitrack.posiciones_gps
UNION ALL SELECT 'logitrack.puntos_recorrido', COUNT(*) FROM logitrack.puntos_recorrido
UNION ALL SELECT 'logitrack.repartidores', COUNT(*) FROM logitrack.repartidores
UNION ALL SELECT 'logitrack.ruta_envios', COUNT(*) FROM logitrack.ruta_envios
UNION ALL SELECT 'logitrack.rutas', COUNT(*) FROM logitrack.rutas
UNION ALL SELECT 'logitrack.staging_puntos_recorrido', COUNT(*) FROM logitrack.staging_puntos_recorrido
UNION ALL SELECT 'logitrack.tarifas', COUNT(*) FROM logitrack.tarifas
UNION ALL SELECT 'logitrack.tipos_servicio', COUNT(*) FROM logitrack.tipos_servicio
UNION ALL SELECT 'logitrack.vehiculos', COUNT(*) FROM logitrack.vehiculos
UNION ALL SELECT 'seguridad.claves', COUNT(*) FROM seguridad.claves;

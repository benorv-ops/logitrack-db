-- =========================================================
-- CONSULTAS DE AUDITORIA
-- PROYECTO: LogiTrack-DB (apartado 11.6)
-- =========================================================

-- Requisito: haber ejecutado antes 09_auditoria.sql.
-- Se ejecuta como auditor1 (auditor), conectado a logitrack_db.
-- auditor1 solo tiene permiso de lectura. Solo lee: puede repetirse.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts
-- (forma usada en este proyecto, apartado 11.6):
--   psql -h localhost -U auditor1 -d logitrack_db -f 10_consultas_auditoria.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U auditor1 -d logitrack_db -f 10_consultas_auditoria.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como
-- auditor1 a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 10_consultas_auditoria.sql

-- Se detiene en el primer error
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8. En Windows, psql usa por defecto
-- la codificacion WIN1252 y algunos caracteres de los comentarios
-- darian error al enviarse al servidor.
SET client_encoding = 'UTF8';

/*
Operadores JSON usados:
 ->   devuelve el valor como jsonb     ({"envio_id": 22} -> 'envio_id' = 22)
 ->>  devuelve el valor como texto     (para mostrarlo o compararlo)
*/


-- =========================================================
-- CONSULTAS DE AUDITORIA
-- =========================================================

/*
A01. Ultimas operaciones registradas
Necesidad: el auditor revisa la actividad mas reciente.

 [ Tabla: audi.auditoria_operaciones (ao) ]
                 │
                 ▼
 Ordenar de la mas reciente a la mas antigua (auditoria_id)
                 │
                 ▼
 ✅ Las 20 primeras: cuando, quien, tabla, operacion y registro

Alias:
ao = auditoria_operaciones
*/

SELECT ao.auditoria_id,
       to_char(ao.fecha_hora, 'DD/MM/YYYY HH24:MI:SS') AS fecha_hora,
       ao.usuario,
       ao.tabla_afectada,
       ao.operacion,
       ao.registro_id
FROM audi.auditoria_operaciones ao
ORDER BY ao.auditoria_id DESC
LIMIT 20;


/*
A02. Actividad por usuario
Necesidad: el auditor ve quien modifica cada tabla y cuantas veces.

 [ Tabla: audi.auditoria_operaciones (ao) ]
                 │
                 ▼
 GROUP BY usuario, tabla, operacion
 • COUNT ──► operaciones
 • MAX(fecha_hora) ──► ultima
                 │
                 ▼
          Ordenar por usuario y tabla

Alias:
ao = auditoria_operaciones
*/

SELECT ao.usuario,
       ao.tabla_afectada,
       ao.operacion,
       COUNT(*) AS operaciones,
       to_char(MAX(ao.fecha_hora), 'DD/MM/YYYY HH24:MI:SS') AS ultima
FROM audi.auditoria_operaciones ao
GROUP BY ao.usuario, ao.tabla_afectada, ao.operacion
ORDER BY ao.usuario, ao.tabla_afectada, ao.operacion;


/*
A03. Cambios de precio de las tarifas
Necesidad: el auditor comprueba quien cambio un precio, cuando,
y el valor anterior y el nuevo.

 [ Tabla: audi.auditoria_operaciones (ao) ]
                 │
                 ▼
 ¿tabla = 'tarifas' y operacion = 'UPDATE'? ── (No) ──► ❌ Descartada
                 │
                (Si)
                 ▼
 ¿precio anterior <> precio nuevo? ── (No: cambio otra columna) ──► ❌ Descartada
 (valores_anteriores ->> 'precio', valores_nuevos ->> 'precio')
                 │
                (Si)
                 ▼
 ✅ tarifa, precio anterior, precio nuevo, usuario y fecha

Alias:
ao = auditoria_operaciones
*/

SELECT ao.registro_id ->> 'tarifa_id' AS tarifa_id,
       ao.valores_anteriores ->> 'precio' AS precio_anterior,
       ao.valores_nuevos ->> 'precio' AS precio_nuevo,
       ao.usuario,
       to_char(ao.fecha_hora, 'DD/MM/YYYY HH24:MI:SS') AS fecha_hora
FROM audi.auditoria_operaciones ao
WHERE ao.tabla_afectada = 'tarifas'
  AND ao.operacion = 'UPDATE'
  AND ao.valores_anteriores ->> 'precio' <> ao.valores_nuevos ->> 'precio'
ORDER BY ao.auditoria_id;


/*
A04. Registros borrados
Necesidad: el auditor recupera quien borro cada registro y que contenia.

 [ Tabla: audi.auditoria_operaciones (ao) ]
                 │
                 ▼
 ¿operacion = 'DELETE'? ── (No) ──► ❌ Descartada
                 │
                (Si)
                 ▼
 ✅ tabla, registro, usuario, fecha y la fila borrada
    (valores_anteriores: la fila completa antes del borrado)

Alias:
ao = auditoria_operaciones
*/

SELECT ao.tabla_afectada,
       ao.registro_id,
       ao.usuario,
       to_char(ao.fecha_hora, 'DD/MM/YYYY HH24:MI:SS') AS fecha_hora,
       ao.valores_anteriores
FROM audi.auditoria_operaciones ao
WHERE ao.operacion = 'DELETE'
ORDER BY ao.auditoria_id;

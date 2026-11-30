-- =========================================================
-- CONSULTAS DE SEGUIMIENTO GPS
-- PROYECTO: LogiTrack-DB (apartado 7.11)
-- =========================================================

-- Requisito: haber ejecutado la simulacion GPS (apartado 8.6.1),
-- para que posiciones_gps tenga datos.
-- Se ejecuta como trafico1 (operador de trafico), conectado a
-- logitrack_db. Solo lee: puede repetirse.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U trafico1 -d logitrack_db -f 08_consultas_gps.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U trafico1 -d logitrack_db -f 08_consultas_gps.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como
-- trafico1 a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 08_consultas_gps.sql

-- Se detiene en el primer error
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8. En Windows, psql usa por defecto
-- la codificacion WIN1252 y algunos caracteres de los comentarios
-- darian error al enviarse al servidor.
SET client_encoding = 'UTF8';


-- =========================================================
-- CONSULTAS DE SEGUIMIENTO
-- =========================================================

/*
G01. Ultima posicion de cada ruta
Necesidad: el operador de trafico sabe donde esta (o donde termino) cada moto.

 [ Tabla: logitrack.posiciones_gps (pg) ]
                 │
                 ▼
 ¿pg.fecha_hora = la mas reciente de su ruta?
 (subconsulta: MAX(fecha_hora) de la misma ruta) ── (No) ──► ❌ Descartada
                 │
                (Si: 1 fila por ruta)
                 ▼
 JOIN rutas (r) ──► JOIN repartidores (rp) ──► JOIN vehiculos (v)
 (quien conduce y con que vehiculo)
                 │
                 ▼
          Ordenar por ruta

Alias:
pg  = posiciones_gps
pg2 = posiciones_gps (subconsulta)
r   = rutas
rp  = repartidores
v   = vehiculos
*/

SELECT r.ruta_id,
       rp.nombre || ' ' || rp.apellidos AS repartidor,
       v.matricula,
       pg.latitud,
       pg.longitud,
       pg.velocidad_kmh,
       to_char(pg.fecha_hora, 'DD/MM/YYYY HH24:MI:SS') AS ultima_posicion
FROM logitrack.posiciones_gps pg
JOIN logitrack.rutas r ON r.ruta_id = pg.ruta_id
JOIN logitrack.repartidores rp ON rp.repartidor_id = r.repartidor_id
JOIN logitrack.vehiculos v ON v.vehiculo_id = r.vehiculo_id
WHERE pg.fecha_hora = (SELECT MAX(pg2.fecha_hora)
                       FROM logitrack.posiciones_gps pg2
                       WHERE pg2.ruta_id = pg.ruta_id)
ORDER BY r.ruta_id;


/*
G02. Resumen de cada ruta
Necesidad: el operador de trafico revisa como fue cada ruta: posiciones,
hora de la primera y de la ultima, duracion y velocidad media.

 [ Tabla: logitrack.rutas (r) ]
                 │
                 ▼
 JOIN repartidores (rp)
                 │
                 ▼
 JOIN posiciones_gps (pg) ── (ruta sin posiciones) ──► ❌ Descartada
                 │
                (1 fila por posicion)
                 ▼
 GROUP BY ruta
 • COUNT ──► posiciones
 • MIN / MAX(fecha_hora) ──► primera y ultima
 • MAX - MIN ──► duracion
 • AVG(velocidad_kmh) ──► velocidad media
                 │
                 ▼
          Ordenar por ruta

Alias:
r  = rutas
rp = repartidores
pg = posiciones_gps
*/

SELECT r.ruta_id,
       rp.nombre || ' ' || rp.apellidos AS repartidor,
       COUNT(pg.posicion_id) AS posiciones,
       to_char(MIN(pg.fecha_hora), 'HH24:MI:SS') AS primera,
       to_char(MAX(pg.fecha_hora), 'HH24:MI:SS') AS ultima,
       to_char(MAX(pg.fecha_hora) - MIN(pg.fecha_hora), 'HH24:MI:SS') AS duracion,
       ROUND(AVG(pg.velocidad_kmh), 1) AS velocidad_media_kmh
FROM logitrack.rutas r
JOIN logitrack.repartidores rp ON rp.repartidor_id = r.repartidor_id
JOIN logitrack.posiciones_gps pg ON pg.ruta_id = r.ruta_id
GROUP BY r.ruta_id, rp.nombre, rp.apellidos
ORDER BY r.ruta_id;


/*
G03. Cortes de senal
Necesidad: el operador de trafico detecta los periodos en que una moto dejo
de enviar posiciones durante mas de 1 minuto (lo normal es una cada 15 s).

 [ Tabla: logitrack.posiciones_gps (pg) ]
                 │
                 ▼
 Para cada posicion: ¿cual es la ANTERIOR de la misma ruta?
 (subconsulta: MAX(fecha_hora) menor que la actual)
                 │
                 ▼
 Tabla derivada x: ruta, actual, anterior
                 │
                 ▼
 ¿actual - anterior > 1 minuto? ── (No: cada 15 s) ──► ❌ Descartada
                 │
                (Si)
                 ▼
 ✅ CORTE: ruta, sin senal desde, senal recuperada, duracion
                 │
                 ▼
          Ordenar por ruta y hora

La primera posicion de cada ruta no tiene anterior (NULL) y no
cumple la condicion: no aparece como corte.

Alias:
x  = tabla derivada (posicion actual y anterior)
pg = posiciones_gps
a  = posiciones_gps (posicion anterior)
*/

SELECT x.ruta_id,
       to_char(x.anterior, 'DD/MM/YYYY HH24:MI:SS') AS sin_senal_desde,
       to_char(x.actual, 'DD/MM/YYYY HH24:MI:SS') AS senal_recuperada,
       to_char(x.actual - x.anterior, 'HH24:MI:SS') AS duracion
FROM (SELECT pg.ruta_id,
             pg.fecha_hora AS actual,
             (SELECT MAX(a.fecha_hora)
              FROM logitrack.posiciones_gps a
              WHERE a.ruta_id = pg.ruta_id
                AND a.fecha_hora < pg.fecha_hora) AS anterior
      FROM logitrack.posiciones_gps pg) x
WHERE x.actual - x.anterior > INTERVAL '1 minute'
ORDER BY x.ruta_id, x.actual;


/*
G04. Avance del recorrido
Necesidad: el operador de trafico ve que parte de su recorrido lleva cada
ruta (util mientras esta en curso).

 [ Tabla: logitrack.rutas (r) ]
                 │
                 ▼
 Tabla derivada x:
 • subconsulta COUNT(puntos_recorrido) ──► puntos planificados
 • subconsulta COUNT(posiciones_gps)   ──► posiciones registradas
                 │
                 ▼
 ¿Tiene recorrido planificado? ── (No: 0 puntos) ──► ❌ Descartada
                 │
                (Si)
                 ▼
 avance = 100 * posiciones / puntos (ROUND a 1 decimal)
                 │
                 ▼
          Ordenar por ruta

Alias:
x  = tabla derivada (contadores por ruta)
r  = rutas
pr = puntos_recorrido
pg = posiciones_gps
*/

SELECT x.ruta_id,
       x.estado_ruta,
       x.puntos_planificados,
       x.posiciones_registradas,
       ROUND(100.0 * x.posiciones_registradas / x.puntos_planificados, 1) AS avance_pct
FROM (SELECT r.ruta_id,
             r.estado_ruta,
             (SELECT COUNT(*) FROM logitrack.puntos_recorrido pr WHERE pr.ruta_id = r.ruta_id) AS puntos_planificados,
             (SELECT COUNT(*) FROM logitrack.posiciones_gps pg WHERE pg.ruta_id = r.ruta_id) AS posiciones_registradas
      FROM logitrack.rutas r) x
WHERE x.puntos_planificados > 0
ORDER BY x.ruta_id;

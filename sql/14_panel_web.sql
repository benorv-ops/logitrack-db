-- =========================================================
-- PANEL WEB: VISTAS, ROL, USUARIO Y ALTA DE ENVIOS
-- PROYECTO: LogiTrack-DB (ampliacion, apartado 15)
-- =========================================================

-- Requisito: haber ejecutado antes los scripts 00 a 13 en orden.
-- Se ejecuta una sola vez (CREATE ROLE), como dba, conectado a
-- logitrack_db. Opciones de psql: ver 00_crear_bd.sql
--
-- El usuario operador1 se crea sin contrasena: se asigna despues con
-- \password operador1. Ninguna contrasena aparece en este script.
-- El panel web se conecta a PostgreSQL con operador1, que solo puede:
-- leer las vistas del panel, dar de alta clientes y registrar envios.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 14_panel_web.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 14_panel_web.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 14_panel_web.sql

-- Se detiene en el primer error.
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8 y tiene simbolos en los
-- comentarios. En Windows, psql usa por defecto WIN1252 y daria
-- error de codificacion al enviarlos al servidor.
SET client_encoding = 'UTF8';


-- =========================================================
-- 1. ROL Y USUARIO DEL PANEL
-- =========================================================
-- Los crea dba: rol_propietario no puede crear roles.

CREATE ROLE rol_operador NOLOGIN;

CREATE USER operador1
NOSUPERUSER
NOCREATEDB
NOCREATEROLE;

GRANT rol_operador TO operador1;

-- Contrasena: despues del script, desde psql (la pide por teclado):
-- \password operador1


-- Las vistas y la funcion se crean como rol_propietario (apartado 9)
SET ROLE rol_propietario;


-- =========================================================
-- 2. VISTAS DEL PANEL
-- =========================================================
-- Una vista consulta las tablas con los permisos de su dueno
-- (rol_propietario): operador1 lee lo que muestra el panel sin
-- tener permiso sobre las tablas.

/*
v_panel_indicadores: las 4 tarjetas del panel (una sola fila)

 envios ──► COUNT por estado (registrado, en_reparto, entregado)  (como C07)
 incidencias ──► COUNT con fecha_resolucion NULL                  (como C05)

Alias:
e = envios
i = incidencias
*/

CREATE OR REPLACE VIEW logitrack.v_panel_indicadores AS
SELECT (SELECT COUNT(*) FROM logitrack.envios e WHERE e.estado = 'registrado') AS registrados,
       (SELECT COUNT(*) FROM logitrack.envios e WHERE e.estado = 'en_reparto') AS en_reparto,
       (SELECT COUNT(*) FROM logitrack.envios e WHERE e.estado = 'entregado') AS entregados,
       (SELECT COUNT(*) FROM logitrack.incidencias i WHERE i.fecha_resolucion IS NULL) AS incidencias_abiertas;


/*
v_panel_servicios: grafico circular de envios por servicio

 tipos_servicio ──► LEFT JOIN envios ──► GROUP BY servicio ──► COUNT
 (LEFT JOIN: tambien aparecen los servicios sin envios, con 0)

Alias:
ts = tipos_servicio
e  = envios
*/

CREATE OR REPLACE VIEW logitrack.v_panel_servicios AS
SELECT ts.nombre AS servicio,
       COUNT(e.envio_id) AS envios
FROM logitrack.tipos_servicio ts
LEFT JOIN logitrack.envios e ON e.tipo_servicio_id = ts.tipo_servicio_id
GROUP BY ts.tipo_servicio_id, ts.nombre;


/*
v_panel_ultimos_envios: tabla de ultimos envios, sin datos personales
(ni nombre, ni direccion, ni telefono del destinatario).
El orden, el filtro por estado y el LIMIT 10 los pone el panel.

Alias:
e  = envios
ts = tipos_servicio
*/

CREATE OR REPLACE VIEW logitrack.v_panel_ultimos_envios AS
SELECT e.codigo_seguimiento,
       ts.nombre AS servicio,
       e.estado,
       e.destinatario_ciudad,
       e.fecha_registro
FROM logitrack.envios e
JOIN logitrack.tipos_servicio ts ON ts.tipo_servicio_id = e.tipo_servicio_id;


/*
v_panel_rutas: lista de rutas en curso y ventana emergente del mapa

 [ Tabla: logitrack.rutas (r) ]
                 │
 ¿r.estado_ruta = 'en_curso'? ── (No) ──► ❌ Descartada
                 │
                (Si)
                 ▼
 JOIN repartidores (rp) y vehiculos (v)
                 │
                 ▼
 LEFT JOIN su ultima posicion (pg)              (como G01)
 (LEFT: una ruta recien iniciada aun no tiene posiciones)
                 │
                 ▼
 Subconsultas por ruta:
 • puntos planificados y posiciones registradas  (como G04)
 • cortes de mas de 1 minuto sin posiciones      (como G03)

Alias:
r  = rutas
rp = repartidores
v  = vehiculos
pg = posiciones_gps (ultima posicion)
pr = puntos_recorrido
p2 = posiciones_gps (recuento)
p3 = posiciones_gps (cada posicion, para buscar cortes)
a  = posiciones_gps (posicion anterior)
p4 = posiciones_gps (hora de la ultima posicion)
*/

CREATE OR REPLACE VIEW logitrack.v_panel_rutas AS
SELECT r.ruta_id,
       rp.nombre || ' ' || rp.apellidos AS repartidor,
       v.matricula,
       v.tipo_vehiculo,
       (SELECT COUNT(*) FROM logitrack.puntos_recorrido pr WHERE pr.ruta_id = r.ruta_id) AS puntos_planificados,
       (SELECT COUNT(*) FROM logitrack.posiciones_gps p2 WHERE p2.ruta_id = r.ruta_id) AS posiciones_registradas,
       pg.velocidad_kmh,
       pg.fecha_hora AS ultima_hora,
       pg.latitud,
       pg.longitud,
       (SELECT COUNT(*)
        FROM logitrack.posiciones_gps p3
        WHERE p3.ruta_id = r.ruta_id
          AND p3.fecha_hora - (SELECT MAX(a.fecha_hora)
                               FROM logitrack.posiciones_gps a
                               WHERE a.ruta_id = p3.ruta_id
                                 AND a.fecha_hora < p3.fecha_hora) > INTERVAL '1 minute') AS cortes
FROM logitrack.rutas r
JOIN logitrack.repartidores rp ON rp.repartidor_id = r.repartidor_id
JOIN logitrack.vehiculos v ON v.vehiculo_id = r.vehiculo_id
LEFT JOIN logitrack.posiciones_gps pg ON pg.ruta_id = r.ruta_id
                                     AND pg.fecha_hora = (SELECT MAX(p4.fecha_hora)
                                                          FROM logitrack.posiciones_gps p4
                                                          WHERE p4.ruta_id = r.ruta_id)
WHERE r.estado_ruta = 'en_curso';


/*
v_panel_recorrido: recorrido planificado de las rutas en curso
(linea discontinua del mapa)

Alias:
pr = puntos_recorrido
r  = rutas
*/

CREATE OR REPLACE VIEW logitrack.v_panel_recorrido AS
SELECT pr.ruta_id,
       pr.numero_punto_recorrido,
       pr.latitud,
       pr.longitud
FROM logitrack.puntos_recorrido pr
JOIN logitrack.rutas r ON r.ruta_id = pr.ruta_id
WHERE r.estado_ruta = 'en_curso';


/*
v_panel_posiciones: recorrido hecho de las rutas en curso
(linea continua del mapa)

Alias:
pg = posiciones_gps
r  = rutas
*/

CREATE OR REPLACE VIEW logitrack.v_panel_posiciones AS
SELECT pg.ruta_id,
       pg.latitud,
       pg.longitud,
       pg.fecha_hora
FROM logitrack.posiciones_gps pg
JOIN logitrack.rutas r ON r.ruta_id = pg.ruta_id
WHERE r.estado_ruta = 'en_curso';


/*
v_panel_servicios_activos: lista de servicios del formulario de envio
(el servicio nocturno, inactivo, no aparece)

Alias:
ts = tipos_servicio
*/

CREATE OR REPLACE VIEW logitrack.v_panel_servicios_activos AS
SELECT ts.codigo,
       ts.nombre,
       ts.plazo_horas
FROM logitrack.tipos_servicio ts
WHERE ts.activo = true;


-- =========================================================
-- 3. ALTA DE ENVIOS DESDE EL PANEL
-- =========================================================

/*
registrar_envio_panel(...)
Necesidad: el panel registra un envio con registrar_envio (apartado 8)
y muestra al usuario el codigo y el importe que se han generado.
registrar_envio no se modifica: los comunica con RAISE NOTICE, que
PHP no puede leer.

[ INICIO: SELECT * FROM logitrack.registrar_envio_panel(nif, servicio, ...) ]
                 │
                 ▼
 CALL registrar_envio(...)  (apartado 8, sin cambios)
   ├─► ¿cliente activo? ──────── (No) ──► ❌ RAISE EXCEPTION
   ├─► ¿servicio activo? ─────── (No) ──► ❌ RAISE EXCEPTION
   ├─► ¿tarifa para ese peso? ── (No) ──► ❌ RAISE EXCEPTION
   └─► INSERT envio + bulto ──► triggers: cifrado, historial y auditoria
                 │
                 ▼
 v_codigo := '08905A' || numero de currval(seq_codigo_seguimiento)
   currval = ultimo numero generado EN ESTA SESION: aunque otra
   persona registre un envio a la vez, cada una recibe el suyo
                 │
                 ▼
 SELECT importe INTO v_importe del envio con ese codigo
                 │
 ¿v_importe IS NULL? ── (Si) ──► ❌ RAISE EXCEPTION
                 │
                (No)
                 ▼
 ✅ Devuelve codigo e importe (parametros OUT)

Si algo falla, se deshace todo: no queda un envio a medias.

SECURITY DEFINER: se ejecuta con los permisos de rol_propietario, de
modo que operador1 no necesita permiso sobre registrar_envio ni sobre
la tabla envios. La auditoria sigue registrando "operador1", porque
usa session_user (apartado 11).

Limitacion: el prefijo '08905A' esta tambien en
generar_codigo_seguimiento(); si cambiara, hay que cambiarlo en los dos.
*/

CREATE OR REPLACE FUNCTION logitrack.registrar_envio_panel(
    p_nif_cliente VARCHAR,
    p_codigo_servicio VARCHAR,
    p_destinatario_nombre VARCHAR,
    p_destinatario_telefono VARCHAR,
    p_destinatario_direccion VARCHAR,
    p_destinatario_codigo_postal VARCHAR,
    p_destinatario_ciudad VARCHAR,
    p_peso_kg NUMERIC,
    p_descripcion VARCHAR DEFAULT NULL,
    p_fragil BOOLEAN DEFAULT false,
    OUT codigo VARCHAR,
    OUT importe NUMERIC
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = logitrack, pg_temp
AS $$
DECLARE
    v_codigo VARCHAR;
    v_importe NUMERIC;
BEGIN
    CALL logitrack.registrar_envio(p_nif_cliente, p_codigo_servicio, p_destinatario_nombre,
                                   p_destinatario_telefono, p_destinatario_direccion,
                                   p_destinatario_codigo_postal, p_destinatario_ciudad,
                                   p_peso_kg, p_descripcion, p_fragil);

    v_codigo := '08905A' || lpad(currval('logitrack.seq_codigo_seguimiento')::TEXT, 5, '0');

    SELECT e.importe INTO v_importe
    FROM logitrack.envios e
    WHERE e.codigo_seguimiento = v_codigo;

    IF v_importe IS NULL THEN
        RAISE EXCEPTION 'No se encuentra el envio % recien registrado', v_codigo;
    END IF;

    codigo := v_codigo;
    importe := v_importe;
END;
$$;

-- Solo la ejecuta quien tenga permiso explicito
REVOKE EXECUTE ON FUNCTION logitrack.registrar_envio_panel(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, NUMERIC, VARCHAR, BOOLEAN) FROM PUBLIC;


-- =========================================================
-- 4. PERMISOS DE rol_operador
-- =========================================================

GRANT CONNECT ON DATABASE logitrack_db TO rol_operador;
GRANT USAGE ON SCHEMA logitrack TO rol_operador;

-- Lectura: solo vistas (las nuevas y V01, V02 del apartado 7)
GRANT SELECT ON logitrack.v_panel_indicadores,
                logitrack.v_panel_servicios,
                logitrack.v_panel_ultimos_envios,
                logitrack.v_panel_rutas,
                logitrack.v_panel_recorrido,
                logitrack.v_panel_posiciones,
                logitrack.v_panel_servicios_activos,
                logitrack.v_seguimiento_envios,
                logitrack.v_hoja_ruta
TO rol_operador;

-- Alta de clientes: solo las columnas del formulario.
-- Sin permiso de lectura: el panel no usa RETURNING.
GRANT INSERT (nif, nombre, tipo_cliente, telefono, email, direccion, codigo_postal, ciudad)
ON logitrack.clientes TO rol_operador;

-- Alta de envios: solo a traves de la funcion
GRANT EXECUTE ON FUNCTION logitrack.registrar_envio_panel(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, NUMERIC, VARCHAR, BOOLEAN)
TO rol_operador;

RESET ROLE;


-- =========================================================
-- PRUEBAS (apartado 15.3)
-- Se ejecutan a mano, conectado como cada usuario:
-- \c logitrack_db usuario   (pide la contrasena)
-- =========================================================

-- operador1: lo que puede hacer
-- SELECT * FROM logitrack.v_panel_indicadores;                                       -- permitido
-- SELECT * FROM logitrack.v_panel_servicios;                                         -- permitido
-- SELECT * FROM logitrack.v_panel_ultimos_envios ORDER BY fecha_registro DESC LIMIT 10;  -- permitido
-- INSERT INTO logitrack.clientes (nif, nombre, tipo_cliente, telefono, email, direccion, codigo_postal, ciudad)
-- VALUES ('B66900010', 'Distribuciones Norte SL', 'empresa', '932223344', NULL,
--         'Carrer de Girona 25', '08901', 'Hospitalet de Llobregat');               -- INSERT 0 1
-- SELECT * FROM logitrack.registrar_envio_panel('B66900010', 'EST', 'Marta Ruiz', '612000130',
--      'Carrer de Pujos 40', '08904', 'Hospitalet de Llobregat', 3.20, 'Ropa');      -- codigo e importe

-- operador1: lo que NO puede hacer
-- INSERT INTO logitrack.clientes (nif, nombre, tipo_cliente, telefono, direccion, codigo_postal, ciudad)
-- VALUES ('B66900010', 'Repetido SL', 'empresa', '932223345',
--         'Carrer de Girona 26', '08901', 'Hospitalet de Llobregat');               -- error 23505 (UNIQUE)
-- SELECT * FROM logitrack.clientes;                                                 -- permiso denegado
-- SELECT * FROM audi.auditoria_operaciones;                                         -- permiso denegado
-- CALL logitrack.registrar_envio('B66900010', 'EST', 'Prueba', '612000131',
--      'Calle Prueba 1', '08905', 'Hospitalet de Llobregat', 1.00);                 -- permiso denegado
-- UPDATE logitrack.envios SET importe = 0 WHERE codigo_seguimiento = '08905A00001'; -- permiso denegado
-- SELECT logitrack.descifrar_telefono('08905A00001');                               -- permiso denegado

-- auditor1: las altas del panel quedan registradas con el usuario operador1
-- SELECT ao.usuario, ao.tabla_afectada, ao.operacion, ao.registro_id
-- FROM audi.auditoria_operaciones ao
-- ORDER BY ao.auditoria_id DESC
-- LIMIT 5;

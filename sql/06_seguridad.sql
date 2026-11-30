-- =========================================================
-- SEGURIDAD: ROLES, USUARIOS Y PERMISOS
-- PROYECTO: LogiTrack-DB (apartado 9)
-- =========================================================

-- Requisito: haber ejecutado antes 05_programacion.sql.
-- Se ejecuta una sola vez, en orden, como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Los usuarios se crean sin contrasena: se asigna despues con
-- \password (bloque 2). Ninguna contrasena aparece en este script.
--
-- Los roles son del servidor, no de la base de datos: DROP DATABASE
-- no los borra. Si se empieza de nuevo desde 00_crear_bd.sql en el
-- mismo servidor, borrarlos antes, conectado a postgres como dba:
--   DROP ROLE atencion1, trafico1, direccion1, auditor1, simulador1;
--   DROP ROLE rol_atencion, rol_trafico, rol_direccion, rol_auditoria,
--             rol_simulacion, rol_propietario;
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 06_seguridad.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 06_seguridad.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db (forma usada en este proyecto, apartado 9):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 06_seguridad.sql

-- Se detiene en el primer error.
\set ON_ERROR_STOP on
-- =========================================================
-- 1. ROLES DE GRUPO
-- =========================================================

CREATE ROLE rol_propietario NOLOGIN CREATEDB;
CREATE ROLE rol_atencion NOLOGIN;
CREATE ROLE rol_trafico NOLOGIN;
CREATE ROLE rol_direccion NOLOGIN;
CREATE ROLE rol_auditoria NOLOGIN;
CREATE ROLE rol_simulacion NOLOGIN;


-- =========================================================
-- 2. USUARIOS
-- =========================================================

CREATE USER atencion1
NOSUPERUSER
NOCREATEDB
NOCREATEROLE;

CREATE USER trafico1
NOSUPERUSER
NOCREATEDB
NOCREATEROLE;

CREATE USER direccion1
NOSUPERUSER
NOCREATEDB
NOCREATEROLE;

CREATE USER auditor1
NOSUPERUSER
NOCREATEDB
NOCREATEROLE;

-- Cuenta tecnica: no hereda permisos, debe activar SET ROLE rol_simulacion
CREATE USER simulador1
NOSUPERUSER
NOCREATEDB
NOCREATEROLE
NOINHERIT;

-- Contrasenas: despues del script, desde psql (las pide por teclado):
-- \password atencion1
-- \password trafico1
-- \password direccion1
-- \password auditor1
-- \password simulador1


-- =========================================================
-- 3. ASIGNACION DE USUARIOS A ROLES
-- =========================================================

GRANT rol_propietario TO dba;
GRANT rol_atencion TO atencion1;
GRANT rol_trafico TO trafico1;
GRANT rol_direccion TO direccion1;
GRANT rol_auditoria TO auditor1;
GRANT rol_simulacion TO simulador1;


-- =========================================================
-- 4. PROPIETARIO DE LOS OBJETOS
-- =========================================================
-- Todo lo que pertenece a dba en esta base de datos (la propia base
-- de datos, esquemas, tablas, vistas, rutinas y secuencia) pasa a
-- rol_propietario. dba lo sigue administrando como miembro.
-- Orden obligatorio: el nuevo dueno de un objeto debe poder crear en
-- su contenedor, por eso primero la base de datos (por eso el rol
-- lleva CREATEDB), despues los esquemas y por ultimo el resto.

ALTER DATABASE logitrack_db OWNER TO rol_propietario;
ALTER SCHEMA logitrack OWNER TO rol_propietario;
ALTER SCHEMA audi OWNER TO rol_propietario;
REASSIGN OWNED BY dba TO rol_propietario;


-- =========================================================
-- 5. RUTINAS QUE SE EJECUTAN CON PERMISOS DEL PROPIETARIO
-- =========================================================
-- SECURITY DEFINER: la rutina se ejecuta con los permisos de su dueno.
-- search_path fijado para que no pueda desviarse a otros esquemas.

-- El historial lo escribe el trigger: ningun perfil necesita INSERT
-- en historial_estados, y por tanto ninguno puede escribirlo a mano.
ALTER FUNCTION logitrack.trg_registrar_historial()
SECURITY DEFINER
SET search_path = logitrack, pg_temp;

-- Los envios solo se dan de alta con el procedimiento: atencion no
-- tiene INSERT en envios ni en paquetes, asi que no puede poner un
-- importe distinto del de la tarifa (RN12) ni un codigo a mano.
ALTER PROCEDURE logitrack.registrar_envio(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, NUMERIC, VARCHAR, BOOLEAN)
SECURITY DEFINER
SET search_path = logitrack, pg_temp;


-- =========================================================
-- 6. REVOKE: PARTIR DE CERO
-- =========================================================
-- Por defecto PostgreSQL da a PUBLIC (todos los usuarios) la conexion
-- a la base de datos y la ejecucion de todas las rutinas.

REVOKE CONNECT ON DATABASE logitrack_db FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA logitrack FROM PUBLIC;
REVOKE EXECUTE ON ALL PROCEDURES IN SCHEMA logitrack FROM PUBLIC;

-- Lo mismo para las rutinas que se creen mas adelante
ALTER DEFAULT PRIVILEGES FOR ROLE rol_propietario
REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;


-- =========================================================
-- 7. CONEXION Y USO DE LOS ESQUEMAS
-- =========================================================

GRANT CONNECT ON DATABASE logitrack_db
TO rol_atencion,
   rol_trafico,
   rol_direccion,
   rol_auditoria,
   rol_simulacion;

-- simulador1 es NOINHERIT: tampoco hereda CONNECT de su rol, y sin
-- conectarse no podria activar SET ROLE. Es el unico permiso que se
-- da directamente a un usuario.
GRANT CONNECT ON DATABASE logitrack_db TO simulador1;

GRANT USAGE ON SCHEMA logitrack
TO rol_atencion,
   rol_trafico,
   rol_direccion,
   rol_auditoria,
   rol_simulacion;

GRANT USAGE ON SCHEMA audi TO rol_auditoria;


-- =========================================================
-- 8. PERMISOS DE ATENCION AL CLIENTE
-- =========================================================

GRANT SELECT ON logitrack.clientes, logitrack.tipos_servicio, logitrack.tarifas,
                logitrack.envios, logitrack.paquetes, logitrack.historial_estados,
                logitrack.incidencias, logitrack.v_seguimiento_envios
TO rol_atencion;

GRANT INSERT ON logitrack.clientes TO rol_atencion;

GRANT UPDATE (telefono, email, direccion, codigo_postal, ciudad)
ON logitrack.clientes TO rol_atencion;

GRANT UPDATE (destinatario_nombre, destinatario_telefono, destinatario_direccion,
              destinatario_codigo_postal, destinatario_ciudad, observaciones)
ON logitrack.envios TO rol_atencion;

GRANT EXECUTE ON PROCEDURE logitrack.registrar_envio(VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, NUMERIC, VARCHAR, BOOLEAN)
TO rol_atencion;


-- =========================================================
-- 9. PERMISOS DEL OPERADOR DE TRAFICO
-- =========================================================

GRANT SELECT ON logitrack.clientes, logitrack.tipos_servicio, logitrack.tarifas,
                logitrack.envios, logitrack.paquetes, logitrack.historial_estados,
                logitrack.repartidores, logitrack.vehiculos, logitrack.rutas,
                logitrack.ruta_envios, logitrack.incidencias, logitrack.puntos_recorrido,
                logitrack.posiciones_gps, logitrack.v_seguimiento_envios, logitrack.v_hoja_ruta
TO rol_trafico;

GRANT INSERT, UPDATE ON logitrack.rutas TO rol_trafico;
GRANT INSERT, DELETE ON logitrack.ruta_envios TO rol_trafico;
GRANT UPDATE (estado, fecha_entrega) ON logitrack.envios TO rol_trafico;
GRANT INSERT ON logitrack.incidencias TO rol_trafico;
GRANT UPDATE (fecha_resolucion, descripcion) ON logitrack.incidencias TO rol_trafico;


-- =========================================================
-- 10. PERMISOS DE DIRECCION (SIN DATOS PERSONALES)
-- =========================================================

GRANT SELECT ON logitrack.tipos_servicio, logitrack.tarifas,
                logitrack.rutas, logitrack.posiciones_gps
TO rol_direccion;

GRANT SELECT (cliente_id, tipo_cliente, ciudad, fecha_alta, activo)
ON logitrack.clientes TO rol_direccion;

GRANT SELECT (envio_id, codigo_seguimiento, cliente_id, tipo_servicio_id, estado,
              fecha_registro, fecha_entrega, importe)
ON logitrack.envios TO rol_direccion;

GRANT SELECT (repartidor_id, nombre, activo)
ON logitrack.repartidores TO rol_direccion;

GRANT SELECT (vehiculo_id, matricula, tipo_vehiculo, activo)
ON logitrack.vehiculos TO rol_direccion;

GRANT SELECT (incidencia_id, envio_id, ruta_id, tipo_incidencia, fecha_hora, fecha_resolucion)
ON logitrack.incidencias TO rol_direccion;


-- =========================================================
-- 11. PERMISOS DE AUDITORIA (SOLO LECTURA)
-- =========================================================

GRANT SELECT ON ALL TABLES IN SCHEMA logitrack TO rol_auditoria;
GRANT SELECT ON ALL TABLES IN SCHEMA audi TO rol_auditoria;


-- =========================================================
-- 12. PERMISOS DE LA CUENTA TECNICA DE SIMULACION
-- =========================================================

GRANT EXECUTE ON FUNCTION logitrack.avanzar_simulacion() TO rol_simulacion;
GRANT SELECT ON logitrack.puntos_recorrido TO rol_simulacion;
GRANT SELECT (ruta_id, estado_ruta) ON logitrack.rutas TO rol_simulacion;
GRANT SELECT, INSERT ON logitrack.posiciones_gps TO rol_simulacion;


-- =========================================================
-- PRUEBAS DE MINIMO PRIVILEGIO (apartado 9.7)
-- Se ejecutan a mano, conectado como cada usuario:
-- \c logitrack_db usuario   (pide la contrasena)
-- =========================================================

-- atencion1
-- CALL logitrack.registrar_envio('39876543V', 'URG', 'Pere Soler', '612000115',
--      'Carrer de Badal 80', '08014', 'Barcelona', 1.20, 'Documentos');      -- permitido
-- INSERT INTO logitrack.envios (codigo_seguimiento, cliente_id, tipo_servicio_id, destinatario_nombre,
--      destinatario_direccion, destinatario_codigo_postal, destinatario_ciudad, importe)
-- VALUES ('08905A99999', 1, 1, 'Prueba', 'Calle 1', '08905', 'Hospitalet de Llobregat', 0.01);  -- denegado
-- UPDATE logitrack.envios SET estado = 'en_reparto' WHERE codigo_seguimiento = '08905A00021';    -- denegado
-- SELECT * FROM audi.auditoria_operaciones;                                                      -- denegado

-- trafico1
-- UPDATE logitrack.envios SET estado = 'en_reparto' WHERE codigo_seguimiento = '08905A00021';    -- permitido
-- UPDATE logitrack.envios SET importe = 0 WHERE codigo_seguimiento = '08905A00021';              -- denegado
-- INSERT INTO logitrack.historial_estados (envio_id, estado_anterior, estado_nuevo)
-- VALUES (21, 'en_reparto', 'entregado');                                                        -- denegado
-- DELETE FROM logitrack.envios WHERE codigo_seguimiento = '08905A00021';                         -- denegado

-- direccion1
-- SELECT estado, COUNT(*), SUM(importe) FROM logitrack.envios GROUP BY estado;                   -- permitido
-- SELECT destinatario_nombre FROM logitrack.envios;                                              -- denegado
-- SELECT nif FROM logitrack.clientes;                                                            -- denegado

-- auditor1
-- SELECT COUNT(*) FROM audi.auditoria_operaciones;                                               -- permitido
-- SELECT COUNT(*) FROM logitrack.envios;                                                         -- permitido
-- DELETE FROM audi.auditoria_operaciones;                                                        -- denegado

-- simulador1
-- SELECT logitrack.avanzar_simulacion();                                                         -- denegado (sin SET ROLE)
-- SET ROLE rol_simulacion;
-- SELECT logitrack.avanzar_simulacion();                                                         -- permitido
-- SELECT * FROM logitrack.clientes;                                                              -- denegado

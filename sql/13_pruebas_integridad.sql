-- =========================================================
-- PRUEBAS DE INTEGRIDAD
-- PROYECTO: LogiTrack-DB (apartado 14.2)
-- =========================================================

-- Requisito: haber ejecutado antes los scripts 00 a 12 en orden.
-- Se ejecuta como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Cada prueba intenta guardar un dato que viola una restriccion:
-- TODAS deben terminar con ERROR. No se guarda ningun dato.
-- Puede repetirse. Cada INSERT rechazado consume un numero de
-- la columna IDENTITY (es normal: IDENTITY no reutiliza numeros).
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts
-- (forma usada en este proyecto, apartado 14.2):
--   psql -h localhost -U dba -d logitrack_db -f 13_pruebas_integridad.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 13_pruebas_integridad.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 13_pruebas_integridad.sql

-- Aqui NO se detiene en el primer error: los errores son el
-- resultado esperado de cada prueba.
\set ON_ERROR_STOP off

-- El script esta guardado en UTF-8. En Windows, psql usa por defecto
-- la codificacion WIN1252 y algunos caracteres de los comentarios
-- darian error al enviarse al servidor.
SET client_encoding = 'UTF8';


/*
P01. UNIQUE: NIF que ya existe
 INSERT cliente con NIF B66123456 ──► ¿ya existe? (Si) ──► ❌ 23505 clientes_nif_key
*/
\echo '=== P01. UNIQUE: cliente con un NIF que ya existe'
INSERT INTO logitrack.clientes (nif, nombre, tipo_cliente, telefono, direccion, codigo_postal, ciudad)
VALUES ('B66123456', 'Prueba Duplicado SL', 'empresa', '931000000', 'Carrer de Prova 1', '08901', 'Hospitalet de Llobregat');


/*
P02. FOREIGN KEY: envio inexistente
 INSERT paquete del envio 99999 ──► ¿existe el envio? (No) ──► ❌ 23503 paquetes_envio_id_fkey
*/
\echo '=== P02. FOREIGN KEY: paquete de un envio que no existe'
INSERT INTO logitrack.paquetes (envio_id, numero_bulto, descripcion, peso_kg)
VALUES (99999, 1, 'Prueba', 1.00);


/*
P07. CHECK entre columnas: envio entregado sin fecha de entrega
 estado = 'entregado' y fecha_entrega NULL ──► CHECK (estado = 'entregado') = (fecha_entrega IS NOT NULL)
 ──► ❌ 23514 envios_check1
*/
\echo '=== P07. CHECK: envio entregado sin fecha de entrega'
INSERT INTO logitrack.envios (codigo_seguimiento, cliente_id, tipo_servicio_id, destinatario_nombre, destinatario_telefono,
                              destinatario_direccion, destinatario_codigo_postal, destinatario_ciudad, importe, estado)
VALUES ('08905A99998', 1, 2, 'Prueba Check', '612000199',
        'Carrer de Prova 2', '08901', 'Hospitalet de Llobregat', 5.90, 'entregado');


/*
P08. NOT NULL: cliente sin nombre
 nombre NULL ──► NOT NULL ──► ❌ 23502
*/
\echo '=== P08. NOT NULL: cliente sin nombre'
INSERT INTO logitrack.clientes (nif, nombre, tipo_cliente, telefono, direccion, codigo_postal, ciudad)
VALUES ('B66900001', NULL, 'empresa', '931000001', 'Carrer de Prova 3', '08901', 'Hospitalet de Llobregat');


/*
P09. Dominio: codigo postal con 4 cifras
 '8905' ──► dom_codigo_postal ──► ❌ 23514
*/
\echo '=== P09. DOMINIO: codigo postal con 4 cifras'
INSERT INTO logitrack.clientes (nif, nombre, tipo_cliente, telefono, direccion, codigo_postal, ciudad)
VALUES ('B66900002', 'Prueba Dominio SL', 'empresa', '931000002', 'Carrer de Prova 4', '8905', 'Hospitalet de Llobregat');


-- Comprobacion: ninguna prueba ha guardado datos (debe devolver 0)
\echo '=== Comprobacion: filas de prueba guardadas'
SELECT COUNT(*) AS filas_de_prueba
FROM logitrack.clientes
WHERE nombre LIKE 'Prueba%' OR nif IN ('B66900001', 'B66900002');

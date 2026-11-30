-- =========================================================
-- PANEL WEB: JUSTIFICANTE, ETIQUETAS Y BUSQUEDA DE CLIENTES
-- PROYECTO: LogiTrack-DB (ampliacion, apartado 15)
-- =========================================================

-- Requisito: haber ejecutado antes 14_panel_web.sql (rol_operador).
-- Se ejecuta como dba, conectado a logitrack_db.
-- Se puede repetir: CREATE OR REPLACE VIEW y GRANT no fallan.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 15_panel_ampliacion.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 15_panel_ampliacion.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 15_panel_ampliacion.sql

-- Se detiene en el primer error.
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8 y tiene simbolos en los
-- comentarios. En Windows, psql usa por defecto WIN1252 y daria
-- error de codificacion al enviarlos al servidor.
SET client_encoding = 'UTF8';

-- Las vistas se crean como rol_propietario (apartado 9)
SET ROLE rol_propietario;


/*
V. Justificante de recogida (RF15)
Necesidad: el mostrador entrega al cliente un justificante con los
datos del envio, el numero de bultos, el peso total y el importe.

[ envios (e) ] ──JOIN──► [ clientes (c) ]        remitente y NIF
      │        ──JOIN──► [ tipos_servicio (ts) ] servicio y plazo
      │        ──LEFT JOIN──► [ paquetes (p) ]   bultos del envio
      ▼
 GROUP BY e.envio_id, c.cliente_id, ts.tipo_servicio_id
      │  (un grupo por envio)
      ▼
 COUNT(p.paquete_id) ──► total de bultos
 SUM(p.peso_kg) ───────► peso total
      ▼
 1 fila por envio (sin el telefono del destinatario)

Alias:
e  = envios
c  = clientes
ts = tipos_servicio
p  = paquetes
*/

CREATE OR REPLACE VIEW logitrack.v_panel_justificante AS
SELECT e.codigo_seguimiento,
       e.fecha_registro,
       c.nombre AS cliente,
       c.nif,
       ts.nombre AS servicio,
       ts.plazo_horas,
       e.destinatario_nombre,
       e.destinatario_direccion,
       e.destinatario_codigo_postal,
       e.destinatario_ciudad,
       e.importe,
       COUNT(p.paquete_id) AS total_bultos,
       SUM(p.peso_kg) AS peso_total_kg
FROM logitrack.envios e
JOIN logitrack.clientes c ON c.cliente_id = e.cliente_id
JOIN logitrack.tipos_servicio ts ON ts.tipo_servicio_id = e.tipo_servicio_id
LEFT JOIN logitrack.paquetes p ON p.envio_id = e.envio_id
GROUP BY e.envio_id, c.cliente_id, ts.tipo_servicio_id;


/*
V. Etiquetas de transporte (RF16, RN13)
Necesidad: una etiqueta por bulto, con el codigo del envio seguido
del numero de bulto (08905A00031-01), el destino bien visible y el
remitente, para poder devolver el paquete si no se entrega.

[ paquetes (p) ] ──JOIN──► [ envios (e) ]         destinatario y fecha
       │         ──JOIN──► [ tipos_servicio (ts) ] servicio
       │         ──JOIN──► [ clientes (c) ]        remitente
       ▼
 codigo_bulto = codigo_seguimiento || '-' || numero de bulto con 2 cifras
 total_bultos = subconsulta: bultos del mismo envio (para "Bulto 1 de 2")
       ▼
 1 fila por bulto

Las columnas cliente y fecha_registro van al final: CREATE OR REPLACE
VIEW solo permite anadir columnas nuevas detras de las que ya existen.

Alias:
p  = paquetes
e  = envios
ts = tipos_servicio
c  = clientes
p2 = paquetes (subconsulta: bultos del mismo envio)
*/

CREATE OR REPLACE VIEW logitrack.v_panel_etiquetas AS
SELECT e.codigo_seguimiento,
       e.codigo_seguimiento || '-' || lpad(p.numero_bulto::TEXT, 2, '0') AS codigo_bulto,
       p.numero_bulto,
       (SELECT COUNT(*)
        FROM logitrack.paquetes p2
        WHERE p2.envio_id = e.envio_id) AS total_bultos,
       p.peso_kg,
       p.fragil,
       ts.nombre AS servicio,
       ts.plazo_horas,
       e.destinatario_nombre,
       e.destinatario_direccion,
       e.destinatario_codigo_postal,
       e.destinatario_ciudad,
       c.nombre AS cliente,
       e.fecha_registro
FROM logitrack.paquetes p
JOIN logitrack.envios e ON e.envio_id = p.envio_id
JOIN logitrack.tipos_servicio ts ON ts.tipo_servicio_id = e.tipo_servicio_id
JOIN logitrack.clientes c ON c.cliente_id = e.cliente_id;


/*
V. Busqueda de clientes (RF01)
Necesidad: en el mostrador, encontrar a un cliente por su NIF o por
parte de su nombre para registrarle un envio. Solo clientes activos
(registrar_envio rechaza los inactivos) y sin datos de contacto.

[ clientes (c) ] ──LEFT JOIN──► [ envios (e) ]   envios del cliente
       │
       ▼
 WHERE c.activo = true
       ▼
 GROUP BY c.cliente_id ──► COUNT(e.envio_id) = numero de envios
       ▼
 1 fila por cliente activo (sin telefono, email ni direccion)

Alias:
c = clientes
e = envios
*/

CREATE OR REPLACE VIEW logitrack.v_panel_clientes AS
SELECT c.nif,
       c.nombre,
       c.tipo_cliente,
       c.ciudad,
       COUNT(e.envio_id) AS total_envios
FROM logitrack.clientes c
LEFT JOIN logitrack.envios e ON e.cliente_id = c.cliente_id
WHERE c.activo = true
GROUP BY c.cliente_id;


-- =========================================================
-- PERMISOS: el panel solo lee las vistas, nunca las tablas
-- =========================================================
GRANT SELECT ON logitrack.v_panel_justificante,
                logitrack.v_panel_etiquetas,
                logitrack.v_panel_clientes
TO rol_operador;

RESET ROLE;


-- =========================================================
-- PRUEBAS (apartado 15.3)
-- Se ejecutan a mano, conectado como operador1:
-- \c logitrack_db operador1
-- =========================================================

-- Permitido: justificante y etiquetas del envio del panel
-- SELECT * FROM logitrack.v_panel_justificante WHERE codigo_seguimiento = '08905A00031';
-- SELECT * FROM logitrack.v_panel_etiquetas WHERE codigo_seguimiento = '08905A00031' ORDER BY numero_bulto;

-- Permitido: buscar clientes por parte del nombre
-- SELECT * FROM logitrack.v_panel_clientes WHERE nombre ILIKE '%tienda%' ORDER BY nombre;

-- Denegado: las tablas
-- SELECT * FROM logitrack.paquetes;          -- permiso denegado
-- SELECT telefono FROM logitrack.clientes;   -- permiso denegado

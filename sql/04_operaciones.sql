-- =========================================================
-- OPERACIONES DE MODIFICACION Y TRANSACCIONES
-- PROYECTO: LogiTrack-DB (apartados 7.7 a 7.10)
-- =========================================================

-- Requisito: haber ejecutado antes 03_consultas.sql.
-- Se ejecuta como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Este script modifica datos y se ejecuta una sola vez, en orden,
-- y ANTES de 05_programacion.sql: sus INSERT del historial son
-- manuales y, con los triggers del 05, se duplicarian.
-- Para empezar de cero: desde 00_crear_bd.sql en una maquina nueva,
-- o desde 01_tablas.sql si todavia no se ha ejecutado 05_programacion.sql.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 04_operaciones.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 04_operaciones.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db (forma usada en este proyecto, apartado 7):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 04_operaciones.sql

-- El script esta guardado en UTF-8 y tiene acentos y simbolos en
-- los comentarios. En Windows, psql usa por defecto WIN1252 y daria
-- error de codificacion al enviarlos al servidor.
SET client_encoding = 'UTF8';


-- =========================================================
-- 7.7 OPERACIONES INSERT
-- =========================================================
-- Se detiene en el primer error.
\set ON_ERROR_STOP on

/*
I01. Registrar un envio nuevo con su paquete y su historial
Necesidad: la oficina da de alta el primer envio del cliente 19 (Marc Sole Pujol).

 PASO 1: INSERT en envios
 ┌───────────────────────────────────────────────────┐
 │ Codigo 08905A00026, servicio Estandar (id 2)      │
 │ Importe 5.90 = tarifa Estandar de 2 a 5 kg        │
 │ estado y fecha_registro toman su valor DEFAULT    │
 │ ('registrado' y now())                            │
 └─────────────────────────┬─────────────────────────┘
                           │  envio_id lo genera la identidad:
                           │  se busca por el codigo (UNIQUE)
                           ▼
 PASO 2: INSERT en paquetes
 ┌───────────────────────────────────────────────────┐
 │ Bulto 1 de 3.20 kg                                │
 │ ¿Existe el envio? (FK) ── (No) ──► ❌ Error 23503 │
 └─────────────────────────┬─────────────────────────┘
                          (Sí)
                           ▼
 PASO 3: INSERT en historial_estados
 ┌───────────────────────────────────────────────────┐
 │ estado_anterior NULL ──► estado_nuevo 'registrado'│
 │ (primer estado del envio)                         │
 └─────────────────────────┬─────────────────────────┘
                           ▼
          ✅ Envio completo: cabecera + bulto + historial
             (el orden lo marcan las claves foraneas)

Alias:
e = envios
*/

INSERT INTO logitrack.envios
(codigo_seguimiento, cliente_id, tipo_servicio_id, destinatario_nombre, destinatario_telefono,
 destinatario_direccion, destinatario_codigo_postal, destinatario_ciudad, importe)
VALUES
('08905A00026', 19, 2, 'Pablo Ruiz', '612000113',
 'Carrer de Ferran Puig 15', '08820', 'El Prat de Llobregat', 5.90);

INSERT INTO logitrack.paquetes (envio_id, numero_bulto, descripcion, peso_kg)
VALUES ((SELECT e.envio_id FROM logitrack.envios e WHERE e.codigo_seguimiento = '08905A00026'),
        1, 'Ropa', 3.20);

INSERT INTO logitrack.historial_estados (envio_id, estado_anterior, estado_nuevo)
VALUES ((SELECT e.envio_id FROM logitrack.envios e WHERE e.codigo_seguimiento = '08905A00026'),
        NULL, 'registrado');

-- Comprobacion:
-- SELECT * FROM logitrack.v_seguimiento_envios WHERE codigo_seguimiento = '08905A00026';
-- La consulta C12 (clientes sin envios) ya no muestra al cliente 19.


-- =========================================================
-- 7.8 OPERACIONES UPDATE
-- =========================================================

/*
U01. Corregir la direccion de un envio registrado
Necesidad: el cliente avisa de un error en el numero de la calle antes del reparto.

 [ Tabla: logitrack.envios (e) ]
                 │
                 ▼
 ¿codigo_seguimiento = '08905A00022'? ── (No) ──► fila sin cambios
                 │
               (Sí)
                 ▼
 ¿estado = 'registrado'? ── (No: ya salio a reparto) ──► fila sin cambios
                 │                                      (0 filas actualizadas)
               (Sí)
                 ▼
        ✅ SET destinatario_direccion y observaciones
           (UPDATE 1)

Alias:
e = envios
*/

UPDATE logitrack.envios e
SET destinatario_direccion = 'Carrer de Sant Feliu 6',
    observaciones = 'Direccion corregida a peticion del cliente'
WHERE e.codigo_seguimiento = '08905A00022'
  AND e.estado = 'registrado';

-- Comprobacion:
-- SELECT codigo_seguimiento, destinatario_direccion, observaciones
-- FROM logitrack.envios WHERE codigo_seguimiento = '08905A00022';


/*
U02. Resolver una incidencia
Necesidad: el jefe de trafico cierra la incidencia 6 (destinatario ausente del envio 14),
porque el nuevo intento ya esta asignado a la ruta 10.

 [ Tabla: logitrack.incidencias (i) ]
                 │
                 ▼
 ¿incidencia_id = 6? ── (No) ──► fila sin cambios
                 │
               (Sí)
                 ▼
 ¿fecha_resolucion IS NULL? ── (No: ya resuelta) ──► fila sin cambios
                 │
               (Sí)
                 ▼
 ¿now() >= fecha_hora? (CHECK) ── (No) ──► ❌ Error 23514
                 │
               (Sí)
                 ▼
        ✅ SET fecha_resolucion = now()
           (la consulta C05 muestra una incidencia abierta menos)

Alias:
i = incidencias
*/

UPDATE logitrack.incidencias i
SET fecha_resolucion = now()
WHERE i.incidencia_id = 6
  AND i.fecha_resolucion IS NULL;

-- Comprobacion:
-- SELECT incidencia_id, tipo_incidencia, fecha_resolucion
-- FROM logitrack.incidencias WHERE incidencia_id = 6;


-- =========================================================
-- 7.9 OPERACIONES DELETE
-- =========================================================

/*
D01. Eliminar un envio cancelado
Necesidad: el cliente cancela el envio 08905A00025 antes de que salga a reparto.

 [ Tabla: logitrack.envios (e) ]
                 │
                 ▼
 ¿codigo_seguimiento = '08905A00025'
  y estado = 'registrado'? ── (No) ──► no se borra nada
                 │
               (Sí)
                 ▼
 ¿Esta asignado a alguna ruta? (ruta_envios, ON DELETE RESTRICT)
                 │
     ┌───────────┴───────────┐
     ▼                       ▼
   (Sí)                    (No)
     │                       │
 ❌ Error 23503          ✅ Se borra el envio
 (no se borra:            y en cascada (ON DELETE CASCADE):
  ya esta planificado)    • sus paquetes
                          • su historial de estados

Alias:
e = envios
*/

DELETE FROM logitrack.envios e
WHERE e.codigo_seguimiento = '08905A00025'
  AND e.estado = 'registrado';

-- Comprobacion (las dos deben devolver 0):
-- SELECT COUNT(*) FROM logitrack.paquetes WHERE envio_id = 25;
-- SELECT COUNT(*) FROM logitrack.historial_estados WHERE envio_id = 25;


/*
D02. Pruebas negativas: borrados que la base de datos debe impedir

 DELETE cliente con envios ──► FK envios.cliente_id (RESTRICT)    ──► ❌ Error 23503
 DELETE envio en una ruta  ──► FK ruta_envios.envio_id (RESTRICT) ──► ❌ Error 23503

Se dejan comentadas para que el script no se detenga con ON_ERROR_STOP.
*/

-- DELETE FROM logitrack.clientes WHERE cliente_id = 1;
-- ERROR: update or delete on table "clientes" violates foreign key constraint "envios_cliente_id_fkey" on table "envios"

-- DELETE FROM logitrack.envios WHERE codigo_seguimiento = '08905A00016';
-- ERROR: update or delete on table "envios" violates foreign key constraint "ruta_envios_envio_id_fkey" on table "ruta_envios"


-- =========================================================
-- 7.10 TRANSACCIONES
-- =========================================================

/*
T01. Devolver un envio deteriorado (COMMIT)
Necesidad: el envio 08905A00008 llego deteriorado (incidencia 5) y se devuelve al cliente.
Hay que cambiar tres tablas: o se guardan los tres cambios o ninguno.

 BEGIN
   │
   ├── 1. UPDATE envios            estado: 'incidencia' ──► 'devuelto'
   │
   ├── 2. INSERT historial_estados 'incidencia' ──► 'devuelto'
   │
   ├── 3. UPDATE incidencias       incidencia 5: fecha_resolucion = now()
   │
   ¿Algun paso falla?
     │
     ├── (Sí) ──► ❌ La transaccion queda abortada: no se guarda nada
     │            (ningun envio devuelto sin historial)
     │
     └── (No)
           ▼
 COMMIT ──► ✅ Los tres cambios se guardan a la vez

Alias:
e = envios
i = incidencias
*/

BEGIN;

UPDATE logitrack.envios e
SET estado = 'devuelto'
WHERE e.codigo_seguimiento = '08905A00008'
  AND e.estado = 'incidencia';

INSERT INTO logitrack.historial_estados (envio_id, estado_anterior, estado_nuevo)
VALUES ((SELECT e.envio_id FROM logitrack.envios e WHERE e.codigo_seguimiento = '08905A00008'),
        'incidencia', 'devuelto');

UPDATE logitrack.incidencias i
SET fecha_resolucion = now()
WHERE i.incidencia_id = 5
  AND i.fecha_resolucion IS NULL;

COMMIT;

-- Comprobacion:
-- SELECT * FROM logitrack.v_seguimiento_envios WHERE codigo_seguimiento = '08905A00008';
-- SELECT * FROM logitrack.historial_estados WHERE envio_id = 8 ORDER BY fecha_hora;


/*
T02. Deshacer un cambio equivocado (ROLLBACK)
Necesidad: un operador cambia por error el importe del envio 08905A00024
y lo deshace antes de confirmar.

 BEGIN
   │
   ├── UPDATE envios      importe: 4.50 ──► 45.00 (error)
   │
   ├── SELECT             dentro de la transaccion se ve 45.00
   │
 ROLLBACK ──► se descartan los cambios desde el BEGIN
   │
   └── SELECT             ✅ el importe vuelve a ser 4.50

Alias:
e = envios
*/

BEGIN;

UPDATE logitrack.envios e
SET importe = 45.00
WHERE e.codigo_seguimiento = '08905A00024';

SELECT e.codigo_seguimiento, e.importe
FROM logitrack.envios e
WHERE e.codigo_seguimiento = '08905A00024';

ROLLBACK;

SELECT e.codigo_seguimiento, e.importe
FROM logitrack.envios e
WHERE e.codigo_seguimiento = '08905A00024';

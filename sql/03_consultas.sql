-- =========================================================
-- CONSULTAS DE EXPLOTACION
-- PROYECTO: LogiTrack-DB (apartado 7)
-- =========================================================

-- Requisito: haber ejecutado antes 02_datos.sql.
-- Se ejecuta como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Solo lee datos y crea dos vistas. Se puede repetir mientras no
-- se haya ejecutado 07_proteccion.sql, que cambia v_hoja_ruta
-- (V02). Despues, ejecutar solo las consultas C01 a C15.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 03_consultas.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 03_consultas.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db (forma usada en este proyecto, apartado 7):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 03_consultas.sql

-- El script esta guardado en UTF-8 y tiene acentos y simbolos en
-- los comentarios. En Windows, psql usa por defecto WIN1252 y daria
-- error de codificacion al enviarlos al servidor.
SET client_encoding = 'UTF8';


-- =========================================================
-- CONSULTAS DE SELECCION
-- =========================================================
-- Se detiene en el primer error.
\set ON_ERROR_STOP on

/*
C01. Envios pendientes de entrega
Necesidad: la oficina ve que envios faltan por entregar, del mas antiguo al mas reciente.

       ENVIOS
         │
 WHERE estado IN ('registrado', 'en_reparto')
         │
         ▼
 ORDER BY fecha_registro

Alias:
e = envios
*/

SELECT e.codigo_seguimiento,
       e.destinatario_nombre,
       e.destinatario_ciudad,
       e.estado,
       to_char(e.fecha_registro, 'DD/MM/YYYY HH24:MI') AS fecha_registro
FROM logitrack.envios e
WHERE e.estado IN ('registrado', 'en_reparto')
ORDER BY e.fecha_registro;


/*
C02. Seguimiento de un envio por su codigo
Necesidad: atencion al cliente informa del estado de un envio a partir del codigo de seguimiento.

       ENVIOS
         │
 WHERE codigo_seguimiento = '08905A00008'

Alias:
e = envios
*/

SELECT e.codigo_seguimiento,
       e.estado,
       e.destinatario_nombre,
       e.destinatario_direccion || ', ' || e.destinatario_ciudad AS direccion_entrega,
       to_char(e.fecha_registro, 'DD/MM/YYYY HH24:MI') AS fecha_registro,
       to_char(e.fecha_entrega, 'DD/MM/YYYY HH24:MI') AS fecha_entrega
FROM logitrack.envios e
WHERE e.codigo_seguimiento = '08905A00008';


/*
C03. Historial de estados de un envio
Necesidad: atencion al cliente revisa por que estados ha pasado un envio ante una reclamacion.

[ Tabla: logitrack.envios (e) ]
               │
               ▼
 ¿e.codigo_seguimiento = '08905A00008'? ── (No) ──► ❌ Descartado
               │
              (Sí)
               ▼
 ┌───────────────────────────────────────────┐
 │ JOIN historial_estados (h)                │
 │ Buscar todas las filas donde:             │
 │ h.envio_id = e.envio_id                   ├── (Ninguna) ──► ❌ Sin resultado
 └─────────────────────┬─────────────────────┘
         (Sí: 1 fila por cambio de estado)
                       │
                       ▼
            ✅ FILAS INCLUIDAS
   (Formatea fecha_hora a 'DD/MM/YYYY HH24:MI')
                       │
                       ▼
         Ordenar por h.fecha_hora
         (De más antiguo a más reciente)


Alias:
e = envios
h = historial_estados
*/

SELECT e.codigo_seguimiento,
       h.estado_anterior,
       h.estado_nuevo,
       to_char(h.fecha_hora, 'DD/MM/YYYY HH24:MI') AS fecha_hora
FROM logitrack.envios e
JOIN logitrack.historial_estados h ON h.envio_id = e.envio_id
WHERE e.codigo_seguimiento = '08905A00008'
ORDER BY h.fecha_hora;


/*
C04. Hoja de ruta de las rutas en curso
Necesidad: el repartidor consulta que envios entrega, en que orden y donde.

[ Tabla: logitrack.rutas (r) ]
               │
               ▼
 ¿r.estado_ruta = 'en_curso'? ── (No) ──► ❌ Descartada
               │
              (Sí)
               ▼
 ┌───────────────────────────────────────────┐
 │ JOIN repartidores (rp)                    │
 │ ¿Existe rp.repartidor_id =r.repartidor_id?├── (No) ──► ❌ Descartada
 └─────────────────────┬─────────────────────┘
                      (Sí)
                       ▼
 ┌───────────────────────────────────────────┐
 │ JOIN vehiculos (v)                        │
 │ ¿Existe v.vehiculo_id = r.vehiculo_id?    ├── (No) ──► ❌ Descartada
 └─────────────────────┬─────────────────────┘
                      (Sí)
                       ▼
 ┌───────────────────────────────────────────┐
 │ JOIN ruta_envios (re)                     │
 │ ¿Tiene envíos asignados (re.ruta_id)?     ├── (No) ──► ❌ Descartada
 └─────────────────────┬─────────────────────┘
               (Sí: 1 fila por envío)
                       ▼
 ┌───────────────────────────────────────────┐
 │ JOIN envios (e)                           │
 │ ¿Existe e.envio_id = re.envio_id?         ├── (No) ──► ❌ Descartada
 └─────────────────────┬─────────────────────┘
                      (Sí)
                       ▼
            ✅ FILA INCLUIDA
   (Concatena nombre + apellidos con '||')
                       │
                       ▼
    Ordenar por r.ruta_id, re.orden_entrega


Alias:
r  = rutas
rp = repartidores
v  = vehiculos
re = ruta_envios
e  = envios
*/

SELECT r.ruta_id,
       rp.nombre || ' ' || rp.apellidos AS repartidor,
       v.matricula,
       re.orden_entrega,
       e.codigo_seguimiento,
       e.destinatario_nombre,
       e.destinatario_direccion,
       e.destinatario_ciudad
FROM logitrack.rutas r
JOIN logitrack.repartidores rp ON rp.repartidor_id = r.repartidor_id
JOIN logitrack.vehiculos v ON v.vehiculo_id = r.vehiculo_id
JOIN logitrack.ruta_envios re ON re.ruta_id = r.ruta_id
JOIN logitrack.envios e ON e.envio_id = re.envio_id
WHERE r.estado_ruta = 'en_curso'
ORDER BY r.ruta_id, re.orden_entrega;


/*
C05. Incidencias abiertas
Necesidad: el jefe de trafico ve las incidencias sin resolver, con el envio y el cliente afectado.

[ Tabla: logitrack.incidencias (i) ]
                 │
                 ▼
 ¿i.fecha_resolucion IS NULL? ── (No, tiene fecha) ──► ❌ Descartada
                 │                                       (Ya está resuelta)
      (Sí, está vacía / NULL)
                 ▼
 ┌───────────────────────────────────────────┐
 │ JOIN envios (e)                           │
 │ Buscar envio afectado:                  │
 │ e.envio_id = i.envio_id                   ├── (No) ──► ❌ Descartada
 └─────────────────────┬─────────────────────┘
                      (Sí)
                       ▼
 ┌───────────────────────────────────────────┐
 │ JOIN clientes (c)                         │
 │ Buscar dueño del envío:                   │
 │ c.cliente_id = e.cliente_id               ├── (No) ──► ❌ Descartada
 └─────────────────────┬─────────────────────┘
                      (Sí)
                       ▼
            ✅ FILA INCLUIDA
   (Formatea fecha_hora a 'DD/MM/YYYY HH24:MI')
                       │
                       ▼
          Ordenar por i.fecha_hora
     (Las incidencias más antiguas primero)


Alias:
i = incidencias
e = envios
c = clientes
*/

SELECT i.incidencia_id,
       i.tipo_incidencia,
       to_char(i.fecha_hora, 'DD/MM/YYYY HH24:MI') AS fecha_incidencia,
       e.codigo_seguimiento,
       e.estado,
       c.nombre AS cliente,
       c.telefono
FROM logitrack.incidencias i
JOIN logitrack.envios e ON e.envio_id = i.envio_id
JOIN logitrack.clientes c ON c.cliente_id = e.cliente_id
WHERE i.fecha_resolucion IS NULL
ORDER BY i.fecha_hora;


/*
C06. Envios e importe total por cliente
Necesidad: facturacion conoce cuantos envios ha hecho cada cliente y cuanto ha facturado.

[ Tabla: logitrack.clientes (c) ]
                 │
                 ▼
 ┌───────────────────────────────────────────┐
 │ JOIN envios (e)                           │
 │ Buscar todos los envíos del cliente:      │
 │ e.cliente_id = c.cliente_id               ├── (Ninguno) ──► ❌ Descartado
 └─────────────────────┬─────────────────────┘
        (Sí: 1 fila por cada envío)
                       │
                       ▼
 ┌───────────────────────────────────────────┐
 │ GROUP BY c.cliente_id, c.nif, c.nombre    │
 │ Colapsa múltiples filas en "cubos"        │
 │ (un cubo único por cada cliente)          │
 └─────────────────────┬─────────────────────┘
                       │
                       ▼
 ┌───────────────────────────────────────────┐
 │ FUNCIONES DE AGREGACIÓN (por cada cubo)   │
 │ • COUNT(e.envio_id) ──► Cuenta envios    │
 │ • SUM(e.importe)    ──► Suma el dinero   │
 └─────────────────────┬─────────────────────┘
                       │
                       ▼
            ✅ FILA RESUMEN INCLUIDA
                       │
                       ▼
        Ordenar por importe_total DESC
        (Los mejores clientes primero)


Alias:
c = clientes
e = envios
*/

SELECT c.nif,
       c.nombre,
       COUNT(e.envio_id) AS total_envios,
       SUM(e.importe) AS importe_total
FROM logitrack.clientes c
JOIN logitrack.envios e ON e.cliente_id = c.cliente_id
GROUP BY c.cliente_id, c.nif, c.nombre
ORDER BY importe_total DESC;


/*
C07. Numero de envios por estado
Necesidad: la oficina tiene una vision rapida de la situacion de todos los envios.

       ENVIOS
         │
         ▼
 GROUP BY estado
 COUNT(*)
         │
         ▼
 ORDER BY total_envios DESC

Alias:
e = envios
*/

SELECT e.estado,
       COUNT(*) AS total_envios
FROM logitrack.envios e
GROUP BY e.estado
ORDER BY total_envios DESC;


/*
C08. Tiempo medio de entrega por tipo de servicio
Necesidad: calidad compara el tiempo real de entrega con el plazo prometido de cada servicio.

[ Tabla: logitrack.tipos_servicio (ts) ]
                   │
                   ▼
 ┌───────────────────────────────────────────────────┐
 │ JOIN envios (e)                                   │
 │ Une cada categoría con sus envíos:                │
 │ e.tipo_servicio_id = ts.tipo_servicio_id          ├── (Ninguno) ──► ❌ Descartado
 └─────────────────────────┬─────────────────────────┘
         (Sí: 1 fila por cada envío)
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ FILTRO PREVIO: WHERE e.estado = 'entregado'       │
 │ Descarta paquetes en reparto, almacén o incid.    ├── (No) ───────► ❌ Descartado
 └─────────────────────────┬─────────────────────────┘
                 (Sí: ya entregados)
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ GROUP BY ts.tipo_servicio_id, ts.nombre,          │
 │          ts.plazo_horas                           │
 │ Crea un "cubo" por cada modalidad de servicio     │
 └─────────────────────────┬─────────────────────────┘
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ CÁLCULOS POR CADA CUBO                            │
 │ • COUNT(e.envio_id) ──► Total envíos completados  │
 │ • Resta: fecha_entrega - fecha_registro           │
 │ • AVG(...) ──► Promedio de duración (INTERVAL)    │
 └─────────────────────────┬─────────────────────────┘
                           │
                           ▼
                ✅ FILA RESUMEN INCLUIDA
                           │
                           ▼
            Ordenar por ts.plazo_horas ASC
            (Servicios más urgentes primero)


Alias:
ts = tipos_servicio
e  = envios
*/

SELECT ts.nombre AS servicio,
       ts.plazo_horas,
       COUNT(e.envio_id) AS envios_entregados,
       AVG(e.fecha_entrega - e.fecha_registro) AS tiempo_medio_entrega
FROM logitrack.tipos_servicio ts
JOIN logitrack.envios e ON e.tipo_servicio_id = ts.tipo_servicio_id
WHERE e.estado = 'entregado'
GROUP BY ts.tipo_servicio_id, ts.nombre, ts.plazo_horas
ORDER BY ts.plazo_horas;


/*
C09. Clientes frecuentes
Necesidad: el area comercial identifica a los clientes con mas de 2 envios.

[ Tabla: logitrack.clientes (c) ]
                 │
                 ▼
 ┌───────────────────────────────────────────┐
 │ JOIN envios (e)                           │
 │ Buscar todos los envíos del cliente:      │
 │ e.cliente_id = c.cliente_id               ├── (Ninguno) ──► ❌ Descartado
 └─────────────────────┬─────────────────────┘
        (Sí: 1 fila por cada envío)
                       │
                       ▼
 ┌───────────────────────────────────────────┐
 │ GROUP BY c.cliente_id, c.nombre,          │
 │          c.tipo_cliente                   │
 │ Crea un "cubo" único por cada cliente     │
 └─────────────────────┬─────────────────────┘
                       │
                       ▼
 ┌───────────────────────────────────────────┐
 │ CÁLCULO DE AGREGACIÓN (por cubo)          │
 │ • COUNT(e.envio_id) ──► Cuenta envíos     │
 └─────────────────────┬─────────────────────┘
                       │
                       ▼
 ┌───────────────────────────────────────────┐
 │ FILTRO POST-AGRUPACIÓN: HAVING            │
 │ ¿COUNT(e.envio_id) > 2?                   ├── (No: 1 o 2) ─► ❌ Descartado
 └─────────────────────┬─────────────────────┘
               (Sí: 3 o más)
                       │
                       ▼
            ✅ FILA RESUMEN INCLUIDA
                       │
                       ▼
         Ordenar por total_envios DESC
       (Los más recurrentes primero)


Alias:
c = clientes
e = envios
*/

SELECT c.nombre,
       c.tipo_cliente,
       COUNT(e.envio_id) AS total_envios
FROM logitrack.clientes c
JOIN logitrack.envios e ON e.cliente_id = c.cliente_id
GROUP BY c.cliente_id, c.nombre, c.tipo_cliente
HAVING COUNT(e.envio_id) > 2
ORDER BY total_envios DESC;


/*
C10. Envios con importe superior a la media
Necesidad: facturacion revisa los envios de mayor importe.

┌──────────────────────────────────────────────────────────┐
│ PASO 1: Subconsulta independiente (se ejecuta 1 sola vez)│
│ SELECT AVG(importe) FROM logitrack.envios                │
│ • Suma todos los importes y divide entre el total        │
│ • Devuelve un ÚNICO valor fijo (ej: 45.00 €)             │
└────────────────────────────┬─────────────────────────────┘
                             │
                             ▼  (Inyecta el valor 45.00 en el WHERE)
┌──────────────────────────────────────────────────────────┐
│ PASO 2: Consulta principal sobre logitrack.envios (e)    │
└────────────────────────────┬─────────────────────────────┘
                             │
                             ▼
               ¿e.importe > 45.00? ── (No: <= 45.00) ──► ❌ Descartado
                             │
                   (Sí: > 45.00)
                             │
                             ▼
                  ✅ FILA INCLUIDA
                             │
                             ▼
                Ordenar por e.importe DESC
                (Los envíos más caros primero)


Alias:
e = envios
*/

SELECT e.codigo_seguimiento,
       e.destinatario_ciudad,
       e.importe
FROM logitrack.envios e
WHERE e.importe > (SELECT AVG(importe) FROM logitrack.envios)
ORDER BY e.importe DESC;


/*
C11. Repartidores libres en una fecha
Necesidad: planificacion busca repartidores activos sin ruta asignada el 12/11/2026
para crear una ruta nueva.

[ Tabla: logitrack.repartidores (rp) ]
                 │
                 ▼
   ¿rp.activo = true? ──── (No) ───► ❌ Descartado
                 │
                (Sí)
                 ▼
   ┌───────────────────────────────────────────────────┐
   │  Subconsulta: NOT EXISTS (SELECT 1 FROM rutas r)  │
   │  ¿Existe alguna fila en 'rutas' donde:            │
   │   • r.repartidor_id = rp.repartidor_id   Y        │
   │   • r.fecha = '2026-11-12'?                       │
   └───────────────────────────────────────────────────┘
          │                                     │
   (Sí existe al menos 1)               (No existe ninguna)
          │                                     │
          ▼                                     ▼
   ❌ Descartado                         ✅ INCLUIDO
   (Ya tiene ruta ese día)               (Está disponible)
                                                │
                                                ▼
                                   Ordenar por rp.apellidos


Alias:
rp = repartidores
r  = rutas
*/

SELECT rp.nombre,
       rp.apellidos,
       rp.telefono
FROM logitrack.repartidores rp
WHERE rp.activo = true
  AND NOT EXISTS (SELECT 1
                  FROM logitrack.rutas r
                  WHERE r.repartidor_id = rp.repartidor_id
                    AND r.fecha = DATE '2026-11-12')
ORDER BY rp.apellidos;


/*
C12. Clientes sin envios
Necesidad: el area comercial localiza clientes dados de alta que nunca han hecho un envio.

[ Tabla izquierda: logitrack.clientes (c) ]
                     │
                     ▼
 ┌───────────────────────────────────────────────────┐
 │ LEFT JOIN envios (e)                              │
 │ Intenta emparejar c.cliente_id = e.cliente_id     │
 └─────────┬───────────────────────────────┬─────────┘
           │                               │
 (Encuentra envíos)             (No encuentra ningún envío)
           │                               │
           ▼                               ▼
  Rellena columnas de 'e'         Rellena columnas de 'e'
  con datos reales del envío      con valores NULL
  (ej: e.envio_id = 300)          (ej: e.envio_id = NULL)
           │                               │
           ▼                               ▼
 ┌───────────────────────────────────────────────────┐
 │ FILTRO: WHERE e.envio_id IS NULL                  │
 └─────────┬───────────────────────────────┬─────────┘
           │                               │
     (Falso: tiene ID)               (Verdadero: es NULL)
           │                               │
           ▼                               ▼
    ❌ Descartado                   ✅ INCLUIDO
   (Ya tiene envios)           (Nunca ha enviado nada)
                                           │
                                           ▼
                                Ordenar por c.fecha_alta
                                (Los más antiguos primero)


Alias:
c = clientes
e = envios
*/

SELECT c.nif,
       c.nombre,
       c.telefono,
       c.fecha_alta
FROM logitrack.clientes c
LEFT JOIN logitrack.envios e ON e.cliente_id = c.cliente_id
WHERE e.envio_id IS NULL
ORDER BY c.fecha_alta;


/*
C13. Paquete mas pesado y paquete mas ligero
Necesidad: logistica conoce los extremos de peso para planificar la carga de los vehiculos.

┌──────────────────────────────────────────────────────────┐
│ PASO 1: Subconsultas independientes (se ejecutan 1 vez)  │
│ • MAX(peso_kg) ──► Obtiene el peso récord máximo (14.5)  │
│ • MIN(peso_kg) ──► Obtiene el peso récord mínimo (0.5)   │
└────────────────────────────┬─────────────────────────────┘
                             │
                             ▼  (Inyecta 14.5 y 0.5 en el WHERE)
┌──────────────────────────────────────────────────────────┐
│ PASO 2: Recorrido de logitrack.paquetes (p)              │
└────────────────────────────┬─────────────────────────────┘
                             │
                             ▼
     ¿p.peso_kg = 14.5  OR  p.peso_kg = 0.5?
          │                           │
    (No: peso intermedio)       (Sí: coincide con alguno)
          │                           │
          ▼                          ▼
		❌ Descartado 		          
                          ┌───────────────────────────────┐
                          │ JOIN envios (e)               │
                          │ Busca e.envio_id = p.envio_id │
                          │ para traer codigo_seguimiento │
                          └───────────────┬───────────────┘
                                          │
  
   Tabla paquetes (p)                  Tabla envios (e)
  ┌──────────────────┐                ┌──────────────────┐
  │ Paquete 1 (id 10)├───────┐ ┌──────┤ Envío 10         │ ──► ✅ SALE (1 fila)
  │ Paquete 2 (id 10)├───────┤ │      │                  │ ──► ✅ SALE (1 fila)
  │ Paquete 3 (NULL) │ ──► ❌  ❌ ◄┤ Envío 20 (vacío) │
  └──────────────────┘       │ │      └──────────────────┘
                             ▼ ▼
                    [ Intersección común ]
              (Solo pares que existen en ambos)

										  |
										  | 
                                          ▼
                                 ✅ FILA INCLUIDA
                                          │
                                          ▼
                             Ordenar por p.peso_kg DESC
                            (El más pesado aparece arriba)


Alias:
p = paquetes
e = envios
*/

SELECT e.codigo_seguimiento,
       p.numero_bulto,
       p.descripcion,
       p.peso_kg
FROM logitrack.paquetes p
JOIN logitrack.envios e ON e.envio_id = p.envio_id
WHERE p.peso_kg = (SELECT MAX(peso_kg) FROM logitrack.paquetes)
   OR p.peso_kg = (SELECT MIN(peso_kg) FROM logitrack.paquetes)
ORDER BY p.peso_kg DESC;


/*
C14. Destinatarios repetidos
Necesidad: atencion al cliente detecta destinatarios habituales (mismo telefono en varios envios).

[ Tabla única: logitrack.envios (e) ]
                 │
                 ▼
 ┌───────────────────────────────────────────────────┐
 │ GROUP BY e.destinatario_telefono,                 │
 │          e.destinatario_nombre                    │
 │ Agrupa filas que compartan exactamente el MISMO   │
 │ teléfono Y el MISMO nombre en un mismo "cubo"     │
 └─────────────────────────┬─────────────────────────┘
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ CÁLCULO DE AGREGACIÓN (por cada cubo)             │
 │ • COUNT(*) ──► Cuenta cuántas filas hay dentro    │
 └─────────────────────────┬─────────────────────────┘
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ FILTRO POST-AGRUPACIÓN: HAVING                    │
 │ ¿COUNT(*) > 1?                                    ├── (No: solo 1 envío) ─► ❌ Descartado
 └─────────────────────────┬─────────────────────────┘
                 (Sí: 2 o más envíos)
                           │
                           ▼
                ✅ FILA RESUMEN INCLUIDA
                           │
                           ▼
    Ordenar por total_envios DESC, destinatario_telefono
     (Más repetidos primero; empates por teléfono)


Alias:
e = envios
*/

SELECT e.destinatario_telefono,
       e.destinatario_nombre,
       COUNT(*) AS total_envios
FROM logitrack.envios e
GROUP BY e.destinatario_telefono, e.destinatario_nombre
HAVING COUNT(*) > 1
ORDER BY total_envios DESC, e.destinatario_telefono;


/*
C15. Envios con varias incidencias
Necesidad: el jefe de trafico detecta envios problematicos que han tenido mas de una incidencia.

[ Tabla: logitrack.incidencias (i) ]
                 │
                 ▼
 ┌───────────────────────────────────────────────────┐
 │ JOIN envios (e)                                   │
 │ Une cada incidencia con su envío:                 │
 │ e.envio_id = i.envio_id                           ├── (No) ──► ❌ Descartada
 └─────────────────────────┬─────────────────────────┘
        (Sí: 1 fila por cada incidencia)
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ GROUP BY e.envio_id, e.codigo_seguimiento,        │
 │          e.estado                                 │
 │ Agrupa todas las incidencias de un mismo envio    │
 │ dentro de un único "cubo"                         │
 └─────────────────────────┬─────────────────────────┘
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ CÁLCULO DE AGREGACIÓN (por cada cubo)             │
 │ • COUNT(i.incidencia_id) ──► Cuenta incidencias   │
 └─────────────────────────┬─────────────────────────┘
                           │
                           ▼
 ┌───────────────────────────────────────────────────┐
 │ FILTRO POST-AGRUPACIÓN: HAVING                    │
 │ ¿COUNT(i.incidencia_id) > 1?                      ├── (No: solo 1) ──► ❌ Descartado
 └─────────────────────────┬─────────────────────────┘
              (Sí: 2 o más incidencias)
                           │
                           ▼
                ✅ FILA RESUMEN INCLUIDA
                           │
                           ▼
          Ordenar por total_incidencias DESC
         (Los envíos más conflictivos primero)


Alias:
i = incidencias
e = envios
*/

SELECT e.codigo_seguimiento,
       e.estado,
       COUNT(i.incidencia_id) AS total_incidencias
FROM logitrack.incidencias i
JOIN logitrack.envios e ON e.envio_id = i.envio_id
GROUP BY e.envio_id, e.codigo_seguimiento, e.estado
HAVING COUNT(i.incidencia_id) > 1
ORDER BY total_incidencias DESC;


-- =========================================================
-- VISTAS
-- =========================================================

/*
V01. Seguimiento de envios
Necesidad: atencion al cliente consulta toda la informacion de un envio en una sola vista.

          [ Tabla central: logitrack.envios (e) ]
                             │
                             ▼
 ┌───────────────────────────────────────────────────────┐
 │ JOIN clientes (c)  &  JOIN tipos_servicio (ts)        │
 │ Enriquecen cada envío con el nombre del remitente     │
 │ y el tipo de tarifa contratada                        │
 └───────────────────────────┬───────────────────────────┘
                             │
                             ▼
 ┌───────────────────────────────────────────────────────┐
 │ LEFT JOIN paquetes (p)                                │
 │ Intenta emparejar e.envio_id = p.envio_id             │
 └─────────────┬───────────────────────────┬─────────────┘
               │                           │
    (Tiene 1 o más bultos)          (Aún no tiene bultos)
               │                           │
               ▼                           ▼
   Multiplica la fila por          Mantiene la fila del envío
   cada paquete encontrado         rellenando 'p' con NULL
               │                           │
               └─────────────┬─────────────┘
                             │
                             ▼
 ┌───────────────────────────────────────────────────────┐
 │ GROUP BY e.envio_id, c.nombre, ts.nombre              │
 │ Vuelve a colapsar las filas multiplicadas en          │
 │ UNA ÚNICA FILA por cada envío                         │
 └───────────────────────────┬───────────────────────────┘
                             │
                             ▼
 ┌───────────────────────────────────────────────────────┐
 │ CÁLCULOS POR ENVÍO                                    │
 │ • COUNT(p.paquete_id) ──► Cuenta bultos (0 si es NULL)│
 │ • SUM(p.peso_kg)      ──► Suma kilos (NULL si no hay) │
 └───────────────────────────┬───────────────────────────┘
                             │
                             ▼
      ✅ FILA DISPONIBLE EN logitrack.v_seguimiento_envios


Alias:
e  = envios
c  = clientes
ts = tipos_servicio
p  = paquetes
*/

CREATE OR REPLACE VIEW logitrack.v_seguimiento_envios AS
SELECT e.codigo_seguimiento,
       c.nombre AS cliente,
       ts.nombre AS servicio,
       e.destinatario_nombre,
       e.destinatario_direccion,
       e.destinatario_ciudad,
       e.estado,
       e.fecha_registro,
       e.fecha_entrega,
       COUNT(p.paquete_id) AS total_bultos,
       SUM(p.peso_kg) AS peso_total_kg
FROM logitrack.envios e
JOIN logitrack.clientes c ON c.cliente_id = e.cliente_id
JOIN logitrack.tipos_servicio ts ON ts.tipo_servicio_id = e.tipo_servicio_id
LEFT JOIN logitrack.paquetes p ON p.envio_id = e.envio_id
GROUP BY e.envio_id, c.nombre, ts.nombre;

-- Uso:
-- SELECT * FROM logitrack.v_seguimiento_envios WHERE codigo_seguimiento = '08905A00008';


/*
V02. Hoja de ruta del repartidor
Necesidad: el repartidor ve los envios de su ruta en orden de entrega, sin acceder
a clientes ni importes.

          [ Tabla eje: logitrack.rutas (r) ]
                          │
                          ▼
 ┌───────────────────────────────────────────────────┐
 │ JOIN repartidores (rp)  &  JOIN vehiculos (v)     │
 │ Añade nombre completo del conductor ('||') y la   │
 │ matrícula del vehículo asignado a esa ruta        │
 └────────────────────────┬──────────────────────────┘
                          │
                          ▼
 ┌───────────────────────────────────────────────────┐
 │ JOIN ruta_envios (re)                             │
 │ Multiplica cada ruta por sus paradas asignadas    │
 │ y trae el número de secuencia (re.orden_entrega)  │
 └────────────────────────┬──────────────────────────┘
                          │
                          ▼
 ┌───────────────────────────────────────────────────┐
 │ JOIN envios (e)                                   │
 │ Proyecta SOLO datos operativos de entrega         │
 │ (Omite e.cliente_id y e.importe por seguridad)    │
 └────────────────────────┬──────────────────────────┘
                          │
                          ▼
       ✅ FILAS DISPONIBLES EN logitrack.v_hoja_ruta

Alias:
r  = rutas
rp = repartidores
v  = vehiculos
re = ruta_envios
e  = envios
*/

CREATE OR REPLACE VIEW logitrack.v_hoja_ruta AS
SELECT r.ruta_id,
       r.fecha,
       rp.nombre || ' ' || rp.apellidos AS repartidor,
       v.matricula,
       re.orden_entrega,
       e.codigo_seguimiento,
       e.destinatario_nombre,
       e.destinatario_telefono,
       e.destinatario_direccion,
       e.destinatario_ciudad,
       e.estado
FROM logitrack.rutas r
JOIN logitrack.repartidores rp ON rp.repartidor_id = r.repartidor_id
JOIN logitrack.vehiculos v ON v.vehiculo_id = r.vehiculo_id
JOIN logitrack.ruta_envios re ON re.ruta_id = r.ruta_id
JOIN logitrack.envios e ON e.envio_id = re.envio_id;

-- Uso:
-- SELECT * FROM logitrack.v_hoja_ruta WHERE ruta_id = 8 ORDER BY orden_entrega;

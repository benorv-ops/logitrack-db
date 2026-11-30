-- =========================================================
-- PROGRAMACION EN LA BASE DE DATOS
-- PROYECTO: LogiTrack-DB (apartado 8)
-- =========================================================

-- Requisito: haber ejecutado antes 04_operaciones.sql.
-- Se ejecuta como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Se puede repetir (CREATE OR REPLACE) SOLO antes de ejecutar
-- 06_seguridad.sql. Despues no: CREATE OR REPLACE quitaria el
-- SECURITY DEFINER que el 06 pone a trg_registrar_historial y a
-- registrar_envio, y devolveria importar_puntos_recorrido a esta
-- version (el 12 la mejora). No daria error, pero dejaria de funcionar.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 05_programacion.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 05_programacion.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db (forma usada en este proyecto, apartado 8):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 05_programacion.sql
--
-- Despues del script se importan los puntos de las rutas 8 y 9
-- (prueba P6, con staging ya cargado con \copy, apartado 13.2).

-- El script esta guardado en UTF-8 y tiene acentos y simbolos en
-- los comentarios. En Windows, psql usa por defecto WIN1252 y daria
-- error de codificacion al enviarlos al servidor.
SET client_encoding = 'UTF8';


-- =========================================================
-- FUNCIONES DE UTILIDAD
-- =========================================================
-- Se detiene en el primer error.
\set ON_ERROR_STOP on

/*
R5. generar_codigo_seguimiento()
Necesidad: cada envio nuevo recibe un codigo unico con el formato 08905A00027
(codigo postal del local + serie A + contador de 5 digitos).

No se marca STABLE: nextval devuelve un valor distinto en cada llamada.

[ INICIO: Ejecutas SELECT setval('logitrack.seq_codigo_seguimiento', (MAX = 26, +1 = 27), false) ]
                                  │
                                  ▼
           ┌─────────────────────────────────────────────┐
           │ Estado inicial en memoria de la secuencia:  │
           │     last_value = 27  |  is_called = false   │
           └─────────────────────────────────────────────┘
                                  │
                                  ▼
				Se llama a generar_codigo_seguimiento():				  
               [ Llega un INSERT: pide nextval() ] ◄──────────┐
                                  │                             
                                  ▼                           │
                         /-----------------\                   │
                        /   ¿is_called es   \                  │
                        \      false?       /                  │
                         \-----------------/                   │
                          /               \                    │
                  SÍ (1er envío)     NO (2do envío en adelante)│
                        /                   \                  │
                       ▼                   ▼                  │
       ┌──────────────────────────┐   ┌──────────────────────┐ │
       │ 1. No suma nada          │   │ 1. Suma +1 al valor  │ │
       │ 2. Entrega last_value    │   │    (27 + 1 = 28)     │ │
       │    (Entrega el 27)       │   │ 2. Actualiza estado: │ │
       │ 3. Cambia bandera:       │   │    last_value = 28   │ │
       │    is_called = true      │   │    is_called = true  │ │
       └──────────────────────────┘   └──────────────────────┘ │
                       │                      │                │
                       ▼                     ▼      
					   │                      │
lpad(27, 5, ‘0’) → 00027 → ‘08905A’ || ‘00027’ 
lpad(28, 5, ‘0’) → 00028 → ‘08905A’ || ‘00028’       
		               │                       │
		   [ Guarda: 08905A00027 ]  [ Guarda: 08905A00028 ]    │
                       │                     │                 │
                       └──────────┬──────────┘                 │
                                  │                            │
                                  ▼                            │
                      [ ¿Hay otro INSERT? ] ──── SÍ ───────────┘
                                  │
                                 NO
                                  ▼
                              [ FIN ]


*/

CREATE SEQUENCE IF NOT EXISTS logitrack.seq_codigo_seguimiento;

SELECT setval('logitrack.seq_codigo_seguimiento',
              COALESCE((SELECT MAX(RIGHT(codigo_seguimiento, 5)::INTEGER) FROM logitrack.envios), 0) + 1,
              false);

CREATE OR REPLACE FUNCTION logitrack.generar_codigo_seguimiento()
RETURNS VARCHAR
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN '08905A' || lpad(nextval('logitrack.seq_codigo_seguimiento')::TEXT, 5, '0');
END;
$$;


/*
R1. calcular_importe(p_tipo_servicio_id, p_peso_kg)
Necesidad: obtener el precio de un envio segun su servicio y su peso (RN12).

 [ Tabla: logitrack.tarifas ]
                 │
                 ▼
 ¿tipo_servicio_id = p_tipo_servicio_id? ── (No) ──► ❌ Descartada
                 │
                (Sí)
                 ▼
 ¿p_peso_kg > peso_desde_kg
  y p_peso_kg <= peso_hasta_kg? ── (No) ──► ❌ Otro tramo
                 │
                (Sí)
                 ▼
        ✅ Devuelve el precio del tramo
           (NULL si ningun tramo cubre el peso)

STABLE: solo lee datos; con los mismos parametros devuelve
lo mismo dentro de una consulta.
*/

CREATE OR REPLACE FUNCTION logitrack.calcular_importe(
    p_tipo_servicio_id INTEGER,
    p_peso_kg NUMERIC
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT precio
    FROM logitrack.tarifas
    WHERE tipo_servicio_id = p_tipo_servicio_id
      AND p_peso_kg > peso_desde_kg
      AND p_peso_kg <= peso_hasta_kg;
$$;


-- =========================================================
-- TRIGGERS DE NEGOCIO
-- =========================================================

/*
T1. validar_transicion_estado
Necesidad: un envio solo cambia de estado segun las transiciones permitidas (RN02).
Esta función crea una máquina de estados finitos para un trigger de PostgreSQL que impide
cambiar el estado de un envío si no sigue el flujo lógico permitido en tu negocio.
Si alguien intenta saltar pasos (por ejemplo, pasar un envío directamente de 'registrado' a 'entregado')
o cambiar el estado de un envío que ya finalizó ('entregado' o 'devuelto'), la función bloquea la actualización y lanza un error.

[ INICIO: UPDATE en logitrack.envios -> Ejecuta trigger trg_validar_transicion_estado() ]
                                           │
                                           ▼
                            /-----------------------------\
                           /  ¿OLD.estado IS DISTINCT FROM \
                           \          NEW.estado?          /
                            \-----------------------------/
                             /                           \
                NO (El estado no cambió)          SÍ (El estado cambió)
                           /                               \
                          ▼                                 ▼
          ┌───────────────────────────────┐  /-----------------------------\
          │ No hace ninguna validación    │ / ¿Cumple alguna transición   \
          │ de estado.                    │ \     permitida (RN02)?       /
          └───────────────────────────────┘  \-----------------------------/
                          │                   /                           \
                          │         NO (Transición inválida)      SÍ (Transición válida)
                          │                 /                               \
                          │                ▼                                 ▼
                          │ ┌───────────────────────────────┐ ┌───────────────────────────────┐
                          │ │ Ejecuta RAISE EXCEPTION:      │ │ Permite el cambio de estado:  │
                          │ │ 'Transicion de estado no      │ │ - registrado -> en_reparto    │
                          │ │  permitida en el envio...'    │ │ - en_reparto -> entregado /   │
                          │ └───────────────────────────────┘ │                 incidencia    │
                          │                │                  │ - incidencia -> en_reparto /  │
                          │                ▼                  │                 devuelto      │
                          │ ┌───────────────────────────────┐ └───────────────────────────────┘
                          │ │ ABORTA EL UPDATE              │                 │
                          │ │ (Hace ROLLBACK automático)    │                 │
                          │ └───────────────────────────────┘                 │
                          │                │                                  │
                          │                ▼                                  │
                          │       [ FIN CON ERROR ]                           │
                          │                                                   │
                          └─────────────────────────┬─────────────────────────┘
                                                    │
                                                    ▼
                                        ┌───────────────────────┐
                                        │      RETURN NEW       │
                                        └───────────────────────┘
                                                    │
                                                    ▼
                                    [ FIN EXITOSO: Guarda cambios ]

*/

CREATE OR REPLACE FUNCTION logitrack.trg_validar_transicion_estado()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.estado IS DISTINCT FROM NEW.estado THEN

        IF NOT (   (OLD.estado = 'registrado' AND NEW.estado = 'en_reparto')
                OR (OLD.estado = 'en_reparto' AND NEW.estado IN ('entregado', 'incidencia'))
                OR (OLD.estado = 'incidencia' AND NEW.estado IN ('en_reparto', 'devuelto'))) THEN
            RAISE EXCEPTION 'Transicion de estado no permitida en el envio %: % -> %',
                NEW.codigo_seguimiento, OLD.estado, NEW.estado;
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER validar_transicion_estado
BEFORE UPDATE OF estado ON logitrack.envios
FOR EACH ROW EXECUTE FUNCTION logitrack.trg_validar_transicion_estado();


/*
T2. registrar_historial
Necesidad: cada cambio de estado, incluido el inicial, queda en el historial
automaticamente (RN11).

[ INICIO: Se ejecuta INSERT o UPDATE en logitrack.envios ]
                           │
                           ▼
            /-----------------------------\
           / ¿Es INSERT o es un UPDATE que \
           \  toca la columna "estado"?    /  <-- Filtro de: AFTER INSERT OR UPDATE OF estado
            \-----------------------------/
             /                           \
    NO (Ej: UPDATE importe)          SÍ (Dispara el trigger)
           /                               \
          ▼                               ▼
┌───────────────────────┐   [ Ejecuta trg_registrar_historial() ]
│ El trigger NO se      │                   │
│ dispara.              │                   ▼
└───────────────────────┘    /-----------------------------\
          │                 /  ¿Qué operación se ejecutó?   \
          │                 \          (TG_OP)              /
          │                  \-----------------------------/
          │                   /                           \
          │       TG_OP = 'INSERT'                   TG_OP = 'UPDATE'
          │                 /                               \
          │                ▼                               ▼
          │┌───────────────────────────────┐  /-----------------------------\
          ││ Es un envío recién creado.    │ / ¿OLD.estado IS DISTINCT FROM \
          ││ No existe estado anterior.    │ \         NEW.estado?          /
          │└───────────────────────────────┘  \-----------------------------/
          │                │                   /                           \
          │                │        NO (Mismo valor)              SÍ (Valor distinto)
          │                │                 /                               \
          │                │                ▼                               ▼
          │                │┌───────────────────────────────┐ ┌───────────────────────────────┐
          │                ││ No inserta nada en el         │ │ INSERT en historial_estados:  │
          │                ││ historial (evita duplicar     │ │ - envio_id: NEW.envio_id      │
          │                ││ el mismo estado).             │ │ - estado_anterior: OLD.estado │
          │                │└───────────────────────────────┘ │ - estado_nuevo: NEW.estado    │
          │               ▼                │                 └───────────────────────────────┘
          │┌───────────────────────────────┐│                                 │
          ││ INSERT en historial_estados:  ││                                 │
          ││ - envio_id: NEW.envio_id      ││                                 │
          ││ - estado_anterior: NULL       ││                                 │
          ││ - estado_nuevo: NEW.estado    ││                                 │
          │└───────────────────────────────┘│                                 │
          │                │                │                                 │
          │                └────────────────┴────────────────┬────────────────┘
          │                                                  │
          │                                                  ▼
          │                                      ┌───────────────────────┐
          │                                      │      RETURN NEW       │
          │                                      └───────────────────────┘
          │                                                  │
          └────────────────────────┬─────────────────────────┘
                                   │
                                   ▼
                          [ FIN DE OPERACIÓN ]

Desde que existe este trigger, el historial no se inserta a mano.
*/

CREATE OR REPLACE FUNCTION logitrack.trg_registrar_historial()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN

        INSERT INTO logitrack.historial_estados (envio_id, estado_anterior, estado_nuevo)
        VALUES (NEW.envio_id, NULL, NEW.estado);

    ELSIF OLD.estado IS DISTINCT FROM NEW.estado THEN

        INSERT INTO logitrack.historial_estados (envio_id, estado_anterior, estado_nuevo)
        VALUES (NEW.envio_id, OLD.estado, NEW.estado);

    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER registrar_historial
AFTER INSERT OR UPDATE OF estado ON logitrack.envios
FOR EACH ROW EXECUTE FUNCTION logitrack.trg_registrar_historial();


/*
T3. validar_ruta_activos
Necesidad: solo se asignan a rutas repartidores y vehiculos activos (RN07).

 [ INICIO: Se ejecuta INSERT o UPDATE en logitrack.rutas ]
                           │
                           ▼
            /-----------------------------\
           / ¿Es INSERT o es un UPDATE que \
           \  toca repartidor o vehiculo?  /  <-- Filtro de: BEFORE INSERT OR UPDATE OF
            \-----------------------------/      repartidor_id, vehiculo_id
             /                           \
    NO (Ej: UPDATE fecha)         SÍ (Dispara el trigger)
           /                               \
          ▼                                 ▼
┌───────────────────────┐   [ Ejecuta trg_validar_ruta_activos() ]
│ El trigger NO se      │                   │
│ dispara.              │                   ▼
└───────────────────────┘   ┌───────────────────────────────┐
          │                 │ 1. Consulta estado del        │
          │                 │    repartidor en tabla:       │
          │                 │    SELECT activo INTO          │
          │                 │    v_repartidor_activo        │
          │                 └───────────────────────────────┘
          │                                 │
          │                                 ▼
          │                  /-----------------------------\
          │                 / ¿v_repartidor_activo = false? \
          │                 \-------------------------------/
          │                  /                             \
          │                SÍ                              NO (Es true o NULL)
          │                /                                 \
          │               ▼                                   ▼
          │ ┌───────────────────────────┐     ┌───────────────────────────────┐
          │ │ RAISE EXCEPTION:          │     │ 2. Consulta estado del        │
          │ │ 'El repartidor X no esta  │     │    vehículo en tabla:         │
          │ │  activo' -> ABORTA TODO   │     │    SELECT activo INTO         │
          │ └───────────────────────────┘     │    v_vehiculo_activo          │
          │               │                   └───────────────────────────────┘
          │               ▼                                   │
          │      [ FIN CON ERROR ]                            ▼
          │                                    /-----------------------------\
          │                                   /  ¿v_vehiculo_activo = false?  \
          │                                   \-------------------------------/
          │                                    /                             \
          │                                  SÍ                              NO (Es true o NULL)
          │                                  /                                 \
          │                                 ▼                                   ▼
          │                   ┌───────────────────────────┐         ┌───────────────────────┐
          │                   │ RAISE EXCEPTION:          │         │      RETURN NEW       │
          │                   │ 'El vehiculo Y no esta    │         └───────────────────────┘
          │                   │  activo' -> ABORTA TODO   │                     │
          │                   └───────────────────────────┘                     │
          │                                 │                                   │
          │                                 ▼                                   │
          │                        [ FIN CON ERROR ]                            │
          │                                                                     │
          └─────────────────────────────────┬───────────────────────────────────┘
                                            │
                                            ▼
                             [ FIN EXITOSO: Guarda la ruta ]


Solo salta si cambian el repartidor o el vehiculo: cambiar el estado de una
ruta antigua no falla aunque su repartidor se haya dado de baja despues.
La existencia ya la garantizan las claves foraneas.
*/

CREATE OR REPLACE FUNCTION logitrack.trg_validar_ruta_activos()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_repartidor_activo BOOLEAN;
    v_vehiculo_activo BOOLEAN;
BEGIN
    SELECT activo INTO v_repartidor_activo
    FROM logitrack.repartidores
    WHERE repartidor_id = NEW.repartidor_id;

    IF v_repartidor_activo = false THEN
        RAISE EXCEPTION 'El repartidor % no esta activo', NEW.repartidor_id;
    END IF;

    SELECT activo INTO v_vehiculo_activo
    FROM logitrack.vehiculos
    WHERE vehiculo_id = NEW.vehiculo_id;

    IF v_vehiculo_activo = false THEN
        RAISE EXCEPTION 'El vehiculo % no esta activo', NEW.vehiculo_id;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER validar_ruta_activos
BEFORE INSERT OR UPDATE OF repartidor_id, vehiculo_id ON logitrack.rutas
FOR EACH ROW EXECUTE FUNCTION logitrack.trg_validar_ruta_activos();


-- =========================================================
-- PROCEDIMIENTOS
-- =========================================================

/*
R2. registrar_envio(...)
Necesidad: la oficina da de alta un envio con su bulto en una sola operacion,
sin escribir el codigo ni el importe a mano (RN01, RN12).

[ INICIO: CALL logitrack.registrar_envio(nif, servicio, datos_destinatario, peso, ...) ]
                                           │
                                           ▼
                         ┌───────────────────────────────────┐
                         │ 1. Busca cliente activo           │
                         │    WHERE nif = upper(btrim(nif))  │
                         │      AND activo = true            │
                         └───────────────────────────────────┘
                                           │
                                           ▼
                            /-----------------------------\
                           /    ¿v_cliente_id IS NULL?     \
                           \  (No existe o está inactivo)  /
                            \-----------------------------/
                             /                           \
                           SÍ                            NO (Cliente válido)
                           /                               \
                          ▼                                 ▼
          ┌───────────────────────────────┐ ┌───────────────────────────────────┐
          │ RAISE EXCEPTION:              │ │ 2. Busca servicio activo          │
          │ 'No existe un cliente activo  │ │    WHERE codigo = upper(btrim())  │
          │  con NIF ...' -> ABORTA TODO  │ │      AND activo = true            │
          └───────────────────────────────┘ └───────────────────────────────────┘
                          │                                 │
                          ▼                                 ▼
                 [ FIN CON ERROR ]           /-----------------------------\
                                            /  ¿v_tipo_servicio_id IS NULL? \
                                            \ (No existe o está inactivo)   /
                                             \-----------------------------/
                                              /                           \
                                            SÍ                            NO (Servicio válido)
                                            /                               \
                                           ▼                                 ▼
                           ┌───────────────────────────────┐ ┌───────────────────────────────────┐
                           │ RAISE EXCEPTION:              │ │ 3. Calcula importe automático:  │
                           │ 'No existe un servicio activo │ │    v_importe := calcular_importe( │
                           │  con codigo ...' -> ABORTA    │ │    v_tipo_servicio_id, p_peso_kg) │
                           └───────────────────────────────┘ └───────────────────────────────────┘
                                           │                                 │
                                           ▼                                 ▼
                                  [ FIN CON ERROR ]           /-----------------------------\
                                                             /      ¿v_importe IS NULL?      \
                                                             \ (Peso fuera de rango/tarifa)  /
                                                              \-----------------------------/
                                                               /                           \
                                                             SÍ                            NO (Tarifa encontrada)
                                                             /                               \
                                                            ▼                                 ▼
                                            ┌───────────────────────────────┐ ┌───────────────────────────────────┐
                                            │ RAISE EXCEPTION:              │ │ 4. Genera código único:         │
                                            │ 'No hay tarifa para X kg en   │ │    v_codigo := generar_codigo_    │
                                            │  el servicio...' -> ABORTA    │ │    seguimiento()                  │
                                            └───────────────────────────────┘ └───────────────────────────────────┘
                                                            │                                 │
                                                            ▼                                 ▼
                                                   [ FIN CON ERROR ]          ┌───────────────────────────────────┐
                                                                              │ 5. INSERT en logitrack.envios     │
                                                                              │    (Dispara Trigger T2 historial) │
                                                                              │    RETURNING envio_id             │
                                                                              │    INTO v_envio_id                │
                                                                              └───────────────────────────────────┘
                                                                                              │
                                                                                              ▼
                                                                              ┌───────────────────────────────────┐
                                                                              │ 6. INSERT en logitrack.paquetes   │
                                                                              │    (envio_id = v_envio_id,        │
                                                                              │     numero_bulto = 1, peso...)    │
                                                                              └───────────────────────────────────┘
                                                                                              │
                                                                                              ▼
                                                                              ┌───────────────────────────────────┐
                                                                              │ 7. RAISE NOTICE:                  │
                                                                              │    'Envio X registrado con un     │
                                                                              │     importe de Y euros'           │
                                                                              └───────────────────────────────────┘
                                                                                              │
                                                                                              ▼
                                                                             [ FIN EXITOSO: COMMIT AUTOMÁTICO ]



Si algo falla, CALL deshace todo: no queda un envio sin bulto.
Un envio con varios bultos queda como mejora futura.
*/

CREATE OR REPLACE PROCEDURE logitrack.registrar_envio(
    p_nif_cliente VARCHAR,
    p_codigo_servicio VARCHAR,
    p_destinatario_nombre VARCHAR,
    p_destinatario_telefono VARCHAR,
    p_destinatario_direccion VARCHAR,
    p_destinatario_codigo_postal VARCHAR,
    p_destinatario_ciudad VARCHAR,
    p_peso_kg NUMERIC,
    p_descripcion VARCHAR DEFAULT NULL,
    p_fragil BOOLEAN DEFAULT false
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cliente_id INTEGER;
    v_tipo_servicio_id INTEGER;
    v_importe NUMERIC;
    v_codigo VARCHAR;
    v_envio_id INTEGER;
BEGIN
    SELECT cliente_id INTO v_cliente_id
    FROM logitrack.clientes
    WHERE nif = upper(btrim(p_nif_cliente))
      AND activo = true;

    IF v_cliente_id IS NULL THEN
        RAISE EXCEPTION 'No existe un cliente activo con NIF %', p_nif_cliente;
    END IF;

    SELECT tipo_servicio_id INTO v_tipo_servicio_id
    FROM logitrack.tipos_servicio
    WHERE codigo = upper(btrim(p_codigo_servicio))
      AND activo = true;

    IF v_tipo_servicio_id IS NULL THEN
        RAISE EXCEPTION 'No existe un servicio activo con codigo %', p_codigo_servicio;
    END IF;

    v_importe := logitrack.calcular_importe(v_tipo_servicio_id, p_peso_kg);

    IF v_importe IS NULL THEN
        RAISE EXCEPTION 'No hay tarifa para % kg en el servicio %', p_peso_kg, p_codigo_servicio;
    END IF;

    v_codigo := logitrack.generar_codigo_seguimiento();

    INSERT INTO logitrack.envios
        (codigo_seguimiento, cliente_id, tipo_servicio_id, destinatario_nombre,
         destinatario_telefono, destinatario_direccion, destinatario_codigo_postal,
         destinatario_ciudad, importe)
    VALUES
        (v_codigo, v_cliente_id, v_tipo_servicio_id, p_destinatario_nombre,
         p_destinatario_telefono, p_destinatario_direccion, p_destinatario_codigo_postal,
         p_destinatario_ciudad, v_importe)
    RETURNING envio_id INTO v_envio_id;

    INSERT INTO logitrack.paquetes (envio_id, numero_bulto, descripcion, peso_kg, fragil)
    VALUES (v_envio_id, 1, p_descripcion, p_peso_kg, p_fragil);

    RAISE NOTICE 'Envio % registrado con un importe de % euros', v_codigo, v_importe;
END;
$$;


/*
R3. importar_puntos_recorrido(p_ruta_id)
Necesidad: pasar los puntos de una ruta desde la tabla staging (texto, tal como
llegan del CSV) a puntos_recorrido, comprobando antes que son validos.
El proceso completo de importacion se documenta en el apartado 13.

[ INICIO: CALL logitrack.importar_puntos_recorrido(p_ruta_id) ]
                                  │
                                  ▼
                   /-----------------------------\
                  / ¿Existe la ruta p_ruta_id en  \
                  \        logitrack.rutas?       /
                   \-----------------------------/
                    /                           \
                  NO                            SÍ (La ruta existe)
                  /                               \
                 ▼                                 ▼
 ┌───────────────────────────────┐ ┌───────────────────────────────────┐
 │ RAISE EXCEPTION:              │ │ 1. Cuenta puntos ya cargados en   │
 │ 'No existe la ruta X'         │ │    puntos_recorrido (v_existentes)│
 └───────────────────────────────┘ └───────────────────────────────────┘
                 │                                 │
                 ▼                                 ▼
        [ FIN CON ERROR ]           /-----------------------------\
                                   /     ¿v_existentes > 0?        \
                                   \ (Evita duplicar la carga)     /
                                    \-----------------------------/
                                     /                           \
                                   SÍ                            NO (Ruta limpia)
                                   /                               \
                                  ▼                                 ▼
                  ┌───────────────────────────────┐ ┌───────────────────────────────────┐
                  │ RAISE EXCEPTION:              │ │ 2. Cuenta filas disponibles en    │
                  │ 'La ruta X ya tiene Y puntos  │ │    staging_puntos_recorrido      │
                  │  cargados' -> ABORTA TODO     │ │    (v_total)                      │
                  └───────────────────────────────┘ └───────────────────────────────────┘
                                  │                                 │
                                  ▼                                 ▼
                         [ FIN CON ERROR ]           /-----------------------------\
                                                    /        ¿v_total = 0?          \
                                                    \  (No hay datos en staging)    /
                                                     \-----------------------------/
                                                      /                           \
                                                    SÍ                            NO (Hay datos crudos)
                                                    /                               \
                                                   ▼                                 ▼
                                   ┌───────────────────────────────┐ ┌───────────────────────────────────┐
                                   │ RAISE EXCEPTION:              │ │ 3. Busca filas con formato malo   │
                                   │ 'No hay puntos de la ruta X   │ │    usando Expresiones Regulares   │
                                   │  en staging' -> ABORTA TODO   │ │    (!~) -> guarda en v_errores    │
                                   └───────────────────────────────┘ └───────────────────────────────────┘
                                                   │                                 │
                                                   ▼                                 ▼
                                          [ FIN CON ERROR ]           /-----------------------------\
                                                                     /        ¿v_errores > 0?        \
                                                                     \ (Algún dato no es numérico)   /
                                                                      \-----------------------------/
                                                                       /                           \
                                                                     SÍ                            NO (Todo válido)
                                                                     /                               \
                                                                    ▼                                 ▼
                                                    ┌───────────────────────────────┐ ┌───────────────────────────────────┐
                                                    │ RAISE EXCEPTION:              │ │ 4. Limpia espacios (btrim),       │
                                                    │ 'La ruta X tiene Y filas con  │ │    convierte tipos (::INTEGER,    │
                                                    │  formato incorrecto...'       │ │    ::NUMERIC) e INSERTA en        │
                                                    └───────────────────────────────┘ │    logitrack.puntos_recorrido    │
                                                                    │                 └───────────────────────────────────┘
                                                                    ▼                                 │
                                                           [ FIN CON ERROR ]                          ▼
                                                                                      ┌───────────────────────────────────┐
                                                                                      │ RAISE NOTICE:                     │
                                                                                      │ 'Ruta X: Y puntos importados'     │
                                                                                      └───────────────────────────────────┘
                                                                                                      │
                                                                                                      ▼
                                                                                     [ FIN EXITOSO: COMMIT AUTOMÁTICO ]


El operador ~ compara un texto con una expresion regular:
'^[0-9]+$' = solo digitos de principio a fin.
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

    SELECT COUNT(*) INTO v_errores
    FROM logitrack.staging_puntos_recorrido
    WHERE btrim(ruta_id) = p_ruta_id::TEXT
      AND (   btrim(numero_punto_recorrido) !~ '^[0-9]+$'
           OR btrim(latitud) !~ '^-?[0-9]+(\.[0-9]+)?$'
           OR btrim(longitud) !~ '^-?[0-9]+(\.[0-9]+)?$');

    IF v_errores > 0 THEN
        RAISE EXCEPTION 'La ruta % tiene % filas con formato incorrecto en staging', p_ruta_id, v_errores;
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


-- =========================================================
-- SIMULACION GPS
-- =========================================================

/*
R4. avanzar_simulacion()
Necesidad: simular el GPS de las motos. Cada llamada (cada 15 s con el
temporizador del servidor, o a mano) registra el siguiente punto de cada ruta en curso.
[ INICIO: SELECT logitrack.avanzar_simulacion() (Ejecutado cada 15s o manual) ]
                                       │
                                       ▼
                     ┌───────────────────────────────────┐
                     │ 1. Filtra rutas activas:          │
                     │    JOIN con logitrack.rutas       │
                     │    WHERE r.estado_ruta = 'en_curso'│
                     └───────────────────────────────────┘
                                       │
                                       ▼
                        /-----------------------------\
                       / ¿Existen rutas en estado      \
                       \         'en_curso'?           /
                        \-----------------------------/
                         /                           \
               NO (Ninguna activa)             SÍ (Hay rutas activas)
                       /                               \
                      ▼                               ▼
      ┌───────────────────────────────┐ ┌───────────────────────────────────┐
      │ No selecciona ninguna fila.   │ │ 2. Por cada ruta en curso, calcula│
      │ No inserta nada en            │ │    el siguiente punto pendiente:  │
      │ posiciones_gps.               │ │    siguiente_punto =              │
      └───────────────────────────────┘ │    COUNT(*) en posiciones_gps + 1 │
                      │                 └───────────────────────────────────┘
                      │                                 │
                      │                                 ▼
                      │                  /-----------------------------\
                      │                 / ¿Existe ese numero_punto en   \
                      │                 \   puntos_recorrido?           /
                      │                  \-----------------------------/
                      │                   /                           \
                      │         NO (Ya llegó al final)         SÍ (Queda recorrido)
                      │                 /                               \
                      │                ▼                               ▼
                      │ ┌───────────────────────────────┐ ┌───────────────────────────────────┐
                      │ │ Ignora esta ruta (ya no tiene │ │ 3. Toma latitud y longitud de ese │
                      │ │ más puntos planificados por   │ │    punto y genera velocidad       │
                      │ │ recorrer).                    │ │    aleatoria (10.0 a 40.0 km/h)   │
                      │ └───────────────────────────────┘ └───────────────────────────────────┘
                      │                │                                 │
                      │                │                                 ▼
                      │                │                  ┌───────────────────────────────────┐
                      │                │                  │ 4. INSERT masivo en               │
                      │                │                  │    logitrack.posiciones_gps       │
                      │                │                  └───────────────────────────────────┘
                      │                │                                 │
                      └────────────────┴────────────────┬────────────────┘
                                                        │
                                                        ▼
                                      ┌───────────────────────────────────┐
                                      │ 5. GET DIAGNOSTICS v_insertadas   │
                                      │    = ROW_COUNT (Cuenta cuántas    │
                                      │    motos registraron posición)    │
                                      └───────────────────────────────────┘
                                                        │
                                                        ▼
                                         [ RETURN v_insertadas (INTEGER) ]

    (0 = ninguna ruta en curso o todas han llegado al final)
*/

CREATE OR REPLACE FUNCTION logitrack.avanzar_simulacion()
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_insertadas INTEGER;
BEGIN
    INSERT INTO logitrack.posiciones_gps (ruta_id, latitud, longitud, velocidad_kmh)
    SELECT pr.ruta_id,
           pr.latitud,
           pr.longitud,
           round((10 + random() * 30)::NUMERIC, 1)
    FROM logitrack.puntos_recorrido pr
    JOIN logitrack.rutas r ON r.ruta_id = pr.ruta_id
    WHERE r.estado_ruta = 'en_curso'
      AND pr.numero_punto_recorrido = (SELECT COUNT(*) + 1
                                       FROM logitrack.posiciones_gps pg
                                       WHERE pg.ruta_id = pr.ruta_id);

    GET DIAGNOSTICS v_insertadas = ROW_COUNT;

    RETURN v_insertadas;
END;
$$;


-- =========================================================
-- PRUEBAS (apartado 8.6)
-- Se ejecutan a mano, una a una, despues del script.
-- =========================================================

-- P1. Alta con el procedimiento (cliente 20, sin envios):
-- CALL logitrack.registrar_envio('46781234Q', 'EST', 'Marta Vila', '612000114',
--      'Carrer de Laureano Miro 120', '08950', 'Esplugues de Llobregat', 3.40, 'Libros');
-- NOTICE: Envio 08905A00027 registrado con un importe de 5.90 euros
-- SELECT * FROM logitrack.v_seguimiento_envios WHERE codigo_seguimiento = '08905A00027';
-- SELECT * FROM logitrack.historial_estados WHERE envio_id =
--      (SELECT envio_id FROM logitrack.envios WHERE codigo_seguimiento = '08905A00027');

-- P2. Procedimiento con un cliente inexistente (debe fallar):
-- CALL logitrack.registrar_envio('00000000T', 'EST', 'Prueba', NULL,
--      'Calle Prueba 1', '08905', 'Hospitalet de Llobregat', 1.00);
-- ERROR: No existe un cliente activo con NIF 00000000T

-- P3. Transicion permitida (registrado -> en_reparto) y su historial automatico:
-- UPDATE logitrack.envios SET estado = 'en_reparto' WHERE codigo_seguimiento = '08905A00027';
-- SELECT estado_anterior, estado_nuevo, fecha_hora FROM logitrack.historial_estados
-- WHERE envio_id = (SELECT envio_id FROM logitrack.envios WHERE codigo_seguimiento = '08905A00027')
-- ORDER BY fecha_hora;

-- P4. Transicion no permitida (entregado -> en_reparto, debe fallar):
-- UPDATE logitrack.envios SET estado = 'en_reparto' WHERE codigo_seguimiento = '08905A00001';
-- ERROR: Transicion de estado no permitida en el envio 08905A00001: entregado -> en_reparto

-- P5. Ruta con un repartidor inactivo (repartidor 6, debe fallar):
-- INSERT INTO logitrack.rutas (fecha, repartidor_id, vehiculo_id) VALUES ('2026-11-20', 6, 1);
-- ERROR: El repartidor 6 no esta activo

-- P6. Importacion de puntos (staging cargado con \copy, apartado 13):
-- CALL logitrack.importar_puntos_recorrido(8);
-- CALL logitrack.importar_puntos_recorrido(9);
-- NOTICE: Ruta 8: 262 puntos importados / Ruta 9: 93 puntos importados

-- P7. Simulacion GPS (repetir varias veces):
-- SELECT logitrack.avanzar_simulacion();
-- SELECT ruta_id, COUNT(*) AS posiciones, MAX(fecha_hora) AS ultima
-- FROM logitrack.posiciones_gps GROUP BY ruta_id ORDER BY ruta_id;

-- =========================================================
-- AUDITORIA Y TRAZABILIDAD
-- PROYECTO: LogiTrack-DB (apartado 11)
-- =========================================================

-- Requisito: haber ejecutado antes 07_proteccion.sql.
-- Se ejecuta una sola vez, en orden, como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- La auditoria registra desde ese momento: los datos cargados antes
-- no tienen registro. La tabla audi.auditoria_operaciones ya existe
-- (01_tablas.sql).
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts
-- (forma usada en este proyecto, apartado 11):
--   psql -h localhost -U dba -d logitrack_db -f 09_auditoria.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 09_auditoria.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 09_auditoria.sql

-- Se detiene en el primer error
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8. En Windows, psql usa por defecto
-- la codificacion WIN1252 y algunos caracteres de los comentarios
-- (los que van dentro de las funciones) darian error.
SET client_encoding = 'UTF8';

-- Los objetos se crean como rol_propietario (apartado 9)
SET ROLE rol_propietario;


-- =========================================================
-- 1. FUNCION DE AUDITORIA
-- =========================================================

/*
audi.trg_auditar_operacion()
Necesidad: registrar quien cambia que, cuando, y los valores antes y despues.
Una sola funcion para las cinco tablas; cada trigger le pasa el nombre de
su clave primaria como argumento (TG_ARGV[0]).

 INSERT, UPDATE o DELETE (AFTER, una vez por fila)
                 │
                 ▼
           ¿Que TG_OP es?
   ┌─────────────┼──────────────────┐
   ▼             ▼                  ▼
 INSERT        UPDATE             DELETE
   │             │                  │
   │      ¿OLD IS DISTINCT FROM NEW?│
   │        │            │          │
   │       (No)         (Si)        │
   │        ▼            │          │
   │   sin registro      │          │
   ▼                     ▼          ▼
 anteriores: NULL    OLD (jsonb)   OLD (jsonb)
 nuevos: NEW (jsonb) NEW (jsonb)   nuevos: NULL
   │                     │          │
   └──────────┬──────────┴──────────┘
              ▼
 INSERT INTO audi.auditoria_operaciones
   tabla_afectada = TG_TABLE_NAME
   operacion      = TG_OP
   registro_id    = {"envio_id": 22}  (clave segun TG_ARGV[0])
   usuario y fecha_hora = DEFAULT (session_user y now())

Variables que PostgreSQL rellena en un trigger:
TG_OP = operacion, TG_TABLE_NAME = tabla, OLD/NEW = fila antes/despues,
TG_ARGV[0] = primer argumento del CREATE TRIGGER.
to_jsonb(fila) convierte la fila completa en JSON.

SECURITY DEFINER: la funcion se ejecuta con los permisos de rol_propietario.
Ningun usuario tiene INSERT sobre la tabla de auditoria (nadie puede escribir
registros falsos), pero sus cambios quedan registrados igualmente.

 trafico1: UPDATE rutas ──► trigger ──► funcion como rol_propietario ──► INSERT
                                              │
                    usuario = session_user ──► sigue siendo "trafico1"
                    (current_user seria rol_propietario)

El telefono del destinatario solo aparece cifrado (bytea): la columna de
entrada queda en NULL por el trigger cifrar_telefono (apartado 10).
*/

CREATE OR REPLACE FUNCTION audi.trg_auditar_operacion()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = audi, pg_temp
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN

        INSERT INTO audi.auditoria_operaciones
            (tabla_afectada, operacion, registro_id, valores_nuevos)
        VALUES
            (TG_TABLE_NAME, TG_OP,
             jsonb_build_object(TG_ARGV[0], to_jsonb(NEW) -> TG_ARGV[0]),
             to_jsonb(NEW));

        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' THEN

        IF OLD IS DISTINCT FROM NEW THEN
            INSERT INTO audi.auditoria_operaciones
                (tabla_afectada, operacion, registro_id, valores_anteriores, valores_nuevos)
            VALUES
                (TG_TABLE_NAME, TG_OP,
                 jsonb_build_object(TG_ARGV[0], to_jsonb(NEW) -> TG_ARGV[0]),
                 to_jsonb(OLD), to_jsonb(NEW));
        END IF;

        RETURN NEW;

    ELSE

        INSERT INTO audi.auditoria_operaciones
            (tabla_afectada, operacion, registro_id, valores_anteriores)
        VALUES
            (TG_TABLE_NAME, TG_OP,
             jsonb_build_object(TG_ARGV[0], to_jsonb(OLD) -> TG_ARGV[0]),
             to_jsonb(OLD));

        RETURN OLD;

    END IF;
END;
$$;

-- La funcion solo la ejecutan los triggers
REVOKE EXECUTE ON FUNCTION audi.trg_auditar_operacion() FROM PUBLIC;


-- =========================================================
-- 2. TRIGGERS DE AUDITORIA (5 TABLAS)
-- =========================================================

/*
 Tabla        ¿Por que se audita?
 envios       estados, importe, direccion y telefono (cifrado) del destinatario
 rutas        salida, llegada y cierre de las rutas
 incidencias  alta y resolucion de incidencias
 tarifas      un cambio de precio afecta a la facturacion
 clientes     datos personales y fiscales (NIF, direccion)

 No se auditan: historial_estados (ya es trazabilidad), posiciones_gps,
 puntos_recorrido y staging (volumen o importacion), paquetes, ruta_envios,
 repartidores y vehiculos (pocos cambios y poco riesgo).
*/

CREATE OR REPLACE TRIGGER auditar_envios
AFTER INSERT OR UPDATE OR DELETE ON logitrack.envios
FOR EACH ROW EXECUTE FUNCTION audi.trg_auditar_operacion('envio_id');

CREATE OR REPLACE TRIGGER auditar_rutas
AFTER INSERT OR UPDATE OR DELETE ON logitrack.rutas
FOR EACH ROW EXECUTE FUNCTION audi.trg_auditar_operacion('ruta_id');

CREATE OR REPLACE TRIGGER auditar_incidencias
AFTER INSERT OR UPDATE OR DELETE ON logitrack.incidencias
FOR EACH ROW EXECUTE FUNCTION audi.trg_auditar_operacion('incidencia_id');

CREATE OR REPLACE TRIGGER auditar_tarifas
AFTER INSERT OR UPDATE OR DELETE ON logitrack.tarifas
FOR EACH ROW EXECUTE FUNCTION audi.trg_auditar_operacion('tarifa_id');

CREATE OR REPLACE TRIGGER auditar_clientes
AFTER INSERT OR UPDATE OR DELETE ON logitrack.clientes
FOR EACH ROW EXECUTE FUNCTION audi.trg_auditar_operacion('cliente_id');

RESET ROLE;


-- =========================================================
-- PRUEBAS DE TRAZABILIDAD (apartado 11.7)
-- Se ejecutan a mano, conectado como cada usuario:
-- \c logitrack_db usuario   (pide la contrasena)
-- Despues de cada bloque, auditor1 lo comprueba con
-- 10_consultas_auditoria.sql
-- =========================================================

-- atencion1
-- CALL logitrack.registrar_envio('B66123456', 'EST', 'Laia Ferrer', '612000121',
--      'Carrer de Girona 12', '08905', 'Hospitalet de Llobregat', 2.50, 'Libros');       -- INSERT envios
-- UPDATE logitrack.envios SET destinatario_telefono = '612000122'
-- WHERE destinatario_nombre = 'Laia Ferrer';                                             -- UPDATE envios (telefono cifrado)
-- UPDATE logitrack.clientes SET email = 'logistica@tiendanet.es' WHERE cliente_id = 1;    -- UPDATE clientes
-- UPDATE logitrack.clientes SET email = email WHERE cliente_id = 1;                      -- sin cambios: no se registra
-- INSERT INTO audi.auditoria_operaciones (tabla_afectada, operacion, registro_id, valores_nuevos)
-- VALUES ('envios', 'INSERT', '{"envio_id": 1}', '{}');                                  -- denegado

-- trafico1
-- INSERT INTO logitrack.incidencias (envio_id, tipo_incidencia, descripcion)
-- VALUES ((SELECT envio_id FROM logitrack.envios WHERE destinatario_nombre = 'Laia Ferrer'),
--         'direccion_erronea', 'El destinatario avisa de que falta el piso');             -- INSERT incidencias
-- UPDATE logitrack.incidencias SET fecha_resolucion = now()
-- WHERE descripcion = 'El destinatario avisa de que falta el piso';                      -- UPDATE incidencias

-- dba
-- UPDATE logitrack.tarifas SET precio = 7.20 WHERE tarifa_id = 1;                        -- UPDATE tarifas (6.90 -> 7.20)
-- UPDATE logitrack.tarifas SET precio = 6.90 WHERE tarifa_id = 1;                        -- UPDATE tarifas (se deja como estaba)
-- DELETE FROM logitrack.incidencias
-- WHERE descripcion = 'El destinatario avisa de que falta el piso';                      -- DELETE incidencias

-- auditor1
-- \i 10_consultas_auditoria.sql                                                          -- permitido
-- DELETE FROM audi.auditoria_operaciones;                                                -- denegado
-- UPDATE audi.auditoria_operaciones SET usuario = 'otro';                                -- denegado

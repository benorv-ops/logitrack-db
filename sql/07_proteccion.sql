-- =========================================================
-- PROTECCION DE LA INFORMACION: CIFRADO DEL TELEFONO
-- PROYECTO: LogiTrack-DB (apartado 10)
-- =========================================================

-- Requisito: haber ejecutado antes 06_seguridad.sql.
-- Se ejecuta una sola vez, en orden, como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Pide la clave de cifrado por teclado (bloque 2): ninguna clave
-- aparece en este script. La clave se ve en pantalla al escribirla:
-- no capturar ese momento. Guardarla fuera del proyecto: sin ella
-- no se pueden descifrar los telefonos.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts
-- (forma usada en este proyecto, apartado 10.4):
--   psql -h localhost -U dba -d logitrack_db -f 07_proteccion.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 07_proteccion.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db:
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 07_proteccion.sql

-- Se detiene en el primer error: si la clave no es valida, no se
-- crea nada mas y la base de datos no queda a medias.
\set ON_ERROR_STOP on

-- El script esta guardado en UTF-8 y tiene acentos y simbolos en
-- los comentarios. En Windows, psql usa por defecto WIN1252 y daria
-- error de codificacion al enviarlos al servidor.
SET client_encoding = 'UTF8';

-- Los objetos se crean como rol_propietario (apartado 9)
SET ROLE rol_propietario;


-- =========================================================
-- 1. ESQUEMA Y TABLA DE LA CLAVE
-- =========================================================
-- Ningun rol recibe USAGE sobre el esquema seguridad: la clave solo
-- la leen las funciones SECURITY DEFINER de su propietario.

CREATE SCHEMA seguridad;

CREATE TABLE seguridad.claves (
    nombre  VARCHAR(30) PRIMARY KEY,
    valor   TEXT NOT NULL CHECK (length(valor) >= 16)
);


-- =========================================================
-- 2. CLAVE DE CIFRADO (SE INTRODUCE POR TECLADO)
-- =========================================================
-- \prompt guarda lo que se escribe en la variable clave_telefono.
-- Minimo 16 caracteres (CHECK). Guardarla fuera del proyecto: sin
-- ella no se pueden descifrar los telefonos.

\prompt 'Clave de cifrado del telefono (minimo 16 caracteres): ' clave_telefono

INSERT INTO seguridad.claves (nombre, valor)
VALUES ('telefono', :'clave_telefono');

\unset clave_telefono


-- =========================================================
-- 3. COLUMNA CIFRADA
-- =========================================================
-- Se crea admitiendo NULL: los envios existentes aun no tienen
-- el telefono cifrado (se cifra en el bloque 6).

ALTER TABLE logitrack.envios
ADD COLUMN destinatario_telefono_cifrado BYTEA;


-- =========================================================
-- 4. FUNCION DE CIFRADO
-- =========================================================

/*
T. cifrar_telefono
Necesidad: el telefono del destinatario nunca queda guardado en claro.

 INSERT o UPDATE OF destinatario_telefono ON envios (BEFORE)
                 │
                 ▼
 (el dominio dom_telefono ya ha validado el formato:
  un telefono incorrecto se rechaza antes de llegar aqui)
                 │
                 ▼
 ¿NEW.destinatario_telefono IS NOT NULL? ── (No) ──► sin cambios
                 │
                (Sí)
                 ▼
 SELECT valor INTO v_clave FROM seguridad.claves
                 │
 ¿v_clave IS NULL? ── (Sí) ──► ❌ RAISE EXCEPTION
                 │
                (No)
                 ▼
 destinatario_telefono_cifrado := pgp_sym_encrypt(telefono, v_clave)
 destinatario_telefono         := NULL
                 │
                 ▼
          ✅ RETURN NEW (solo se guarda el valor cifrado)

SECURITY DEFINER: se ejecuta con los permisos de rol_propietario,
el unico que puede leer seguridad.claves.
*/

CREATE OR REPLACE FUNCTION logitrack.trg_cifrar_telefono()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = logitrack, pg_temp
AS $$
DECLARE
    v_clave TEXT;
BEGIN
    IF NEW.destinatario_telefono IS NOT NULL THEN

        SELECT valor INTO v_clave
        FROM seguridad.claves
        WHERE nombre = 'telefono';

        IF v_clave IS NULL THEN
            RAISE EXCEPTION 'No hay clave de cifrado del telefono';
        END IF;

        NEW.destinatario_telefono_cifrado := public.pgp_sym_encrypt(NEW.destinatario_telefono, v_clave);
        NEW.destinatario_telefono := NULL;

    END IF;

    RETURN NEW;
END;
$$;


-- =========================================================
-- 5. TRIGGER
-- =========================================================

CREATE OR REPLACE TRIGGER cifrar_telefono
BEFORE INSERT OR UPDATE OF destinatario_telefono ON logitrack.envios
FOR EACH ROW EXECUTE FUNCTION logitrack.trg_cifrar_telefono();


-- =========================================================
-- 6. CIFRAR LOS TELEFONOS EXISTENTES
-- =========================================================
-- Asignar el telefono a si mismo dispara el trigger, que lo cifra
-- y vacia la columna en claro.

UPDATE logitrack.envios
SET destinatario_telefono = destinatario_telefono
WHERE destinatario_telefono IS NOT NULL;


-- =========================================================
-- 7. TELEFONO OBLIGATORIO
-- =========================================================
-- Todos los envios tienen ya el telefono cifrado (diccionario, 5.2).

ALTER TABLE logitrack.envios
ALTER COLUMN destinatario_telefono_cifrado SET NOT NULL;


-- =========================================================
-- 8. FUNCION DE DESCIFRADO
-- =========================================================

/*
F. descifrar_telefono(p_codigo_seguimiento)
Necesidad: el operador de trafico o atencion al cliente obtienen el
telefono de un envio concreto para llamar al destinatario, sin conocer
la clave.

 SELECT logitrack.descifrar_telefono('08905A00016')
                 │
                 ▼
 ¿Tiene EXECUTE? ── (No: direccion, auditoria, simulacion) ──► ❌ permiso denegado
                 │
                (Sí: trafico, atencion)
                 ▼
 SELECT telefono cifrado del envio
                 │
 ¿Existe el envio? ── (No) ──► ❌ RAISE EXCEPTION
                 │
                (Sí)
                 ▼
 SELECT clave (SECURITY DEFINER: el usuario no la ve)
                 │
                 ▼
 ✅ RETURN pgp_sym_decrypt(cifrado, clave)  (un solo telefono)
*/

CREATE OR REPLACE FUNCTION logitrack.descifrar_telefono(
    p_codigo_seguimiento VARCHAR
)
RETURNS VARCHAR
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = logitrack, pg_temp
AS $$
DECLARE
    v_cifrado BYTEA;
    v_clave TEXT;
BEGIN
    SELECT destinatario_telefono_cifrado INTO v_cifrado
    FROM logitrack.envios
    WHERE codigo_seguimiento = upper(btrim(p_codigo_seguimiento));

    IF v_cifrado IS NULL THEN
        RAISE EXCEPTION 'No existe el envio %', p_codigo_seguimiento;
    END IF;

    SELECT valor INTO v_clave
    FROM seguridad.claves
    WHERE nombre = 'telefono';

    RETURN public.pgp_sym_decrypt(v_cifrado, v_clave);
END;
$$;

GRANT EXECUTE ON FUNCTION logitrack.descifrar_telefono(VARCHAR) TO rol_trafico, rol_atencion;


-- =========================================================
-- 9. HOJA DE RUTA SIN TELEFONO
-- =========================================================
-- La columna del telefono en claro ya esta siempre vacia. No se
-- sustituye por la funcion de descifrado: auditor1 puede leer todas
-- las vistas y veria los telefonos. CREATE OR REPLACE VIEW no puede
-- quitar columnas: se borra la vista, se crea y se vuelven a dar
-- sus permisos.

DROP VIEW logitrack.v_hoja_ruta;

CREATE VIEW logitrack.v_hoja_ruta AS
SELECT r.ruta_id,
       r.fecha,
       rp.nombre || ' ' || rp.apellidos AS repartidor,
       v.matricula,
       re.orden_entrega,
       e.codigo_seguimiento,
       e.destinatario_nombre,
       e.destinatario_direccion,
       e.destinatario_ciudad,
       e.estado
FROM logitrack.rutas r
JOIN logitrack.repartidores rp ON rp.repartidor_id = r.repartidor_id
JOIN logitrack.vehiculos v ON v.vehiculo_id = r.vehiculo_id
JOIN logitrack.ruta_envios re ON re.ruta_id = r.ruta_id
JOIN logitrack.envios e ON e.envio_id = re.envio_id;

GRANT SELECT ON logitrack.v_hoja_ruta TO rol_trafico, rol_auditoria;

RESET ROLE;


-- =========================================================
-- PRUEBAS (apartado 10.7)
-- Se ejecutan a mano, conectado como cada usuario.
-- =========================================================

-- dba: el telefono en claro ha desaparecido
-- SELECT codigo_seguimiento, destinatario_telefono, destinatario_telefono_cifrado
-- FROM logitrack.envios ORDER BY envio_id LIMIT 3;

-- dba: la clave no aparece en la definicion de la funcion
-- \sf logitrack.trg_cifrar_telefono

-- dba: el cifrado no es determinista (clave de prueba, no la real)
-- SELECT public.pgp_sym_encrypt('612000101', 'clave_de_prueba_123')
--      = public.pgp_sym_encrypt('612000101', 'clave_de_prueba_123') AS iguales;   -- false

-- trafico1: descifra un telefono (permitido)
-- SELECT logitrack.descifrar_telefono('08905A00016');                            -- 612000106

-- atencion1: corrige un telefono y lo comprueba (permitido)
-- UPDATE logitrack.envios SET destinatario_telefono = '612000199'
-- WHERE codigo_seguimiento = '08905A00022';
-- SELECT logitrack.descifrar_telefono('08905A00022');                            -- 612000199

-- atencion1: telefono con formato incorrecto (lo rechaza el dominio)
-- UPDATE logitrack.envios SET destinatario_telefono = '12345'
-- WHERE codigo_seguimiento = '08905A00022';                                       -- error

-- direccion1: descifrar (denegado)
-- SELECT logitrack.descifrar_telefono('08905A00016');                            -- permiso denegado

-- auditor1: leer la clave o descifrar (denegado)
-- SELECT * FROM seguridad.claves;                                                -- permiso denegado
-- SELECT logitrack.descifrar_telefono('08905A00016');                            -- permiso denegado

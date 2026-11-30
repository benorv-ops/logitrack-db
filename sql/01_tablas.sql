-- =========================================================
-- CREACION DE ESQUEMAS, DOMINIOS Y TABLAS
-- PROYECTO: LogiTrack-DB
-- =========================================================

-- Requisito: haber ejecutado antes 00_crear_bd.sql.
-- Se ejecuta como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Se puede repetir mientras no se hayan ejecutado los scripts
-- 03 en adelante: borra las tablas con CASCADE, y con ellas las
-- vistas, triggers y permisos creados despues. En ese caso,
-- empezar de nuevo desde 00_crear_bd.sql.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 01_tablas.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 01_tablas.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db (forma usada en este proyecto, apartado 6.3):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 01_tablas.sql


-- =========================================================
-- ESQUEMAS, EXTENSION Y SEARCH_PATH
-- =========================================================
-- Se detiene en el primer error.
\set ON_ERROR_STOP on

CREATE SCHEMA IF NOT EXISTS logitrack;
CREATE SCHEMA IF NOT EXISTS audi;

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;

ALTER DATABASE logitrack_db SET search_path = logitrack, public;


-- =========================================================
-- ELIMINACION DE TABLAS
-- =========================================================

DROP TABLE IF EXISTS audi.auditoria_operaciones CASCADE;
DROP TABLE IF EXISTS logitrack.staging_puntos_recorrido CASCADE;
DROP TABLE IF EXISTS logitrack.posiciones_gps CASCADE;
DROP TABLE IF EXISTS logitrack.puntos_recorrido CASCADE;
DROP TABLE IF EXISTS logitrack.incidencias CASCADE;
DROP TABLE IF EXISTS logitrack.ruta_envios CASCADE;
DROP TABLE IF EXISTS logitrack.rutas CASCADE;
DROP TABLE IF EXISTS logitrack.historial_estados CASCADE;
DROP TABLE IF EXISTS logitrack.paquetes CASCADE;
DROP TABLE IF EXISTS logitrack.envios CASCADE;
DROP TABLE IF EXISTS logitrack.vehiculos CASCADE;
DROP TABLE IF EXISTS logitrack.repartidores CASCADE;
DROP TABLE IF EXISTS logitrack.tarifas CASCADE;
DROP TABLE IF EXISTS logitrack.tipos_servicio CASCADE;
DROP TABLE IF EXISTS logitrack.clientes CASCADE;


-- =========================================================
-- ELIMINACION DE DOMINIOS
-- =========================================================

DROP DOMAIN IF EXISTS logitrack.dom_telefono;
DROP DOMAIN IF EXISTS logitrack.dom_email;
DROP DOMAIN IF EXISTS logitrack.dom_dni;
DROP DOMAIN IF EXISTS logitrack.dom_nif;
DROP DOMAIN IF EXISTS logitrack.dom_codigo_postal;
DROP DOMAIN IF EXISTS logitrack.dom_matricula;
DROP DOMAIN IF EXISTS logitrack.dom_codigo_seguimiento;
DROP DOMAIN IF EXISTS logitrack.dom_latitud;
DROP DOMAIN IF EXISTS logitrack.dom_longitud;
DROP DOMAIN IF EXISTS logitrack.dom_peso_kg;
DROP DOMAIN IF EXISTS logitrack.dom_importe;
DROP DOMAIN IF EXISTS logitrack.dom_entero_positivo;
DROP DOMAIN IF EXISTS logitrack.dom_medida_positiva;
DROP DOMAIN IF EXISTS logitrack.dom_estado_envio;
DROP DOMAIN IF EXISTS logitrack.dom_estado_ruta;
DROP DOMAIN IF EXISTS logitrack.dom_tipo_cliente;
DROP DOMAIN IF EXISTS logitrack.dom_tipo_vehiculo;
DROP DOMAIN IF EXISTS logitrack.dom_tipo_incidencia;


-- =========================================================
-- DOMINIOS DE FORMATO
-- =========================================================

CREATE DOMAIN logitrack.dom_telefono AS VARCHAR(9)
CHECK (
    VALUE ~ '^[6-9][0-9]{8}$'
);

CREATE DOMAIN logitrack.dom_email AS VARCHAR(120)
CHECK (
    VALUE ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'
);

CREATE DOMAIN logitrack.dom_dni AS VARCHAR(9)
CHECK (
    VALUE ~ '^([0-9]{8}|[XYZ][0-9]{7})[A-Z]$'
);

CREATE DOMAIN logitrack.dom_nif AS VARCHAR(9)
CHECK (
    VALUE ~ '^(([0-9]{8}|[XYZ][0-9]{7})[A-Z]|[ABCDEFGHJNPQRSUVW][0-9]{7}[0-9A-J])$'
);

CREATE DOMAIN logitrack.dom_codigo_postal AS VARCHAR(5)
CHECK (
    VALUE ~ '^(0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}$'
);

CREATE DOMAIN logitrack.dom_matricula AS VARCHAR(7)
CHECK (
    VALUE ~ '^[0-9]{4}[BCDFGHJKLMNPRSTVWXYZ]{3}$'
);

CREATE DOMAIN logitrack.dom_codigo_seguimiento AS VARCHAR(11)
CHECK (
    VALUE ~ '^[0-9]{5}[A-Z][0-9]{5}$'
);


-- =========================================================
-- DOMINIOS NUMERICOS
-- =========================================================

CREATE DOMAIN logitrack.dom_latitud AS NUMERIC(8,6)
CHECK (VALUE BETWEEN -90 AND 90);

CREATE DOMAIN logitrack.dom_longitud AS NUMERIC(9,6)
CHECK (VALUE BETWEEN -180 AND 180);

CREATE DOMAIN logitrack.dom_peso_kg AS NUMERIC(5,2)
CHECK (VALUE > 0 AND VALUE <= 30);

CREATE DOMAIN logitrack.dom_importe AS NUMERIC(7,2)
CHECK (VALUE >= 0);

CREATE DOMAIN logitrack.dom_entero_positivo AS INTEGER
CHECK (VALUE > 0);

CREATE DOMAIN logitrack.dom_medida_positiva AS NUMERIC(6,2)
CHECK (VALUE > 0);


-- =========================================================
-- DOMINIOS DE LISTAS DE VALORES
-- =========================================================

CREATE DOMAIN logitrack.dom_estado_envio AS VARCHAR(15)
CHECK (
    VALUE IN (
        'registrado',
        'en_reparto',
        'entregado',
        'incidencia',
        'devuelto'
    )
);

CREATE DOMAIN logitrack.dom_estado_ruta AS VARCHAR(15)
CHECK (
    VALUE IN (
        'planificada',
        'en_curso',
        'finalizada'
    )
);

CREATE DOMAIN logitrack.dom_tipo_cliente AS VARCHAR(15)
CHECK (
    VALUE IN (
        'empresa',
        'particular'
    )
);

CREATE DOMAIN logitrack.dom_tipo_vehiculo AS VARCHAR(15)
CHECK (
    VALUE IN (
        'furgoneta',
        'moto',
        'bicicleta'
    )
);

CREATE DOMAIN logitrack.dom_tipo_incidencia AS VARCHAR(20)
CHECK (
    VALUE IN (
        'ausente',
        'direccion_erronea',
        'rechazado',
        'deteriorado',
        'otro'
    )
);


-- =========================================================
-- TABLA: clientes
-- =========================================================

CREATE TABLE logitrack.clientes (
    cliente_id     INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nif            logitrack.dom_nif NOT NULL UNIQUE,
    nombre         VARCHAR(100) NOT NULL,
    tipo_cliente   logitrack.dom_tipo_cliente NOT NULL,
    telefono       logitrack.dom_telefono NOT NULL,
    email          logitrack.dom_email,
    direccion      VARCHAR(150) NOT NULL,
    codigo_postal  logitrack.dom_codigo_postal NOT NULL,
    ciudad         VARCHAR(80) NOT NULL,
    fecha_alta     DATE NOT NULL DEFAULT CURRENT_DATE,
    activo         BOOLEAN NOT NULL DEFAULT true
);


-- =========================================================
-- TABLA: tipos_servicio
-- =========================================================

CREATE TABLE logitrack.tipos_servicio (
    tipo_servicio_id  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo            VARCHAR(10) NOT NULL UNIQUE,
    nombre            VARCHAR(50) NOT NULL,
    plazo_horas       logitrack.dom_entero_positivo NOT NULL,
    activo            BOOLEAN NOT NULL DEFAULT true
);


-- =========================================================
-- TABLA: tarifas
-- =========================================================

CREATE TABLE logitrack.tarifas (
    tarifa_id         INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tipo_servicio_id  INTEGER NOT NULL REFERENCES logitrack.tipos_servicio(tipo_servicio_id) ON DELETE RESTRICT,
    peso_desde_kg     NUMERIC(6,2) NOT NULL CHECK (peso_desde_kg >= 0),
    peso_hasta_kg     logitrack.dom_medida_positiva NOT NULL,
    precio            logitrack.dom_importe NOT NULL,
    UNIQUE (tipo_servicio_id, peso_desde_kg),
    CHECK (peso_hasta_kg > peso_desde_kg)
);


-- =========================================================
-- TABLA: repartidores
-- =========================================================

CREATE TABLE logitrack.repartidores (
    repartidor_id  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    dni            logitrack.dom_dni NOT NULL UNIQUE,
    nombre         VARCHAR(50) NOT NULL,
    apellidos      VARCHAR(100) NOT NULL,
    telefono       logitrack.dom_telefono NOT NULL,
    email          logitrack.dom_email,
    fecha_alta     DATE NOT NULL DEFAULT CURRENT_DATE,
    activo         BOOLEAN NOT NULL DEFAULT true
);


-- =========================================================
-- TABLA: vehiculos
-- =========================================================

CREATE TABLE logitrack.vehiculos (
    vehiculo_id      INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    matricula        logitrack.dom_matricula NOT NULL UNIQUE,
    tipo_vehiculo    logitrack.dom_tipo_vehiculo NOT NULL,
    marca_modelo     VARCHAR(60) NOT NULL,
    carga_maxima_kg  logitrack.dom_medida_positiva NOT NULL,
    activo           BOOLEAN NOT NULL DEFAULT true
);


-- =========================================================
-- TABLA: envios
-- =========================================================

CREATE TABLE logitrack.envios (
    envio_id                       INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo_seguimiento             logitrack.dom_codigo_seguimiento NOT NULL UNIQUE,
    cliente_id                     INTEGER NOT NULL REFERENCES logitrack.clientes(cliente_id) ON DELETE RESTRICT,
    tipo_servicio_id               INTEGER NOT NULL REFERENCES logitrack.tipos_servicio(tipo_servicio_id) ON DELETE RESTRICT,
    destinatario_nombre            VARCHAR(100) NOT NULL,
    destinatario_telefono          logitrack.dom_telefono,
    destinatario_direccion         VARCHAR(150) NOT NULL,
    destinatario_codigo_postal     logitrack.dom_codigo_postal NOT NULL,
    destinatario_ciudad            VARCHAR(80) NOT NULL,
    estado                         logitrack.dom_estado_envio NOT NULL DEFAULT 'registrado',
    fecha_registro                 TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_entrega                  TIMESTAMPTZ,
    importe                        logitrack.dom_importe NOT NULL,
    observaciones                  TEXT,
    CHECK (fecha_entrega IS NULL OR fecha_entrega >= fecha_registro),
    CHECK ((estado = 'entregado') = (fecha_entrega IS NOT NULL))
);


-- =========================================================
-- TABLA: paquetes
-- =========================================================

CREATE TABLE logitrack.paquetes (
    paquete_id    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    envio_id      INTEGER NOT NULL REFERENCES logitrack.envios(envio_id) ON DELETE CASCADE,
    numero_bulto  logitrack.dom_entero_positivo NOT NULL CHECK (numero_bulto <= 99),
    descripcion   VARCHAR(150),
    peso_kg       logitrack.dom_peso_kg NOT NULL,
    fragil        BOOLEAN NOT NULL DEFAULT false,
    UNIQUE (envio_id, numero_bulto)
);


-- =========================================================
-- TABLA: historial_estados
-- =========================================================

CREATE TABLE logitrack.historial_estados (
    historial_id     INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    envio_id         INTEGER NOT NULL REFERENCES logitrack.envios(envio_id) ON DELETE CASCADE,
    estado_anterior  logitrack.dom_estado_envio,
    estado_nuevo     logitrack.dom_estado_envio NOT NULL,
    fecha_hora       TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- =========================================================
-- TABLA: rutas
-- =========================================================

CREATE TABLE logitrack.rutas (
    ruta_id        INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fecha          DATE NOT NULL,
    repartidor_id  INTEGER NOT NULL REFERENCES logitrack.repartidores(repartidor_id) ON DELETE RESTRICT,
    vehiculo_id    INTEGER NOT NULL REFERENCES logitrack.vehiculos(vehiculo_id) ON DELETE RESTRICT,
    estado_ruta    logitrack.dom_estado_ruta NOT NULL DEFAULT 'planificada',
    hora_salida    TIME,
    hora_llegada   TIME,
    UNIQUE (repartidor_id, fecha),
    UNIQUE (vehiculo_id, fecha),
    CHECK (hora_llegada IS NULL OR hora_llegada >= hora_salida)
);


-- =========================================================
-- TABLA: ruta_envios
-- =========================================================

CREATE TABLE logitrack.ruta_envios (
    ruta_id        INTEGER NOT NULL REFERENCES logitrack.rutas(ruta_id) ON DELETE RESTRICT,
    envio_id       INTEGER NOT NULL REFERENCES logitrack.envios(envio_id) ON DELETE RESTRICT,
    orden_entrega  logitrack.dom_entero_positivo NOT NULL,
    PRIMARY KEY (ruta_id, envio_id),
    UNIQUE (ruta_id, orden_entrega)
);


-- =========================================================
-- TABLA: incidencias
-- =========================================================

CREATE TABLE logitrack.incidencias (
    incidencia_id     INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    envio_id          INTEGER NOT NULL REFERENCES logitrack.envios(envio_id) ON DELETE RESTRICT,
    ruta_id           INTEGER,
    tipo_incidencia   logitrack.dom_tipo_incidencia NOT NULL,
    descripcion       TEXT,
    fecha_hora        TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_resolucion  TIMESTAMPTZ,
    FOREIGN KEY (ruta_id, envio_id) REFERENCES logitrack.ruta_envios(ruta_id, envio_id) ON DELETE RESTRICT,
    CHECK (fecha_resolucion IS NULL OR fecha_resolucion >= fecha_hora)
);


-- =========================================================
-- TABLA: puntos_recorrido
-- =========================================================

CREATE TABLE logitrack.puntos_recorrido (
    punto_id                INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ruta_id                 INTEGER NOT NULL REFERENCES logitrack.rutas(ruta_id) ON DELETE CASCADE,
    numero_punto_recorrido  logitrack.dom_entero_positivo NOT NULL,
    latitud                 logitrack.dom_latitud NOT NULL,
    longitud                logitrack.dom_longitud NOT NULL,
    UNIQUE (ruta_id, numero_punto_recorrido)
);


-- =========================================================
-- TABLA: posiciones_gps
-- =========================================================

CREATE TABLE logitrack.posiciones_gps (
    posicion_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ruta_id        INTEGER NOT NULL REFERENCES logitrack.rutas(ruta_id) ON DELETE RESTRICT,
    latitud        logitrack.dom_latitud NOT NULL,
    longitud       logitrack.dom_longitud NOT NULL,
    velocidad_kmh  NUMERIC(5,1) NOT NULL CHECK (velocidad_kmh >= 0),
    fecha_hora     TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- =========================================================
-- TABLA: staging_puntos_recorrido
-- =========================================================

CREATE TABLE logitrack.staging_puntos_recorrido (
    numero_fila             INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ruta_id                 TEXT,
    numero_punto_recorrido  TEXT,
    latitud                 TEXT,
    longitud                TEXT
);


-- =========================================================
-- TABLA: auditoria_operaciones
-- =========================================================

CREATE TABLE audi.auditoria_operaciones (
    auditoria_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tabla_afectada      VARCHAR(63) NOT NULL,
    operacion           VARCHAR(6) NOT NULL CHECK (operacion IN ('INSERT','UPDATE','DELETE')),
    registro_id         JSONB NOT NULL,
    usuario             VARCHAR(63) NOT NULL DEFAULT session_user,
    fecha_hora          TIMESTAMPTZ NOT NULL DEFAULT now(),
    valores_anteriores  JSONB,
    valores_nuevos      JSONB,
    CHECK (
        (operacion = 'INSERT' AND valores_anteriores IS NULL AND valores_nuevos IS NOT NULL) OR
        (operacion = 'UPDATE' AND valores_anteriores IS NOT NULL AND valores_nuevos IS NOT NULL) OR
        (operacion = 'DELETE' AND valores_anteriores IS NOT NULL AND valores_nuevos IS NULL)
    )
);

-- =========================================================
-- INDICES
-- =========================================================

CREATE INDEX idx_posiciones_gps_ruta_fecha
ON logitrack.posiciones_gps (ruta_id, fecha_hora);

CREATE INDEX idx_historial_estados_envio_fecha
ON logitrack.historial_estados (envio_id, fecha_hora);

CREATE INDEX idx_ruta_envios_envio
ON logitrack.ruta_envios (envio_id);

CREATE INDEX idx_incidencias_envio
ON logitrack.incidencias (envio_id);

CREATE INDEX idx_envios_cliente
ON logitrack.envios (cliente_id);
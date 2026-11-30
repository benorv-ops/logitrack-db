-- =========================================================
-- CREACION DE LA BASE DE DATOS
-- PROYECTO: LogiTrack-DB
-- =========================================================

-- Requisito: el rol dba ya existe (apartado 6.2). En un servidor
-- nuevo se crea asi, y la contrasena se escribe por teclado:
--   sudo -u postgres createuser --login --createdb --createrole --pwprompt dba
--
-- Opciones de psql:
-- -h localhost = servidor al que se conecta
-- -p 5433      = puerto (solo por el tunel SSH; el normal es 5432)
-- -U dba       = usuario que crea la base de datos (pide su contrasena)
-- -d postgres  = base a la que se conecta (logitrack_db aun no existe)
-- -f           = archivo con las ordenes que se ejecutan
--
-- FORMA 1. En el propio servidor (Linux), con el script copiado
-- en una carpeta del servidor. Abrir la terminal en esa carpeta:
--   psql -h localhost -U dba -d postgres -f 00_crear_bd.sql
--
-- FORMA 2. Desde un PC con Windows y psql instalado, por el tunel
-- SSH (localhost:5433). Abrir PowerShell en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d postgres -f 00_crear_bd.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a la base postgres (forma usada en este proyecto, apartado 6.3):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 00_crear_bd.sql
-- (\cd cambia a la carpeta donde estan los scripts en ese equipo)


-- =========================================================
-- BASE DE DATOS
-- =========================================================
-- Se detiene en el primer error.
\set ON_ERROR_STOP on

CREATE DATABASE logitrack_db
WITH
  OWNER = dba
  ENCODING = 'UTF8'
  LC_COLLATE = 'es_ES.UTF-8'
  LC_CTYPE = 'es_ES.UTF-8'
  TEMPLATE = template0;

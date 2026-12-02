-- 00_crear_dba.sql (version Docker)
-- Crea el usuario dba antes del script 00, que lo usa como propietario
-- de la base de datos. En UBUCLI este paso se hacia a mano.
-- La contrasena llega por la variable de entorno DBA_PASSWORD (.env).
-- Lo ejecuta el superusuario postgres, conectado a la base postgres.

\set ON_ERROR_STOP on

\getenv dba_password DBA_PASSWORD

CREATE ROLE dba LOGIN CREATEDB CREATEROLE PASSWORD :'dba_password';

\unset dba_password

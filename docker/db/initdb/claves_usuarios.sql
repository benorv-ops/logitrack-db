-- claves_usuarios.sql (version Docker)
-- Pone contrasena a los dos usuarios que deben poder entrar en la v1:
-- operador1 (panel web, creado en el 14) y simulador1 (simulador GPS,
-- creado en el 06). En UBUCLI se hacia a mano con \password.
-- Los demas usuarios (atencion1, trafico1, direccion1, auditor1) quedan
-- sin contrasena: no pueden entrar.
-- Las contrasenas llegan por OPERADOR1_PASSWORD y SIMULADOR1_PASSWORD (.env).
-- Lo ejecuta dba, conectado a logitrack_db, despues del 14.

\set ON_ERROR_STOP on

\getenv operador1_password OPERADOR1_PASSWORD
\getenv simulador1_password SIMULADOR1_PASSWORD

ALTER ROLE operador1 PASSWORD :'operador1_password';
ALTER ROLE simulador1 PASSWORD :'simulador1_password';

\unset operador1_password
\unset simulador1_password

#!/bin/bash
# arranque.sh - Orquestador del primer arranque de LogiTrack-DB (version 1)
# Lo ejecuta el entrypoint de la imagen oficial solo con el volumen vacio.
# Sigue el orden de la Guia de reproduccion.
#   sql/    : scripts entregados, sin modificar
#   docker/ : archivos nuevos o adaptados para ejecutarse sin teclado
# Se para en el primer error (set -e y ON_ERROR_STOP=1 en cada psql).
# No se ejecutan: 08, 10, 11 (consultas y verificacion) ni 13 (deja filas de prueba).

set -e

SQL=/logitrack/sql
DOCKER=/logitrack/docker

echo "=== LogiTrack 1/17: crear usuario dba"
psql -v ON_ERROR_STOP=1 -U postgres -d postgres -f "$DOCKER/00_crear_dba.sql"

echo "=== LogiTrack 2/17: 00 crear base de datos"
psql -v ON_ERROR_STOP=1 -U dba -d postgres -f "$SQL/00_crear_bd.sql"

echo "=== LogiTrack 3/17: 01 tablas"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/01_tablas.sql"

echo "=== LogiTrack 4/17: 02 datos"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/02_datos.sql"

echo "=== LogiTrack 5/17: carga del CSV de puntos (355)"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$DOCKER/carga_puntos.sql"

echo "=== LogiTrack 6/17: 03 consultas y vistas"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/03_consultas.sql"

echo "=== LogiTrack 7/17: 04 operaciones (antes del 05)"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/04_operaciones.sql"

echo "=== LogiTrack 8/17: 05 programacion"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/05_programacion.sql"

echo "=== LogiTrack 9/17: importar rutas 8 y 9 (antes del 12)"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$DOCKER/importar_rutas.sql"

echo "=== LogiTrack 10/17: 06 seguridad"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/06_seguridad.sql"

echo "=== LogiTrack 11/17: 07 proteccion (version Docker)"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$DOCKER/07_proteccion_docker.sql"

echo "=== LogiTrack 12/17: 09 auditoria"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/09_auditoria.sql"

echo "=== LogiTrack 13/17: 12 importacion"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/12_importacion.sql"

echo "=== LogiTrack 14/17: 14 panel web"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/14_panel_web.sql"

echo "=== LogiTrack 15/17: 15 panel ampliacion"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$SQL/15_panel_ampliacion.sql"

echo "=== LogiTrack 16/17: 16 docker (consulta y bucle de la simulacion)"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$DOCKER/16_docker.sql"

echo "=== LogiTrack 17/17: contrasenas de operador1, consulta1 y simulador1"
psql -v ON_ERROR_STOP=1 -U dba -d logitrack_db -f "$DOCKER/claves_usuarios.sql"

echo "=== LogiTrack: arranque completado"

#!/bin/bash
# ------------------------------------------------------------
# SUBIDA DE LAS COPIAS DE BETA A AMAZON S3 (apartado 12)
# Lo ejecuta el usuario copias (servicio subir-s3.service).
# Usa las credenciales de ~/.aws del usuario copias:
# el script no contiene ninguna clave.
# El usuario de AWS solo puede listar y subir: no puede
# leer ni borrar. S3 borra las copias antiguas (30 dias).
# ------------------------------------------------------------

# Si un comando falla, el script se detiene en ese punto.
set -e

ORIGEN=/srv/copias/logitrack
BUCKET=s3://logitrack-copias-dba/logitrack/

# ------------------------------------------------------------
# Sube las copias cifradas (.gpg) que todavia no estan en S3.
# --exclude "*" --include "*.gpg" = solo archivos .gpg
# --only-show-errors              = solo muestra los errores
# Sin --delete: lo que BETA borra a los 14 dias sigue en S3.
# ------------------------------------------------------------
aws s3 sync "$ORIGEN" "$BUCKET" --exclude "*" --include "*.gpg" --only-show-errors

echo "Copias subidas a $BUCKET"

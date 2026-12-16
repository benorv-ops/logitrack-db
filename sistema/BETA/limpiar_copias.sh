#!/bin/bash
# ------------------------------------------------------------
# BORRADO DE COPIAS ANTIGUAS EN BETA (apartado 12)
# Lo ejecuta el usuario copias (servicio limpiar-copias.service).
# Conserva las copias de logitrack de los ultimos 14 dias.
# ------------------------------------------------------------

# Si un comando falla, el script se detiene en ese punto.
set -e

DESTINO=/srv/copias/logitrack
DIAS=14

# ------------------------------------------------------------
# 1. Comprueba que han llegado copias en los ultimos 2 dias.
# Si UBUCLI deja de enviar copias, NO se borra nada: si no,
# al cabo de 14 dias BETA se quedaria sin ninguna copia.
# El servicio queda en failed para que se vea el problema.
# ------------------------------------------------------------
RECIENTES=$(find "$DESTINO" -name "*.gpg" -mtime -2 | wc -l)

if [ "$RECIENTES" -eq 0 ]; then
    echo "AVISO: no hay copias de los ultimos 2 dias. No se borra nada."
    exit 1
fi

# ------------------------------------------------------------
# 2. Borra las copias con mas de 14 dias.
# ------------------------------------------------------------
find "$DESTINO" -name "*.gpg" -mtime +"$DIAS" -delete

echo "Copias recientes: $RECIENTES. Borradas las de mas de $DIAS dias."

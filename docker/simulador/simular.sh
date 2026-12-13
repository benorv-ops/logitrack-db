#!/bin/bash
# =========================================================
# simular.sh - simulacion GPS de LogiTrack-DB (version Docker)
# Cada 15 s: simulador1 activa rol_simulacion y llama a
# ciclo_simulacion() (cerrar, reiniciar y avanzar rutas 8 y 9).
# Sustituye a logitrack-simulacion.timer de UBUCLI.
# Conexion: PGHOST, PGUSER, PGDATABASE y PGPASSWORD (Compose).
# =========================================================

while true
do
    psql -w -q -t -A -c "SET ROLE rol_simulacion; SELECT logitrack.ciclo_simulacion();"
    sleep 15
done

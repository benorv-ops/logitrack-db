#!/bin/bash
# ------------------------------------------------------------
# COPIA DE SEGURIDAD DE logitrack_db (apartado 12.3)
# Lo ejecuta el usuario postgres. No pide contrasena (peer)
# y no contiene ningun secreto: solo usa la clave PUBLICA.
# ------------------------------------------------------------

# ------------------------------------------------------------
# Si un comando falla, el script se detiene en ese punto.
# Asi nunca se borran copias antiguas si la nueva ha fallado.
# ------------------------------------------------------------
set -e

# ------------------------------------------------------------
# Los archivos nuevos solo los puede leer postgres (600).
# ------------------------------------------------------------
umask 077

# ------------------------------------------------------------
# Variables (siempre se usan entre comillas)
# BD       = base de datos que se copia
# DESTINO  = carpeta de las copias
# RECEPTOR = clave publica GPG con la que se cifra
# DIAS     = dias que se conservan las copias
# FECHA    = fecha y hora, por ejemplo 20261121_210000
# COPIA    = copia de la base de datos
# ROLES    = copia de los roles (misma FECHA: van juntas)
# ------------------------------------------------------------
BD=logitrack_db
DESTINO=/var/backups/logitrack
RECEPTOR=backup@logitrack.local
DIAS=7
FECHA=$(date +%Y%m%d_%H%M%S)
COPIA="$DESTINO/${BD}_$FECHA.dump"
ROLES="$DESTINO/logitrack_roles_$FECHA.sql"

# ------------------------------------------------------------
# Al terminar el script, por bien o por mal, se borran:
# - las copias sin cifrar (.dump y .sql)
# - las copias cifradas a medias (.gpg.part)
# Si todo ha ido bien, ya no existen y no se borra nada.
# ------------------------------------------------------------
trap 'rm -f "$COPIA" "$COPIA.gpg.part" "$ROLES" "$ROLES.gpg.part"' EXIT

echo "Iniciando copia de seguridad de $BD..."

# ------------------------------------------------------------
# 1. Copia con pg_dump
# -Fc = formato custom (se restaura con pg_restore)
# -f  = archivo de salida
# ------------------------------------------------------------
pg_dump -Fc -f "$COPIA" "$BD"

# ------------------------------------------------------------
# 2. Comprueba que la copia se puede leer.
# pg_restore -l lee el indice del archivo; si esta danado,
# falla y el script se detiene.
# ------------------------------------------------------------
pg_restore -l "$COPIA" > /dev/null

# ------------------------------------------------------------
# 3. Cifra la copia con la clave publica en un archivo .part
# (.part = todavia se esta escribiendo).
# --batch              = sin preguntas (ejecucion desatendida)
# --trust-model always = no pregunta si se confia en la clave
# --recipient          = clave con la que se cifra
# --output             = archivo cifrado
# ------------------------------------------------------------
gpg --batch --trust-model always --encrypt --recipient "$RECEPTOR" --output "$COPIA.gpg.part" "$COPIA"

# ------------------------------------------------------------
# 4. Solo si el cifrado ha terminado bien, se le pone el
# nombre definitivo: un .dump.gpg siempre es una copia completa.
# ------------------------------------------------------------
mv "$COPIA.gpg.part" "$COPIA.gpg"

# ------------------------------------------------------------
# 5. Borra la copia sin cifrar.
# ------------------------------------------------------------
rm "$COPIA"

# ------------------------------------------------------------
# 6. Copia de los roles y usuarios (pg_dump no los incluye).
# Solo se usa para recuperar en un servidor nuevo.
# --globals-only      = solo roles y pertenencias, sin datos
# --no-role-passwords = sin contrasenas (se ponen con \password)
# Se cifra igual que la copia de la base de datos.
# ------------------------------------------------------------
pg_dumpall --globals-only --no-role-passwords -f "$ROLES"
gpg --batch --trust-model always --encrypt --recipient "$RECEPTOR" --output "$ROLES.gpg.part" "$ROLES"
mv "$ROLES.gpg.part" "$ROLES.gpg"
rm "$ROLES"

# ------------------------------------------------------------
# 7. Envia las copias cifradas a BETA (servidor de archivos).
# Se envian todas las .gpg de la carpeta: rsync solo transfiere
# las que BETA todavia no tiene, asi que si BETA estuvo apagada,
# las copias pendientes se envian en la siguiente ejecucion.
# -a = conserva la fecha de cada archivo (BETA borra por antiguedad)
# -e "ssh -o BatchMode=yes" = nunca pregunta nada: si falla, falla
#    en lugar de quedarse esperando una respuesta
# En BETA, la clave de postgres solo puede escribir en una carpeta
# (restrict + rrsync -wo -no-del): no puede leer ni borrar.
# Si BETA no responde, el script se detiene aqui (servicio failed)
# y no se borra ninguna copia local.
# ------------------------------------------------------------
rsync -a -e "ssh -o BatchMode=yes" "$DESTINO"/*.gpg copias@10.0.200.15:

# ------------------------------------------------------------
# 8. Borra las copias cifradas con mas de 7 dias.
# Solo se llega aqui si la copia de hoy ha salido bien.
# ------------------------------------------------------------
find "$DESTINO" -name "${BD}_*.dump.gpg" -mtime +"$DIAS" -delete
find "$DESTINO" -name "logitrack_roles_*.sql.gpg" -mtime +"$DIAS" -delete

# ------------------------------------------------------------
# 9. Borra archivos huerfanos de mas de 1 dia (.part, .dump y .sql)
# que quedan si la maquina se apaga de golpe durante una copia
# (en ese caso el trap no llega a ejecutarse).
# ------------------------------------------------------------
find "$DESTINO" -name "*.part" -mtime +1 -delete
find "$DESTINO" -name "*.dump" -mtime +1 -delete
find "$DESTINO" -name "*.sql" -mtime +1 -delete

echo "Copia finalizada."
echo "Archivo generado: $COPIA.gpg"
echo "Archivo generado: $ROLES.gpg"
echo "Copias enviadas a BETA."

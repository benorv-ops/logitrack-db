# sistema/ · Copias de seguridad 3-2-1 y simulación GPS (proyecto final)

Archivos de sistema de las máquinas virtuales del proyecto final (apartado 12 de la memoria).
Ninguno contiene contraseñas ni claves: las copias se cifran con la clave **pública** de GPG
y las credenciales de AWS viven en `~/.aws` del usuario `copias` de BETA.

## Flujo de las copias

```
UBUCLI (PostgreSQL)                BETA (servidor de archivos)          Amazon S3 (eu-south-2)
21:00 · logitrack-backup.timer
pg_dump -Fc + pg_dumpall --globals-only
gpg (clave pública) → .gpg
7 días en /var/backups/logitrack ──rsync──► 14 días en /srv/copias/logitrack ──aws s3 sync──► 30 días
                                   (rrsync -wo -no-del:                (usuario IAM: solo listar
                                    solo puede escribir)                 y subir; borra S3 por regla)
```

Regla 3-2-1: **3** copias (UBUCLI, BETA, S3), **2** soportes distintos (disco local y nube),
**1** fuera de casa (S3). RTO < 1 h, RPO 24 h.

## Archivos

| Archivo | Dónde se instala | Qué hace |
|---|---|---|
| `UBUCLI/logitrack_backup.sh` | `/usr/local/bin` (root, 755) | Copia, comprueba, cifra, envía a BETA y borra las de más de 7 días |
| `UBUCLI/logitrack-backup.service` y `.timer` | `/etc/systemd/system` | Copia diaria a las 21:00 como `postgres` (peer, sin contraseñas); `Persistent=true` |
| `UBUCLI/logitrack-simulacion.service` y `.timer` | `/etc/systemd/system` | Simulación GPS cada 15 s como `simulador` |
| `BETA/subir_s3.sh` | `/usr/local/bin` (root, 755) | Sube a S3 solo las copias `.gpg` que faltan |
| `BETA/subir-s3.service` y `.timer` | `/etc/systemd/system` | Subida programada como `copias` |
| `BETA/limpiar_copias.sh` y `limpiar-copias.service` / `.timer` | `/usr/local/bin` y `/etc/systemd/system` | Borra en BETA las copias de más de 14 días |
| `BETA/politica_iam_logitrack-beta.json` | AWS IAM | El usuario de BETA solo puede listar el bucket y subir objetos |
| `BETA/regla_ciclo_vida_s3.json` | AWS S3 | S3 borra las copias a los 30 días |

## Recuperación probada

Se simuló la pérdida completa de la base de datos (`DROP DATABASE … WITH (FORCE)`) y se
recuperó desde la última copia cifrada (`gpg --decrypt` + `pg_restore --create`)
en **5 min 38 s**, con los datos, los permisos y la auditoría intactos.

## Antes de reutilizarlo

- El bucket `logitrack-copias-dba` es el del proyecto (cuenta cerrada el 30/12/2026):
  cambiarlo por uno propio en `subir_s3.sh` y en los dos archivos `.json`.
- `10.0.200.15` es la IP privada de BETA en la red del laboratorio.
- `backup@logitrack.local` es la identidad de la clave GPG pública que cifra las copias.

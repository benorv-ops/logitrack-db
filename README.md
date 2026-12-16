# LogiTrack-DB

Base de datos para la logística de última milla de una franquicia de paquetería: clientes,
envíos, rutas de reparto, repartidores, incidencias y seguimiento GPS. Proyecto final del
certificado **IFCT0310 · Administración de Bases de Datos**, ampliado con un panel web y
llevado después a **Docker** y **AWS**.

![Arquitectura lógica por capas](docs/arquitectura_aplicacion.png)

## Parte 1 · El proyecto final

![Infraestructura del laboratorio](docs/arquitectura_entorno.png)

### Base de datos (PostgreSQL 17)

- **17 tablas** en 3 esquemas (`logitrack`, `audi`, `seguridad`), normalizadas, con las reglas de
  negocio dentro de la base de datos: restricciones, dominios, vistas, funciones y triggers.
- **23 consultas** de explotación, 2 transacciones, **10 rutinas** PL/pgSQL y **9 triggers**.
- **Geolocalización**: dos rutas reales trazadas en GPX (355 posiciones) y simulación programada.
- Scripts numerados (`sql/00` a `sql/15`) que se ejecutan en orden y reproducen todo el proyecto.

### Seguridad y protección

- **6 roles** y **5 usuarios** con mínimo privilegio; todos los objetos pertenecen a un rol
  (`rol_propietario`), no a la cuenta de una persona.
- **Teléfono cifrado con pgcrypto** mediante un trigger; la clave nunca está en los scripts.
- **Auditoría** genérica en JSONB de 5 tablas (valores anteriores y nuevos, usuario real),
  sin que ningún usuario pueda escribir en ella.

### Copias de seguridad 3-2-1

| | |
|---|---|
| Qué | `pg_dump -Fc` de la base de datos + `pg_dumpall --globals-only` de los roles |
| Cuándo | Cada día a las 21:00 con un **systemd timer** (`Persistent=true`) |
| Cifrado | **GPG con clave pública**: el servidor cifra, pero no puede descifrar |
| Dónde | Servidor 7 días → servidor de archivos 14 días (`rrsync` de solo escritura) → **Amazon S3** 30 días (usuario IAM que solo lista y sube) |
| Objetivos | RTO < 1 h · RPO 24 h |
| Prueba | Recuperación completa tras `DROP DATABASE` en **5 min 38 s** |

Código y unidades de systemd en [`sistema/`](sistema/).

### Importación y exportación

CSV con `COPY` y `\copy`, tablas *staging* y validaciones antes de cargar.

### Ampliación: panel web y acceso remoto

- Panel en **PHP 8.3 + Apache** (11 páginas): indicadores, mapa **Leaflet** actualizado cada 15 s
  por **AJAX** (`fetch`), altas de clientes y envíos, justificante y etiquetas con código de barras.
- El login se valida **contra PostgreSQL**: sin tabla de usuarios ni contraseñas en archivos.
- Acceso desde Internet por **Cloudflare Tunnel** (sin abrir puertos) con autenticación básica
  de Apache delante.

### Validación

32 pruebas del núcleo superadas (16 de ellas de rechazo) y 37 pruebas de la ampliación.

## Parte 2 · Evolución: Docker y AWS

![Despliegue en Docker y AWS](docs/arquitectura_docker_aws.png)

- **Docker Compose** con 4 servicios: `db` (PostgreSQL 17.12, inicialización automática con
  `arranque.sh`), `web` (Apache + PHP), `simulador` (bash + psql) y `tunel` (cloudflared).
- Red `interna` sin salida a Internet para la base de datos; web solo en `127.0.0.1:8080`.
- Límites de memoria por contenedor para caber en 1 GB; `init: true` y `stop_signal: SIGTERM`
  en el simulador (parada de 13,9 s a 3,1 s).
- Desplegado en una **EC2 t3.micro** (`eu-south-2`) con **acceso solo por Session Manager**
  (cero puertos de entrada), código traído con una **deploy key** de solo lectura y los secretos
  escritos en la propia instancia.
- El mismo `docker-compose.yml` sirve en local y en AWS: el túnel lleva `profiles: ["aws"]`.

## Estructura del repositorio

```
sql/        scripts de la base de datos (00 a 15) y puntos de las rutas GPS
web/        panel PHP (páginas, panel.js, estilos, Leaflet y JsBarcode)
sistema/    copias 3-2-1 y simulación con systemd (servidor y servidor de archivos)
docker/     docker-compose.yml, .env.example e imágenes db, web, simulador y tunel
docs/       diagramas de arquitectura (3)
```

## Arrancar en local

Requisitos: Docker y Docker Compose.

```bash
git clone https://github.com/benorv-ops/logitrack-db.git
cd logitrack-db/docker
cp .env.example .env          # rellenar las contraseñas
docker compose up -d --build
docker compose ps             # db (healthy), web y simulador Up
```

El archivo de usuarios de la autenticación básica (`secretos/logitrack.htpasswd`) se crea
con `htpasswd -B` y no está en el repositorio.

## Cómo sería en producción

Este despliegue es de demostración (una sola máquina). En producción, PostgreSQL pasaría a
**Amazon RDS** o se añadiría archivado de WAL con pgBackRest para un RPO de minutos, y la
infraestructura se describiría con Terraform.

## Autor

Benito E. Rodriguez Vasquez · [GitHub](https://github.com/benorv-ops) . 

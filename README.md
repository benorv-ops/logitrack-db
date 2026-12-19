# LogiTrack-DB

Base de datos para la logística de última milla de una franquicia de paquetería: clientes,
envíos, rutas de reparto, repartidores, incidencias y seguimiento GPS. Proyecto final del
certificado **IFCT0310 · Administración de Bases de Datos**, ampliado con un panel web y
llevado después a **Docker** y **AWS**.

![Arquitectura lógica por capas](docs/arquitectura_aplicacion.png)

## Parte 1 · El proyecto final

![Infraestructura del laboratorio](docs/arquitectura_entorno.png)

### Base de datos (PostgreSQL 17)

- **17 tablas** en 3 esquemas (`logitrack`, `audi`, `seguridad`), normalizadas hasta **3FN**, con las reglas de
  negocio dentro de la base de datos: restricciones, dominios, vistas, funciones y triggers.
- **23 consultas** de explotación, **2 vistas**, 2 transacciones, **10 rutinas** PL/pgSQL y **9 triggers**.
- **Geolocalización**: dos recorridos trazados con [gpx.studio](https://gpx.studio/) sobre calles reales de L'Hospitalet (355 puntos) y convertidos de GPX a CSV con Python; un simulador inserta una posición cada 15 s.
- Scripts numerados (`sql/00` a `sql/15`) que se ejecutan en orden y reproducen todo el proyecto.

### Seguridad y protección

- **6 roles** y **5 usuarios** con mínimo privilegio; todos los objetos pertenecen a un rol
  (`rol_propietario`), no a la cuenta de una persona.
- **Teléfono cifrado con pgcrypto** mediante un trigger; la clave vive en un esquema sin acceso (`seguridad`) que solo leen funciones `SECURITY DEFINER`, y se introduce con `\prompt`: nunca está en los scripts.
- **Auditoría** genérica en JSONB de 5 tablas (valores anteriores y nuevos, usuario real),
  sin que ningún usuario pueda escribir en ella.

### Copias de seguridad 3-2-1

| Aspecto | Detalle |
|---|---|
| Qué | `pg_dump -Fc` de la base de datos + `pg_dumpall --globals-only --no-role-passwords` de los roles (sin contraseñas) |
| Cuándo | Cada día a las 21:00 con un **systemd timer** (`Persistent=true`) |
| Cifrado | **GPG con clave pública**: el servidor cifra, pero no puede descifrar |
| Dónde | Servidor 7 días → servidor de archivos 14 días (`rrsync` solo escritura y sin borrado) → **Amazon S3** 30 días con versionado (usuario IAM que solo lista y sube) |
| Objetivos | RTO < 1 h · RPO 24 h |
| Prueba | Recuperación completa tras `DROP DATABASE` en **5 min 38 s** |

Código y unidades de systemd en [`sistema/`](sistema/).

### Importación y exportación

Importación de CSV con `COPY` y `\copy`: los datos entran primero en tablas *staging*, se validan y solo después pasan a las tablas definitivas (por ejemplo, los 355 puntos de los recorridos).

Exportación con `\copy` a CSV con cabecera y UTF-8: por ejemplo, un resumen de envíos e importes por servicio y estado, sin datos personales, hecho por un usuario de dirección con sus permisos de solo lectura.

### Ampliación: panel web y acceso remoto

- Panel en **PHP 8.3 + Apache** (11 páginas): indicadores, mapa **Leaflet** actualizado cada 15 s
  por **AJAX** (`fetch`), altas de clientes y envíos, justificante y etiquetas con código de barras.
- El login se valida **contra PostgreSQL**: PHP se conecta con el usuario y la clave que escribe la persona y solo deja entrar a miembros de `rol_operador`; el código no guarda contraseñas. Formularios con token CSRF y sesión que caduca a los 15 min.
- Acceso desde Internet por **Cloudflare Tunnel** (sin abrir puertos) con autenticación básica
  de Apache delante.

![Panel con la simulación de las rutas 8 y 9](docs/panel_simulacion.gif)
*Grabación del panel (acelerada): las dos furgonetas salen del local y el mapa se actualiza cada 15 s por AJAX.*

### Validación

32 pruebas del núcleo superadas (16 de ellas de rechazo) y 37 pruebas de la ampliación.

## Parte 2 · Evolución: Docker y AWS

![Despliegue en Docker y AWS](docs/arquitectura_docker_aws.png)

- **Docker Compose** con 4 servicios: `db` (PostgreSQL 17.12, inicialización automática con
  `arranque.sh`), `web` (Apache + PHP), `simulador` (bash + psql) y `tunel` (cloudflared).
- Red `interna` sin salida a Internet para la base de datos; web solo en `127.0.0.1:8080`.
- Límites de memoria por contenedor para caber en 1 GB; `init: true` y `stop_signal: SIGTERM`
  en el simulador: el reinicio pasa de 13,9 s a 3,1 s (medido con `time`), porque se detiene al momento en lugar de esperar a que Docker lo mate a los 10 s.
- Desplegado en una **EC2 t3.micro** (`eu-south-2`) con **acceso solo por Session Manager**
  (cero puertos de entrada), código traído con una **deploy key** de solo lectura y los secretos
  escritos en la propia instancia.
- El mismo `docker-compose.yml` sirve en local y en AWS: el túnel lleva `profiles: ["aws"]`.

## Estructura del repositorio

```
sql/        scripts de la base de datos (00 a 15) y puntos de las rutas GPS
web/        panel PHP (páginas, panel.js, estilos, Leaflet y JsBarcode)
sistema/    copias 3-2-1 y simulación con systemd (servidor y servidor de archivos)
docker/     docker-compose.yml, .env.example, Dockerfiles de db y web, script del simulador y plantilla del túnel
docs/       diagramas de arquitectura (3) y GIF del panel
```
## Arrancar en local

Requisitos: Docker y Docker Compose, y `htpasswd` (en Ubuntu: `sudo apt install apache2-utils`).

```bash
git clone https://github.com/benorv-ops/logitrack-db.git
cd logitrack-db/docker
cp .env.example .env          # copiar la plantilla y rellenar los valores en .env
mkdir ../secretos
htpasswd -cB ../secretos/logitrack.htpasswd acceso1    # usuario de la autenticación básica
docker compose up -d --build
docker compose ps             # db (healthy), web y simulador Up
```

Panel en `http://127.0.0.1:8080`: primero pide el usuario de `htpasswd` (`acceso1`) y después
el login del panel (`operador1` con la contraseña de `OPERADOR1_PASSWORD`).
El servicio `tunel` no arranca en local: solo se activa con el perfil `aws`.

## Cómo sería en producción

Este despliegue es de demostración: una sola máquina y sin alta disponibilidad. En producción:

- **Base de datos**: Amazon RDS para PostgreSQL, o archivado de WAL con pgBackRest para un RPO de minutos.
  En la EC2 no corren las copias 3-2-1, que están montadas en el laboratorio.
- **Secretos**: AWS Secrets Manager o Parameter Store, en lugar de un `.env` escrito a mano.
- **Acceso**: Cloudflare Access con un proveedor de identidad, en lugar de la autenticación básica.
- **Automatización**: infraestructura con Terraform y despliegue con GitHub Actions.
- **Supervisión**: métricas y alertas con CloudWatch.

## Autor

Benito E. Rodriguez Vasquez · [GitHub](https://github.com/benorv-ops)

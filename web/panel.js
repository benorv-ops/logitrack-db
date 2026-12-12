// =========================================================
// PANEL: mapa de seguimiento e indicadores
// =========================================================
/*
 Al cargar la pagina:
   contador animado de los indicadores (de 0 a su valor)
   pide posiciones.php ──► dibuja rutas, recorridos y posiciones
 Cada 15 s:
   pide posiciones.php ──► mueve los puntos, alarga las lineas,
                           actualiza la lista y los indicadores
 Sesion caducada (401) ──► vuelve al login
*/

const SEGUNDOS = 15;
const LOCAL = [41.371419, 2.108812];   // local de L'Hospitalet: salida de las rutas
const COLORES = ["#2563EB", "#0E9F6E", "#9333EA", "#EA580C"];  // un color por ruta

let rutaSeleccionada = null;
let primeraCarga = true;
const capas = {};   // por ruta: linea planificada, linea hecha y marcador

// ---------- Mapa (Leaflet + OpenStreetMap) ----------
const mapa = L.map("mapa").setView(LOCAL, 14);
L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
    maxZoom: 19,
    attribution: "© OpenStreetMap"
}).addTo(mapa);

L.marker(LOCAL, {
    icon: L.divIcon({ className: "", html: '<div class="local">L</div>', iconSize: [22, 22] })
}).addTo(mapa).bindPopup("Local de L'Hospitalet");

// ---------- Contador animado: de 0 al valor en 0,8 s ----------
function animarNumero(elemento, valor) {
    const inicio = performance.now();
    function paso(ahora) {
        const t = Math.min((ahora - inicio) / 800, 1);
        elemento.textContent = Math.round(valor * t);
        if (t < 1) {
            requestAnimationFrame(paso);
        }
    }
    requestAnimationFrame(paso);
}

document.querySelectorAll(".ind .n").forEach(function (n) {
    animarNumero(n, parseInt(n.dataset.valor));
});

// ---------- Indicadores actualizados cada 15 s ----------
function actualizarIndicadores(ind) {
    document.getElementById("n-registrados").textContent = ind.registrados;
    document.getElementById("n-reparto").textContent = ind.en_reparto;
    document.getElementById("n-entregados").textContent = ind.entregados;
    document.getElementById("n-incidencias").textContent = ind.incidencias_abiertas;
    // Rojo vivo solo si hay alguna incidencia abierta
    document.getElementById("tarjeta-incidencias")
        .classList.toggle("alerta", ind.incidencias_abiertas > 0);
}

// Texto seguro para meter en HTML
function texto(valor) {
    const div = document.createElement("div");
    div.textContent = valor === null ? "" : valor;
    return div.innerHTML;
}

function hora(fecha) {
    return fecha ? new Date(fecha).toLocaleTimeString("es-ES") : "sin posiciones";
}

// ---------- Lista de rutas en curso ----------
function pintarLista(rutas) {
    const lista = document.getElementById("lista-rutas");
    if (rutas.length === 0) {
        lista.innerHTML = '<div class="vacio">No hay rutas en curso.</div>';
        return;
    }
    let html = "";
    rutas.forEach(function (r, i) {
        const color = COLORES[i % COLORES.length];
        const avance = r.puntos_planificados > 0
            ? Math.round(100 * r.posiciones_registradas / r.puntos_planificados) : 0;
        const velocidad = r.velocidad_kmh !== null ? r.velocidad_kmh + " km/h" : "";
        html += '<div class="ruta' + (r.ruta_id == rutaSeleccionada ? " sel" : "") + '" data-ruta="' + r.ruta_id + '">'
            + '<div class="r1"><span class="punto" style="background:' + color + '"></span>Ruta ' + r.ruta_id + " · " + texto(r.repartidor) + "</div>"
            + '<div class="r2">' + texto(r.matricula) + " · " + texto(r.tipo_vehiculo) + "</div>"
            + '<div class="barra"><div style="width:' + avance + "%;background:" + color + '"></div></div>'
            + '<div class="r3"><span>' + r.posiciones_registradas + " de " + r.puntos_planificados + " puntos · " + avance + " %</span><span>" + velocidad + "</span></div>"
            + '<a href="hoja_ruta.php?ruta=' + r.ruta_id + '">Ver entregas →</a></div>';
    });
    lista.innerHTML = html;

    // Pulsar una ruta: el mapa la encuadra y abre su ventana
    lista.querySelectorAll(".ruta").forEach(function (tarjeta) {
        tarjeta.addEventListener("click", function (ev) {
            if (ev.target.tagName === "A") {
                return;
            }
            seleccionar(tarjeta.dataset.ruta);
        });
    });
}

function seleccionar(rutaId) {
    rutaSeleccionada = rutaId;
    document.querySelectorAll(".ruta").forEach(function (t) {
        t.classList.toggle("sel", t.dataset.ruta == rutaId);
    });
    const c = capas[rutaId];
    if (c) {
        mapa.fitBounds(c.planificada.getBounds(), { padding: [30, 30] });
        if (c.marcador) {
            c.marcador.openPopup();
        }
    }
}

// ---------- Mapa: recorridos y posicion actual ----------
function pintarMapa(datos) {
    datos.rutas.forEach(function (r, i) {
        const color = COLORES[i % COLORES.length];
        const planificado = datos.recorrido[r.ruta_id] || [];
        const hecho = datos.posiciones[r.ruta_id] || [];

        if (!capas[r.ruta_id]) {
            capas[r.ruta_id] = {
                planificada: L.polyline(planificado, { color: color, weight: 3, dashArray: "7 6", opacity: 0.8 }).addTo(mapa),
                hecha: L.polyline(hecho, { color: color, weight: 6 }).addTo(mapa),
                marcador: null
            };
        } else {
            capas[r.ruta_id].hecha.setLatLngs(hecho);
        }

        if (r.latitud !== null) {
            const posicion = [parseFloat(r.latitud), parseFloat(r.longitud)];
            const ventana = "<b>Ruta " + r.ruta_id + " · " + texto(r.repartidor) + "</b><br>"
                + texto(r.velocidad_kmh) + " km/h · última posición " + hora(r.ultima_hora) + "<br>"
                + "Cortes de señal: " + r.cortes;
            const c = capas[r.ruta_id];
            if (!c.marcador) {
                c.marcador = L.marker(posicion, {
                    icon: L.divIcon({
                        className: "",
                        html: '<div class="pulso" style="background:' + color + ";color:" + color + '"></div>',
                        iconSize: [16, 16]
                    })
                }).addTo(mapa).bindPopup(ventana);
            } else {
                c.marcador.setLatLng(posicion);
                c.marcador.setPopupContent(ventana);
            }
        }
    });

    // La primera vez: encuadrar todas las rutas
    if (primeraCarga && datos.rutas.length > 0) {
        const grupo = L.featureGroup(Object.values(capas).map(function (c) { return c.planificada; }));
        mapa.fitBounds(grupo.getBounds(), { padding: [30, 30] });
    }
}

// ---------- Peticion a posiciones.php ----------
function actualizar() {
    fetch("posiciones.php", { cache: "no-store" })
        .then(function (respuesta) {
            if (respuesta.status === 401) {
                window.location = "login.php?caducada=1";
                return null;
            }
            return respuesta.json();
        })
        .then(function (datos) {
            if (!datos) {
                return;
            }
            pintarLista(datos.rutas);
            pintarMapa(datos);
            if (!primeraCarga) {
                actualizarIndicadores(datos.indicadores);
            }
            primeraCarga = false;
        })
        .catch(function () {
            // Si falla una peticion, el panel sigue con los ultimos datos
        });
}

actualizar();
setInterval(actualizar, SEGUNDOS * 1000);

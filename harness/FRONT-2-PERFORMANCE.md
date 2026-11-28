# Rendimiento Front 2 — 2026-11-28

Trabajo local. Sin deploy ni cambios de backend/Supabase.

## Carga inicial de JavaScript

La inspección del build encontró que el chunk compartido `vendor` arrastraba
gráficas, PDF y animaciones mediante imports estáticos. Filtrar únicamente
los hints `modulepreload` del HTML no eliminaba esas dependencias.

Se separaron MUI/Emotion y los helpers compartidos de Babel/core-js del
grupo genérico, conservando las importaciones bajo demanda existentes.

| Dependencias del arranque | Antes | Después |
| --- | ---: | ---: |
| JavaScript sin comprimir | 2.975.556 bytes | 1.966.735 bytes |
| Suma estimada con gzip | 867.100 bytes | 560.123 bytes |

Reducción aproximada: 35,4 % en gzip. Incluye imports estáticos transitivos
y modulepreloads del HTML. Excluye CSS, imágenes y rutas dinámicas.
No representa tiempo de carga real ni garantiza igual compresión en hosting.

## Verificación reproducible

Desde `frontend`, después de compilar `/v2/`:

```sh
node scripts/measure-entry.mjs dist-v2 --check
```

El chequeo falla si charts, PDF, motion, flow o zoom vuelven al grafo inicial.
Usa el parser de TypeScript para seguir imports estáticos; no ejecuta servicios.

Chrome contra el preview de producción: login renderizado sin descargar
charts/PDF/motion; importación posterior de TendenciaAsistenciaChart y
exportarPdf aprobada. Las conexiones externas se interceptaron y bloquearon.
Esto verifica carga de módulos, no exportación de un reporte real.

## Consultas de Seguimiento

Las dos consultas de testimonios, el historial de fechas reportadas y las
reuniones no realizadas se habilitan al abrir Seguimiento en el Dashboard
de Líder de Casa de Paz. Se mantienen las claves de caché y la habilitación
por defecto en los otros consumidores de los hooks. La pestaña muestra
espera/error/reintento locales para no presentar ceros durante la carga.

Prueba sin servicios reales, usando QueryObserver de TanStack:

```sh
node scripts/check-dashboard-loading.cjs
```

Comprueba consultas deshabilitadas, activación, reutilización de caché,
invalidación y separación de claves entre Casas de Paz.

## Cierre del bloque de frontend

- Precarga automática de banners grandes retirada; se conservan los pequeños emblemas.
- Modales de ficha/alta de Personas bajo demanda y búsqueda local con prioridad diferida.
- Caché del roster durante 60 segundos, con invalidación de roster/indicadores/cumpleaños al editar identidad, fecha de nacimiento, crear o mover personas.
- Catálogos de Reportes y Calendario ya tenían vigencias largas; se conservaron.
- Membresía ya usa páginas del servidor; no se reescribió su contrato.

Build final: 565.756 bytes estimados con gzip para el grafo inicial (34,8 % menos
que los 867.100 bytes originales). Es una fotografía del build, no un presupuesto
fijo por hash ni una medición de descarga real.

## Prueba de recorridos con páginas reales

```sh
node scripts/check-dashboard-loading.cjs
node scripts/check-personas-cache.cjs
node node_modules/vite/bin/vite.js build --config scripts/performance/vite.config.ts --base=/v2/
node node_modules/vite/bin/vite.js preview --outDir dist-perf-qa --base=/v2/ --host 127.0.0.1 --port 18576
# En otra terminal:
node scripts/performance/run.cjs
```

El build QA es separado, está excluido de git y no se publica. La entrada
de pruebas exige el marcador del runner antes de modificar su store local.
Playwright crea contextos nuevos, intercepta todas las conexiones externas,
simula lecturas y rechaza escrituras. No se usan cuentas reales.

Recorrido: Dashboard → Personas → Reportes → Calendario → Personas → Dashboard,
con CPU 4x, descarga de 1,6 Mbps, latencia 150 ms y demora de API simulada 80 ms.
Se usaron 1.000 personas, desktop claro (1440 px) y móvil oscuro (390 px).
Comprueba DOM paginado, ausencia de errores JS/escrituras y apertura/cierre del alta.

| Tiempo observado en una ejecución | PC | Móvil |
| --- | ---: | ---: |
| Entrada fría de Dashboard | 4,25 s | 3,62 s |
| Primera entrada a Personas | 1,59 s | 1,17 s |
| Reportes | 2,00 s | 1,47 s |
| Calendario | 0,94 s | 0,93 s |
| Regreso a Personas | 0,22 s | 0,18 s |
| Regreso a Dashboard | 1,03 s | 0,49 s |

Los dos regresos no solicitaron nuevamente datos. Son tiempos de disponibilidad
de contenido en un harness con proveedores/router y páginas reales, **sin el
AppShell ni login completos**. No son LCP/INP/CLS, SLA ni una comparación temporal
antes/después. Las respuestas son simuladas; no miden latencia o capacidad real
de Supabase/hosting. Los archivos iniciales del harness difieren de los del build
normal; el peso inicial de la app se comprueba por separado con measure-entry.

## Límites fuera del bloque

El roster de miembros todavía recibe todas las filas del RPC fn_personas_de_cdp:
sus filtros, conteos e indicadores dependen de ese conjunto completo. Para
paginarlo de verdad en el servidor hay que acordar una API con filtros, orden,
conteo global y agregados. No se cambió el backend ni se recortaron resultados.
LCP/INP/CLS de sesiones reales, carga concurrente de Supabase y configuración
de caché/compresión del hosting requieren una etapa específica posterior.

## Regresión de posición del sidebar con modales

El scroll lock de Radix añade `overflow: hidden` a body. Un sidebar sticky
puede cambiar entonces de ancestro de scroll: con la página a 545 px,
su borde y logo saltaban exactamente -545 px al abrir Dialog y se restauraban
al cerrarlo. Medir solamente con la página arriba no detectaba el error.

El sidebar de Casa de Paz es fixed desde 768 px; desktop-workspace reserva
su ancho. No se desactivan el scroll lock, el foco del modal ni el scroll interno.

Después del build QA, ejecutar desde frontend:

```sh
node scripts/performance/check-sidebar-modal.cjs
```

La prueba inicia y cierra su propio preview, intercepta servicios externos y
compara scroll de ventana, borde del menú, scroll interno y posición del logo
antes/durante/después. Cubre 768/900/1440 px, viewport de 500 px de alto y
claro/oscuro. `MEASURE_ONLY=1` imprime la medición sin exigir estabilidad,
para diagnosticar futuras regresiones. La validación normal debe pasar sin
esa variable.

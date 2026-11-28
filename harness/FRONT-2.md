# Front 2 — trabajo local del equipo

Rama de trabajo: `codex/front-2`. Equipo: Gonzalo, Matías y Daniel.
Estado: experimental. **No desplegar ni fusionar a master.** El sitio oficial sigue sin cambios.

## Iniciar en otra computadora

1. Clonar `https://github.com/astlimbarko/domain-visionhub.git` (se necesita acceso al repositorio).
2. Ejecutar `git fetch origin` y `git switch --track origin/codex/front-2`.
3. Instalar Node.js 22. Desde `frontend`, ejecutar `npm ci`.
4. Copiar `.env.example` a `.env.local` y completar URL y clave pública anon de Supabase del proyecto existente, por un canal privado del equipo. Nunca usar service_role ni commitear archivos de entorno.
5. Ejecutar `npm run dev:v2 -- --host 127.0.0.1` y abrir `http://127.0.0.1:5174/v2/login` (o el puerto que indique Vite).

Login y permisos: Supabase existente. Cada persona usa su cuenta; no hay lista de correos adicional. La conexión es a datos reales: un cambio desde una acción habilitada puede persistir en producción aunque el frontend sea local. No modificar backend, base ni configuración de Supabase.

Con Docker, crear `frontend/.env.preview` con las mismas variables y ejecutar desde la raíz `docker compose -f frontend/compose.preview.yaml up -d --build`. URL: `http://127.0.0.1:5178/v2/login`. Requiere la imagen base `visionhub-frontend:latest`; si falta, usar la opción Node anterior.

## Qué está integrado y qué sigue

- Inicio móvil de Líder de Casa de Paz: diseño aislado en Shadow DOM, datos existentes y tema claro/oscuro compartido con el sistema.
- Menú original del panel, navegación y servicios conservados. Tablet y escritorio todavía usan la presentación anterior.
- Papeletas sigue pendiente: sin contador inventado ni nueva escritura de notificaciones.
- Matías continuará Reporte de Casa de Paz, Asistencia y Evangelismo, y luego tablet/escritorio, conservando handlers y validaciones.
- El transporte experimental habilita acciones reales para el contexto LIDER_CDP. Los otros roles conservan las restricciones de prueba. No eliminar esta protección globalmente para resolver problemas visuales.
- Las pruebas automáticas deben interceptar Supabase: no enviar formularios contra datos reales.

## Preparación para publicación futura

`npm run build:v2` compila a `frontend/dist-v2/` para `/v2/`, incluido `.htaccess` de subcarpeta. `VITE_APP_URL` debe ser el origen del sitio, sin `/v2`; el prefijo se agrega automáticamente.

React Router, recursos estáticos y redirecciones del frontend usan la base del build. Estado de autenticación persistido y borradores de formularios se separan de V1. Supabase conserva el almacenamiento de sesión experimental separado del sitio oficial.

El flujo `.github/workflows/check-v2.yml` solo compila y conserva un artefacto. **No contiene FTP ni pasos de publicación.** Subir esta rama no publica el sitio.

Antes de un deploy futuro: revisar configuración Apache para que el router de V1 deje pasar `/v2/`; excluir `v2/**` de las sincronizaciones FTP de V1; revisar allowlist de redirecciones Supabase para OAuth/recuperación bajo `/v2/`; verificar recargas de rutas profundas en el servidor real. Nada de esto autoriza cambiar Supabase hoy.

El ajuste mínimo de convivencia de hosting se prepara aparte en `codex/v2-host-routing`, sin cambios de interfaz de V1. No fusionarlo ni ejecutarlo hoy.

Cuando se publique, subir únicamente el contenido de `dist-v2/` a la carpeta `v2/` del mismo hosting. Nunca subir este frontend a la raíz ni fusionar toda esta rama para lograrlo. La sustitución definitiva de V1 queda para otro paso aprobado.

## Verificación de esta entrega (2026-11-15)

Tipos y build /v2/ aprobados en Docker; QA con red interceptada aprobado en móvil, tablet y escritorio. Lint sin errores (22 advertencias existentes de Fast Refresh); build con advertencias no bloqueantes de CSS y tamaño de chunks.

GitHub Actions no inició el job por bloqueo de facturación de la cuenta (ejecución 43680554399). Esto no afecta el código subido ni el trabajo local. El equipo puede correr `npm run build:v2` localmente; revisar facturación antes de depender de Actions. No se realizó ningún deploy ni merge a master.

## Acuerdo de migración para el equipo y Codex

Objetivo: trasladar progresivamente todas las funciones del frontend existente a Front 2, conservando su lógica real y renovando su apariencia. Reutilizar componentes, hooks, servicios, rutas, permisos y validaciones existentes cuando corresponda; no reconstruirlos como demos ni duplicar reglas de negocio. La base combina AdminLTE y MUI (Material UI).

Orden de trabajo: primero móvil, después tablet y finalmente PC. Matías tiene asignado terminar el rol completo de Líder de Casa de Paz. Después se continuará con Líder de Red y los demás roles, uno por uno; la asignación de esas etapas se definirá con Gonzalo. No migrar todo de una sola vez.

Reglas de estilos:

- Móvil y tablet deben tener estilos propios, aislados del frontend oficial y de las reglas globales de AdminLTE/MUI. La integración de componentes de estas librerías no autoriza que sus estilos contaminen el diseño personalizado.
- No crear nuevas variables CSS globales, ni reglas en `:root`, `html`, `body` o selectores genéricos que cambien otras pantallas. No borrar ni renombrar los estilos globales del frontend existente para conseguir aislamiento.
- El Inicio móvil actual usa Shadow DOM con CSS local. Conservar ese límite. Para nuevas pantallas usar un aislamiento equivalente verificable, con variables internas al componente si hacen falta. Los ajustes externos de encuadre deben activarse únicamente para esa pantalla y tamaño, sin afectar el resto.
- Tablet todavía NO está migrada: hoy conserva la presentación anterior. Al implementarla se basará en móvil, con el mismo aislamiento. PC se adaptará después de manera coherente; su vista actual no es definitiva.
- Mantener claro/oscuro con el controlador de tema existente, la foto/iniciales y datos dinámicos reales. Conservar la navegación y el menú desplegable original. Las imágenes decorativas no deben contener nombres, direcciones ni otros datos variables.

Antes de dar por terminada cada pantalla: comprobar los datos y acciones existentes con red interceptada, claro/oscuro, tamaños móviles/tablet/PC pertinentes, ausencia de desbordes o recortes y que los estilos no alteren otras pantallas. Registrar avances y pendientes en la bitácora de la persona que trabaja. No hacer pruebas automáticas que escriban en Supabase real.

Todo se trabaja en `codex/front-2`, dentro del repositorio VisionHub. V1 debe permanecer intacta. `/v2/` es la dirección preparada para una publicación futura; hoy solo trabajo local y push a GitHub. No desplegar ni fusionar a `master` sin una nueva autorización de Gonzalo.
## Seguimiento obligatorio en Jira

Toda sesión debe cumplir la regla permanente de registro en Jira de `AGENTS.md`, además de mantener la bitácora por persona. No duplicar tickets ni marcar como terminada la migración completa por haber entregado su Inicio móvil.

| Ticket | Alcance |
| --- | --- |
| [KAN-511](https://visionhubsc.atlassian.net/browse/KAN-511) | Épica de migración gradual de Front 2 |
| [KAN-512](https://visionhubsc.atlassian.net/browse/KAN-512) | Registro retrospectivo de la base experimental, Inicio móvil e integración entregados |
| [KAN-513](https://visionhubsc.atlassian.net/browse/KAN-513) | Matías: terminar Líder de Casa de Paz, reporte/asistencia/evangelismo y adaptación posterior |
| [KAN-514](https://visionhubsc.atlassian.net/browse/KAN-514) | Planificar Líder de Red y demás roles tras Casa de Paz |
| [KAN-515](https://visionhubsc.atlassian.net/browse/KAN-515) | Regla permanente de Jira y documentación compartida |

El registro retrospectivo del 2026-11-19 refleja esta conversación y sus evidencias; no presume el estado de trabajos posteriores o ajenos al chat. Revisar Jira al retomar. No se ejecutó deploy ni merge a master.

## Presentación compartida de Sublíder de Casa de Paz (2026-11-28)

Por solicitud de Matías, Sublíder reutiliza la familia visual existente del Líder:
Perfil, Personas/Membresía, Reportes, Historial de reportes, Asistencia,
Evangelismo y Calendario, en móvil/tablet/PC y claro/oscuro.

`usaDisenoCasaDePaz` es solo un selector de presentación. El contexto activo,
las rutas habilitadas, los handlers y sus condiciones de permisos se conservan.
Actualización por solicitud de Matías: la entrada del sublíder es Inicio, con los
cuatro accesos compartidos del líder. La ruta Dashboard muestra ese Inicio para
el sublíder, incluso con vista=indicadores; no habilita indicadores exclusivos.
Membresía permanece dentro de Personas y los SVG/estilos se comparten, sin copias.

Se mantienen las acciones exclusivas de líder detrás de sus condiciones
originales y la protección experimental de escrituras de Sublíder. Se añadieron
solo consultas de lectura explícitas para los datos del perfil, calendario,
membresía y búsquedas que necesita la presentación. No se cambió Supabase.

Validaciones locales con red interceptada:

```sh
node scripts/check-subleader-transport.cjs
node node_modules/vite/bin/vite.js build --config scripts/performance/vite.config.ts --base=/v2/
node scripts/performance/check-subleader.cjs
```

El segundo chequeo recorre siete secciones y Membresía, con AppShell y el
controlador de tema reales, a 390/900/1440 px en ambos temas. Verifica ausencia
de desbordes, errores JS, escrituras y controles exclusivos del líder. El
transporte se prueba aparte con fetch simulado. Este bloque aún no se desplegó.

Actualización 2026-11-28: Matías autorizó y se publicó este bloque en /v2/ (617019f), incluido Inicio del sublíder e identificador dentro del banner. V1 sin cambios; controles de escritura experimentales conservados.

# Constructor de CdP: miembros de sede actual

Fecha: 2027-01-01. Rama: fix/cdp-daniel-francisco-viviana.

## Caso verificado

En producción, con la sesión admin de Gonzalo, constructor de Centro de Vida Montero > nueva CdP de la red Daniel, buscar Francisco Cabrera devuelve No se encontraron personas. Su ficha existe, tiene formulario de membresía completo y pertenencia principal vigente a la CdP de Ana María. Viviana tiene ficha y pertenencia vigente a la misma CdP, pero formulario de membresía incompleto. No se encontró una nueva CdP encabezada por Francisco ni cargos actuales de ambos. No hay correo ni cuenta asociada con los emails suministrados al iniciar la investigación.

Las dos fichas conservan iglesia de origen 4 Anillo, mientras la Casa de Paz vigente es de Montero. Las sedes pertenecen al mismo grupo administrativo. No cambiar ni duplicar las personas para sortear el defecto.

## Causa y corrección propuesta

fn_buscar_personas, con búsqueda global desactivada en este constructor, restringe por persona.iglesia_id. fn_estructura_crear_cdp también exige coincidencia estricta del origen al validar el líder. Se amplía solo la elegibilidad a miembros principales vigentes de una Casa de Paz activa, no eliminada y perteneciente a la sede seleccionada, siempre dentro del mismo grupo administrativo.

No habilita búsqueda global nueva ni personas de iglesias/grupos ajenos, membresías cerradas, secundarias/eliminadas o CdP inactivas/eliminadas. Mantiene controles de iglesia alcanzable, rol, OTP, visibilidad, firma/OID/ACL/owner/search_path/SECURITY DEFINER y demás cuerpo de las RPC. La migración no actualiza datos ni correos ni membresías: solo esas dos condiciones.

## Pruebas

PostgreSQL 17.6 efímero, sin red/puertos y con datos ficticios: se reprodujo el fallo original y luego se probó búsqueda y creación con líder de origen distinto pero miembro actual válido; también líder nativo y creación sin líder. Pasaron nueve exclusiones, ausencia de alta parcial ante rechazo, búsqueda global opt-in existente, permisos/iglesia/login/OTP, aplicación doble idempotente y preservación de identidad/membresía y metadatos de seguridad.

Los fixtures usan stubs de autorización y OTP: no reemplazan una prueba integral de RLS ni de autenticación real. La prueba de frontend previa al cambio usa la sesión admin real; no se crean datos ficticios en producción.

Reproducción desde raíz de esta rama, con un contenedor vacío llamado visionhub-cdp-daniel-test:

```powershell
docker run -d --rm --name visionhub-cdp-daniel-test --network none --tmpfs /var/lib/postgresql/data -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17.6
docker exec visionhub-cdp-daniel-test pg_isready -U postgres
# Continuar solo cuando acepte conexiones.
docker cp supabase/tests/fixtures/constructor_cdp_sede_baseline.sql visionhub-cdp-daniel-test:/tmp/baseline.sql
docker cp supabase/migrations/20270101212101_constructor_cdp_miembros_sede_actual.sql visionhub-cdp-daniel-test:/tmp/migration.sql
docker cp supabase/tests/constructor_cdp_sede.sql visionhub-cdp-daniel-test:/tmp/tests.sql
docker exec visionhub-cdp-daniel-test psql -U postgres -v ON_ERROR_STOP=1 -f /tmp/baseline.sql -f /tmp/migration.sql -f /tmp/migration.sql -f /tmp/tests.sql
docker stop visionhub-cdp-daniel-test
```

## Estado productivo

Gonzalo autorizó explícitamente la corrección productiva y las operaciones reales solicitadas. Se aplicó la migración con versión remota 20270101212101. Antes de operar se comprobaron huellas idénticas de las fichas y membresías: la migración no modificó esos datos. La búsqueda del frontend encontró a Francisco y desde el constructor se creó una única CdP en la red Daniel de Montero, con Francisco como líder.

Resultado real: Francisco es líder y Viviana sublíder de la nueva CdP. Ambos correos se guardaron desde los formularios del frontend local, autenticado manualmente por Gonzalo contra el proyecto real. Dar acceso creó las dos cuentas confirmadas y vinculadas a las fichas originales, con los roles correspondientes únicamente en Montero y cambio obligatorio de contraseña en app_metadata. No se probaron inicios de sesión suplantando a los nuevos usuarios.

Gonzalo confirmó que la esposa corresponde a la ficha existente Rosmery Perez. Las tres personas quedaron con una sola membresía principal activa en la nueva CdP. Se conservaron las tres filas de Ana María, cerradas el 2027-01-01, y se abrieron filas nuevas con fecha local de Bolivia. Este traslado puntual se hizo por transacción SQL autorizada y comprobaciones atómicas, porque el frontend/RPC existente solo admite cambio a otra red, no entre CdP de la misma red. No se modificó esa regla global ni se simuló un traslado por frontend. La auditoría registra al administrador Gonzalo que autorizó la operación.

Las fichas mantienen su iglesia de origen. Francisco y Rosmery conservan membresia_completada=true; Viviana conserva false: asignar cargo y pertenencia no completa su formulario. No se borraron personas ni pertenencias anteriores, ni se cambiaron asistencias históricas. Dirección y horario no fueron suministrados y no se inventaron.

## Correo faltante desde frontend

Por indicación expresa de Gonzalo, los dos correos se completarán desde el frontend, sin actualizaciones SQL de sus fichas ni copia de correo desde Auth. Se retiró una migración local no aplicada que proponía esa copia.

Se agregó aviso al seleccionar líder/sublíder sin correo en los diálogos de CdP y al usar Dar acceso. El formulario guarda solo el correo en la ficha existente, mediante el cliente autenticado y RLS. Valida el formato, normaliza espacios/mayúsculas y evita sobreescribir un correo que otro operador haya agregado mientras tanto. Un error de lectura o guardado impide continuar; cancelar descarta respuestas tardías. Dar acceso pide una confirmación separada después del guardado, manteniendo la cuenta vinculada a la persona existente.

Siete pruebas automatizadas del control de correo aprobadas: formato, ficha con/sin correo, continuación única, cancelación, fallo de lectura y respuestas concurrentes/tardías. TypeScript/Vite compila; lint terminó sin error con advertencias del repositorio. Prueba visual autenticada en 127.0.0.1:5174 completada: Francisco sin correo desde Dar acceso; Viviana sin correo desde selección de sublíder; guardado y continuación correctos; Dar acceso reutiliza el correo ya guardado y crea la cuenta. Consultas de solo lectura confirmaron correos, cuentas confirmadas, bandera de cambio de contraseña, cargos y unicidad de las pertenencias. La prueba se ejecutó con administrador, sin afirmar cobertura visual de todos los roles ni suplir la revisión de RLS para cada uno.

## CdP de Ana María y revisión visual adicional

Gonzalo reportó la tarjeta de Florida 275 como Líder sin asignar y sin sublíder. Los tres cargos vigentes existen: Ana María como líder y anfitriona, Angela Salvatierra Gutierrez como sublíder. Sus filas conservan la sede de origen 4 Anillo. El constructor filtraba casa_de_paz_cargo.iglesia_id por Montero y obtenía cero cargos para esa casa.

La lectura ahora usa un join interno a casa_de_paz y filtra por la sede real de la casa, manteniendo RLS de ambas tablas y los filtros de cargos vigentes/no eliminados. La comprobación de solo lectura dio cero cargos con el filtro anterior y tres con el corregido. No se reasignaron cargos ni se modificaron fichas o registros de esta casa.

Prueba visual con la misma sesión: tras recargar aparecen líder, sublíder y anfitriona en el panel y en la tarjeta. Dirección Florida 275 La Cruz y horario viernes 19:00 siguen visibles. Se guardaron capturas locales de antes/después y del panel Francisco/Viviana, fuera del repositorio por contener información personal. También se corrigió la alineación del ícono de Restablecer contraseña del sublíder. Compilación TypeScript/Vite aprobada después de estos cambios; lint de los dos archivos modificados sin errores, con advertencia preexistente de estado en efecto del panel. No se probó una reasignación real en la casa de Ana María porque sus cargos ya eran correctos.

## Respaldo de correo para responsables de todas las CdP

La sublíder tiene cuenta confirmada, pero persona.correo es NULL. La RPC fn_estructura_correos_respaldo solo cubría personas con iglesia de origen igual a la sede abierta. La migración 20270102020235, aplicada en el mismo proyecto, conserva esa lectura y agrega responsables con cargo vigente en casas visibles de la sede seleccionada, de origen dentro del mismo grupo administrativo. No contiene nombres, correos ni identificadores particulares: es la misma regla para todas las casas.

No completa correo en la ficha, no modifica cuentas ni cargos y no amplía la lectura a miembros sin cargo. Conserva el permiso de entrada existente y exige fn_puede_ver_cdp para los responsables agregados. Huella completa de la ficha de la sublíder idéntica antes/después. OID, ACL, owner, search_path, SECURITY DEFINER y volatilidad preservados.

Pruebas en PostgreSQL 17.6 efímero: reproducción de exclusión original, respaldo nativo conservado, responsable de sede actual incluido una sola vez aun con dos cargos, aislamiento por sede/grupo, exclusión de cargo cerrado/eliminado, casa eliminada/no visible, persona eliminada, ficha con correo propio y persona sin cuenta; rechazo por permiso y aplicación doble idempotente. Fixtures con autorización/visibilidad simuladas explícitamente. Archivos constructor_correo_sede*.sql y fixture correspondiente. Para reproducir, cargar fixture, migración original 20260811120000, prueba _antes, nueva migración dos veces y prueba final en una base vacía; no ejecutar los fixtures en producción. Contenedor retirado al terminar. Asesores de seguridad antes/después sin aumento ni nuevos tipos de hallazgos; quedan avisos preexistentes fuera de esta tarea.

Jira no se registró: se mantiene la indicación previa de Gonzalo de omitirlo tras rechazos de acceso. PR #154 concentra los cambios para revisión. No hay merge ni deploy de frontend en esta tarea; la migración de búsqueda indicada arriba sí fue aplicada con autorización.

Verificación visual del respaldo aplicada: tras recargar el frontend local autenticado, el panel de Ana María muestra el correo de cuenta de la sublíder y la acción Restablecer contraseña. Captura cdp-ana-maria-correo-sublider.png guardada fuera del repo. No se cambió el correo de la ficha ni su cuenta. Este ajuste es solo SQL de lectura: no requirió cambiar ni recompilar el frontend respecto del commit anterior ya validado.

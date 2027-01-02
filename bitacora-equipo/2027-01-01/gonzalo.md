# Gonzalo — 2027-01-01

- [x] Abrí la rama fix/cdp-daniel-francisco-viviana desde origin/master 85326f2 en worktree separado, conservando los cambios previos del checkout principal.
- [x] Reconocí el proyecto Supabase Centro de Vida (mkgdeunylrmuogrfmdnq) y localicé la red Daniel de Centro de Vida Montero. Francisco Cabrera Rojas y Viviana Karen Becerra Villarreal existen y tienen pertenencia activa a la misma CdP de Montero; sin cargos actuales ni correo/cuenta de acceso con los emails suministrados. Francisco tiene membresia_completada=true; Viviana=false. No se crean personas duplicadas.
- [x] Investigación inicial completada; ver resultados operativos y verificación final al cierre de este archivo.
- [ ] Jira sigue pendiente de acceso; Gonzalo pidió omitir tras dos rechazos 403 en esta sesión. No se afirma registro en Jira.

- [x] Gonzalo inició sesión admin y pidió cuidado con producción. Reproduje desde UI real del constructor de Montero > Nueva CdP de red Daniel: Francisco Cabrera no aparece. No se guardó la CdP ni se enviaron invitaciones durante la prueba.
- [x] Preparé migración local constructor_cdp_miembros_sede_actual y reproduje el rechazo original en PostgreSQL 17.6 aislado. Pruebas aprobadas de búsqueda/creación, 9 exclusiones (grupo ajeno, sin vínculo, cerrada/secundaria/eliminada, CdP inactiva/eliminada), ausencia de creaciones parciales, global opt-in, login, permisos, OTP, idempotencia, identidad/membresía intactas y OID/ACL/config preservados. Fixtures ficticios con stubs de seguridad explícitos, no prueba integral RLS.
- [x] Bloqueo inicial de revisión automática resuelto con la autorización explícita posterior de Gonzalo, registrada abajo.

- [x] La búsqueda real del constructor por nombre simple Viviana devuelve otras homónimas pero excluye a Viviana Karen Becerra Villarreal; confirma filtro por sede de origen, no ausencia de ficha. Cerré el diálogo de alta sin guardar. Seguimiento de autorización de migración productiva pendiente.

- [x] Rama subida (commit efbfea2) y PR borrador #154 creado hacia master: https://github.com/astlimbarko/domain-visionhub/pull/154. Migración aún NO aplicada. Reporte y pruebas aisladas incluidos. Se retiró el contenedor efímero. Corregí whitespace del archivo de pruebas; sin cambio funcional ni repetición innecesaria de tests.
- [x] Autorización recibida y operaciones completadas posteriormente; resultados al cierre de este archivo.

- [x] Gonzalo autorizó explícitamente aplicar la corrección en producción, completar la CdP y crear/configurar las cuentas de Francisco y Viviana con la contraseña inicial que indicó (no se versiona). Indicó trasladar también a Rosmery, esposa de Francisco, previa identificación inequívoca. Se prepara texto breve para Matías por WhatsApp, sin enviarlo automáticamente.

- [x] Con autorización explícita de Gonzalo apliqué la corrección productiva constructor_cdp_miembros_sede_actual (versión 20270101212101). Las huellas de Francisco/Viviana y sus membresías quedaron idénticas antes de operar; el cambio fue solo de funciones. Desde UI real la búsqueda ya encuentra a Francisco y se creó una única CdP nueva en red Daniel, Montero, con su cargo de líder.
- [x] Gonzalo confirmó inequívocamente que la esposa es la ficha existente Rosmery Perez, de la CdP de Ana María. No se renombra ni duplica. Traslado pendiente junto con Francisco y Viviana.
- [x] Aviso general de correo faltante implementado, probado desde frontend y reutilizado para ambos responsables.

- [x] Gonzalo precisó que Francisco y Viviana deben completar sus correos exclusivamente desde el frontend, para validar una solución reutilizable. Se retiró la migración local no aplicada que proponía copiarlos desde Auth. No se actualizaron sus correos por SQL. La compilación TypeScript/Vite terminó correctamente; prueba visual del aviso nuevo pendiente.

- [x] Prueba visual autenticada del frontend local contra el proyecto real: Dar acceso detectó correo faltante de Francisco, lo guardó desde la UI y luego creó su acceso sobre la ficha existente. Seleccionar a Viviana como sublíder mostró el aviso general, guardó su correo desde UI y persistió el cargo SUBLIDER_CDP en la nueva CdP. Consultas solo de lectura confirmaron ambos correos y cargos; ninguna actualización SQL de sus correos. Compilación final aprobada; 7 pruebas aprobadas y lint sin errores (advertencias existentes).

- [x] Acceso de Viviana creado desde frontend; consultas de solo lectura confirmaron cuentas de ambos, roles LIDER_CDP/SUBLIDER_CDP en Montero y app_metadata.debe_cambiar_contrasena=true. No se inició sesión por ellos ni se versionan claves.
- [x] Traslado autorizado de Francisco, Viviana y Rosmery ejecutado mediante transacción SQL atómica con verificaciones de personas, CdP/red, pertenencias esperadas, ausencia de duplicados/cargos de origen y actor Gonzalo en auditoría. El frontend actual solo admite cambiar a otra red; no se afirma prueba visual de este traslado. Se cerraron 3 filas anteriores el 2027-01-01 y abrieron 3 nuevas; cada persona conserva exactamente una pertenencia principal. Sin borrar historia, cambiar origen ni completar ficticiamente la membresía de Viviana.
- [x] Reporte de consistencia actualizado en harness/CONSTRUCTOR-CDP-SEDE-ACTUAL.md. No se inventaron dirección ni horario de reunión. No se hizo merge ni deploy del frontend. Se prepara actualización del PR #154 y texto para Matías, sin enviar WhatsApp.

- [x] Commit 3a2de63 subido a fix/cdp-daniel-francisco-viviana. PR #154 actualizado hacia master y marcado listo para revisión: https://github.com/astlimbarko/domain-visionhub/pull/154. Confirmado abierto, sin merge ni deploy. Recarga del frontend conserva Francisco y Viviana como responsables. Lint de los archivos nuevos/modificados de correo sin advertencias ni errores. Jira sigue omitido por indicación expresa ante falta de acceso.

- [x] Gonzalo pidió guardar capturas y revisar la CdP de Ana María (Florida 275), cuyo líder/sublíder no aparecían. PR #154 volvió a borrador. Consultas de solo lectura confirman cargos vigentes de Ana María y Angela Salvatierra Gutierrez, conservando iglesia de origen 4 Anillo mientras su CdP pertenece a Montero. Se identificó filtro incorrecto en lectura frontend por casa_de_paz_cargo.iglesia_id. Corrección local: join a casa_de_paz y filtro por sede real de la casa, con RLS existente. Sin reasignar cargos ni actualizar datos.

- [x] Revisión visual adicional completada: capturas guardadas fuera del repo de Ana María antes/después y Francisco/Viviana final. Tras recarga, Ana María aparece como líder y anfitriona y Angela Salvatierra Gutierrez como sublíder; dirección y horario conservados. Consulta comparativa: filtro anterior 0 cargos, filtro por sede de la casa 3 cargos. No se alteraron sus cargos/personas. Se ajustó ícono de Restablecer contraseña para que no salte de línea. Compilación aprobada después de ambos cambios; lint sin errores (advertencia preexistente del panel).

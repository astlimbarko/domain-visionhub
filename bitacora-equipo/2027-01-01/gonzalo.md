# Gonzalo — 2027-01-01

- [x] Abrí la rama fix/cdp-daniel-francisco-viviana desde origin/master 85326f2 en worktree separado, conservando los cambios previos del checkout principal.
- [x] Reconocí el proyecto Supabase Centro de Vida (mkgdeunylrmuogrfmdnq) y localicé la red Daniel de Centro de Vida Montero. Francisco Cabrera Rojas y Viviana Karen Becerra Villarreal existen y tienen pertenencia activa a la misma CdP de Montero; sin cargos actuales ni correo/cuenta de acceso con los emails suministrados. Francisco tiene membresia_completada=true; Viviana=false. No se crean personas duplicadas.
- [ ] Verificar Casa de Paz de Ana María, existencia de nueva CdP y probar flujo frontend. Alta/correos/cargos aún sin cambios. Revisar manejo de iglesia de origen 4 Anillo vs membresía actual en Montero antes de operar.
- [ ] Jira sigue pendiente de acceso; Gonzalo pidió omitir tras dos rechazos 403 en esta sesión. No se afirma registro en Jira.

- [x] Gonzalo inició sesión admin y pidió cuidado con producción. Reproduje desde UI real del constructor de Montero > Nueva CdP de red Daniel: Francisco Cabrera no aparece. No se guardó la CdP ni se enviaron invitaciones durante la prueba.
- [x] Preparé migración local constructor_cdp_miembros_sede_actual y reproduje el rechazo original en PostgreSQL 17.6 aislado. Pruebas aprobadas de búsqueda/creación, 9 exclusiones (grupo ajeno, sin vínculo, cerrada/secundaria/eliminada, CdP inactiva/eliminada), ausencia de creaciones parciales, global opt-in, login, permisos, OTP, idempotencia, identidad/membresía intactas y OID/ACL/config preservados. Fixtures ficticios con stubs de seguridad explícitos, no prueba integral RLS.
- [ ] Aplicación productiva bloqueada por revisión automática: cambio en dos funciones SECURITY DEFINER requiere autorización explícita de Gonzalo para producción inmediata. Se le consultó; no se usaron vías alternativas ni se cambió el esquema real.

- [x] La búsqueda real del constructor por nombre simple Viviana devuelve otras homónimas pero excluye a Viviana Karen Becerra Villarreal; confirma filtro por sede de origen, no ausencia de ficha. Cerré el diálogo de alta sin guardar. Seguimiento de autorización de migración productiva pendiente.

- [x] Rama subida (commit efbfea2) y PR borrador #154 creado hacia master: https://github.com/astlimbarko/domain-visionhub/pull/154. Migración aún NO aplicada. Reporte y pruebas aisladas incluidos. Se retiró el contenedor efímero. Corregí whitespace del archivo de pruebas; sin cambio funcional ni repetición innecesaria de tests.
- [ ] Pendiente autorización explícita para aplicar la corrección en producción y continuar la prueba/alta real desde frontend. No se guardaron CdP, cargos ni correos; tampoco invitaciones. El rol admin no dispone de pantalla Personas (redirige a Administración por diseño), sin ampliar sus rutas ni intentar eludirlo.

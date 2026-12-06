# Cuentas permanentes de apoyo sin cargo

## Resultado

Se preparó y aplicó el alta de apoyo en Supabase para el evento del 6 de
diciembre de 2026 de Cuarto Anillo y Montero. Se conservaron dos cuentas
existentes y se crearon diez cuentas vinculadas: ocho personas existentes
y dos personas nuevas. No se asignaron Casas de Paz, cargos ni colaboraciones.
Se conservaron las membresías y cargos existentes. Los datos personales del
lote y el respaldo de los campos modificados permanecen fuera del repositorio.

## Comportamiento

- `private.cuenta_apoyo` identifica las personas incorporadas mediante este flujo.
  No concede un rol; los clientes no pueden leer ni modificar este registro.
- Sin cargo real, la cuenta resuelve únicamente su propia persona y no adquiere
  acceso general a la iglesia por estar vinculada a `persona`.
- La ficha puede permanecer incompleta sin exigir completar el formulario ni
  declarar datos que no se han proporcionado.
- La colaboración se activa mediante el código y sesión departamental existentes.
  No cambian Altar, Bautismo, RSIL ni Membresía.
- Un cargo vigente real evita la restricción de apoyo y conserva el acceso previo.
  Tres de las personas existentes ya tenían cargos de sublíder aunque carecían
  de cuenta; no se crearon ni quitaron cargos en este trabajo.
- El historial de reportes pasa a tener RLS, conservando el comportamiento
  anterior para usuarios ajenos al perfil de apoyo. La vista de totales excluye
  a cuentas de apoyo sin cargo. Esto no es una revisión completa de todos los
  permisos históricos de la plataforma.

## Alta administrativa

`fn_vincular_cuenta_apoyo` es ejecutable exclusivamente por `service_role`.
Valida el registro preparado, el correo y la unicidad antes de vincular.
`provision-support-accounts.ps1` prevalida el lote, crea cada cuenta con Auth
Admin y la vincula inmediatamente; ante fallo de vínculo comprueba el resultado
y compensa eliminando solamente la cuenta recién creada si no quedó vinculada.
No restablece contraseñas de cuentas existentes. El manifiesto, contraseñas,
tokens y claves no se guardan en Git.

## Verificación realizada

- Diez ingresos reales por la API de Auth, resolución de identidad y consulta de
  iglesias/roles. Se cerraron únicamente las sesiones locales de prueba.
- Siete cuentas sin panel operativo y tres con sus cargos preexistentes.
- Trece verificaciones de integración en una transacción revertida: alcance de
  datos, ficha pendiente, canje del código real, colaboración, pausa, vencimiento
  y conservación del comportamiento para una cuenta con cargo.
- Ninguna colaboración ni código de prueba quedó guardado.
- Frontend V1/V2 sin cambios. No se desplegó frontend ni se fusionó a master.

## Límites y continuidad

No se completó un recorrido visual del navegador. V1 tiene una restricción ya
identificada para abrir la página independiente de cambio de contraseña sin
cargo; el modal inicial de contraseña temporal conserva su comportamiento.
No se modificó esa pantalla porque se pidió probar primero sin cambiar frontend.
El indicador de cambio de contraseña continúa siendo posponible en V1.

Jira: se intentó consultar el ticket, pero el conector respondió 403 indicando
que la aplicación no está instalada en la instancia. No se creó ni actualizó
ningún ticket. Queda pendiente sincronizar este registro cuando haya acceso.

Los archivos `rollback_colaboradores_sin_cargo.sql` y
`tests_colaboradores_sin_cargo.sql` documentan recuperación y pruebas. El rollback
no borra personas, cuentas ni vínculos y restaura permisos históricos más amplios;
requiere revisión antes de aplicarse. Las versiones de migración coinciden con
el historial remoto de Supabase.

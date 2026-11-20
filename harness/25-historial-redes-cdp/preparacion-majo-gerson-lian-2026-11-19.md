# Preparación Majo / Gerson / Lian — 19/11/2026

Seguimiento: KAN-516. Investigación y preparación; no se ejecutó una operación.
Fecha efectiva general ya indicada por Gonzalo: 09/11/2026.

## Resultado solicitado y confirmado

- Casa existente af3cef28-1ffb-4c37-9a1a-802b37641350 permanece en Kairos,
  conserva su identidad/historia y pasa a estar liderada por Majo.
- Majo deja SUBLIDER_CDP y asume LIDER_CDP; conserva función de anfitriona.
- Gerson abre otra casa en Kairos con ID nuevo y LIDER_CDP.
- Lian pasa a la nueva y tendrá SUBLIDER_CDP y ANFITRION.
- Solo Gerson y Lian confirmados para mudarse. No arrastrar toda la membresía.
- Los reportes existentes permanecen en su casa original; una nueva casa no
  hereda reportes artificialmente ni cambia de dueño sus asistencias históricas.

## Estado comprobado en lectura

- Gerson aa1faa5e… tiene cuenta, es líder y miembro de la casa existente desde 21/08.
- Majo dd841367… tiene cuenta y cargo SUBLIDER_CDP; 1d3d796b… sin cuenta tiene
  ANFITRION. Daniel confirmó que representan la misma persona.
- Lian b0252f54… tiene cuenta y SUBLIDER_CDP; 40bf54e7… sin cuenta no tiene cargo.
  Ambas fichas figuran como miembros principales de la misma casa. Su identidad
  coincidente aún requiere confirmación expresa; no fusionar por el nombre.
- Funciones fn_estructura_crear_cdp y fn_multiplicar_cdp reciben parámetros de
  creación/división, pero NO fecha efectiva: usan CURRENT_DATE. No sirven tal cual
  para ejecutar esta reorganización retroactiva desde 09/11.
- La multiplicación actual cierra/abre membresías y asigna un líder, pero no
  resuelve el reemplazo de líder en origen ni todos los cargos de Lian ni
  referencias duplicadas. Su permiso/flujo de aprobación también se debe respetar.
- No se halló un helper de fusión/unificación de personas en la búsqueda por
  nombres fn_*fusion*persona*, fn_*unificar*, fn_*duplic*persona*. Esto no prueba
  ausencia de todo flujo de deduplicación con otros nombres.

## Preparación técnica antes de ejecutar

1. Mapear por persona las dos fichas de Majo y, tras respuesta, las de Lian:
   cuenta asociada, membresías, cargos, asistencias y demás referencias. Mantener
   como candidata canónica la cuenta vigente; conservar trazabilidad de las otras
   fichas y resolver colisiones antes de cualquier consolidación. No borrar perfiles.
2. Distinguir consolidación de identidad de cambio de liderazgo y de división de
   casa; ensayar cada paso y su reversión aislados. Ninguna fusión implícita por
   asignación de cargo. Preparar alternativa que preserve datos si hay conflictos.
3. Preparar operación fechada y atómica para reemplazo/creación/cargos/membresías,
   con previsualización, permisos existentes, auditoría e idempotencia. No alterar
   globalmente la fecha del servidor ni ejecutar RPC actual y corregir fechas después.
4. Cerrar solo períodos aprobados y abrir los nuevos desde el corte, sin dos
   membresías principales simultáneas. Mantener cargos y pertenencias anteriores
   consultables por fecha; ajustar acceso derivado según cargos vigentes, sin
   quitar responsabilidades ajenas de una persona.
5. Dejar dirección/horario de la nueva casa como datos pendientes cuando no estén
   confirmados; no copiar automáticamente domicilio de la casa anterior.
6. Ensayo con tipos, restricciones, triggers y políticas reales en PostgreSQL
   aislado; respaldo/snapshot actualizado y verificación autenticada al ejecutar.

## Criterios de comprobación

- Majo entra con su cuenta existente; lidera la casa original y conserva anfitriona.
- Gerson y Lian entran con sus cuentas existentes en la nueva casa de Kairos.
- Lian tiene exactamente los cargos confirmados en la nueva casa; antecedentes
  en origen conservados. No hay nuevos usuarios ni personas por esta mudanza.
- Toda reunión anterior permanece bajo su casa original. Nuevas fechas/cargos
  empiezan en 09/11; no reasignar reportes existentes sin orden expresa distinta.
- Población única del conjunto no aumenta por la división. Las fichas duplicadas
  se tratan como debilidad de identidad separada, con evidencia y trazabilidad.
- Otros miembros/casas intactos; fallo revierte todo el paso; reintento no duplica.

## Preguntas pendientes

- Daniel: ¿las dos fichas de Lian son la misma persona?, dato real para ubicar
  Camila Mamani, y si se agregan más integrantes a Gerson/Carolina.
- Francisco/Ana María o persona informada: confirmar Mery = Rosmery Pérez.
- Acompañantes de Olam siguen separados del alcance de este caso.

No se creó una casa, no se fusionó una persona, no se modificó un cargo o
membresía y no se escribieron migraciones/frontend durante esta preparación.

# Simulación SSVA de Montero

Estado: simulación local, sin funciones SQL instaladas ni cambios en producción.
Primera red: Fares. Gonzalo autorizó simulación y pruebas, no implementación real.

## Qué contiene

- `motor.py`: función pura de escenarios propuestos, sin cliente SQL ni red.
- `test_motor.py`: pruebas sintéticas del comportamiento y sus límites.
- `test_reporte.py`: protección manual y separación entre hipótesis y propuesta.
- `reporte.py`: lector local de una extracción SELECT; genera HTML de revisión.

Los datos personales y resultados reales viven en `scratchpad/` y `outputs/`,
no en este paquete versionable. No se incluyen CI, teléfonos ni correos.
La extracción no sustituye respaldo PostgreSQL ni prueba una reversión.

## Reglas confirmadas y pendientes

- Valores leídos el03/12/2026: dos asistencias para CRE, una falta para SIM,
  edad mínima12. Los escenarios no cambian esos valores.
- La falta NC permite SIM; retorno SIM con antecedente confirmado permite CRE.
- Falta de CRE o RE: decisión pendiente por contradicción de motores actuales.
  Se conserva el estado en el escenario y se señala, sin inferir una regla.
- Semanas lunes-domingo. Dos reportes en una semana no son dos semanas.
- Sin reporte y suspensión no prueban ausencia. Se corta la racha en este
  escenario conservador y se marca para revisión. La continuidad tras
  suspensión no es todavía una decisión aprobada de producción.
- Los menores no reciben una nueva promoción automática CRE por esta vía.
  Sin nacimiento se usa el indicador `es_menor` del reporte; sin evidencia,
  se señala edad desconocida. No se usa edad aproximada actual para el pasado.
- Una persona realmente nueva podría iniciar NC; una persona ya creyente
  no se vuelve nueva por ingresar al sistema, trasladarse o cambiar de red.
  El origen no se adivina por edad de ficha ni por rango autodeclarado del censo.
- Un CRE ya registrado se conserva como ancla de simulación; no se reconstruye
  automáticamente el período anterior a ese antecedente. Coincidencia actual
  no certifica que su historial sea correcto ni que no existan reglas pendientes.
- Todos los cambios manuales **no eliminados**, incluyendo NC por aceptación
  de Cristo y membresía desde0, excluyen a esa persona de esta corrección
  retrospectiva. No se modifica su historia ni se simula corrección sobre ella.
  Esto no es un bloqueo permanente: las transiciones futuras pueden partir
  del estado dejado manualmente, incluso NC si el operador revirtió CRE→NC.

## Alcance del reporte

La población se selecciona por asistencia o membresía en casas vinculadas a
Fares; por ello incluye fichas sin asistencia y no equivale al número de
asistentes únicos de un mes. Se revisa la membresía principal vigente y se
señalan visitas a varias casas; no se reinicia estado por traslado.

Para fichas sin antecedente CRE ni decisión manual se muestran dos escenarios:
nuevo real (NC inicial) y creyente previo (CRE inicial). Son hipótesis, no
correcciones. `propuesto` permanece vacío hasta confirmar el origen. Los
duplicados nominales se señalan sin unir personas. No se propone corrección
cuando hay estado vigente ambiguo, datos eliminados o falta de asistencia.

## Reproducir sin producción

```powershell
python -m unittest discover -s harness/26-ssva-simulacion -p 'test_*.py' -v
python harness/26-ssva-simulacion/reporte.py scratchpad/ssva-fares-2026-12-03/datos.json outputs/01a1a993-b9a5-7a31-aa0d-2d994cdb4498
```

El reporte comprueba IDs únicos, conservación manual, repetición determinista
y huella de la fuente sin cambios. Las pruebas no son una implementación ni
una validación SQL/RLS/concurrencia. No se ejecutó una restauración PostgreSQL.

## Próxima fase, pendiente de aprobación

1. Confirmar con líderes el origen de fichas y resolver datos faltantes.
2. Cerrar comportamiento de ausencias CRE/RE y continuidad tras suspensión.
3. Preparar fuera de producción las dos RPC: vista previa y aplicación
   transaccional, con validación de alcance/actor, copia previa por operación,
   verificación de cambios concurrentes, idempotencia y reversión condicionada.
4. Probar permisos, concurrencia, rollback y reaplicación en PostgreSQL aislado.
5. Revisar diferencias y autorizar un lote mínimo de Fares antes de otra red.

No crear tablas, funciones, triggers ni estados en producción durante esta fase.
No tocar V1/V2, master ni publicar. Jira no disponible HTTP403 durante la
sesión; seguimiento real conservado en bitácora del03/12 para sincronización.

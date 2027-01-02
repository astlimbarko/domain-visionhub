# VisionHub — Entrega técnica CleanDB (personas, iglesias, Casas de Paz, roles, RLS y estados)

- **Fecha:** 2026-12-19
- **Fuente:** esquema, funciones y datos reales de producción (Supabase `mkgdeunylrmuogrfmdnq`, "Centro de Vida", región `ca-central-1`), consultados en modo solo lectura.
- **Alcance:** modelo de iglesias/redes/Casas de Paz/personas, roles y RLS, flujos de alta y edición con validaciones, estados SSVA, origen del correo y vínculo con cuenta, y ejemplos anonimizados de datos problemáticos.
- **Anonimización:** en los ejemplos de la sección 6 no se incluyen nombres, apellidos, CI, correos, teléfonos ni UUID reales. Se usan alias `P-001`, iglesias `I-1`, Casas de Paz `CDP-A`, etc. Las métricas agregadas sí son reales.
- **Paquete:** este documento + `anexo-esquema-politicas.md` (92 tablas con columnas, constraints, índices, triggers y las 201 políticas RLS) + `anexo-funciones-clave.sql` (definición SQL vigente de las funciones clave).

---

## 0. Resumen y mapa del dominio

### 0.1 Volumen actual de producción

| Entidad | Registros activos (sin `fecha_eliminacion`) |
|---|---:|
| Iglesias | 8 |
| Redes | 20 |
| Casas de Paz | 62 |
| Personas | 3.874 (más 56 con borrado lógico) |
| Cuentas `auth.users` | 119 |
| Personas vinculadas a una cuenta | 94 |
| `usuario_rol` activos | 120 |
| Tablas en `public` | 92 (RLS activo en todas) |
| Políticas RLS | 201 |

### 0.2 Jerarquía del dominio

```
cobertura
  └─ iglesia  (tipo: HIJA | SATELITE; iglesia_padre_id para satélites)
       ├─ red
       │    └─ casa_de_paz_red  (relación histórica Red ↔ CdP con fecha_inicio/fecha_fin)
       │         └─ casa_de_paz
       │              ├─ casa_de_paz_membresia  (1 principal vigente por persona)
       │              ├─ casa_de_paz_cargo      (Líder/Sublíder de CdP, etc.)
       │              ├─ casa_de_paz_reporte    (reuniones)
       │              │    └─ casa_de_paz_asistencia (persona ↔ reporte)
       │              └─ casa_de_paz_traslado / movimiento_red_persona / fusion_*
       ├─ persona  (registro maestro, pertenece a UNA iglesia)
       │    ├─ persona_detalle          (1:1; perfil/censo: estado civil, bautismo, etc.)
       │    ├─ persona_censo_membresia  (1:1; censo eclesiástico ampliado)
       │    ├─ persona_estado           (historial SSVA; 1 fila vigente por persona)
       │    ├─ telefono / telefono_asignacion
       │    ├─ direccion / direccion_asignacion
       │    ├─ persona_llegada          (motivo de llegada e invitador)
       │    ├─ evangelismo / evangelismo_seguimiento / evangelismo_testimonio
       │    ├─ persona_proceso_afirmacion (Altar, RSIL, Bautismo, etc.)
       │    ├─ persona_discipulado / persona_seminario / persona_universidad_rey_jesus / persona_mentor / persona_milagro
       │    ├─ referencia_familiar / familia / familia_override
       │    ├─ ministerio_persona / departamento_cargo / persona_cargo
       │    └─ usuario_id → auth.users.id  (vínculo 0 o 1 con cuenta)
       ├─ usuario_rol  (roles de sistema por usuario; iglesia_id nullable solo para SUPER_ADMIN)
       └─ invitacion_lider  (invitaciones pendientes de líderes)
```

**Puntos clave del modelo:**

1. **`persona` pertenece a una sola iglesia** (`iglesia_id NOT NULL`). No existe una persona global compartida entre iglesias; si la misma persona aparece en dos iglesias son dos filas `persona` distintas (ver sección 6, casos C-01 y C-02).
2. **No existe tabla `perfil`**: el perfil es `persona_detalle` (1:1 por `persona_id`) y el censo ampliado es `persona_censo_membresia` (1:1).
3. **Borrado lógico en todas las tablas**: `fecha_eliminacion`, `eliminado_por`; los triggers `fn_bloquear_delete()` rechazan `DELETE` físico (`Borrado fisico prohibido en %. Use borrado logico: UPDATE ... SET fecha_eliminacion = now()`).
4. **Auditoría automática**: `fn_auditoria()` (BEFORE INSERT/UPDATE) setea `fecha_creacion`, `creado_por`, `fecha_actualizacion`, `actualizado_por`, `fecha_eliminacion`, `eliminado_por` con `auth.uid()`.
5. **Historial, no sobrescritura**: membresía de CdP, cargo, estado SSVA y pertenencia a Red se cierran con fecha (`fecha_fin`) y se abre una fila nueva.
6. **RLS activo en las 92 tablas** de `public`; el detalle por tabla está en `anexo-esquema-politicas.md`.

---

## 1. Esquema Supabase

### 1.1 Enums (`public`, 19 tipos)

| Enum | Valores |
|---|---|
| `rol_sistema_enum` | `SUPER_ADMIN`, `PASTOR`, `SUPERVISOR_VISION_ACCION`, `LIDER_RED`, `LIDER_CDP`, `SUBLIDER_CDP` |
| `sexo_enum` | `M`, `F` |
| `iglesia_tipo_enum` | `HIJA`, `SATELITE` |
| `modalidad_cdp_enum` | `PRESENCIAL`, `VIRTUAL` |
| `estado_civil_enum` | `SOLTERO`, `CASADO`, `VIUDO`, `DIVORCIADO`, `CONCUBINATO` |
| `grado_instruccion_enum` | `SIN_INSTRUCCION`, `PRIMARIA_INCOMPLETA`, `PRIMARIA_COMPLETA`, `SECUNDARIA_INCOMPLETA`, `SECUNDARIA_COMPLETA`, `TECNICO_MEDIO`, `TECNICO_SUPERIOR`, `LICENCIATURA_INGENIERIA`, `DIPLOMADO`, `MAESTRIA`, `DOCTORADO` |
| `discipulado_nivel_enum` | `FUNDAMENTOS_VIDA_REINO`, `CARACTER_CRISTO_1`, `CARACTER_CRISTO_2`, `FAMILIA_FELIZ`, `PODER_IDENTIDAD_HIJO`, `LIDERES_CASAS_DE_PAZ`, `MENTORES_DEL_REINO` |
| `proceso_afirmacion_codigo_enum` | `ALTAR`, `RSIL`, `FIESTA_BIENVENIDA`, `BAUTISMO`, `MEMBRESIA_NUEVOS` |
| `estado_url_enum` | `ACTIVO`, `INACTIVO`, `SUSPENDIDO` |
| `precision_fecha_enum` | `EXACTA`, `APROXIMADA`, `SOLO_MES_ANIO`, `SOLO_ANIO` |
| `escala_evangelismo_enum` | `CASA_DE_PAZ`, `RED`, `IGLESIA`, `COBERTURA` |
| `evangelismo_seguimiento_medio_enum` | `WHATSAPP`, `LLAMADA`, `VISITA` |
| `motivo_visita_enum` | `SEGUIMIENTO`, `APERTURA_NUEVA_CDP`, `IMPARTICION` |
| `milagro_categoria_enum` | `SANIDAD_FISICA`, `SANIDAD_EMOCIONAL`, `PROVISION`, `LIBERACION`, `RESTAURACION_FAMILIAR`, `OTRO` |
| `colaborador_estado_enum` | `ACTIVO`, `PAUSADO`, `FINALIZADO` |
| `familia_override_tipo_enum` | `EXCLUIR`, `INCLUIR_CON` |
| `tipo_configuracion_enum` | `BOOLEANO`, `NUMERICO`, `TEXTO` |
| `avance_tipo_enum` | `EN_CURSO`, `TERMINADO`, `CORRECCION` |
| `tipo_cargo_enum` | `A`, `B` |

> Nota: `estado.sigla` es `varchar(10)` (se amplió para `NC_CDP` y `RE_CDP`). Los estados `DA` y `DI` existen en el catálogo con `activo=false` (legado); ver sección 4.

### 1.2 Tablas núcleo (columnas principales)

La lista completa de columnas, constraints, FK, índices y triggers de las 92 tablas está en `anexo-esquema-politicas.md`. Resumen de las tablas centrales:

**`iglesia`** (19 cols) — `id`, `prefijo`, `sufijo`, `nombre`, `ciudad`, `correo`, `iglesia_padre_id` (FK a `iglesia`), `cobertura_id` (FK `cobertura`), `moneda_defecto_id`, `activo`, `pastor_id` (FK `persona`), `supervisor_id` (FK `persona`), `tipo` (`iglesia_tipo_enum`), auditoría y soft-delete. Check `chk_iglesia_no_autopadre` (`iglesia_padre_id <> id`).

**`cobertura`** (11 cols) — `id`, `nombre`, `sede`, `cobertura_padre_id` (auto-FK), `activo`, auditoría. Check de no autopadre.

**`red`** (12 cols) — `id`, `iglesia_id` (NOT NULL), `nombre`, `activo`, `color` (`#RRGGBB`), `fecha_borrado_definitivo_programado`, auditoría. Índice parcial `idx_red_iglesia_vigente(iglesia_id, activo) WHERE fecha_eliminacion IS NULL`.

**`casa_de_paz`** (17 cols) — `id`, `iglesia_id`, `nombre`, `capacidad`, `activo`, `meta_evangelismo`, `iglesia_membresia_id` (puede ser otra iglesia del mismo grupo; check distinta de `iglesia_id`), `dia_reunion` (0–6), `hora_reunion`, `modalidad`, `motivo_eliminacion`, auditoría.

**`casa_de_paz_red`** (12 cols) — relación histórica CdP ↔ Red: `iglesia_id`, `casa_de_paz_id`, `red_id`, `fecha_inicio`, `fecha_fin`, auditoría.

**`casa_de_paz_membresia`** (15 cols) — `iglesia_id`, `casa_de_paz_id`, `persona_id`, `es_principal`, `fecha_inicio`, `fecha_fin`, `asignado_por_envio_en`, `asignado_por_envio_persona_id`, auditoría. **Índice único parcial `uq_membresia_principal_vigente(persona_id) WHERE es_principal AND fecha_fin IS NULL AND fecha_eliminacion IS NULL`**: una persona puede estar en varias CdP históricamente/otros vínculos, pero solo una principal vigente. Check `fecha_fin >= fecha_inicio`.

**`casa_de_paz_cargo`** (13 cols) — `iglesia_id`, `casa_de_paz_id`, `persona_id`, `cargo_id`, `fecha_inicio`, `fecha_fin`, auditoría. Cargo vigente ⇒ liderazgo de esa CdP (`LIDER_CDP`, `SUBLIDER_CDP`, etc.).

**`red_cargo`** (13 cols) — `iglesia_id`, `red_id`, `persona_id`, `cargo_id`, `fecha_inicio`, `fecha_fin`, auditoría.

**`persona`** (29 cols) — `id`, `iglesia_id` (NOT NULL), `usuario_id` (FK `auth.users`, nullable), `primer_nombre` (NOT NULL), `segundo_nombre`, `primer_apellido` (NOT NULL), `segundo_apellido`, `apellido_casada`, `mostrar_apellido_casada` (default true), `sexo` (nullable en BD), `fecha_nacimiento` (check ≤ `CURRENT_DATE`), `ci` (`varchar(20)`), `correo` (`varchar(150)`, sin unique), `oculto` (default false), `membresia_completada` (default true; las altas directas del Directorio la fuerzan a `false`), `membresia_paso_actual` (smallint), `membresia_borrador` (jsonb), `membresia_correo_bienvenida_enviado`, `telefono_declarado`, `ministerio_declarado`, `foto_perfil_path`, `edad_aproximada` (0–120), `ci_no_recuerda`, auditoría/soft-delete.

Índices únicos parciales:
- `uq_persona_ci(ci) WHERE ci IS NOT NULL AND fecha_eliminacion IS NULL AND ci !~ '^0+$'` — **compara el texto crudo de `ci`**, no una versión normalizada.
- `uq_persona_usuario(usuario_id) WHERE usuario_id IS NOT NULL AND fecha_eliminacion IS NULL` — una cuenta no puede vincularse a dos personas activas.
- Índice GIN trigram sobre `fn_normalizar_texto_similitud(fn_nombre_completo(p))` para búsqueda de similares.

**`persona_detalle`** (21 cols) — `persona_id` (UNIQUE, FK `persona`), `nacimiento_ciudad`, `estado_civil`, `grado_instruccion`, `ocupacion`, `fecha_bautizo` (≤ hoy), `fecha_retiro` (≤ hoy), `discipulado_nivel`, `bautizado`, `bautizado_en_nuestra_iglesia`, `bautismo_anio` (1900–2100), `bautismo_mes` (1–12), `bautismo_dia` (1–31), `bautismo_precision_fecha`, auditoría.

**`persona_censo_membresia`** (20 cols) — `persona_id` (UNIQUE), `efesio_tipo`, flags `cargo_ministro`, `cargo_anciano`, `cargo_diacono`, `cargo_mentor`, `cargo_sub_mentor`, `cargo_lider_cdp`, `cargo_sublider_cdp`, `cargo_lider_ministerio`, `rango_miembro`, `formulario_version`, auditoría.

**`persona_estado`** (15 cols) — `iglesia_id`, `persona_id`, `estado_id` (FK `estado`), `fecha_inicio`, `fecha_fin`, `motivo` (`varchar(200)`), `es_automatico` (default true), `asistencias_base` (smallint, legado), auditoría. Check `fecha_fin >= fecha_inicio`. **Índice único parcial `uq_persona_estado_vigente(persona_id) WHERE fecha_fin IS NULL AND fecha_eliminacion IS NULL`**. Triggers: `trg_validar_estado_activo` (BEFORE INSERT/UPDATE) valida que el `estado` referenciado tenga `activo=true`; `trg_auditoria_persona_estado`; `trg_no_delete_persona_estado`.

**`estado`** (12 cols) — `sigla` UNIQUE (`varchar(10)`), `nombre` (`varchar(50)`), `descripcion`, `activo`, `orden`, auditoría. Se administra solo por SUPER_ADMIN vía RLS.

**`usuario_rol`** (11 cols) — `usuario_id` (NOT NULL), `iglesia_id` (nullable), `rol` (`rol_sistema_enum`), `es_principal` (default false), auditoría. Checks:
- `chk_rol_iglesia`: `SUPER_ADMIN` ⇔ `iglesia_id IS NULL`; cualquier otro rol ⇒ `iglesia_id IS NOT NULL`.
- `chk_es_principal_solo_super_admin`: solo `SUPER_ADMIN` puede tener `es_principal=true`.

**`invitacion_lider`** (17 cols) — `usuario_id` (auth), `correo`, `iglesia_id`, `rol` (nullable; roles de líder/un sublíder), `red_id`, `casa_de_paz_id`, `departamento_id`, `cargo_id`, `estado` (`PENDIENTE`/`COMPLETADA`), `fecha_completada`, auditoría. Checks de destino según rol y unique parcial `uq_invitacion_lider_pendiente_destino` (correo + rol + destino, `NULLS NOT DISTINCT`, solo pendientes vigentes).

**`persona_proceso_afirmacion`** (12 cols) — `persona_id`, `iglesia_id`, `proceso_codigo` (`proceso_afirmacion_codigo_enum`), `fecha`, `campana_id` (nullable, campaña de afirmación), auditoría. Sin políticas RLS directas (acceso por RPC).

**Contacto y ubicación:**
- `telefono` (`iglesia_id`, `tipo_telefono_id`, `numero`, `observaciones`, auditoría) y `telefono_asignacion` (`telefono_id`, `persona_id` nullable, `iglesia_ref_id`, `es_principal`, `activo`, `casa_de_paz_id`, auditoría). La persona **no** tiene columna teléfono: el principal se resuelve por `telefono_asignacion.es_principal`.
- `direccion` (`ciudad`, `zona`, `anillo`, `calle`, `numero`, `referencia`, `url_gps`, `observaciones`, `ciudad_id`, auditoría) y `direccion_asignacion` con la misma estructura de asignación (`es_principal`, `activo`, `persona_id`, `casa_de_paz_id`).

**Llegada, evangelismo y afinidad:**
- `persona_llegada` (`iglesia_id`, `persona_id`, `motivo_llegada_id`, `fecha_ingreso`, `invitado_por_id` nullable / `invitado_por_txt`, `comentarios`, `casa_paz_url_id`, auditoría). Un trigger `fn_evangelismo_crear_persona()` (AFTER INSERT en `evangelismo`) asegura que la persona sea de la misma iglesia y, si no tiene estado vigente, le crea `SIM` con motivo "Registrado por evangelismo".
- `evangelismo` (`iglesia_id`, `persona_id`, `casa_de_paz_id`, `escala`, `fecha`, `domicilio`, `evangelizado_por_id`, `observaciones`, `tipo_evangelismo_id`, `es_reconciliacion`, auditoría) + `evangelismo_seguimiento`, `evangelismo_testimonio`, `evangelismo_red`.
- `persona_discipulado`, `persona_seminario`, `persona_universidad_rey_jesus`, `persona_mentor`, `persona_milagro`, `referencia_familiar`, `familia`, `familia_override`, `ministerio_persona`, `departamento_cargo`, `persona_cargo`.
- `casa_paz_url` (`slug`, `estado`, `casa_de_paz_id`, `casa_de_paz_cargo_id`, `persona_id` anfitrión, auditoría) para registro público por enlace.
- `membresia_borrador` (`iglesia_id`, `usuario_id`, `payload jsonb`, sin RLS directa).
- `fusion_casa_de_paz`, `fusion_red`, `multiplicacion_casa_de_paz`, `multiplicacion_red`, `movimiento_red_persona`, `casa_de_paz_traslado`, `migracion_propuesta`.

### 1.3 Relaciones clave (FKs compuestas relevantes)

- `persona.iglesia_id → iglesia.id`; `persona.usuario_id → auth.users.id`.
- `persona_detalle.persona_id → persona.id` (UNIQUE); `persona_censo_membresia.persona_id → persona.id` (UNIQUE).
- `persona_estado.persona_id → persona.id`; `persona_estado.estado_id → estado.id`.
- `casa_de_paz_membresia` → `iglesia`, `casa_de_paz`, `persona`.
- `casa_de_paz_cargo` → `iglesia`, `casa_de_paz`, `persona`, `cargo`.
- `red_cargo` → `iglesia`, `red`, `persona`, `cargo`.
- `casa_de_paz_reporte` → `iglesia`, `casa_de_paz`, `libro`, `tema`, `persona` (disertador), `evento_megafiesta`.
- `casa_de_paz_asistencia` → `iglesia`, `reporte_id → casa_de_paz_reporte`, `persona_id`.
- `telefono_asignacion` / `direccion_asignacion` → `iglesia`, `telefono`/`direccion`, `persona_id`, `casa_de_paz_id`.
- Todas las FK de auditoría (`creado_por`, `actualizado_por`, `eliminado_por`) → `auth.users(id)`.

### 1.4 Reglas de integridad y normalización importantes

| Regla | Dónde vive | Comportamiento / error |
|---|---|---|
| Nombre y apellido obligatorios | `fn_validar_campos_membresia_persona` (BEFORE INSERT/UPDATE `persona`) | `CAMPO_OBLIGATORIO` si `primer_nombre` o `primer_apellido` vacíos |
| CI obligatorio al completar membresía | mismo trigger | Si `membresia_completada` pasa a `true` y `MEMBRESIA_CI_OBLIGATORIO` (default `true`) ⇒ `ci IS NULL` falla con `CAMPO_OBLIGATORIO` |
| Fecha de nacimiento obligatoria al completar membresía | mismo trigger | Si `membresia_completada` pasa a `true` y `MEMBRESIA_FECHA_NACIMIENTO_OBLIGATORIO` (default `true`) ⇒ falla si falta |
| Normalización de `correo` | `fn_persona_normalizar` (BEFORE INSERT/UPDATE `persona`) | `lower(btrim(correo))`; cadena vacía ⇒ `NULL` |
| `apellido_casada` | `fn_persona_normalizar` + `fn_limpiar_apellido_casada` | Solo permitido si `persona_detalle.estado_civil = 'CASADO'`; si no ⇒ `APELLIDO_CASADA_SIN_MATRIMONIO` |
| `persona_detalle` | `fn_validar_campos_membresia_detalle` | Función vacía (sin validaciones propias); los checks de fechas/rangos son constraints |
| CI único | `uq_persona_ci` | Único sobre el **texto crudo** de `ci` (no normaliza puntos/guiones/mayúsculas). No bloquea `ci` con solo separadores ni formatos distintos del mismo número (ver 6, C-04) |
| Cuenta única por persona | `uq_persona_usuario` | Una cuenta ↔ una persona activa |
| Estado vigente único | `uq_persona_estado_vigente` | Una persona puede quedar **sin** ninguna fila de estado vigente (ver 4 y 6) |
| CdP principal vigente única | `uq_membresia_principal_vigente` | `es_principal=true`, sin `fecha_fin` ni `fecha_eliminacion` |
| Fechas de cargo/membresía | checks `fecha_fin >= fecha_inicio` en `red_cargo`, `casa_de_paz_cargo`, `casa_de_paz_membresia` | Error de check |
| Membresía CdP de la misma iglesia | `fn_validar_casa_de_paz_membresia()` | `MEMBRESIA_IGLESIA_DISTINTA` si la persona no es de la iglesia (salvo grupo madre-satélite) |
| Asistencia de la misma iglesia | `fn_validar_asistencia()` | `ASISTENCIA_IGLESIA_DISTINTA`; exige `es_menor` si la persona no tiene fecha de nacimiento; marca `es_visita` si no es miembro de la CdP |
| Asignación de rol | `fn_validar_asignacion_rol()` (BEFORE INSERT/UPDATE `usuario_rol`) | Rechaza autoasignación (`ROL_AUTOASIGNACION`), jerarquías (`ROL_NIVEL_SUPERIOR`), Super Admin no principal (`SUPER_ADMIN_SOLO_PRINCIPAL`), `SUPER_ADMIN` solo desde Super Admin; permite roles `LIDER_CDP`/`SUBLIDER_CDP` derivados de cargo vigente con permiso de sede |
| Ocultar persona | `fn_restringir_oculto()` | `OCULTO_REQUIERE_OPERATIVO`: solo Pastor/Supervisor puede cambiar `oculto` |
| Estado activo | `fn_validar_estado_activo()` | `ESTADO_NO_DISPONIBLE` si el catálogo `estado.activo=false` |
| Invitación pendiente | `invitacion_lider` checks + `uq_invitacion_lider_pendiente_destino` | Evita dos invitaciones pendientes al mismo correo/rol/destino |

---

## 2. Roles y RLS

### 2.1 Roles del sistema (`usuario_rol.rol`)

| Rol | Ámbito | Quién lo asigna |
|---|---|---|
| `SUPER_ADMIN` | Global (`iglesia_id NULL`); `es_principal=true` solo para el principal | Solo un `SUPER_ADMIN`; crear otros Super Admin solo el principal (`fn_es_super_admin_principal`) |
| `PASTOR` | Una iglesia | Solo `SUPER_ADMIN` (`fn_validar_asignacion_rol`) |
| `SUPERVISOR_VISION_ACCION` | Una iglesia (operativo) | `SUPER_ADMIN`, `PASTOR` de la iglesia o pastor de iglesia madre/satélite |
| `LIDER_RED` | Una iglesia + Red (cargo) | `SUPER_ADMIN`, operativo o Pastor (directo o de madre-satélite) |
| `LIDER_CDP` | Una iglesia + CdP (cargo) | `SUPER_ADMIN`, operativo, Pastor o Líder de Red de la iglesia/madre |
| `SUBLIDER_CDP` | Una iglesia + CdP (cargo) | Igual que `LIDER_CDP` |

**Fuentes de permiso además de `usuario_rol`:**
- Cargos reales vigentes: `casa_de_paz_cargo` (`LIDER_CDP`, `SUBLIDER_CDP`), `red_cargo` (`LIDER_RED`, `SUBLIDER_RED`), `departamento_cargo`, `ministerio_persona` (con `es_lider`), `persona_cargo`.
- **Alcances especiales** evaluados por funciones:
  - **Evangelismo**: `fn_es_lider_departamento(iglesia_id, 'EVANGELISMO')` y `fn_es_colaborador_activo_en(iglesia_id, 'EVANGELISMO')` (sesión en `colaborador_sesion`).
  - **Afirmación**: `fn_puede_gestionar_afirmacion(iglesia_id)` = Super Admin, operativo, Pastor, Líder de Afirmación o colaborador activo de `AFIRMACION`.
  - **Cuenta de apoyo sin cargo**: `private.fn_cuenta_apoyo_sin_cargo()`; solo puede ver su propia `persona` (`pol_persona_apoyo_propia_select`).
  - **Grupos madre-satélite**: `fn_son_madre_satelite_vigente(a, b)` amplía el alcance de una iglesia satélite a su madre y viceversa en distintas funciones.

### 2.2 Funciones de permisos usadas por RLS

Todas son `SECURITY DEFINER` (las de `public` con `search_path = public`; hay helpers en `private`) para evitar recursión de políticas. Definiciones completas en `anexo-funciones-clave.sql`.

| Función | Qué responde |
|---|---|
| `fn_es_super_admin()` | ¿`auth.uid()` tiene `usuario_rol` activo `SUPER_ADMIN`? |
| `fn_es_super_admin_principal()` | ¿Es el `SUPER_ADMIN` con `es_principal=true`? |
| `fn_mi_persona_id()` | `persona.id` activa con `usuario_id = auth.uid()` (puede ser `NULL`) |
| `fn_mis_iglesias()` | Set de iglesias accesibles: todas si Super Admin; donde es pastor/supervisor; su propia iglesia si no es cuenta de apoyo; iglesias de sus `usuario_rol` activos |
| `fn_es_pastor_en(iglesia_id)` | ¿Tiene rol `PASTOR` activo en esa iglesia? |
| `fn_es_operativo_en(iglesia_id)` | ¿Tiene rol `SUPERVISOR_VISION_ACCION` activo en esa iglesia? |
| `fn_es_operativo_en_o_par_satelite(iglesia_id)` | Operativo/Pastor de la iglesia o de su madre/padre satélite |
| `fn_es_lider_de_red(red_id)` | ¿Cargo vigente `LIDER_RED`/`SUBLIDER_RED` en esa Red? |
| `fn_es_lider_de_red_en_iglesia(iglesia_id)` | ¿Algún cargo de Red vigente en esa iglesia? |
| `fn_es_lider_cdp(cdp_id)` / `fn_es_sublider_cdp(cdp_id)` | ¿Cargo vigente en esa CdP? |
| `fn_es_rol_superior_de_cdp(cdp_id)` | Operativo, Pastor o Líder/Sublíder de Red de la CdP |
| `fn_es_lider_de_ministerio(ministerio_id)` | ¿Líder activo de ese ministerio? |
| `fn_es_colaborador_activo_en(iglesia_id, codigo_depto)` | ¿Sesión `colaborador_sesion` activa/no vencida para ese departamento en esa iglesia (o madre-satélite)? |
| `fn_puede_asignar_rol_en(iglesia_id)` | ¿La iglesia (o una madre/satélite accesible) está en `fn_mis_iglesias()`? |
| `fn_puede_ver_cdp(cdp_id)` | Super Admin, Pastor, operativo, líder de Evangelismo, líder/sublíder de CdP, Líder de Red de la CdP o par satélite |
| `fn_puede_ver_red(red_id)` | Super Admin, Pastor, operativo, líder de Evangelismo, líder de Red, líder/sublíder de CdP de esa Red o par satélite |
| `fn_puede_ver_confidencial(persona_id)` | `NOT fn_es_dato_confidencial(persona_id)` o Super Admin o Pastor de la iglesia de la persona |
| `fn_puede_reportar_cdp(cdp_id)` | Operativo, Pastor, Líder o Sublíder de CdP |
| `fn_puede_editar_reporte_cdp(reporte_id)` | Super Admin; Líder/Sublíder dentro de `DIAS_LIMITE_EDICION_REPORTE_CDP` (3 días desde carga); Líder de Red si la CdP está en su Red dentro de `DIAS_LIMITE_EDICION_REPORTE_RED` (30); Pastor/Supervisor dentro de 30; o autorización temporal (`reporte_autorizacion_edicion` últimos 15 min) |
| `fn_puede_gestionar_afirmacion(iglesia_id)` | Super Admin, operativo, Pastor, Líder de Afirmación o colaborador `AFIRMACION` |
| `fn_puede_invitar(iglesia_id)` | Super Admin, operativo o Pastor de la iglesia |
| `fn_criterio(iglesia_id, codigo)` / `fn_config_bool(iglesia_id, codigo)` | Lee configuración numérica/booleana con override por iglesia (`configuracion_valor`); si no hay, `valor_defecto` |
| `fn_auditoria()` / `fn_bloquear_delete()` | Triggers transversales de auditoría y bloqueo de borrado físico |

### 2.3 Patrón general de RLS

- **RLS habilitado en 92/92 tablas**; `FORCE ROW LEVEL SECURITY` no está activo (los dueños/SECURITY DEFINER pueden saltarlo).
- Las políticas listan los roles `authenticated` (en algunos casos `public`, que aplica a anon+authenticated). El rol `anon` **no tiene ningún privilegio de tabla** en `public` (`information_schema.role_table_grants` = 0 filas), por lo que el acceso es siempre autenticado.
- **Patrón dominante:** 3 políticas por tabla: `SELECT`, `INSERT`, `UPDATE`. **No suele haber política `DELETE`**, coherente con el borrado lógico; además el trigger `fn_bloquear_delete()` rechaza `DELETE` físico.
- Los `UPDATE` suelen implementar soft-delete porque `WITH CHECK` no cambia `fecha_eliminacion`; las políticas `SELECT` filtran normalmente `fecha_eliminacion IS NULL`, con retención especial para Redes/CdP eliminadas (`DIAS_RETENCION_RED`/`DIAS_RETENCION_CDP`, default 365 días) para que sigan viéndose agrisadas en el lienzo de estructura.
- Las operaciones sensibles no se hacen por PostgREST directo sino por **RPC `SECURITY DEFINER`** que revalida permisos y reglas (ver 2.5).

### 2.4 Políticas por tabla núcleo (resumen; predicados exactos en el anexo)

| Tabla | SELECT | INSERT | UPDATE |
|---|---|---|---|
| `iglesia` | `id IN fn_mis_iglesias()` o `fn_es_operativo_en_o_par_satelite(id)`, y activa | `fn_es_super_admin()` o Pastor de `iglesia_padre_id` | `fn_es_operativo_en(id)` |
| `cobertura` | activa (lectura para todos los autenticados) | `fn_es_super_admin()` | `fn_es_super_admin()` |
| `red` | `fn_puede_ver_red(id)` y activa (o dentro de retención) | iglesia en `fn_mis_iglesias()` + operativo | iglesia propia + operativo o Líder de Red |
| `red_cargo` | activa + `fn_puede_ver_red(red_id)` | iglesia propia + operativo/Líder de Red | Super Admin o iglesia propia + operativo/Líder de Red (u operativo en satélite) |
| `casa_de_paz` | `fn_puede_ver_cdp(id)` y activa (o retención) | iglesia propia + operativo o permiso especial de CdP | iglesia propia + Líder de CdP o rol superior de CdP |
| `casa_de_paz_red` | activa + `fn_puede_ver_red(red_id)` o `fn_puede_ver_cdp(cdp_id)` | iglesia propia + operativo/Líder de Red | iglesia propia + operativo/Líder de Red |
| `casa_de_paz_membresia` | activa + `fn_puede_ver_cdp(casa_de_paz_id)` | iglesia propia + operativo o Líder de CdP | iglesia propia + operativo o Líder de CdP |
| `casa_de_paz_cargo` | activa + `fn_puede_ver_cdp(casa_de_paz_id)` | iglesia propia + operativo/Líder de CdP | Super Admin o iglesia propia + operativo/Líder de CdP/superior |
| `casa_de_paz_reporte` | activa + `fn_puede_ver_cdp(casa_de_paz_id)` | iglesia propia + `fn_puede_reportar_cdp` | iglesia propia + `fn_puede_editar_reporte_cdp(id)` |
| `casa_de_paz_asistencia` | activa + `fn_puede_ver_cdp(cdp del reporte)` | iglesia propia + `fn_puede_reportar_cdp(cdp del reporte)` | igual que INSERT |
| `persona` | (`iglesia_id IN fn_mis_iglesias()` u operativo en par satélite o colaborador `AFIRMACION`) y activa; además política especial `pol_persona_apoyo_propia_select`: cuenta de apoyo sin cargo solo su propia persona | iglesia accesible o colaborador `AFIRMACION` | iglesia en `fn_mis_iglesias()` |
| `persona_detalle` | activa + persona de iglesia accesible + `fn_puede_ver_confidencial(persona_id)` | persona de iglesia accesible | persona de iglesia accesible |
| `persona_estado` | iglesia propia + activa | iglesia propia | iglesia propia |
| `estado` | activo (catálogo legible por autenticados) | `fn_es_super_admin()` | `fn_es_super_admin()` |
| `usuario_rol` | `usuario_id = auth.uid()` o (iglesia en `fn_mis_iglesias()` y operativo) | `iglesia_id IS NULL` o `fn_puede_asignar_rol_en(iglesia_id)` | **sin política UPDATE** (se gestiona por RPC/edge) |
| `persona_censo_membresia` | iglesia propia + activa | iglesia propia y (operativo o persona propia) | igual que INSERT |
| `telefono` / `telefono_asignacion` | iglesia propia o colaborador `AFIRMACION`, activa; en asignación, persona visible/confidencial | iglesia propia o colaborador `AFIRMACION` | iglesia propia |
| `direccion` / `direccion_asignacion` | igual patrón que teléfono | igual patrón | iglesia propia |
| `casa_de_paz_reporte_borrador` | `pol_reporte_borrador_select` (borradores del propio usuario/CdP; ver anexo) | `pol_reporte_borrador_insert` | `pol_reporte_borrador_update` (y `pol_reporte_borrador_delete` para limpiar borradores) |
| `casa_de_paz_reporte_testimonio` | `pol_cdp_reporte_testimonio_select` | `pol_cdp_reporte_testimonio_insert` | `pol_cdp_reporte_testimonio_update` |

> Para el resto de tablas (anuncios, finanzas, eventos, estructura organizacional, ministerios, etc.) consultar `anexo-esquema-politicas.md`; sigue el mismo patrón de alcance por iglesia/rol.

### 2.5 Tablas sin políticas directas (acceso solo por RPC o service_role)

Tienen RLS habilitado pero **0 políticas** (deny-by-default para `authenticated`/`anon`):

- `invitacion_lider` (se gestiona con edge functions y RPCs `fn_aceptar_invitacion_lider`, `fn_cancelar_invitacion_lider`, etc.)
- `persona_proceso_afirmacion` (RPCs `fn_afirmacion_registrar_proceso`, `fn_afirmacion_*`)
- `evangelismo_seguimiento`, `persona_evangelista`
- `membresia_borrador` (RPCs de borrador de membresía)
- `casa_de_paz_horario_historial`, `colaborador_codigo`, `colaborador_sesion`
- `anuncio_encargado`, `auditoria_email_envios`, `avance`, `avance_alcance_definicion`, `campana_afirmacion`, `usuario_otp`

### 2.6 RPCs clave de escritura (SECURITY DEFINER)

- **Personas:** `fn_crear_persona_cdp`, `fn_persona_ficha`, `fn_buscar_personas`, `fn_buscar_personas_similares` (2 sobrecargas), `fn_obtener_persona_para_membresia`, `fn_mover_persona_red`, `fn_editar_telefono_membresia`, `fn_dar_acceso_persona`, `fn_persona_por_correo_cuenta`, `fn_correo_tiene_persona`, `fn_usuario_huerfano_por_correo`.
- **Membresía/Afirmación:** `fn_aceptar_invitacion_lider`, `fn_completar_membresia`, `fn_completar_membresia_general`, `fn_guardar_paso_membresia_general`, `fn_guardar_borrador_membresia`, `fn_guardar_membresia_extendida`, `fn_editar_membresia_extendida`, `fn_guardar_membresia_nuevos`, `fn_registrar_persona_afirmacion`, `fn_registrar_persona_via_url`, `fn_afirmacion_registrar_proceso`.
- **Estados:** `fn_transicionar_estado`, `fn_aplicar_estado_altar`, `fn_recalcular_estados_cdp_reporte`, `fn_evaluar_estado_por_asistencia`, `fn_corregir_estado_ssva_manual`, `fn_listar_estados`.
- **Roles/administración:** `fn_crear_usuario_rol`, `fn_actualizar_usuario_rol`, `fn_toggle_usuario_rol`, `fn_crear_persona_si_falta`, `fn_validar_asignacion_rol` (trigger).
- **Estructura:** `fn_crear_red`, `fn_crear_casa_de_paz`, `fn_mover_persona_red`, `fn_personas_de_cdp`, `fn_personas_de_red`.

---

## 3. Flujos de alta, edición y validaciones

### 3.1 Canales de alta de persona

| Canal | Entrada / RPC | Estado inicial / membresía | Observaciones |
|---|---|---|---|
| **Directorio** (Supervisor/Pastor/operativo) | `CrearPersonaDialog` → `supabase.from('persona').insert({... , membresia_completada:false})` | `membresia_completada=false`; sin CdP ni estado; `oculto=false` | Form mínimo: primer nombre, primer apellido, sexo. Opcionales: segundo nombre/apellidos, fecha nacimiento, CI, correo. CI y fecha nacimiento se validan al completar membresía, no en el alta parcial |
| **Alta rápida en Casa de Paz** (Líder/Sublíder de CdP) | `CrearPersonaDialog` con `casaDePazId` → `fn_crear_persona_cdp(p_datos, p_casa_de_paz_id)` | `membresia_completada=false`; inserta `persona` + `casa_de_paz_membresia` (`es_principal=true`) en una transacción | Toma `iglesia_id` desde la CdP; evita persona huérfana si falla la membresía |
| **Reporte de CdP (persona nueva/visita/diezmo)** | Formulario dentro del reporte → `fn_crear_persona_cdp` o inserts directos con `membresia_completada:false` | Sin estado inicial salvo que se marque "Aceptó a Cristo" → `fn_aplicar_estado_altar(..., 'CDP')` | En el reporte se registra `casa_de_paz_asistencia` y luego se dispara `fn_recalcular_estados_cdp_reporte` |
| **Afirmación (formulario de líder de CdP)** | `afirmacion.service.ts` → `fn_registrar_persona_afirmacion(p_datos, p_casa_de_paz_cargo_id)` | Crea `persona`, `persona_detalle`, `persona_llegada` (motivo `INVITACION_PERSONAL`, invitador = líder), `casa_de_paz_membresia` principal, aplicación extendida (discipulados, ministerios, familia, censo) y teléfono | Valida que el cargo elegido sea `LIDER_CDP` vigente y que el usuario tenga permiso de Afirmación |
| **Enlace público de CdP** | `fn_registrar_persona_via_url(p_slug, p_datos)` | Mismas inserciones que Afirmación + `persona_llegada.casa_paz_url_id` | Requiere URL `ACTIVO` y `REGISTRO_URL_ACTIVO=true`; límite 20 registros por enlace cada 10 minutos; el anfitrión es `casa_paz_url.persona_id` |
| **Evangelismo** | Inserción en `evangelismo` (o persona previa) | Trigger `fn_evangelismo_crear_persona()`: si la persona no tiene estado vigente le crea `SIM` con fecha del evangelismo | Solo crea estado; la persona se crea antes por el flujo de evangelismo |
| **Invitación de líder / usuario** | Edge functions `invitar-usuario`, `invitar-lider`, `crear-iglesia`, `crear-red` + `fn_crear_usuario_rol` o `fn_crear_persona_si_falta` | Crea cuenta `auth.users`; al aceptar `fn_aceptar_invitacion_lider` crea `persona` con nombre/apellido/sexo y asigna `cargo` + rol; `fn_crear_persona_si_falta` también crea persona mínima con `correo = auth.users.email` | Ver sección 5 |

### 3.2 Membresía y formularios de Afirmación

- **Membresía general / wizard:** las páginas de `MembresiaObligatoria` y flujos de “Mi membresía” usan `fn_guardar_paso_membresia_general`, `fn_guardar_borrador_membresia` (`membresia_borrador.payload`), `fn_completar_membresia` (invitación pendiente clásica) y `fn_completar_membresia_general` (incluye `persona_detalle`). `persona.membresia_paso_actual` y `membresia_borrador` guardan el avance.
- **Membresía extendida (desde Administración/Afirmación):**
  - `fn_guardar_membresia_extendida` / `fn_editar_membresia_extendida` guardan/editan:
    - Bautismo en `persona_detalle` (`bautizado`, `bautizado_en_nuestra_iglesia`, fecha de precisión variable).
    - `persona_discipulado`, `persona_seminario`, `persona_universidad_rey_jesus`, `persona_mentor`, `persona_milagro`.
    - `ministerio_persona` (y setea `persona.ministerio_declarado=true`).
    - `referencia_familiar` (busca `tipo_relacion` por código; ignora si no existe).
    - `persona_censo_membresia` (upsert con flags de cargos y rango).
  - En edición, las colecciones se **reemplazan por soft-delete + inserción** (`fecha_eliminacion = now()` y reinserción).
- **Afirmación:** `fn_afirmacion_registrar_proceso` registra en `persona_proceso_afirmacion` (ALTAR, RSIL, FIESTA_BIENVENIDA, BAUTISMO, MEMBRESIA_NUEVOS); si es `ALTAR` aplica `fn_aplicar_estado_altar(..., 'AFIRMACION')`. `fn_registrar_persona_afirmacion` y `fn_registrar_persona_via_url` no asignan estado directamente; las reglas de estado aplican al evento/reporte/altar correspondiente.

### 3.3 Edición de persona

- **Ficha de identidad** (`FichaIdentidad.tsx`):
  - Guarda primero `persona_detalle` (`useGuardarDetalle` → upsert `persona_detalle` por `persona_id`) y luego actualiza `persona` (`primer_nombre`, `segundo_nombre`, `primer_apellido`, `segundo_apellido`, `apellido_casada`, `mostrar_apellido_casada`, `sexo`, `fecha_nacimiento`, `ci`, `correo`). El orden es intencional: si `estado_civil` pasa a `CASADO`, la fila de `persona_detalle` debe existir antes del trigger `APELLIDO_CASADA_SIN_MATRIMONIO`.
  - `apellido_casada` solo se envía si `estado_civil === 'CASADO'`; en otro caso se manda `null`.
  - En el frontend, nombres/apellidos se normalizan en `onBlur` con `normalizarNombre` (capitalización por palabra, respeta partículas `de/del/la/las/los/van/von/du` y guiones).
  - **KAN-408:** nombre completo, sexo y fecha de nacimiento quedan bloqueados (`puedeEditarIdentidadBasica=false`) incluso cuando la persona edita su propia ficha desde "Mi cuenta"; solo Supervisor/Pastor/Líder de Afirmación pueden editarlos desde la herramienta de siempre.
  - `persona.oculto` solo puede cambiarlo Pastor/Supervisor (`fn_restringir_oculto`), aunque la columna esté en `persona`.
- **Datos básicos desde Afirmación:** `actualizarPersonaBasicaAfirmacion` actualiza identidad directo (`persona`) y el teléfono principal vía `fn_editar_telefono_membresia` (soft-delete de la asignación principal vigente + alta de `telefono`/`telefono_asignacion`); la dirección principal se hace upsert desde el cliente (`direccion_asignacion.es_principal`).
- **Teléfonos/direcciones:** `agregarTelefono`/`agregarDireccion`, `marcarTelefonoPrincipal`/`marcarDireccionPrincipal` desmarcan las demás asignaciones principales y luego marcan una; `quitar...` hace soft-delete de la asignación.
- **Traslado de Red:** `fn_mover_persona_red`:
  - Valida motivo obligatorio, persona activa, CdP principal vigente y Red de origen, CdP destino activa con Red vigente de la **misma iglesia** (no permite traslado entre iglesias) y que la Red destino sea distinta.
  - Requiere permiso de operativo, Pastor de la iglesia o Líder de la Red origen.
  - Cierra cargos vigentes de la persona en la Red/CdP origen (pide confirmación explícita si existen: `confirmarCierreCargos`) y la membresía principal de CdP; crea nueva membresía principal en la CdP destino; registra `movimiento_red_persona`.
  - Si hay Líder de Red afectado puede quedar pendiente de autorización (`solicitud_estructura`).

### 3.4 Duplicados

- **Detección en frontend** (Evangelismo/CdP/alta): antes de crear una “persona nueva” se llama `fn_buscar_personas_similares(p_iglesia_id, p_primer_nombre, p_primer_apellido, p_segundo_nombre, p_segundo_apellido, p_umbral, p_limite, p_ci, p_telefono, p_sexo)`.
  - Busca solo en la **misma iglesia** y personas activas.
  - Score: CI exacto = 1.0; teléfono exacto (en `telefono_asignacion` vigente) = 0.9; similitud de nombre normalizado con `pg_trgm` (`%`); +0.05 si coincide sexo.
  - La UI (`ConfirmarPosibleDuplicadoDialog`) muestra “¿Ya está en el sistema?” y permite usar el existente o continuar con el alta (“No, es una persona distinta”). **No bloquea el alta**; es una confirmación humana.
  - Existe una sobrecarga anterior de 2 argumentos que solo compara nombre por trigram.
- **Búsqueda normal:** `fn_buscar_personas` filtra por nombre completo (ILIKE), CI o correo, con paginación, incluir ocultas, excluir semillas; puede ser global solo para Super Admin con `p_permitir_global`.
- **Detección por cuenta:** `fn_persona_por_correo_cuenta` / `fn_correo_tiene_persona` buscan por `auth.users.email`; no detectan duplicados por `persona.correo` en iglesias distintas (ver 6).

---

## 4. Estados SSVA y reglas vigentes

### 4.1 Catálogo `estado`

| Sigla | Nombre | Activo | Orden | Uso |
|---|---|---|---|---|
| `SIM` | Simpatizante | sí | 1 | Estado inicial de quien llega/asiste sin ser creyente formal o por evangelismo; también al que deja de asistir 3 reuniones consecutivas |
| `NC` | Nuevo Convertido | sí | 2 | Decisión en altar de iglesia/Afirmación |
| `CRE` | Creyente | sí | 3 | Miembro consolidado; requiere edad mínima (12) y asistencias/antecedente |
| `RE` | Reconciliado | sí | 4 | Retorno tras ausencia prolongada (90 días) o decisión posterior a un NC previo |
| `DA` | Discípulo Activo | **no** | 5 | Legado (inactivo) |
| `DI` | Discípulo Inactivo | **no** | 6 | Legado (inactivo) |
| `NC_CDP` | Nuevo Convertido (Casa de Paz) | sí | 7 | Decisión en altar de CdP/reporte (contexto CdP) |
| `RE_CDP` | Reconciliado (Casa de Paz) | sí | 8 | Retorno a CdP desde NC/NC_CDP o retorno tras `ABANDONO` |
| `ABANDONO` | Abandono | sí | 9 | 60 días sin asistencia a su CdP (config `DIAS_PARA_ABANDONO`, 7–730) |

### 4.2 Estructura del historial (`persona_estado`)

- Un registro activo por persona (`fecha_fin IS NULL AND fecha_eliminacion IS NULL`, único parcial). Cada transición cierra la fila vigente con `fecha_fin = p_fecha` e inserta la nueva con `fecha_inicio = p_fecha`, `motivo`, `es_automatico`.
- `fn_transicionar_estado` es la primitiva:
  - Si ya está en el estado destino, no hace nada.
  - Si la fila vigente empezó **después** de la fecha del evento (`v_actual_inicio > p_fecha`), **no retrocede** el estado (protege de reportes históricos).
  - No valida transición por sí misma; la decisión la toman `fn_aplicar_estado_altar`, `fn_recalcular_estados_cdp_reporte`, `fn_corregir_estado_ssva_manual` y `fn_evaluar_estado_por_asistencia`.
- **Personas sin estado vigente (histórico):** antes del 2026-12-19 existían **616 personas activas sin estado vigente**, las 616 nunca tuvieron ningún estado; 84 de ellas tenían `membresia_completada=true`, 87 membresía CdP activa, 70 alguna asistencia (65 con asistencia anterior a hace 60 días) y 25 cuenta vinculada. La migración `20261219130000_ssva_backfill_global_metricas.sql` las normalizó (12 con altar → `NC`, 5 con 60+ días sin asistir → `ABANDONO`, 599 → `SIM`) y agregó el trigger `trg_persona_estado_inicial`: **toda persona nueva parte en `SIM`**, por lo que ya no quedan personas sin estado.
- `fn_validar_estado_activo` impide usar un estado con `activo=false` (`DA`/`DI`).

### 4.3 Reglas de altar (`fn_aplicar_estado_altar`, contexto `AFIRMACION` / `CDP`)

Código vigente en producción (migración `20261205171000_afirmacion_altar_aplica_estado.sql` y anteriores):

**Contexto `AFIRMACION` (iglesia, Altar de Afirmación):**
- Estado actual `NC`, `NC_CDP` o `RE_CDP`, o antecedente de haber tenido `NC`/`NC_CDP` (si el actual no es `RE`) ⇒ destino `RE` (si ya tuvo `NC`/`NC_CDP` o está en `RE_CDP`) o `NC` (si nunca tuvo `NC`/`NC_CDP`).
- Estado actual `NULL` o `SIM` ⇒ `NC`.
- Estado actual `CRE`, `RE`, `DA`, `DI` ⇒ **no cambia** (`RETURN`).
- Si ya está en `RE`, no se degrada.

**Contexto `CDP` (Altar de Casa de Paz / reporte):**
- Estado actual `NULL` o `SIM` ⇒ `NC_CDP`.
- Estado actual `NC` o `NC_CDP` ⇒ `RE_CDP`.
- Estado actual `RE_CDP` ⇒ no cambia (la siguiente asistencia lo llevará a `CRE`).
- Estado actual `RE`, `CRE`, `DA`, `DI` ⇒ no cambia (el estado de iglesia no se pisa por altar de CdP).

Se invoca en:
- `fn_afirmacion_registrar_proceso` cuando `proceso_codigo = 'ALTAR'` → contexto `AFIRMACION`.
- `marcarNuevoConvertidoSiCorresponde` en `reporte.service.ts` cuando en el reporte de CdP se marca “Aceptó a Cristo” en el alta de una persona → contexto `CDP`.

### 4.4 Reglas de Casa de Paz / reporte (`fn_recalcular_estados_cdp_reporte`)

Es la función que corre **al guardar/editar un reporte de CdP** (el frontend la llama explícitamente después de crear/editar/actualizar el reporte). Evalúa a los miembros con membresía principal vigente en esa CdP:

**Configuración (por defecto; admite override por iglesia):**
- `VISITAS_PARA_CRE = 3` — asistencias acumuladas necesarias para `CRE`.
- `AUSENCIAS_SIMPATIZANTE = 3` — reuniones consecutivas sin asistencia para `SIM`.
- `DIAS_PARA_ABANDONO = 60` — días corridos desde la última asistencia para `ABANDONO` (rango 7–730).
- `VISITAS_PARA_MIEMBRO = 2` — visitas consecutivas para crear membresía CdP (regla hermana).
- `EDAD_MINIMA_CREYENTE = 12` — años mínimos para `CRE` (la persona debe tener fecha de nacimiento; si no, aplica `es_menor`).
- `DIAS_PARA_RE = 90` — usada por el evaluador legado (4.5).

**Definiciones:**
- **Antecedente de iglesia**: haber tenido alguna vez un estado `NC` o `RE` en `persona_estado` (no cuenta solo `NC_CDP`/`RE_CDP`).
- **Antecedente CdP**: haber tenido `NC`, `NC_CDP`, `RE` o `RE_CDP`; la fecha base es el `min(fecha_inicio)` de cualquiera de ellos.
- **Asistencias acumuladas**: cantidad de reportes distintos de la CdP principal de la persona, con `fecha_reunion` entre la fecha base y la fecha del reporte actual, en los que asistió (`casa_de_paz_asistencia` vigente). Solo cuenta en la CdP principal.
- **Días sin asistir**: `current_date - max(fecha_reunion)` de la última asistencia vigente a cualquier CdP de la iglesia.
- **Ausencias consecutivas**: cuenta los últimos `AUSENCIAS_SIMPATIZANTE` reportes de la CdP (por `fecha_reunion DESC, fecha_creacion DESC`) y verifica cuántos no tienen asistencia de la persona.

**Al asistir a este reporte:**
| Estado activo | Resultado |
|---|---|
| `ABANDONO` | → `RE_CDP` |
| `SIM` | → `CRE` si ya fue `CRE` alguna vez, o si tiene antecedente de iglesia (`NC`/`RE`) y asistencias acumuladas ≥ `VISITAS_PARA_CRE`; si no, queda `SIM` |
| `NC` / `NC_CDP` | → `CRE` si tiene antecedente de iglesia y acumuladas ≥ 3; si no → `RE_CDP` |
| `RE` / `RE_CDP` | → `CRE` si ya fue `CRE` alguna vez, o si tiene antecedente de iglesia y acumuladas ≥ 3; si no, queda en `RE`/`RE_CDP` |
| Sin estado | No transiciona automáticamente por esta vía |

**Al NO asistir a este reporte:**
1. Si existe el estado `ABANDONO`, la persona no está ya en `ABANDONO`, tiene última asistencia y `días sin asistir >= DIAS_PARA_ABANDONO` ⇒ **`ABANDONO`** con motivo `"%s días sin asistir a su Casa de Paz"`.
2. Si no está en `ABANDONO` ni en `SIM`, y hay al menos `AUSENCIAS_SIMPATIZANTE` reportes recientes y esos reportes no registran su asistencia ⇒ **`SIM`** con motivo `"%s reuniones consecutivas sin asistir"`.
3. El orden de prioridad es `ABANDONO` antes que `SIM`: una persona que cumple 60 días sin asistir pasa a `ABANDONO`, no a `SIM`.

Notas de implementación:
- La función usa `current_date` en las transiciones (no la fecha del reporte) y devuelve `void`; si la CdP no es visible para el usuario actual (`fn_puede_ver_cdp`), retorna sin hacer nada.
- Solo considera miembros con `casa_de_paz_membresia.es_principal = true` vigentes en esa CdP.
- Se ejecuta con `SECURITY DEFINER`; el `search_path` está fijado a `public`.

### 4.5 Evaluador legado conectado al trigger de asistencia

Sigue existiendo y activo:
- Trigger `trg_evaluar_estado` (AFTER INSERT en `casa_de_paz_asistencia`) → `fn_evaluar_estado_por_asistencia()`.
- Reglas que aplica (código vigente en producción):
  - Busca la última asistencia anterior de la persona en cualquier CdP. Si `fecha_reporte - asistencia_previa >= DIAS_PARA_RE` (90) ⇒ `RE` con motivo `"Retorno tras %s dias sin asistir"` (y evalúa membresía CdP).
  - Si el estado vigente es `NC` o `RE` y la persona no es menor de `EDAD_MINIMA_CREYENTE` (12), y `fn_visitas_consecutivas >= VISITAS_PARA_CRE` (hoy 3) ⇒ `CRE`.
  - Llama a `fn_evaluar_membresia_cdp`: si no es miembro y `visitas_consecutivas >= VISITAS_PARA_MIEMBRO` (2) ⇒ crea `casa_de_paz_membresia`; también gestiona la principal.
- **Consecuencia a tener presente:** la regla de retorno tras 90 días a `RE` sigue viviendo en este trigger, y no en `fn_recalcular_estados_cdp_reporte`; además este evaluador no exige el antecedente `NC`/`RE` de iglesia para `CRE` (a diferencia de la función de reporte). Cualquier reimplementación/homologación en CleanDB debería consolidar ambas rutas en una sola máquina de estados.
- **Nota de estado actual (2026-12-19):** la versión vigente de `fn_recalcular_estados_cdp_reporte` reemplazada por la migración `20261219120000_ssva_tiempos_abandono.sql` solo recorre miembros con membresía principal vigente; ya no incluye el bloque anterior de “Ciclo de Asistentes Nuevos” para visitas sin membresía formal. El trigger `trg_evaluar_estado` sigue activo para asistencias, pero las visitas sin membresía dejan de recibir estado automático (`SIM`/`NC`) por el recálculo del reporte (punto a confirmar con el owner).

### 4.6 Corrección manual

`fn_corregir_estado_ssva_manual(p_persona_id, p_estado_sigla, p_motivo)`:
- Exige persona activa dentro de `fn_mis_iglesias()`.
- Busca `estado` por sigla activa (`ESTADO_SSVA_INVALIDO` si no existe).
- Cierra la fila vigente con `fecha_fin = current_date` e inserta una nueva con `fecha_inicio = current_date`, `es_automatico = false`, motivo recibido o `"Corrección manual desde Reporte de Casa de Paz"`.
- No valida jerarquía/rol más allá del alcance por `fn_mis_iglesias()` ni restringe qué estados se pueden fijar (cualquier estado activo del catálogo).

### 4.7 Distribución actual de estados (producción, 2026-12-19, tras barrido global)

| Estado vigente | Personas activas |
|---|---:|
| `SIM` | 2.887 |
| `CRE` | 454 |
| `ABANDONO` | 353 |
| `NC` | 159 |
| `NC_CDP` | 18 |
| `RE` | 1 |
| `RE_CDP` | 2 |
| Sin estado | 0 |
| `DA` / `DI` | 0 (inactivos) |

Total de personas activas: 3.874. Tras el barrido global de `20261219130000_ssva_backfill_global_metricas.sql`, `fn_ssva_auditoria_personas(p_iglesia_id)` expone las métricas por persona (última asistencia, días sin asistir, ausencias consecutivas, asistencias acumuladas, antecedentes y estado propuesto) para revisar antes de una purga.

---

## 5. Origen del correo y vínculo con la cuenta

### 5.1 Dos correos distintos

| Campo | Dónde vive | Qué es | Unicidad |
|---|---|---|---|
| **Correo de acceso** | `auth.users.email` | Identidad de login de Supabase Auth; a él se envían invitaciones, recuperación y cambio de contraseña | Único a nivel Auth (sin distinguir mayúsculas) |
| **Correo de contacto de la persona** | `persona.correo` | Dato de contacto declarado en la ficha; puede estar vacío, puede escribirse en Mayúsculas (el trigger lo pasa a minúsculas) y no es obligatorio | **No** tiene unique |

- Al crear una persona por invitación/alta mínima con cuenta, algunos flujos copian `auth.users.email` a `persona.correo` (`fn_crear_persona_si_falta`, `fn_completar_membresia`); **no se sincroniza después**. Por eso en producción 38 personas vinculadas tienen `persona.correo` distinto de `auth.users.email`.
- `fn_persona_normalizar` hace `lower(btrim(persona.correo))` y convierte vacío en `NULL`.
- El correo de la cuenta **no determina la iglesia ni la persona**: la relación real es `persona.usuario_id → auth.users.id` (único parcial activo).

### 5.2 Vínculo cuenta ↔ persona

```
auth.users (id, email, ...)
   ▲                    ▲
   │ usuario_id         │ usuario_id
   │ (1:0..1 activo)    │
persona            usuario_rol (rol, iglesia_id, es_principal)
```

- Una `persona` puede tener `usuario_id` nulo o uno (índice `uq_persona_usuario`).
- Un `usuario_id` puede tener 0 o 1 persona activa.
- Un `usuario_id` puede tener uno o más `usuario_rol` activos (p. ej. Pastor de dos iglesias o Super Admin global).
- `usuario_rol.iglesia_id` solo es `NULL` para `SUPER_ADMIN`.
- **`usuario_rol` no referencia `persona.id`**: referencia `auth.users.id`. Por eso una cuenta puede tener rol sin persona vinculada (cuentas/roles huérfanos) y viceversa (persona con cuenta sin `usuario_rol`).

### 5.3 Cómo se crea y vincula una cuenta

1. **Invitación por correo (líderes/usuarios):**
   - Edge functions con `service_role` (`invitar-lider`, `invitar-usuario`, `crear-iglesia`, `crear-red`, `reenviar-invitacion-cargo`) llaman a `auth.admin.inviteUserByEmail(correo, { data: { invitado_por_admin: true, ... } })` (o `createUser` con contraseña directa cuando aplica).
   - El hook **Before User Created** `public.hook_restringir_alta_no_google(event)` bloquea altas públicas por correo/contraseña (solo permite proveedor Google, `invitado_por_admin=true` en `user_metadata`, o cuenta ya invitada). El registro público está cerrado salvo invitación o Google.
   - Para líder/sublíder de CdP o Red se inserta `invitacion_lider` con `usuario_id` (id de `auth.users`), `correo`, `rol`, `iglesia_id`, `red_id`/`casa_de_paz_id`/`departamento_id`, `cargo_id`, `estado='PENDIENTE'`.
   - Al aceptar: `fn_aceptar_invitacion_lider(p_primer_nombre, p_segundo_nombre, p_primer_apellido, p_segundo_apellido, p_sexo)`:
     - Si ya existe persona para `auth.uid()`, retorna sin duplicar.
     - Toma la invitación pendiente del usuario y crea `persona` con `iglesia_id` de la invitación y `usuario_id = auth.uid()` (sin `correo`; `membresia_completada=false`).
     - Según el rol crea `red_cargo` o `casa_de_paz_cargo` y, si corresponde, asegura membresía CdP.
     - Marca la invitación `COMPLETADA` y resuelve invitaciones pendientes extra.
   - Variante clásica: `fn_crear_usuario_rol` inserta `usuario_rol` y, si `iglesia_id` no es nulo, `fn_crear_persona_si_falta` crea una `persona` mínima si no existe, con `correo = auth.users.email`. `fn_completar_membresia` (para `invitacion_lider` pendiente) crea `persona` con `usuario_id` y `membresia_completada` desde datos del wizard.
2. **Dar acceso a una persona existente (sin crear otra):**
   - Edge function `dar-acceso-persona`: crea (o reutiliza si el correo ya existía como cuenta huérfana) el usuario en Auth con contraseña temporal (`debe_cambiar_contrasena=true` en `app_metadata`) y luego llama `fn_dar_acceso_persona(persona_id, usuario_id)`.
   - `fn_dar_acceso_persona`:
     - Verifica que quien llama sea Super Admin, operativo o Pastor de la iglesia.
     - Rechaza si la persona ya tiene `usuario_id` (`PERSONA_YA_TIENE_CUENTA`) o si la cuenta ya está vinculada a otra persona (`CUENTA_YA_VINCULADA`).
     - Actualiza `persona.usuario_id` y asegura `usuario_rol` para los cargos vigentes `LIDER_CDP`/`SUBLIDER_CDP`/`LIDER_RED`/`SUBLIDER_RED`.
3. **Cuenta huérfana:** `fn_usuario_huerfano_por_correo` devuelve el `auth.users.id` si existe una cuenta con ese correo sin persona activa vinculada. Se usa para reparar altas a medias en lugar de crear otra cuenta. `fn_persona_por_correo_cuenta` y `fn_correo_tiene_persona` buscan la persona activa cuyo `usuario_id` tiene ese `email` en `auth.users`.

### 5.4 Situación actual de cuentas y correos (producción)

| Métrica | Valor |
|---|---:|
| Cuentas `auth.users` | 119 (8 inactivas/baneadas) |
| Personas activas con `usuario_id` | 94 |
| Cuentas con algún `usuario_rol` activo | 89 |
| Personas con cuenta y con `usuario_rol` | 79 |
| `usuario_rol` activos de cuentas sin persona vinculada | 10 |
| Personas con cuenta pero sin `usuario_rol` | 15 |
| Personas vinculadas con `persona.correo` distinto de `auth.users.email` (o `persona.correo` vacío) | 38 |
| Cuentas `auth.users` sin persona ni rol | 15 |

Implicancias prácticas:
- El login y los correos de Auth se rigen por `auth.users.email`; el Directorio/Afirmación muestran `persona.correo`, que puede estar desactualizado o vacío.
- Puede haber personas distintas en iglesias distintas con el mismo `persona.correo` (no hay unique); una sola cuenta puede estar vinculada a una sola de ellas.
- La UI tiene pantallas de cuentas huérfanas (`CuentasHuerfanas.tsx`, panel de Super Admin) para detectar cuentas sin persona o roles sin persona; el flujo `invitar-lider` desde 2026-09-23 reutiliza cuentas huérfanas automáticamente.
- Para reasignar una cuenta de una persona a otra no hay RPC directo: se hace por Administración/gestión de usuarios (desvincular/actualizar) con control de Super Admin.

---

## 6. Ejemplos anonimizados de datos problemáticos

> Metodología: consultas SQL de solo lectura sobre producción (`mkgdeunylrmuogrfmdnq`), agrupando por claves normalizadas (CI sin separadores/mayúsculas, `lower(correo)`, teléfono solo dígitos, nombre normalizado sin acentos/mayúsculas/espacios dobles) y cruzando relaciones vigentes (`persona_estado`, `casa_de_paz_membresia`, `casa_de_paz_cargo`, `red_cargo`, `usuario_id`). Se reemplazaron todos los identificadores y valores personales por alias; los conteos y estados son reales. La columna "Iglesia" usa alias `I-1..I-8`, no los nombres ni UUID reales.

### Caso C-01 — Mismo correo en tres iglesias: una cuenta vinculada a una sola persona y otra persona sin estado

**Patrón:** `lower(persona.correo)` idéntico en 3 personas activas, cada una en una iglesia distinta (es el único grupo de correo duplicado con 3 iglesias distintas; hay además 1 grupo de 3 personas dentro de una misma iglesia y varios pares).

| Alias | Iglesia | Estado vigente | CdP activa | Asistencias | Membresía completada | Cuenta vinculada |
|---|---|---|---|---|---:|---|
| P-001 | I-1 | `SIM` | 1 | 0 | sí | no |
| P-002 | I-2 | **sin estado** | 0 | 0 | sí | **sí** |
| P-003 | I-3 | `CRE` | 1 | 35 | sí | no |

- **Problema:** el correo funciona como identificador de facto en la operación y en los flujos de cuenta (`auth.users` es único), pero `persona.correo` no es único y la cuenta quedó vinculada a la persona de I-2, que está sin estado y sin CdP; las otras dos personas no pueden reclamar ese correo. Un mismo contacto queda fragmentado en tres personas y la continuidad pastoral se pierde.
- **Consulta de detección:** agrupar por `lower(btrim(correo))` con `HAVING count(*) > 1`; el subconjunto con `count(distinct iglesia_id) > 1` identificó ese único grupo de 3 iglesias (más ningún otro grupo con 2 iglesias). En total, los duplicados de correo son: 1 grupo de 3 personas en 3 iglesias, 1 grupo de 3 personas en 1 iglesia y varios pares en una misma iglesia.

### Caso C-02 — Teléfono compartido por 4 personas en dos iglesias con CdP y estados diferentes

**Patrón:** mismo número normalizado (solo dígitos, longitud ≥ 7) asignado como teléfono principal/activo a 4 personas en 2 iglesias (`I-1` e `I-2`), todas con CdP distinta entre sí y estados `CRE`/`SIM` diferentes.

| Alias | Iglesia | Estado | CdP activa | Asistencias | Cargos CdP vigentes | Teléfonos activos |
|---|---|---|---|---|---:|---|
| P-010 | I-1 | `SIM` | CDP-A | 0 | 0 | 1 |
| P-011 | I-1 | `CRE` | CDP-B | 4 | 0 | 1 |
| P-012 | I-2 | `SIM` | CDP-C | 8 | 0 | 1 |
| P-013 | I-2 | `CRE` | CDP-D | 8 | 0 | 1 |

- **Problema:** el mismo teléfono se reutiliza como contacto principal en iglesias y CdP distintas; puede ser un número familiar/compartido o datos cargados en bloque. El `fn_buscar_personas_similares` solo busca dentro de la misma iglesia, por lo que no avisa de esta coincidencia entre iglesias.
- **Magnitud:** hay 225 grupos de teléfono compartido por 2 personas; 51 grupos de 3; 10 de 4; 5 de 10; 10 grupos de más de 10 personas (hasta 18 personas compartiendo el mismo número, todas sin membresía completada y sin CdP en el grupo más grande). En total, 450 personas comparten teléfono con otra persona (grupos de 2).
- **Detección:** normalizar `regexp_replace(numero, '[^0-9]', '', 'g')` sobre `telefono` unido a `telefono_asignacion` activa; agrupar y contar `distinct persona_id`, `distinct iglesia_id`, `distinct casa_de_paz_id`.

### Caso C-03 — Mismo número de CI con formatos distintos / CI inválidos

**Patrón A (CI con valor no significativo):** 28 personas activas tienen `ci` no vacío pero compuesto **solo por separadores** (guiones, espacios, etc.): al normalizarlo con `regexp_replace(..., '[^0-9A-Z]', '', 'g')` queda vacío y todas colisionan en la misma clave. Están en 2 iglesias (`I-1` e `I-2`), con `ci` de largo 1 a 20, diferentes sexos y estados (desde sin estado hasta `CRE`/`SIM`), todas con membresía completada.

- El índice `uq_persona_ci` **no** las bloquea porque solo excluye `ci ~ '^0+$'` y compara el valor crudo, no el normalizado; esos 28 registros quedan con CI “único” para la base pero inutilizable para identificar a la persona.

**Patrón B (misma CI cruzando iglesias):** un valor de CI no numérico de 2 letras (una abreviatura del tipo “sin número”) aparece en 2 personas de iglesias distintas (`I-1` e `I-2`), una en `CRE` con 12 asistencias y otra en `SIM` con 0 asistencias. El valor no coincide textualmente entre ambas (2 vs 3 caracteres, por ejemplo con barra), así que el índice único sobre el texto crudo tampoco lo detecta.

- **Problema:** no hay una normalización de CI ni un campo calculado indexado; conviven formatos con puntos, guiones, letras y abreviaturas, por lo que el control de unicidad por CI es débil y el cruce entre iglesias no se detecta.
- **Detección:** `regexp_replace(upper(ci), '[^0-9A-Z]', '', 'g')` y agrupar: aparecen 28 registros con clave vacía y 1 par con clave de 2 caracteres repetido en dos iglesias.

### Caso C-04 — 616 personas sin estado vigente (nunca tuvieron estado) con membresía, asistencia y cuenta

**Patrón:** 616 de las 3.874 personas activas (15,9 %) no tienen ninguna fila vigente en `persona_estado`; en todos los casos tampoco tuvieron nunca una fila histórica. Distribución:

| Atributo | Personas |
|---|---:|
| `membresia_completada = true` | 84 |
| Membresía CdP activa (principal) | 87 |
| Con alguna asistencia registrada | 70 |
| Con asistencia registrada anterior a hace 60 días | 65 |
| Con cuenta vinculada (`usuario_id`) | 25 |
| Con fecha de nacimiento o edad aproximada | 286 |
| Con `persona_llegada` registrada | 89 |
| Creadas hace más de 60 días | 566 |

- **Problema:** el sistema permite crear personas sin estado y no las inicializa; las funciones de estado solo actúan sobre miembros con CdP principal vigente y no crean estado desde cero en todos los casos. Estas personas no aparecen en reportes de estado (`SIM`/`NC`/`CRE`), no disparan `ABANDONO` si no se les evalúa en un reporte y quedan invisibles para el seguimiento SSVA. Las 65 con asistencia antigua son candidatas directas a `ABANDONO` si se regularizara su estado; las 25 con cuenta muestran la desconexión entre cuenta de acceso y seguimiento pastoral.
- **Detección:** `persona` activa sin `EXISTS` en `persona_estado` vigente; complementar con `EXISTS` en `casa_de_paz_membresia` principal y `max(fecha_reunion)` de asistencias.

### Caso C-05 — Nombres repetidos dentro de la misma iglesia sin CI que los desambigüe

**Patrón:** normalizando el nombre completo (`fn_normalizar_texto_similitud(fn_nombre_completo(p))`: minúsculas, sin acentos y con espacios colapsados) hay **255 grupos dentro de una misma iglesia con al menos 2 personas**, que suman 1.354 personas (35 % de las activas). La distribución está muy sesgada:

| Tamaño del grupo | Grupos | Personas |
|---|---:|---:|
| 2 | 176 | 352 |
| 3 | 13 | 39 |
| 4 | 8 | 32 |
| 5–8 | 8 | 54 |
| 9–12 | 27 | 258 |
| 13–24 | 20 | 347 |
| 57 / 98 / 117 | 3 | 272 |
| **Total** | **255** | **1.354** |

- Los grupos de 57, 98 y 117 personas (272 registros) tienen casi todos `ci` vacío y comparten exactamente el mismo nombre; por su tamaño y ausencia de CI/sexo variable son compatibles con **cargas masivas o nombres “placeholder”** (p. ej. registros de control) más que con homónimos reales. Los grupos pequeños (2–4) son compatibles con homónimos, familias con el mismo nombre o errores de tipeo/duplicados reales.
- Al agrupar con `lower` exacto (sin normalizar acentos) los grupos bajan levemente a 226 con 1.295 personas; filtrar por sexo no reduce el problema de forma sustantiva, lo que confirma que la coincidencia no se explica por sexo distinto: el problema es la combinación de nombres repetidos con ausencia de CI, teléfono y/o correo que permita distinguir.
- **Detección:** agrupar por `iglesia_id` + nombre normalizado; revisar `count(*) filter (where ci is null or btrim(ci)='')`; el buscador `fn_buscar_personas_similares` usa trigram y devuelve candidatos, pero la confirmación es manual y no se persiste un “descartado como duplicado”.

### 6.6 Síntesis de hallazgos para CleanDB

1. **Identificadores:** CI sin normalización ni unicidad efectiva; correo de contacto sin unique; teléfono sin unique y compartido masivamente; nombre solo por trigram. Solo `auth.users.email` y `persona.usuario_id` tienen unicidad fuerte.
2. **Multi-iglesia:** las personas no se comparten entre iglesias; el mismo correo/teléfono/CI puede existir en varias iglesias sin alerta. El deduplicado actual (`fn_buscar_personas_similares`) solo mira la iglesia activa.
3. **Estado opcional:** 616 personas sin ningún estado; las reglas SSVA dependen de que el reporte de CdP o el altar las hagan transicionar. La coexistencia de `fn_recalcular_estados_cdp_reporte` (reglas nuevas: 3/3/60 + `ABANDONO` + retorno `RE_CDP`) con el trigger legado `fn_evaluar_estado_por_asistencia` (retorno a los 90 días → `RE`; `CRE` sin exigir antecedente) puede producir transiciones distintas según qué evento ocurra primero.
4. **Cuentas:** 15 cuentas sin persona ni rol, 10 roles sin persona y 38 personas vinculadas con `persona.correo` distinto de `auth.users.email`; el correo de acceso y el de contacto no se sincronizan.
5. **Datos sucios:** 28 CI con solo separadores, 3 grupos grandes de nombre repetido sin CI, 10 grupos de teléfono con más de 10 personas; todo listo para un proceso de limpieza/deduplicación con reglas de prioridad y trazabilidad.

---

## Anexos

- **`anexo-esquema-politicas.md`** — volcado completo de las 92 tablas `public`: columnas y tipos, valores por defecto, PK/FK/UNIQUE/CHECK, índices parciales y únicos, triggers (sin los de auditoría) y todas las políticas RLS con `USING`/`WITH CHECK` textuales. Incluye los 19 enums.
- **`anexo-funciones-clave.sql`** — definiciones SQL vigentes (`pg_get_functiondef`) de 71 funciones clave: helpers de RLS, funciones de estado, altas/membresía, duplicados, invitaciones y auditoría.
- Para el detalle de reglas de negocio y decisiones de producto de los estados SSVA también existe `harness/05-estados-ssva/analisis-guia-integral-2026-12-15.md` (§9) y la migración `supabase/migrations/20261219120000_ssva_tiempos_abandono.sql`.
- **Credenciales:** este paquete no incluye tokens ni claves. El token de Management API usado para las consultas de solo lectura fue compartido en la sesión y conviene revocarlo al cerrar la entrega.

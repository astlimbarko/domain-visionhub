# Anexo CleanDB — Esquema, enums, constraints y políticas RLS (producción)

Generado por consulta de solo lectura a Supabase `mkgdeunylrmuogrfmdnq` el 2026-12-19.

## Enums (`public`)

- **`avance_tipo_enum`**: EN_CURSO, TERMINADO, CORRECCION
- **`colaborador_estado_enum`**: ACTIVO, PAUSADO, FINALIZADO
- **`discipulado_nivel_enum`**: FUNDAMENTOS_VIDA_REINO, CARACTER_CRISTO_1, CARACTER_CRISTO_2, FAMILIA_FELIZ, PODER_IDENTIDAD_HIJO, LIDERES_CASAS_DE_PAZ, MENTORES_DEL_REINO
- **`escala_evangelismo_enum`**: CASA_DE_PAZ, RED, IGLESIA, COBERTURA
- **`estado_civil_enum`**: SOLTERO, CASADO, VIUDO, DIVORCIADO, CONCUBINATO
- **`estado_url_enum`**: ACTIVO, INACTIVO, SUSPENDIDO
- **`evangelismo_seguimiento_medio_enum`**: WHATSAPP, LLAMADA, VISITA
- **`familia_override_tipo_enum`**: EXCLUIR, INCLUIR_CON
- **`grado_instruccion_enum`**: SIN_INSTRUCCION, PRIMARIA_INCOMPLETA, PRIMARIA_COMPLETA, SECUNDARIA_INCOMPLETA, SECUNDARIA_COMPLETA, TECNICO_MEDIO, TECNICO_SUPERIOR, LICENCIATURA_INGENIERIA, DIPLOMADO, MAESTRIA, DOCTORADO
- **`iglesia_tipo_enum`**: HIJA, SATELITE
- **`milagro_categoria_enum`**: SANIDAD_FISICA, SANIDAD_EMOCIONAL, PROVISION, LIBERACION, RESTAURACION_FAMILIAR, OTRO
- **`modalidad_cdp_enum`**: PRESENCIAL, VIRTUAL
- **`motivo_visita_enum`**: SEGUIMIENTO, APERTURA_NUEVA_CDP, IMPARTICION
- **`precision_fecha_enum`**: EXACTA, APROXIMADA, SOLO_MES_ANIO, SOLO_ANIO
- **`proceso_afirmacion_codigo_enum`**: ALTAR, RSIL, FIESTA_BIENVENIDA, BAUTISMO, MEMBRESIA_NUEVOS
- **`rol_sistema_enum`**: SUPER_ADMIN, PASTOR, SUPERVISOR_VISION_ACCION, LIDER_RED, LIDER_CDP, SUBLIDER_CDP
- **`sexo_enum`**: M, F
- **`tipo_cargo_enum`**: A, B
- **`tipo_configuracion_enum`**: BOOLEANO, NUMERICO, TEXTO

## Tablas (`public`, 92 tablas)


### `anuncio`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `red_id` | `uuid` | sí |  |
| `autor_persona_id` | `uuid` | NO |  |
| `titulo` | `character varying(150)` | NO |  |
| `mensaje` | `text` | sí |  |
| `imagen_path` | `text` | NO |  |
| `imagen_orientacion` | `character varying(10)` | NO |  |
| `roles_destinatarios` | `ARRAY` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `prioridad` | `smallint` | NO | `0` |
| `fecha_publicacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_fin` | `timestamp with time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `alcance_tipo` | `text` | NO | `'IGLESIA'::text` |
| `es_borrador` | `boolean` | NO | `false` |
| `imagen_thumb_path` | `text` | sí |  |

**Constraints / FK**

- CHECK `chk_anuncio_alcance_tipo`: CHECK ((alcance_tipo = ANY (ARRAY['IGLESIA'::text, 'RED'::text, 'CDP'::text])))
- CHECK `chk_anuncio_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_publicacion)))
- CHECK `chk_anuncio_orientacion`: CHECK (((imagen_orientacion)::text = ANY ((ARRAY['CUADRADA'::character varying, 'VERTICAL'::character varying])::text[])))
- CHECK `chk_anuncio_roles`: CHECK (((cardinality(roles_destinatarios) > 0) AND (roles_destinatarios <@ ARRAY['LIDER_RED'::text, 'SUBLIDER_RED'::text, 'LIDER_CDP'::text, 'SUBLIDER_CDP'::text, 'MIEMBRO'::text])))
- FK `anuncio_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `anuncio_autor_persona_id_fkey`: FOREIGN KEY (autor_persona_id) REFERENCES persona(id)
- FK `anuncio_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `anuncio_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `anuncio_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `anuncio_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- PK `anuncio_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_anuncio_iglesia_activo`: CREATE INDEX idx_anuncio_iglesia_activo ON public.anuncio USING btree (iglesia_id) WHERE (activo AND (fecha_eliminacion IS NULL))
- `idx_anuncio_red`: CREATE INDEX idx_anuncio_red ON public.anuncio USING btree (red_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_anuncio` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_anuncio_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(private.fn_anuncio_puede_gestionar_iglesia(iglesia_id) AND (autor_persona_id = fn_mi_persona_id()))`
- **`pol_anuncio_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (private.fn_anuncio_fila_administrable(id) OR private.fn_anuncio_es_destinatario(id)))`
- **`pol_anuncio_update`** (`UPDATE`, roles: {authenticated})
  - USING: `private.fn_anuncio_fila_administrable(id)`
  - WITH CHECK: `private.fn_anuncio_fila_administrable(id)`

### `anuncio_alcance_cdp`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `anuncio_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `anuncio_alcance_cdp_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `anuncio_alcance_cdp_anuncio_id_fkey`: FOREIGN KEY (anuncio_id) REFERENCES anuncio(id)
- FK `anuncio_alcance_cdp_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `anuncio_alcance_cdp_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `anuncio_alcance_cdp_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `anuncio_alcance_cdp_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_anuncio_alcance_cdp_anuncio`: CREATE INDEX idx_anuncio_alcance_cdp_anuncio ON public.anuncio_alcance_cdp USING btree (anuncio_id) WHERE (fecha_eliminacion IS NULL)
- `uq_anuncio_alcance_cdp`: CREATE UNIQUE INDEX uq_anuncio_alcance_cdp ON public.anuncio_alcance_cdp USING btree (anuncio_id, casa_de_paz_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_anuncio_alcance_cdp` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_anuncio_alcance_cdp_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (EXISTS ( SELECT 1
   FROM anuncio a
  WHERE ((a.id = anuncio_alcance_cdp.anuncio_id) AND (a.fecha_eliminacion IS NULL)))))`

### `anuncio_alcance_red`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `anuncio_id` | `uuid` | NO |  |
| `red_id` | `uuid` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `anuncio_alcance_red_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `anuncio_alcance_red_anuncio_id_fkey`: FOREIGN KEY (anuncio_id) REFERENCES anuncio(id)
- FK `anuncio_alcance_red_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `anuncio_alcance_red_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `anuncio_alcance_red_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- PK `anuncio_alcance_red_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_anuncio_alcance_red_anuncio`: CREATE INDEX idx_anuncio_alcance_red_anuncio ON public.anuncio_alcance_red USING btree (anuncio_id) WHERE (fecha_eliminacion IS NULL)
- `uq_anuncio_alcance_red`: CREATE UNIQUE INDEX uq_anuncio_alcance_red ON public.anuncio_alcance_red USING btree (anuncio_id, red_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_anuncio_alcance_red` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_anuncio_alcance_red_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (EXISTS ( SELECT 1
   FROM anuncio a
  WHERE ((a.id = anuncio_alcance_red.anuncio_id) AND (a.fecha_eliminacion IS NULL)))))`

### `anuncio_encargado`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `anuncio_encargado_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `anuncio_encargado_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `anuncio_encargado_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `anuncio_encargado_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `anuncio_encargado_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `anuncio_encargado_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_anuncio_encargado_vigente`: CREATE UNIQUE INDEX uq_anuncio_encargado_vigente ON public.anuncio_encargado USING btree (iglesia_id, persona_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_anuncio_encargado` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `anuncio_visto`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `anuncio_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `estado` | `character varying(10)` | NO | `'MOSTRADO'::character varying` |
| `fecha_mostrado` | `timestamp with time zone` | NO | `now()` |
| `fecha_cierre` | `timestamp with time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `sesion_id` | `text` | sí |  |

**Constraints / FK**

- CHECK `chk_anuncio_visto_estado`: CHECK (((estado)::text = ANY ((ARRAY['MOSTRADO'::character varying, 'CERRADO'::character varying])::text[])))
- FK `anuncio_visto_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `anuncio_visto_anuncio_id_fkey`: FOREIGN KEY (anuncio_id) REFERENCES anuncio(id)
- FK `anuncio_visto_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `anuncio_visto_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `anuncio_visto_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `anuncio_visto_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_anuncio_visto_persona`: CREATE UNIQUE INDEX uq_anuncio_visto_persona ON public.anuncio_visto USING btree (anuncio_id, persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_anuncio_visto` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_anuncio_visto_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(persona_id = fn_mi_persona_id())`
- **`pol_anuncio_visto_select`** (`SELECT`, roles: {authenticated})
  - USING: `(persona_id = fn_mi_persona_id())`
- **`pol_anuncio_visto_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(persona_id = fn_mi_persona_id())`
  - WITH CHECK: `(persona_id = fn_mi_persona_id())`

### `auditoria_email_envios`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `usuario_id` | `uuid` | NO |  |
| `otp_id` | `uuid` | sí |  |
| `tipo` | `text` | NO |  |
| `proveedor` | `text` | NO | `'brevo'::text` |
| `estado` | `text` | NO | `'INICIADO'::text` |
| `creado_en` | `timestamp with time zone` | NO | `now()` |
| `envio_iniciado_en` | `timestamp with time zone` | sí |  |
| `proveedor_acepto_en` | `timestamp with time zone` | sí |  |
| `entregado_en` | `timestamp with time zone` | sí |  |
| `proveedor_message_id` | `text` | sí |  |
| `error_codigo` | `text` | sí |  |

**Constraints / FK**

- CHECK `auditoria_email_envios_estado_check`: CHECK ((estado = ANY (ARRAY['INICIADO'::text, 'ACEPTADO'::text, 'ERROR'::text, 'ENTREGADO'::text])))
- FK `auditoria_email_envios_otp_id_fkey`: FOREIGN KEY (otp_id) REFERENCES usuario_otp(id) ON DELETE SET NULL
- FK `auditoria_email_envios_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id) ON DELETE CASCADE
- PK `auditoria_email_envios_pkey`: PRIMARY KEY (id)

### `avance`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `tipo` | `avance_tipo_enum` | NO |  |
| `area` | `character varying(60)` | sí |  |
| `titulo` | `character varying(150)` | NO |  |
| `descripcion` | `text` | NO |  |
| `alcance_codigo` | `character varying(40)` | NO |  |
| `fecha_publicacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `avance_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `avance_alcance_codigo_fkey`: FOREIGN KEY (alcance_codigo) REFERENCES avance_alcance_definicion(codigo)
- FK `avance_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `avance_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `avance_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_avance_fecha_publicacion`: CREATE INDEX idx_avance_fecha_publicacion ON public.avance USING btree (fecha_publicacion DESC) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_avance` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `avance_alcance_definicion`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `codigo` | `character varying(40)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- PK `avance_alcance_definicion_pkey`: PRIMARY KEY (codigo)

### `campana_afirmacion`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `titulo` | `character varying(200)` | NO |  |
| `descripcion` | `text` | sí |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `actividades` | `ARRAY` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_campana_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `campana_afirmacion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `campana_afirmacion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `campana_afirmacion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `campana_afirmacion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `campana_afirmacion_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_campana_afirmacion_iglesia_fecha`: CREATE INDEX idx_campana_afirmacion_iglesia_fecha ON public.campana_afirmacion USING btree (iglesia_id, fecha_inicio DESC) WHERE (fecha_eliminacion IS NULL)

### `cargo`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(40)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `tipo` | `tipo_cargo_enum` | NO |  |
| `nivel` | `character varying(20)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `cargo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `cargo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `cargo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `cargo_pkey`: PRIMARY KEY (id)
- UNIQUE `cargo_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `cargo_codigo_key`: CREATE UNIQUE INDEX cargo_codigo_key ON public.cargo USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_cargo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_cargo_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_cargo_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_cargo_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `casa_de_paz`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `nombre` | `character varying(150)` | sí |  |
| `capacidad` | `smallint` | sí |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `meta_evangelismo` | `integer` | sí |  |
| `iglesia_membresia_id` | `uuid` | sí |  |
| `dia_reunion` | `smallint` | sí |  |
| `hora_reunion` | `time without time zone` | sí |  |
| `modalidad` | `modalidad_cdp_enum` | NO | `'PRESENCIAL'::modalidad_cdp_enum` |
| `motivo_eliminacion` | `text` | sí |  |

**Constraints / FK**

- CHECK `casa_de_paz_dia_reunion_check`: CHECK (((dia_reunion >= 0) AND (dia_reunion <= 6)))
- CHECK `chk_iglesia_membresia_distinta`: CHECK (((iglesia_membresia_id IS NULL) OR (iglesia_membresia_id <> iglesia_id)))
- CHECK `chk_meta_propia_positiva`: CHECK (((meta_evangelismo IS NULL) OR (meta_evangelismo > 0)))
- FK `casa_de_paz_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_iglesia_membresia_id_fkey`: FOREIGN KEY (iglesia_membresia_id) REFERENCES iglesia(id)
- PK `casa_de_paz_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_bloquear_meta_propia_bajo_asignada` BEFORE UPDATE → EXECUTE FUNCTION fn_bloquear_meta_propia_bajo_asignada()
- `trg_cdp_desactivacion_cierra_membresias` BEFORE UPDATE → EXECUTE FUNCTION fn_cdp_desactivacion_cierra_membresias()
- `trg_no_delete_casa_de_paz` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_iglesia_membresia` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_iglesia_membresia()

**Políticas RLS**

- **`pol_casa_de_paz_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (EXISTS ( SELECT 1
   FROM ((red_cargo rc
     JOIN cargo c ON ((c.id = rc.cargo_id)))
     JOIN red r ON ((r.id = rc.red_id)))
  WHERE ((rc.persona_id = fn_mi_persona_id()) AND ((c.codigo)::text = 'LIDER_RED'::text) AND (rc.fecha_fin IS NULL) AND (rc.fecha_eliminacion IS NULL) AND (r.iglesia_id = casa_de_paz.iglesia_id))))))`
- **`pol_casa_de_paz_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fn_puede_ver_cdp(id) AND ((fecha_eliminacion IS NULL) OR (fecha_eliminacion >= (now() - (((fn_criterio(iglesia_id, 'DIAS_RETENCION_CDP'::character varying))::text || ' days'::text))::interval))))`
- **`pol_casa_de_paz_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_lider_cdp(id) OR fn_es_rol_superior_de_cdp(id)))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_lider_cdp(id) OR fn_es_rol_superior_de_cdp(id)))`

### `casa_de_paz_asistencia`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `reporte_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `es_visita` | `boolean` | NO | `false` |
| `es_menor` | `boolean` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `confirmado_manualmente` | `boolean` | NO | `false` |

**Constraints / FK**

- FK `casa_de_paz_asistencia_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_asistencia_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_asistencia_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_asistencia_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_asistencia_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `casa_de_paz_asistencia_reporte_id_fkey`: FOREIGN KEY (reporte_id) REFERENCES casa_de_paz_reporte(id)
- PK `casa_de_paz_asistencia_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_asistencia_persona`: CREATE INDEX idx_asistencia_persona ON public.casa_de_paz_asistencia USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)
- `uq_asistencia_reporte_persona`: CREATE UNIQUE INDEX uq_asistencia_reporte_persona ON public.casa_de_paz_asistencia USING btree (reporte_id, persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_evaluar_estado` AFTER INSERT → EXECUTE FUNCTION fn_evaluar_estado_por_asistencia()
- `trg_no_delete_casa_de_paz_asistencia` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_asistencia` BEFORE INSERT → EXECUTE FUNCTION fn_validar_asistencia()
- `trg_validar_asistencia` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_asistencia()

**Políticas RLS**

- **`pol_casa_de_paz_asistencia_insert`** (`INSERT`, roles: {public})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_puede_reportar_cdp(( SELECT casa_de_paz_reporte.casa_de_paz_id
   FROM casa_de_paz_reporte
  WHERE (casa_de_paz_reporte.id = casa_de_paz_asistencia.reporte_id))) OR fn_puede_editar_reporte_cdp(reporte_id)))`
- **`pol_casa_de_paz_asistencia_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND fn_puede_ver_cdp(( SELECT r.casa_de_paz_id
   FROM casa_de_paz_reporte r
  WHERE (r.id = casa_de_paz_asistencia.reporte_id))))`
- **`pol_casa_de_paz_asistencia_update`** (`UPDATE`, roles: {public})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_puede_reportar_cdp(( SELECT casa_de_paz_reporte.casa_de_paz_id
   FROM casa_de_paz_reporte
  WHERE (casa_de_paz_reporte.id = casa_de_paz_asistencia.reporte_id))) OR fn_puede_editar_reporte_cdp(reporte_id)))`

### `casa_de_paz_cargo`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `cargo_id` | `uuid` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_cdp_cargo_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `casa_de_paz_cargo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_cargo_cargo_id_fkey`: FOREIGN KEY (cargo_id) REFERENCES cargo(id)
- FK `casa_de_paz_cargo_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_cargo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_cargo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_cargo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_cargo_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `casa_de_paz_cargo_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_casa_de_paz_cargo_cdp`: CREATE INDEX idx_casa_de_paz_cargo_cdp ON public.casa_de_paz_cargo USING btree (casa_de_paz_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))
- `idx_casa_de_paz_cargo_persona`: CREATE INDEX idx_casa_de_paz_cargo_persona ON public.casa_de_paz_cargo USING btree (persona_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_casa_de_paz_cargo_auditar_actor` BEFORE INSERT → EXECUTE FUNCTION private.fn_cargo_auditar_actor()
- `trg_casa_de_paz_cargo_auditar_actor` BEFORE UPDATE → EXECUTE FUNCTION private.fn_cargo_auditar_actor()
- `trg_gestionar_casa_paz_url` AFTER UPDATE → EXECUTE FUNCTION fn_gestionar_casa_paz_url()
- `trg_gestionar_casa_paz_url` AFTER INSERT → EXECUTE FUNCTION fn_gestionar_casa_paz_url()
- `trg_no_delete_casa_de_paz_cargo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_cdp_cargo` BEFORE INSERT → EXECUTE FUNCTION fn_validar_cdp_cargo()
- `trg_validar_cdp_cargo` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_cdp_cargo()

**Políticas RLS**

- **`pol_casa_de_paz_cargo_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_cdp(casa_de_paz_id) OR (EXISTS ( SELECT 1
   FROM casa_de_paz_red cdr
  WHERE ((cdr.casa_de_paz_id = casa_de_paz_cargo.casa_de_paz_id) AND (cdr.fecha_fin IS NULL) AND (cdr.fecha_eliminacion IS NULL) AND fn_es_lider_de_red(cdr.red_id))))))`
- **`pol_casa_de_paz_cargo_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND fn_puede_ver_cdp(casa_de_paz_id))`
- **`pol_casa_de_paz_cargo_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(fn_es_super_admin() OR ((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_cdp(casa_de_paz_id) OR (EXISTS ( SELECT 1
   FROM casa_de_paz_red cdr
  WHERE ((cdr.casa_de_paz_id = casa_de_paz_cargo.casa_de_paz_id) AND (cdr.fecha_fin IS NULL) AND (cdr.fecha_eliminacion IS NULL) AND fn_es_lider_de_red(cdr.red_id)))))))`
  - WITH CHECK: `(fn_es_super_admin() OR ((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_cdp(casa_de_paz_id) OR (EXISTS ( SELECT 1
   FROM casa_de_paz_red cdr
  WHERE ((cdr.casa_de_paz_id = casa_de_paz_cargo.casa_de_paz_id) AND (cdr.fecha_fin IS NULL) AND (cdr.fecha_eliminacion IS NULL) AND fn_es_lider_de_red(cdr.red_id)))))))`

### `casa_de_paz_horario_historial`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `casa_de_paz_id` | `uuid` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `dia_reunion` | `smallint` | sí |  |
| `hora_reunion` | `time without time zone` | sí |  |
| `fecha_cambio` | `timestamp with time zone` | NO | `now()` |
| `cambiado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `casa_de_paz_horario_historial_cambiado_por_fkey`: FOREIGN KEY (cambiado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_horario_historial_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_horario_historial_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `casa_de_paz_horario_historial_pkey`: PRIMARY KEY (id)

### `casa_de_paz_membresia`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `es_principal` | `boolean` | NO | `true` |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `asignado_por_envio_en` | `timestamp with time zone` | sí |  |
| `asignado_por_envio_persona_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_membresia_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `casa_de_paz_membresia_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_membresia_asignado_por_envio_persona_id_fkey`: FOREIGN KEY (asignado_por_envio_persona_id) REFERENCES persona(id)
- FK `casa_de_paz_membresia_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_membresia_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_membresia_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_membresia_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_membresia_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `casa_de_paz_membresia_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_casa_de_paz_membresia_cdp`: CREATE INDEX idx_casa_de_paz_membresia_cdp ON public.casa_de_paz_membresia USING btree (casa_de_paz_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))
- `uq_membresia_principal_vigente`: CREATE UNIQUE INDEX uq_membresia_principal_vigente ON public.casa_de_paz_membresia USING btree (persona_id) WHERE (es_principal AND (fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_casa_de_paz_membresia` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_casa_de_paz_membresia` BEFORE INSERT → EXECUTE FUNCTION fn_validar_casa_de_paz_membresia()
- `trg_validar_casa_de_paz_membresia` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_casa_de_paz_membresia()

**Políticas RLS**

- **`pol_casa_de_paz_membresia_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_cdp(casa_de_paz_id)))`
- **`pol_casa_de_paz_membresia_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND fn_puede_ver_cdp(casa_de_paz_id))`
- **`pol_casa_de_paz_membresia_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_cdp(casa_de_paz_id)))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_cdp(casa_de_paz_id)))`

### `casa_de_paz_red`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `red_id` | `uuid` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_cdp_red_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `casa_de_paz_red_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_red_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_red_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_red_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_red_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_red_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- PK `casa_de_paz_red_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `ex_cdp_red_periodos_no_superpuestos`: CREATE INDEX ex_cdp_red_periodos_no_superpuestos ON public.casa_de_paz_red USING gist (casa_de_paz_id, daterange(fecha_inicio, fecha_fin, '[)'::text)) WHERE (fecha_eliminacion IS NULL)
- `idx_cdp_red_vigente`: CREATE INDEX idx_cdp_red_vigente ON public.casa_de_paz_red USING btree (casa_de_paz_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))
- `uq_cdp_red_vigente`: CREATE UNIQUE INDEX uq_cdp_red_vigente ON public.casa_de_paz_red USING btree (casa_de_paz_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_casa_de_paz_red` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_casa_de_paz_red_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(red_id)))`
- **`pol_casa_de_paz_red_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (fn_puede_ver_red(red_id) OR fn_puede_ver_cdp(casa_de_paz_id)))`
- **`pol_casa_de_paz_red_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(red_id)))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(red_id)))`

### `casa_de_paz_reporte`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `fecha_reunion` | `date` | NO |  |
| `libro_id` | `uuid` | sí |  |
| `tema_id` | `uuid` | sí |  |
| `tema_especial_txt` | `character varying(200)` | sí |  |
| `disertador_id` | `uuid` | sí |  |
| `salio_evangelizar` | `boolean` | NO | `false` |
| `evangelizados_declarados` | `smallint` | sí |  |
| `testimonios` | `text` | sí |  |
| `comentarios` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `evento_megafiesta_id` | `uuid` | sí |  |
| `reunion_no_realizada` | `boolean` | NO | `false` |
| `motivo_no_realizada` | `text` | sí |  |

**Constraints / FK**

- CHECK `chk_reporte_evangelizados`: CHECK ((salio_evangelizar OR (COALESCE((evangelizados_declarados)::integer, 0) = 0)))
- CHECK `chk_reporte_evangelizados_no_negativo`: CHECK (((evangelizados_declarados IS NULL) OR (evangelizados_declarados >= 0)))
- CHECK `chk_reporte_fecha`: CHECK ((fecha_reunion <= CURRENT_DATE))
- CHECK `chk_reporte_motivo_no_realizada`: CHECK (((NOT reunion_no_realizada) OR (motivo_no_realizada IS NOT NULL)))
- FK `casa_de_paz_reporte_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_reporte_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_reporte_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_reporte_disertador_id_fkey`: FOREIGN KEY (disertador_id) REFERENCES persona(id)
- FK `casa_de_paz_reporte_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_reporte_evento_megafiesta_id_fkey`: FOREIGN KEY (evento_megafiesta_id) REFERENCES evento(id)
- FK `casa_de_paz_reporte_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_reporte_libro_id_fkey`: FOREIGN KEY (libro_id) REFERENCES cdp_libro(id)
- FK `casa_de_paz_reporte_tema_id_fkey`: FOREIGN KEY (tema_id) REFERENCES cdp_tema(id)
- PK `casa_de_paz_reporte_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_reporte_cdp_fecha`: CREATE INDEX idx_reporte_cdp_fecha ON public.casa_de_paz_reporte USING btree (casa_de_paz_id, fecha_reunion DESC) WHERE (fecha_eliminacion IS NULL)
- `uq_reporte_cdp_fecha`: CREATE UNIQUE INDEX uq_reporte_cdp_fecha ON public.casa_de_paz_reporte USING btree (casa_de_paz_id, fecha_reunion) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_historial_reporte_cdp` BEFORE UPDATE → EXECUTE FUNCTION fn_registrar_historial_reporte_cdp()
- `trg_no_delete_casa_de_paz_reporte` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_notificar_reporte_editado` AFTER UPDATE → EXECUTE FUNCTION fn_notificar_edicion_reporte_sublider()
- `trg_notificar_reporte_sublider` AFTER INSERT → EXECUTE FUNCTION fn_notificar_reporte_sublider()
- `trg_reporte_cascada_ingresos` AFTER UPDATE → EXECUTE FUNCTION fn_reporte_cascada_ingresos()
- `trg_sede_nuevo_reporte_trasladado` BEFORE INSERT → EXECUTE FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado()
- `trg_validar_campos_reporte` BEFORE INSERT → EXECUTE FUNCTION fn_validar_campos_reporte()
- `trg_validar_campos_reporte` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_campos_reporte()
- `trg_validar_reporte_megafiesta` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_reporte_megafiesta()
- `trg_validar_reporte_megafiesta` BEFORE INSERT → EXECUTE FUNCTION fn_validar_reporte_megafiesta()
- `trg_validar_tema_libro` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_tema_libro()
- `trg_validar_tema_libro` BEFORE INSERT → EXECUTE FUNCTION fn_validar_tema_libro()

**Políticas RLS**

- **`pol_casa_de_paz_reporte_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`
- **`pol_casa_de_paz_reporte_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND fn_puede_ver_cdp(casa_de_paz_id))`
- **`pol_casa_de_paz_reporte_update`** (`UPDATE`, roles: {public})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_editar_reporte_cdp(id))`

### `casa_de_paz_reporte_borrador`

RLS activo: sí (forzado: no) | políticas: 4

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `payload` | `jsonb` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | NO | `now()` |
| `actualizado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `casa_de_paz_reporte_borrador_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_reporte_borrador_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_reporte_borrador_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `casa_de_paz_reporte_borrador_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_reporte_borrador_cdp_fecha`: CREATE UNIQUE INDEX uq_reporte_borrador_cdp_fecha ON public.casa_de_paz_reporte_borrador USING btree (casa_de_paz_id, ((payload ->> 'fecha_reunion'::text)))

**Políticas RLS**

- **`pol_reporte_borrador_delete`** (`DELETE`, roles: {public})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`
- **`pol_reporte_borrador_insert`** (`INSERT`, roles: {public})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`
- **`pol_reporte_borrador_select`** (`SELECT`, roles: {public})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`
- **`pol_reporte_borrador_update`** (`UPDATE`, roles: {public})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`

### `casa_de_paz_reporte_historial`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `reporte_id` | `uuid` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `tipo` | `character varying(20)` | NO |  |
| `snapshot_anterior` | `jsonb` | NO |  |
| `modificado_por` | `uuid` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- CHECK `casa_de_paz_reporte_historial_tipo_check`: CHECK (((tipo)::text = ANY ((ARRAY['MODIFICADO'::character varying, 'ANULADO'::character varying])::text[])))
- FK `casa_de_paz_reporte_historial_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_reporte_historial_modificado_por_fkey`: FOREIGN KEY (modificado_por) REFERENCES auth.users(id)
- FK `casa_de_paz_reporte_historial_reporte_id_fkey`: FOREIGN KEY (reporte_id) REFERENCES casa_de_paz_reporte(id)
- PK `casa_de_paz_reporte_historial_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_casa_de_paz_reporte_historial` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_historial_compatibilidad`** (`ALL`, roles: {authenticated})
  - USING: `(NOT ( SELECT private.fn_cuenta_apoyo_sin_cargo() AS fn_cuenta_apoyo_sin_cargo))`
  - WITH CHECK: `(NOT ( SELECT private.fn_cuenta_apoyo_sin_cargo() AS fn_cuenta_apoyo_sin_cargo))`

### `casa_de_paz_reporte_testimonio`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `reporte_id` | `uuid` | NO |  |
| `categoria` | `text` | NO |  |
| `texto` | `text` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `persona_id` | `uuid` | sí |  |
| `nombre_persona` | `text` | sí |  |

**Constraints / FK**

- CHECK `casa_de_paz_reporte_testimonio_categoria_check`: CHECK ((categoria = ANY (ARRAY['FINANZAS'::text, 'SANIDAD'::text, 'RESTAURACION'::text])))
- FK `casa_de_paz_reporte_testimonio_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `casa_de_paz_reporte_testimonio_reporte_id_fkey`: FOREIGN KEY (reporte_id) REFERENCES casa_de_paz_reporte(id)
- PK `casa_de_paz_reporte_testimonio_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_cdp_reporte_testimonio_reporte`: CREATE INDEX idx_cdp_reporte_testimonio_reporte ON public.casa_de_paz_reporte_testimonio USING btree (reporte_id) WHERE (fecha_eliminacion IS NULL)

**Políticas RLS**

- **`pol_cdp_reporte_testimonio_insert`** (`INSERT`, roles: {public})
  - WITH CHECK: `fn_puede_editar_reporte_cdp(reporte_id)`
- **`pol_cdp_reporte_testimonio_select`** (`SELECT`, roles: {public})
  - USING: `((fecha_eliminacion IS NULL) AND (EXISTS ( SELECT 1
   FROM casa_de_paz_reporte r
  WHERE ((r.id = casa_de_paz_reporte_testimonio.reporte_id) AND fn_puede_ver_cdp(r.casa_de_paz_id)))))`
- **`pol_cdp_reporte_testimonio_update`** (`UPDATE`, roles: {public})
  - USING: `(EXISTS ( SELECT 1
   FROM casa_de_paz_reporte r
  WHERE ((r.id = casa_de_paz_reporte_testimonio.reporte_id) AND fn_puede_editar_reporte_cdp(r.id))))`

### `casa_de_paz_traslado`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `relacion_origen_id` | `uuid` | NO |  |
| `relacion_destino_id` | `uuid` | NO |  |
| `fecha_efectiva` | `date` | NO |  |
| `motivo` | `text` | NO |  |
| `solicitado_por` | `uuid` | NO |  |
| `registrado_en` | `timestamp with time zone` | NO | `now()` |
| `iglesia_origen_id` | `uuid` | NO |  |
| `iglesia_destino_id` | `uuid` | NO |  |
| `grupo_administrativo_id` | `uuid` | NO |  |

**Constraints / FK**

- CHECK `casa_de_paz_traslado_check`: CHECK ((relacion_origen_id <> relacion_destino_id))
- CHECK `casa_de_paz_traslado_motivo_check`: CHECK ((length(btrim(motivo)) > 0))
- FK `casa_de_paz_traslado_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_de_paz_traslado_grupo_administrativo_id_fkey`: FOREIGN KEY (grupo_administrativo_id) REFERENCES iglesia(id)
- FK `casa_de_paz_traslado_iglesia_destino_id_fkey`: FOREIGN KEY (iglesia_destino_id) REFERENCES iglesia(id)
- FK `casa_de_paz_traslado_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_de_paz_traslado_iglesia_origen_id_fkey`: FOREIGN KEY (iglesia_origen_id) REFERENCES iglesia(id)
- FK `casa_de_paz_traslado_relacion_destino_id_fkey`: FOREIGN KEY (relacion_destino_id) REFERENCES casa_de_paz_red(id)
- FK `casa_de_paz_traslado_relacion_origen_id_fkey`: FOREIGN KEY (relacion_origen_id) REFERENCES casa_de_paz_red(id)
- FK `casa_de_paz_traslado_solicitado_por_fkey`: FOREIGN KEY (solicitado_por) REFERENCES auth.users(id)
- PK `casa_de_paz_traslado_pkey`: PRIMARY KEY (id)
- UNIQUE `casa_de_paz_traslado_relacion_destino_id_key`: UNIQUE (relacion_destino_id)

**Índices parciales / únicos relevantes**

- `casa_de_paz_traslado_relacion_destino_id_key`: CREATE UNIQUE INDEX casa_de_paz_traslado_relacion_destino_id_key ON public.casa_de_paz_traslado USING btree (relacion_destino_id)

**Políticas RLS**

- **`pol_traslado_lectura_administrativa`** (`SELECT`, roles: {authenticated})
  - USING: `(fn_puede_administrar_sede_grupo(iglesia_origen_id) OR fn_puede_administrar_sede_grupo(iglesia_destino_id))`

### `casa_paz_url`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `casa_de_paz_cargo_id` | `uuid` | NO |  |
| `slug` | `character varying(160)` | NO |  |
| `estado` | `estado_url_enum` | NO | `'INACTIVO'::estado_url_enum` |
| `fecha_activacion` | `timestamp with time zone` | sí |  |
| `fecha_desactivacion` | `timestamp with time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `casa_paz_url_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `casa_paz_url_casa_de_paz_cargo_id_fkey`: FOREIGN KEY (casa_de_paz_cargo_id) REFERENCES casa_de_paz_cargo(id)
- FK `casa_paz_url_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `casa_paz_url_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `casa_paz_url_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `casa_paz_url_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `casa_paz_url_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `casa_paz_url_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_casa_paz_url_iglesia`: CREATE INDEX idx_casa_paz_url_iglesia ON public.casa_paz_url USING btree (iglesia_id) WHERE (fecha_eliminacion IS NULL)
- `uq_casa_paz_url_slug`: CREATE UNIQUE INDEX uq_casa_paz_url_slug ON public.casa_paz_url USING btree (slug) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_marcar_fechas_casa_paz_url` BEFORE UPDATE → EXECUTE FUNCTION fn_marcar_fechas_casa_paz_url()
- `trg_no_delete_casa_paz_url` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_casa_paz_url_select`** (`SELECT`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_casa_paz_url_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_operativo_en(iglesia_id)`
  - WITH CHECK: `fn_es_operativo_en(iglesia_id)`
- **`pol_casa_paz_url_update_afirmacion`** (`UPDATE`, roles: {public})
  - USING: `(fn_es_lider_afirmacion_en(iglesia_id) OR fn_es_pastor_en(iglesia_id))`
  - WITH CHECK: `(fn_es_lider_afirmacion_en(iglesia_id) OR fn_es_pastor_en(iglesia_id))`

### `cdp_libro`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `numero` | `smallint` | NO |  |
| `nombre` | `character varying(100)` | NO | `'52 Lecciones de Vida'::character varying` |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_libro_numero`: CHECK ((numero > 0))
- FK `cdp_libro_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `cdp_libro_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `cdp_libro_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `cdp_libro_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_cdp_libro_numero`: CREATE UNIQUE INDEX uq_cdp_libro_numero ON public.cdp_libro USING btree (numero) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_cdp_libro` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_cdp_libro_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_cdp_libro_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_cdp_libro_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `cdp_tema`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | sí |  |
| `libro_id` | `uuid` | NO |  |
| `numero` | `smallint` | sí |  |
| `nombre` | `character varying(200)` | NO |  |
| `es_especial` | `boolean` | NO | `false` |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_tema_numero`: CHECK (((es_especial AND (numero IS NULL)) OR ((NOT es_especial) AND ((numero >= 1) AND (numero <= 52)))))
- FK `cdp_tema_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `cdp_tema_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `cdp_tema_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `cdp_tema_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `cdp_tema_libro_id_fkey`: FOREIGN KEY (libro_id) REFERENCES cdp_libro(id)
- PK `cdp_tema_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_cdp_tema_global`: CREATE UNIQUE INDEX uq_cdp_tema_global ON public.cdp_tema USING btree (libro_id, numero) WHERE ((iglesia_id IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_cdp_tema` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_cdp_tema_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id)) OR ((iglesia_id IS NULL) AND fn_es_super_admin()))`
- **`pol_cdp_tema_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND ((iglesia_id IS NULL) OR (iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))))`
- **`pol_cdp_tema_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`

### `ciudad`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(60)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `ciudad_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `ciudad_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `ciudad_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `ciudad_pkey`: PRIMARY KEY (id)
- UNIQUE `ciudad_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `ciudad_codigo_key`: CREATE UNIQUE INDEX ciudad_codigo_key ON public.ciudad USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_ciudad` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_ciudad_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_ciudad_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_ciudad_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `cobertura`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `nombre` | `character varying(200)` | NO |  |
| `sede` | `character varying(100)` | sí |  |
| `cobertura_padre_id` | `uuid` | sí |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_cobertura_no_autopadre`: CHECK ((cobertura_padre_id IS DISTINCT FROM id))
- FK `cobertura_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `cobertura_cobertura_padre_id_fkey`: FOREIGN KEY (cobertura_padre_id) REFERENCES cobertura(id)
- FK `cobertura_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `cobertura_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `cobertura_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_cobertura` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_cobertura_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_cobertura_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_cobertura_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `colaborador_codigo`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `departamento_codigo` | `character varying` | NO | `'AFIRMACION'::character varying` |
| `codigo` | `character varying(8)` | NO |  |
| `duracion_minutos` | `integer` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `creado_por` | `uuid` | NO |  |
| `campana_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `colaborador_codigo_duracion_minutos_check`: CHECK ((duracion_minutos > 0))
- FK `colaborador_codigo_campana_id_fkey`: FOREIGN KEY (campana_id) REFERENCES campana_afirmacion(id)
- FK `colaborador_codigo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `colaborador_codigo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `colaborador_codigo_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_colaborador_codigo`: CREATE UNIQUE INDEX uq_colaborador_codigo ON public.colaborador_codigo USING btree (codigo)

### `colaborador_sesion`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `colaborador_codigo_id` | `uuid` | NO |  |
| `usuario_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | sí |  |
| `iglesia_id` | `uuid` | NO |  |
| `departamento_codigo` | `character varying` | NO |  |
| `fecha_inicio` | `timestamp with time zone` | NO | `now()` |
| `fecha_fin` | `timestamp with time zone` | NO |  |
| `estado` | `colaborador_estado_enum` | NO | `'ACTIVO'::colaborador_estado_enum` |
| `fecha_finalizado` | `timestamp with time zone` | sí |  |
| `finalizado_por` | `uuid` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `campana_id` | `uuid` | sí |  |

**Constraints / FK**

- FK `colaborador_sesion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `colaborador_sesion_campana_id_fkey`: FOREIGN KEY (campana_id) REFERENCES campana_afirmacion(id)
- FK `colaborador_sesion_colaborador_codigo_id_fkey`: FOREIGN KEY (colaborador_codigo_id) REFERENCES colaborador_codigo(id)
- FK `colaborador_sesion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `colaborador_sesion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `colaborador_sesion_finalizado_por_fkey`: FOREIGN KEY (finalizado_por) REFERENCES auth.users(id)
- FK `colaborador_sesion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `colaborador_sesion_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `colaborador_sesion_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `colaborador_sesion_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_colaborador_sesion_campana`: CREATE INDEX idx_colaborador_sesion_campana ON public.colaborador_sesion USING btree (campana_id) WHERE (campana_id IS NOT NULL)
- `uq_colaborador_sesion_vigente`: CREATE UNIQUE INDEX uq_colaborador_sesion_vigente ON public.colaborador_sesion USING btree (usuario_id, iglesia_id, departamento_codigo) WHERE (estado = ANY (ARRAY['ACTIVO'::colaborador_estado_enum, 'PAUSADO'::colaborador_estado_enum]))

**Triggers (sin auditoría)**

- `trg_no_delete_colaborador_sesion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `configuracion_definicion`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(60)` | NO |  |
| `nombre` | `character varying(150)` | NO |  |
| `descripcion` | `text` | NO |  |
| `tipo` | `tipo_configuracion_enum` | NO |  |
| `valor_defecto` | `text` | NO |  |
| `valor_min` | `numeric` | sí |  |
| `valor_max` | `numeric` | sí |  |
| `unidad` | `character varying(20)` | sí |  |
| `categoria` | `character varying(40)` | NO |  |
| `modulo` | `smallint` | NO | `1` |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `configuracion_definicion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `configuracion_definicion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `configuracion_definicion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `configuracion_definicion_pkey`: PRIMARY KEY (id)
- UNIQUE `configuracion_definicion_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `configuracion_definicion_codigo_key`: CREATE UNIQUE INDEX configuracion_definicion_codigo_key ON public.configuracion_definicion USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_configuracion_definicion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_configuracion_definicion_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_configuracion_definicion_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_configuracion_definicion_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `configuracion_valor`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `definicion_id` | `uuid` | NO |  |
| `valor` | `text` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `configuracion_valor_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `configuracion_valor_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `configuracion_valor_definicion_id_fkey`: FOREIGN KEY (definicion_id) REFERENCES configuracion_definicion(id)
- FK `configuracion_valor_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `configuracion_valor_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `configuracion_valor_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_configuracion_valor`: CREATE UNIQUE INDEX uq_configuracion_valor ON public.configuracion_valor USING btree (iglesia_id, definicion_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_configuracion_valor` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_configuracion` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_configuracion()
- `trg_validar_configuracion` BEFORE INSERT → EXECUTE FUNCTION fn_validar_configuracion()

**Políticas RLS**

- **`pol_configuracion_valor_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_configuracion_valor_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_configuracion_valor_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `departamento`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `codigo` | `character varying(20)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `color_nombre` | `text` | NO |  |
| `color` | `text` | NO |  |

**Constraints / FK**

- CHECK `chk_departamento_color`: CHECK ((color ~ '^#[0-9A-Fa-f]{6}$'::text))
- CHECK `chk_departamento_color_nombre`: CHECK ((btrim(color_nombre) <> ''::text))
- FK `departamento_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `departamento_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `departamento_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `departamento_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `departamento_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_departamento` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_departamento_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
- **`pol_departamento_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_operativo_en_o_par_satelite(iglesia_id)) AND (fecha_eliminacion IS NULL))`
- **`pol_departamento_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`

### `departamento_cargo`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `departamento_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `cargo_id` | `uuid` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_departamento_cargo_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `departamento_cargo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `departamento_cargo_cargo_id_fkey`: FOREIGN KEY (cargo_id) REFERENCES cargo(id)
- FK `departamento_cargo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `departamento_cargo_departamento_id_fkey`: FOREIGN KEY (departamento_id) REFERENCES departamento(id)
- FK `departamento_cargo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `departamento_cargo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `departamento_cargo_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `departamento_cargo_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_departamento_cargo_iglesia`: CREATE INDEX idx_departamento_cargo_iglesia ON public.departamento_cargo USING btree (iglesia_id) WHERE (fecha_eliminacion IS NULL)
- `idx_departamento_cargo_persona`: CREATE INDEX idx_departamento_cargo_persona ON public.departamento_cargo USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)
- `uq_departamento_cargo_lider_vigente`: CREATE UNIQUE INDEX uq_departamento_cargo_lider_vigente ON public.departamento_cargo USING btree (departamento_id, cargo_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_departamento_cargo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_departamento_cargo` BEFORE INSERT → EXECUTE FUNCTION fn_validar_departamento_cargo()
- `trg_validar_departamento_cargo` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_departamento_cargo()

**Políticas RLS**

- **`pol_departamento_cargo_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `direccion`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `ciudad` | `character varying(100)` | sí |  |
| `zona` | `character varying(100)` | sí |  |
| `anillo` | `character varying(20)` | sí |  |
| `calle` | `character varying(150)` | sí |  |
| `numero` | `character varying(20)` | sí |  |
| `referencia` | `text` | sí |  |
| `url_gps` | `text` | sí |  |
| `observaciones` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `ciudad_id` | `uuid` | sí |  |

**Constraints / FK**

- FK `direccion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `direccion_ciudad_id_fkey`: FOREIGN KEY (ciudad_id) REFERENCES ciudad(id)
- FK `direccion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `direccion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `direccion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `direccion_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_direccion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_direccion_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying))`
- **`pol_direccion_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying)) AND (fecha_eliminacion IS NULL))`
- **`pol_direccion_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `direccion_asignacion`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `direccion_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | sí |  |
| `iglesia_ref_id` | `uuid` | sí |  |
| `es_principal` | `boolean` | NO | `false` |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `casa_de_paz_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_direccion_una_sola_entidad`: CHECK ((((((persona_id IS NOT NULL))::integer + ((iglesia_ref_id IS NOT NULL))::integer) + ((casa_de_paz_id IS NOT NULL))::integer) = 1))
- FK `direccion_asignacion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `direccion_asignacion_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `direccion_asignacion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `direccion_asignacion_direccion_id_fkey`: FOREIGN KEY (direccion_id) REFERENCES direccion(id)
- FK `direccion_asignacion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `direccion_asignacion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `direccion_asignacion_iglesia_ref_id_fkey`: FOREIGN KEY (iglesia_ref_id) REFERENCES iglesia(id)
- FK `direccion_asignacion_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `direccion_asignacion_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_direccion_cdp_vigente`: CREATE UNIQUE INDEX uq_direccion_cdp_vigente ON public.direccion_asignacion USING btree (casa_de_paz_id) WHERE (activo AND (casa_de_paz_id IS NOT NULL) AND (fecha_eliminacion IS NULL))
- `uq_direccion_principal_persona`: CREATE UNIQUE INDEX uq_direccion_principal_persona ON public.direccion_asignacion USING btree (persona_id) WHERE (es_principal AND activo AND (persona_id IS NOT NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_direccion_asignacion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_direccion_asignacion_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying))`
- **`pol_direccion_asignacion_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying)) AND (fecha_eliminacion IS NULL) AND ((persona_id IS NULL) OR fn_puede_ver_confidencial(persona_id)))`
- **`pol_direccion_asignacion_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `estado`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `sigla` | `character varying(10)` | NO |  |
| `nombre` | `character varying(50)` | NO |  |
| `descripcion` | `text` | sí |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `estado_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `estado_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `estado_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `estado_pkey`: PRIMARY KEY (id)
- UNIQUE `estado_sigla_key`: UNIQUE (sigla)

**Índices parciales / únicos relevantes**

- `estado_sigla_key`: CREATE UNIQUE INDEX estado_sigla_key ON public.estado USING btree (sigla)

**Triggers (sin auditoría)**

- `trg_no_delete_estado` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_estado_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_estado_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_estado_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `estructura_nodo_posicion`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `bigint` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `nodo_clave` | `text` | NO |  |
| `tipo_nodo` | `text` | NO |  |
| `entidad_id` | `uuid` | sí |  |
| `posicion_x` | `integer` | NO |  |
| `posicion_y` | `integer` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_estructura_nodo_clave`: CHECK ((nodo_clave ~ '^[a-z0-9:_-]+$'::text))
- CHECK `chk_estructura_nodo_cuadricula`: CHECK (((mod(posicion_x, 16) = 0) AND (mod(posicion_y, 16) = 0)))
- CHECK `chk_estructura_nodo_tipo`: CHECK ((tipo_nodo = ANY (ARRAY['PASTOR_SLOT'::text, 'SUPERVISOR_SLOT'::text, 'GRUPO_DEPARTAMENTOS'::text, 'DEPARTAMENTO'::text, 'GRUPO_REDES'::text, 'RED'::text, 'CASA_DE_PAZ'::text])))
- FK `estructura_nodo_posicion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `estructura_nodo_posicion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `estructura_nodo_posicion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `estructura_nodo_posicion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `estructura_nodo_posicion_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_estructura_nodo_actualizado_por`: CREATE INDEX idx_estructura_nodo_actualizado_por ON public.estructura_nodo_posicion USING btree (actualizado_por) WHERE (actualizado_por IS NOT NULL)
- `idx_estructura_nodo_creado_por`: CREATE INDEX idx_estructura_nodo_creado_por ON public.estructura_nodo_posicion USING btree (creado_por) WHERE (creado_por IS NOT NULL)
- `idx_estructura_nodo_eliminado_por`: CREATE INDEX idx_estructura_nodo_eliminado_por ON public.estructura_nodo_posicion USING btree (eliminado_por) WHERE (eliminado_por IS NOT NULL)
- `idx_estructura_nodo_posicion_entidad`: CREATE INDEX idx_estructura_nodo_posicion_entidad ON public.estructura_nodo_posicion USING btree (entidad_id) WHERE (entidad_id IS NOT NULL)
- `uq_estructura_nodo_clave_vigente`: CREATE UNIQUE INDEX uq_estructura_nodo_clave_vigente ON public.estructura_nodo_posicion USING btree (iglesia_id, nodo_clave) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_estructura_nodo_posicion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_estructura_nodo_posicion_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (( SELECT fn_es_super_admin() AS fn_es_super_admin) OR ( SELECT fn_es_operativo_en(estructura_nodo_posicion.iglesia_id) AS fn_es_operativo_en) OR (EXISTS ( SELECT 1
   FROM iglesia i
  WHERE ((i.id = estructura_nodo_posicion.iglesia_id) AND (i.tipo = 'SATELITE'::iglesia_tipo_enum) AND (i.fecha_eliminacion IS NULL) AND (i.iglesia_padre_id IS NOT NULL) AND fn_es_operativo_en(i.iglesia_padre_id))))))`

### `estructura_organigrama`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `iglesia_id` | `uuid` | NO |  |
| `otp_requerido` | `boolean` | NO | `false` |
| `version` | `bigint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `estructura_organigrama_version_check`: CHECK ((version >= 0))
- FK `estructura_organigrama_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `estructura_organigrama_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `estructura_organigrama_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `estructura_organigrama_pkey`: PRIMARY KEY (iglesia_id)

**Índices parciales / únicos relevantes**

- `idx_estructura_organigrama_actualizado_por`: CREATE INDEX idx_estructura_organigrama_actualizado_por ON public.estructura_organigrama USING btree (actualizado_por) WHERE (actualizado_por IS NOT NULL)
- `idx_estructura_organigrama_creado_por`: CREATE INDEX idx_estructura_organigrama_creado_por ON public.estructura_organigrama USING btree (creado_por) WHERE (creado_por IS NOT NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_estructura_organigrama` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_estructura_organigrama_select`** (`SELECT`, roles: {authenticated})
  - USING: `(( SELECT fn_es_super_admin() AS fn_es_super_admin) OR ( SELECT fn_es_operativo_en(estructura_organigrama.iglesia_id) AS fn_es_operativo_en) OR (EXISTS ( SELECT 1
   FROM iglesia i
  WHERE ((i.id = estructura_organigrama.iglesia_id) AND (i.tipo = 'SATELITE'::iglesia_tipo_enum) AND (i.fecha_eliminacion IS NULL) AND (i.iglesia_padre_id IS NOT NULL) AND fn_es_operativo_en(i.iglesia_padre_id)))))`

### `estructura_otp_auditoria`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `bigint` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `usuario_id` | `uuid` | NO |  |
| `valor_anterior` | `boolean` | NO |  |
| `valor_nuevo` | `boolean` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- CHECK `chk_estructura_otp_cambio`: CHECK ((valor_anterior IS DISTINCT FROM valor_nuevo))
- FK `estructura_otp_auditoria_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `estructura_otp_auditoria_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `estructura_otp_auditoria_pkey`: PRIMARY KEY (id)

**Políticas RLS**

- **`pol_estructura_otp_auditoria_select`** (`SELECT`, roles: {authenticated})
  - USING: `(( SELECT fn_es_super_admin() AS fn_es_super_admin) OR ( SELECT fn_es_operativo_en(estructura_otp_auditoria.iglesia_id) AS fn_es_operativo_en) OR (EXISTS ( SELECT 1
   FROM iglesia i
  WHERE ((i.id = estructura_otp_auditoria.iglesia_id) AND (i.tipo = 'SATELITE'::iglesia_tipo_enum) AND (i.fecha_eliminacion IS NULL) AND (i.iglesia_padre_id IS NOT NULL) AND fn_es_operativo_en(i.iglesia_padre_id)))))`

### `evangelismo`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | sí |  |
| `escala` | `escala_evangelismo_enum` | NO | `'CASA_DE_PAZ'::escala_evangelismo_enum` |
| `fecha` | `date` | NO |  |
| `domicilio` | `text` | sí |  |
| `evangelizado_por_id` | `uuid` | sí |  |
| `observaciones` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `tipo_evangelismo_id` | `uuid` | sí |  |
| `es_reconciliacion` | `boolean` | NO | `false` |

**Constraints / FK**

- CHECK `chk_evangelismo_escala_cdp`: CHECK (((escala <> 'CASA_DE_PAZ'::escala_evangelismo_enum) OR (casa_de_paz_id IS NOT NULL)))
- CHECK `chk_evangelismo_fecha`: CHECK ((fecha <= CURRENT_DATE))
- CHECK `chk_evangelismo_solo_cdp_modulo1`: CHECK ((escala = 'CASA_DE_PAZ'::escala_evangelismo_enum))
- FK `evangelismo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `evangelismo_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `evangelismo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `evangelismo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `evangelismo_evangelizado_por_id_fkey`: FOREIGN KEY (evangelizado_por_id) REFERENCES persona(id)
- FK `evangelismo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `evangelismo_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `evangelismo_tipo_evangelismo_id_fkey`: FOREIGN KEY (tipo_evangelismo_id) REFERENCES tipo_evangelismo(id)
- PK `evangelismo_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_evangelismo_cdp_fecha`: CREATE INDEX idx_evangelismo_cdp_fecha ON public.evangelismo USING btree (casa_de_paz_id, fecha) WHERE (fecha_eliminacion IS NULL)
- `uq_evangelismo_persona_cdp_fecha`: CREATE UNIQUE INDEX uq_evangelismo_persona_cdp_fecha ON public.evangelismo USING btree (persona_id, casa_de_paz_id, fecha) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_evangelismo_crear_persona` AFTER INSERT → EXECUTE FUNCTION fn_evangelismo_crear_persona()
- `trg_no_delete_evangelismo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_evangelismo_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`
- **`pol_evangelismo_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND fn_puede_ver_cdp(casa_de_paz_id))`
- **`pol_evangelismo_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`

### `evangelismo_red`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `red_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `fecha` | `date` | NO |  |
| `domicilio` | `text` | sí |  |
| `evangelizado_por_id` | `uuid` | sí |  |
| `observaciones` | `text` | sí |  |
| `tipo_evangelismo_id` | `uuid` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_evangelismo_red_fecha`: CHECK ((fecha <= CURRENT_DATE))
- FK `evangelismo_red_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `evangelismo_red_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `evangelismo_red_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `evangelismo_red_evangelizado_por_id_fkey`: FOREIGN KEY (evangelizado_por_id) REFERENCES persona(id)
- FK `evangelismo_red_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `evangelismo_red_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `evangelismo_red_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- FK `evangelismo_red_tipo_evangelismo_id_fkey`: FOREIGN KEY (tipo_evangelismo_id) REFERENCES tipo_evangelismo(id)
- PK `evangelismo_red_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_evangelismo_red_red_fecha`: CREATE INDEX idx_evangelismo_red_red_fecha ON public.evangelismo_red USING btree (red_id, fecha) WHERE (fecha_eliminacion IS NULL)
- `uq_evangelismo_red_persona_red_fecha`: CREATE UNIQUE INDEX uq_evangelismo_red_persona_red_fecha ON public.evangelismo_red USING btree (persona_id, red_id, fecha) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_evangelismo_red` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_evangelismo_red_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_lider_de_red(red_id))`
- **`pol_evangelismo_red_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_evangelismo_red_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_lider_de_red(red_id))`

### `evangelismo_seguimiento`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `evangelismo_id` | `uuid` | NO |  |
| `fecha_hora` | `timestamp with time zone` | NO | `now()` |
| `medio` | `evangelismo_seguimiento_medio_enum` | NO |  |
| `notas` | `text` | sí |  |
| `registrado_por` | `uuid` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `creado_por` | `uuid` | sí |  |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `evangelismo_seguimiento_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `evangelismo_seguimiento_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `evangelismo_seguimiento_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `evangelismo_seguimiento_evangelismo_id_fkey`: FOREIGN KEY (evangelismo_id) REFERENCES evangelismo(id)
- FK `evangelismo_seguimiento_registrado_por_fkey`: FOREIGN KEY (registrado_por) REFERENCES persona(id)
- PK `evangelismo_seguimiento_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `ix_evangelismo_seguimiento_evangelismo`: CREATE INDEX ix_evangelismo_seguimiento_evangelismo ON public.evangelismo_seguimiento USING btree (evangelismo_id, fecha_hora DESC) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_evangelismo_seguimiento` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `evangelismo_testimonio`

RLS activo: sí (forzado: no) | políticas: 2

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `evangelismo_id` | `uuid` | NO |  |
| `texto` | `text` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_evangelismo_testimonio_texto`: CHECK ((btrim(texto) <> ''::text))
- FK `evangelismo_testimonio_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `evangelismo_testimonio_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `evangelismo_testimonio_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `evangelismo_testimonio_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `evangelismo_testimonio_evangelismo_id_fkey`: FOREIGN KEY (evangelismo_id) REFERENCES evangelismo(id)
- FK `evangelismo_testimonio_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `evangelismo_testimonio_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_evangelismo_testimonio_cdp`: CREATE INDEX idx_evangelismo_testimonio_cdp ON public.evangelismo_testimonio USING btree (casa_de_paz_id) WHERE (fecha_eliminacion IS NULL)
- `idx_evangelismo_testimonio_evangelismo`: CREATE INDEX idx_evangelismo_testimonio_evangelismo ON public.evangelismo_testimonio USING btree (evangelismo_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_evangelismo_testimonio` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_evangelismo_testimonio_elite` BEFORE INSERT → EXECUTE FUNCTION fn_validar_evangelismo_testimonio_elite()

**Políticas RLS**

- **`pol_evangelismo_testimonio_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_puede_reportar_cdp(casa_de_paz_id))`
- **`pol_evangelismo_testimonio_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `evento`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | sí |  |
| `red_id` | `uuid` | sí |  |
| `tipo_evento_id` | `uuid` | NO |  |
| `titulo` | `character varying(200)` | NO |  |
| `descripcion` | `text` | sí |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `hora_inicio` | `time without time zone` | sí |  |
| `hora_fin` | `time without time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `es_afirmacion` | `boolean` | NO | `false` |
| `afirmacion_actividades` | `ARRAY` | sí |  |

**Constraints / FK**

- CHECK `chk_evento_ambito`: CHECK (((((casa_de_paz_id IS NOT NULL))::integer + ((red_id IS NOT NULL))::integer) <= 1))
- CHECK `chk_evento_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- CHECK `chk_evento_horas`: CHECK (((hora_fin IS NULL) OR (hora_inicio IS NULL) OR (fecha_fin IS DISTINCT FROM fecha_inicio) OR (hora_fin >= hora_inicio)))
- FK `evento_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `evento_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `evento_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `evento_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `evento_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `evento_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- FK `evento_tipo_evento_id_fkey`: FOREIGN KEY (tipo_evento_id) REFERENCES tipo_evento(id)
- PK `evento_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_evento_cdp_fecha`: CREATE INDEX idx_evento_cdp_fecha ON public.evento USING btree (casa_de_paz_id, fecha_inicio) WHERE (fecha_eliminacion IS NULL)
- `idx_evento_iglesia_fecha`: CREATE INDEX idx_evento_iglesia_fecha ON public.evento USING btree (iglesia_id, fecha_inicio) WHERE ((casa_de_paz_id IS NULL) AND (red_id IS NULL) AND (fecha_eliminacion IS NULL))
- `idx_evento_red_fecha`: CREATE INDEX idx_evento_red_fecha ON public.evento USING btree (red_id, fecha_inicio) WHERE (fecha_eliminacion IS NULL)
- `uq_evento_megafiesta_red_fecha`: CREATE UNIQUE INDEX uq_evento_megafiesta_red_fecha ON public.evento USING btree (red_id, fecha_inicio) WHERE ((tipo_evento_id = '58640324-aa09-4fb2-b581-ddf634c57c12'::uuid) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_evento` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_evento_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_operativo_en_o_padre_de(iglesia_id)) AND (((casa_de_paz_id IS NOT NULL) AND fn_puede_crear_evento(casa_de_paz_id, tipo_evento_id)) OR ((red_id IS NOT NULL) AND fn_es_lider_de_red(red_id)) OR ((casa_de_paz_id IS NULL) AND (red_id IS NULL) AND fn_es_operativo_en_o_padre_de(iglesia_id))))`
- **`pol_evento_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (fn_es_operativo_en_o_padre_de(iglesia_id) OR ((casa_de_paz_id IS NOT NULL) AND fn_puede_ver_cdp(casa_de_paz_id)) OR ((red_id IS NOT NULL) AND fn_puede_ver_red(red_id)) OR ((casa_de_paz_id IS NULL) AND (red_id IS NULL) AND (iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`
- **`pol_evento_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_operativo_en_o_padre_de(iglesia_id)) AND (((casa_de_paz_id IS NOT NULL) AND fn_puede_crear_evento(casa_de_paz_id, tipo_evento_id)) OR ((red_id IS NOT NULL) AND fn_es_lider_de_red(red_id)) OR ((casa_de_paz_id IS NULL) AND (red_id IS NULL) AND fn_es_operativo_en_o_padre_de(iglesia_id))))`

### `evento_megafiesta_detalle`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `evento_id` | `uuid` | NO |  |
| `libro_id` | `uuid` | sí |  |
| `tema_id` | `uuid` | sí |  |
| `tema_especial_txt` | `character varying(200)` | sí |  |
| `total_ofrendas` | `numeric` | sí |  |
| `moneda_id` | `uuid` | sí |  |
| `testimonios` | `text` | sí |  |
| `fecha_actualizacion` | `timestamp with time zone` | NO | `now()` |
| `actualizado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `evento_megafiesta_detalle_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `evento_megafiesta_detalle_evento_id_fkey`: FOREIGN KEY (evento_id) REFERENCES evento(id) ON DELETE CASCADE
- FK `evento_megafiesta_detalle_libro_id_fkey`: FOREIGN KEY (libro_id) REFERENCES cdp_libro(id)
- FK `evento_megafiesta_detalle_moneda_id_fkey`: FOREIGN KEY (moneda_id) REFERENCES moneda(id)
- FK `evento_megafiesta_detalle_tema_id_fkey`: FOREIGN KEY (tema_id) REFERENCES cdp_tema(id)
- PK `evento_megafiesta_detalle_pkey`: PRIMARY KEY (evento_id)

**Políticas RLS**

- **`pol_evento_megafiesta_detalle_insert`** (`INSERT`, roles: {public})
  - WITH CHECK: `(EXISTS ( SELECT 1
   FROM evento e
  WHERE ((e.id = evento_megafiesta_detalle.evento_id) AND (fn_es_lider_de_red(e.red_id) OR fn_es_operativo_en_o_padre_de(e.iglesia_id)))))`
- **`pol_evento_megafiesta_detalle_select`** (`SELECT`, roles: {public})
  - USING: `(EXISTS ( SELECT 1
   FROM evento e
  WHERE ((e.id = evento_megafiesta_detalle.evento_id) AND (fn_puede_ver_red(e.red_id) OR fn_es_operativo_en_o_padre_de(e.iglesia_id)))))`
- **`pol_evento_megafiesta_detalle_update`** (`UPDATE`, roles: {public})
  - USING: `(EXISTS ( SELECT 1
   FROM evento e
  WHERE ((e.id = evento_megafiesta_detalle.evento_id) AND (fn_es_lider_de_red(e.red_id) OR fn_es_operativo_en_o_padre_de(e.iglesia_id)))))`

### `familia`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `familiar_id` | `uuid` | NO |  |
| `tipo_relacion_id` | `uuid` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_familia_no_autorelacion`: CHECK ((persona_id <> familiar_id))
- FK `familia_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `familia_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `familia_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `familia_familiar_id_fkey`: FOREIGN KEY (familiar_id) REFERENCES persona(id)
- FK `familia_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `familia_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `familia_tipo_relacion_id_fkey`: FOREIGN KEY (tipo_relacion_id) REFERENCES tipo_relacion(id)
- PK `familia_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_familia_par`: CREATE UNIQUE INDEX uq_familia_par ON public.familia USING btree (persona_id, familiar_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_familia_simetria` AFTER INSERT → EXECUTE FUNCTION fn_familia_simetria()
- `trg_familia_simetria` AFTER UPDATE → EXECUTE FUNCTION fn_familia_simetria()
- `trg_no_delete_familia` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_familia_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_familia_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_familia_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `familia_override`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `tipo` | `familia_override_tipo_enum` | NO |  |
| `persona_referencia_id` | `uuid` | sí |  |
| `motivo` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_familia_override_referencia`: CHECK ((((tipo = 'EXCLUIR'::familia_override_tipo_enum) AND (persona_referencia_id IS NULL)) OR ((tipo = 'INCLUIR_CON'::familia_override_tipo_enum) AND (persona_referencia_id IS NOT NULL) AND (persona_referencia_id <> persona_id))))
- FK `familia_override_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `familia_override_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `familia_override_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `familia_override_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `familia_override_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `familia_override_persona_referencia_id_fkey`: FOREIGN KEY (persona_referencia_id) REFERENCES persona(id)
- PK `familia_override_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_familia_override_persona`: CREATE UNIQUE INDEX uq_familia_override_persona ON public.familia_override USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_familia_override` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_familia_override_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_familia_override_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_familia_override_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `finanzas_ingreso`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `tipo_ingreso_id` | `uuid` | NO |  |
| `reporte_id` | `uuid` | sí |  |
| `casa_de_paz_id` | `uuid` | sí |  |
| `persona_id` | `uuid` | sí |  |
| `monto` | `numeric` | NO |  |
| `moneda_id` | `uuid` | NO |  |
| `fecha` | `date` | NO |  |
| `observaciones` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_ingreso_fecha`: CHECK ((fecha <= CURRENT_DATE))
- CHECK `chk_ingreso_monto`: CHECK ((monto > (0)::numeric))
- FK `finanzas_ingreso_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `finanzas_ingreso_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `finanzas_ingreso_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `finanzas_ingreso_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `finanzas_ingreso_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `finanzas_ingreso_moneda_id_fkey`: FOREIGN KEY (moneda_id) REFERENCES moneda(id)
- FK `finanzas_ingreso_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `finanzas_ingreso_reporte_id_fkey`: FOREIGN KEY (reporte_id) REFERENCES casa_de_paz_reporte(id)
- FK `finanzas_ingreso_tipo_ingreso_id_fkey`: FOREIGN KEY (tipo_ingreso_id) REFERENCES finanzas_tipo_ingreso(id)
- PK `finanzas_ingreso_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_ingreso_cdp_fecha`: CREATE INDEX idx_ingreso_cdp_fecha ON public.finanzas_ingreso USING btree (casa_de_paz_id, fecha) WHERE (fecha_eliminacion IS NULL)
- `idx_ingreso_reporte`: CREATE INDEX idx_ingreso_reporte ON public.finanzas_ingreso USING btree (reporte_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_ingreso_moneda_defecto` BEFORE INSERT → EXECUTE FUNCTION fn_ingreso_moneda_defecto()
- `trg_no_delete_finanzas_ingreso` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_moneda_activa` BEFORE INSERT → EXECUTE FUNCTION fn_validar_moneda_activa_iglesia()
- `trg_validar_moneda_activa` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_moneda_activa_iglesia()

**Políticas RLS**

- **`pol_ingreso_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND ((casa_de_paz_id IS NULL) OR fn_puede_reportar_cdp(casa_de_paz_id)))`
- **`pol_ingreso_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL) AND ((casa_de_paz_id IS NULL) OR fn_puede_ver_ingresos_cdp(casa_de_paz_id)))`
- **`pol_ingreso_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND ((casa_de_paz_id IS NULL) OR fn_puede_reportar_cdp(casa_de_paz_id)))`

### `finanzas_tipo_ingreso`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | sí |  |
| `codigo` | `character varying(30)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `finanzas_tipo_ingreso_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `finanzas_tipo_ingreso_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `finanzas_tipo_ingreso_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `finanzas_tipo_ingreso_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `finanzas_tipo_ingreso_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_tipo_ingreso_codigo`: CREATE UNIQUE INDEX uq_tipo_ingreso_codigo ON public.finanzas_tipo_ingreso USING btree (COALESCE(iglesia_id, '00000000-0000-0000-0000-000000000000'::uuid), codigo) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_finanzas_tipo_ingreso` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_finanzas_tipo_ingreso_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id)) OR ((iglesia_id IS NULL) AND fn_es_super_admin()))`
- **`pol_finanzas_tipo_ingreso_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND ((iglesia_id IS NULL) OR (iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))))`
- **`pol_finanzas_tipo_ingreso_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`

### `fusion_casa_de_paz`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_origen_id` | `uuid` | NO |  |
| `casa_de_paz_destino_id` | `uuid` | NO |  |
| `fecha_fusion` | `timestamp with time zone` | NO | `now()` |
| `motivo` | `text` | NO |  |
| `deshecha_en` | `timestamp with time zone` | sí |  |
| `deshecha_motivo` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_fusion_cdp_distintas`: CHECK ((casa_de_paz_origen_id <> casa_de_paz_destino_id))
- CHECK `chk_fusion_cdp_motivo`: CHECK ((btrim(motivo) <> ''::text))
- FK `fusion_casa_de_paz_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `fusion_casa_de_paz_casa_de_paz_destino_id_fkey`: FOREIGN KEY (casa_de_paz_destino_id) REFERENCES casa_de_paz(id)
- FK `fusion_casa_de_paz_casa_de_paz_origen_id_fkey`: FOREIGN KEY (casa_de_paz_origen_id) REFERENCES casa_de_paz(id)
- FK `fusion_casa_de_paz_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `fusion_casa_de_paz_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `fusion_casa_de_paz_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `fusion_casa_de_paz_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_fusion_casa_de_paz` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_fusion_cdp_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `fusion_red`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `red_origen_id` | `uuid` | NO |  |
| `red_destino_id` | `uuid` | NO |  |
| `fecha_fusion` | `timestamp with time zone` | NO | `now()` |
| `motivo` | `text` | NO |  |
| `deshecha_en` | `timestamp with time zone` | sí |  |
| `deshecha_motivo` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_fusion_red_distintas`: CHECK ((red_origen_id <> red_destino_id))
- CHECK `chk_fusion_red_motivo`: CHECK ((btrim(motivo) <> ''::text))
- FK `fusion_red_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `fusion_red_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `fusion_red_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `fusion_red_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `fusion_red_red_destino_id_fkey`: FOREIGN KEY (red_destino_id) REFERENCES red(id)
- FK `fusion_red_red_origen_id_fkey`: FOREIGN KEY (red_origen_id) REFERENCES red(id)
- PK `fusion_red_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_fusion_red` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_fusion_red_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `iglesia`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `prefijo` | `character varying(100)` | NO | `'Centro de Vida'::character varying` |
| `sufijo` | `character varying(100)` | NO |  |
| `nombre` | `character varying(200)` | sí |  |
| `ciudad` | `character varying(100)` | NO |  |
| `correo` | `character varying(150)` | sí |  |
| `iglesia_padre_id` | `uuid` | sí |  |
| `cobertura_id` | `uuid` | NO |  |
| `moneda_defecto_id` | `uuid` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `pastor_id` | `uuid` | sí |  |
| `supervisor_id` | `uuid` | sí |  |
| `tipo` | `iglesia_tipo_enum` | NO | `'HIJA'::iglesia_tipo_enum` |

**Constraints / FK**

- CHECK `chk_iglesia_no_autopadre`: CHECK ((iglesia_padre_id IS DISTINCT FROM id))
- FK `iglesia_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `iglesia_cobertura_id_fkey`: FOREIGN KEY (cobertura_id) REFERENCES cobertura(id)
- FK `iglesia_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `iglesia_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `iglesia_iglesia_padre_id_fkey`: FOREIGN KEY (iglesia_padre_id) REFERENCES iglesia(id)
- FK `iglesia_moneda_defecto_id_fkey`: FOREIGN KEY (moneda_defecto_id) REFERENCES moneda(id)
- FK `iglesia_pastor_id_fkey`: FOREIGN KEY (pastor_id) REFERENCES persona(id)
- FK `iglesia_supervisor_id_fkey`: FOREIGN KEY (supervisor_id) REFERENCES persona(id)
- PK `iglesia_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_iglesia_sin_ciclo` BEFORE UPDATE → EXECUTE FUNCTION fn_iglesia_sin_ciclo()
- `trg_iglesia_sin_ciclo` BEFORE INSERT → EXECUTE FUNCTION fn_iglesia_sin_ciclo()
- `trg_no_delete_iglesia` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_sembrar_defaults_iglesia` AFTER INSERT → EXECUTE FUNCTION fn_sembrar_defaults_iglesia()

**Políticas RLS**

- **`pol_iglesia_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(fn_es_super_admin() OR ((iglesia_padre_id IS NOT NULL) AND fn_es_pastor_en(iglesia_padre_id)))`
- **`pol_iglesia_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_operativo_en_o_par_satelite(id)) AND (fecha_eliminacion IS NULL))`
- **`pol_iglesia_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_operativo_en(id)`
  - WITH CHECK: `fn_es_operativo_en(id)`

### `iglesia_moneda`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `moneda_id` | `uuid` | NO |  |
| `activa` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `fk_iglesia_moneda_iglesia`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `iglesia_moneda_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `iglesia_moneda_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `iglesia_moneda_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `iglesia_moneda_moneda_id_fkey`: FOREIGN KEY (moneda_id) REFERENCES moneda(id)
- PK `iglesia_moneda_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_iglesia_moneda`: CREATE UNIQUE INDEX uq_iglesia_moneda ON public.iglesia_moneda USING btree (iglesia_id, moneda_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_iglesia_moneda` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_iglesia_moneda_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
- **`pol_iglesia_moneda_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_iglesia_moneda_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`

### `invitacion_lider`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `usuario_id` | `uuid` | NO |  |
| `correo` | `character varying` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `rol` | `rol_sistema_enum` | sí |  |
| `red_id` | `uuid` | sí |  |
| `casa_de_paz_id` | `uuid` | sí |  |
| `cargo_id` | `uuid` | NO |  |
| `estado` | `character varying` | NO | `'PENDIENTE'::character varying` |
| `fecha_completada` | `timestamp with time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `departamento_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_invitacion_lider_destino`: CHECK ((((rol = 'LIDER_RED'::rol_sistema_enum) AND (red_id IS NOT NULL) AND (casa_de_paz_id IS NULL) AND (departamento_id IS NULL)) OR ((rol = ANY (ARRAY['LIDER_CDP'::rol_sistema_enum, 'SUBLIDER_CDP'::rol_sistema_enum])) AND (casa_de_paz_id IS NOT NULL) AND (red_id IS NULL) AND (departamento_id IS NULL)) OR ((rol IS NULL) AND (departamento_id IS NOT NULL) AND (red_id IS NULL) AND (casa_de_paz_id IS NULL))))
- CHECK `chk_invitacion_lider_estado`: CHECK (((estado)::text = ANY ((ARRAY['PENDIENTE'::character varying, 'COMPLETADA'::character varying])::text[])))
- CHECK `chk_invitacion_lider_rol`: CHECK (((rol IS NULL) OR (rol = ANY (ARRAY['LIDER_RED'::rol_sistema_enum, 'LIDER_CDP'::rol_sistema_enum, 'SUBLIDER_CDP'::rol_sistema_enum]))))
- FK `invitacion_lider_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `invitacion_lider_cargo_id_fkey`: FOREIGN KEY (cargo_id) REFERENCES cargo(id)
- FK `invitacion_lider_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `invitacion_lider_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `invitacion_lider_departamento_id_fkey`: FOREIGN KEY (departamento_id) REFERENCES departamento(id)
- FK `invitacion_lider_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `invitacion_lider_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `invitacion_lider_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- FK `invitacion_lider_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `invitacion_lider_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_invitacion_lider_red_pendiente`: CREATE INDEX idx_invitacion_lider_red_pendiente ON public.invitacion_lider USING btree (iglesia_id, red_id, cargo_id) WHERE (((estado)::text = 'PENDIENTE'::text) AND (fecha_eliminacion IS NULL))
- `uq_invitacion_lider_pendiente_destino`: CREATE UNIQUE INDEX uq_invitacion_lider_pendiente_destino ON public.invitacion_lider USING btree (correo, rol, COALESCE(red_id, casa_de_paz_id, departamento_id)) NULLS NOT DISTINCT WHERE (((estado)::text = 'PENDIENTE'::text) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_invitacion_lider` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `membresia_borrador`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `usuario_id` | `uuid` | NO |  |
| `payload` | `jsonb` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- FK `membresia_borrador_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `membresia_borrador_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `membresia_borrador_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_membresia_borrador_usuario`: CREATE UNIQUE INDEX uq_membresia_borrador_usuario ON public.membresia_borrador USING btree (iglesia_id, usuario_id)

### `meta_evangelismo_asignada`

RLS activo: sí (forzado: no) | políticas: 2

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | sí |  |
| `asignador_id` | `uuid` | NO |  |
| `meta` | `integer` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | NO |  |
| `observaciones` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `red_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_meta_asignada_ambito`: CHECK (((((casa_de_paz_id IS NOT NULL))::integer + ((red_id IS NOT NULL))::integer) = 1))
- CHECK `chk_meta_asignada_fechas`: CHECK ((fecha_fin >= fecha_inicio))
- CHECK `chk_meta_asignada_positiva`: CHECK ((meta > 0))
- FK `meta_evangelismo_asignada_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `meta_evangelismo_asignada_asignador_id_fkey`: FOREIGN KEY (asignador_id) REFERENCES persona(id)
- FK `meta_evangelismo_asignada_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `meta_evangelismo_asignada_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `meta_evangelismo_asignada_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `meta_evangelismo_asignada_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `meta_evangelismo_asignada_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- PK `meta_evangelismo_asignada_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `excl_meta_asignada_red_solapada`: CREATE INDEX excl_meta_asignada_red_solapada ON public.meta_evangelismo_asignada USING gist (red_id, daterange(fecha_inicio, fecha_fin, '[]'::text)) WHERE ((fecha_eliminacion IS NULL) AND (red_id IS NOT NULL))
- `excl_meta_asignada_solapada`: CREATE INDEX excl_meta_asignada_solapada ON public.meta_evangelismo_asignada USING gist (casa_de_paz_id, daterange(fecha_inicio, fecha_fin, '[]'::text)) WHERE (fecha_eliminacion IS NULL)
- `idx_meta_asignada_red`: CREATE INDEX idx_meta_asignada_red ON public.meta_evangelismo_asignada USING btree (red_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_meta_evangelismo_asignada` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_meta_asignada_insert`** (`INSERT`, roles: {public})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (((casa_de_paz_id IS NOT NULL) AND fn_es_rol_superior_de_cdp(casa_de_paz_id)) OR ((red_id IS NOT NULL) AND (fn_es_lider_de_red(red_id) OR fn_es_operativo_en(iglesia_id) OR fn_es_lider_evangelismo_en(iglesia_id)))))`
- **`pol_meta_asignada_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `migracion_propuesta`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `cdp_origen_id` | `uuid` | NO |  |
| `cdp_destino_id` | `uuid` | NO |  |
| `visitas` | `smallint` | NO |  |
| `fecha_propuesta` | `date` | NO |  |
| `resuelta` | `boolean` | NO | `false` |
| `aceptada` | `boolean` | sí |  |
| `resuelta_por` | `uuid` | sí |  |
| `fecha_resolucion` | `timestamp with time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `migracion_propuesta_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `migracion_propuesta_cdp_destino_id_fkey`: FOREIGN KEY (cdp_destino_id) REFERENCES casa_de_paz(id)
- FK `migracion_propuesta_cdp_origen_id_fkey`: FOREIGN KEY (cdp_origen_id) REFERENCES casa_de_paz(id)
- FK `migracion_propuesta_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `migracion_propuesta_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `migracion_propuesta_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `migracion_propuesta_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `migracion_propuesta_resuelta_por_fkey`: FOREIGN KEY (resuelta_por) REFERENCES auth.users(id)
- PK `migracion_propuesta_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_migracion_pendiente`: CREATE UNIQUE INDEX uq_migracion_pendiente ON public.migracion_propuesta USING btree (persona_id, cdp_destino_id) WHERE (NOT resuelta)

**Triggers (sin auditoría)**

- `trg_no_delete_migracion_propuesta` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_migracion_propuesta_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_migracion_propuesta_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_migracion_propuesta_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `ministerio`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `codigo` | `character varying(40)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `ministerio_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `ministerio_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `ministerio_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `ministerio_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `ministerio_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_ministerio_codigo_iglesia`: CREATE UNIQUE INDEX uq_ministerio_codigo_iglesia ON public.ministerio USING btree (iglesia_id, codigo) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_ministerio` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_ministerio_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
- **`pol_ministerio_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_ministerio_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`

### `ministerio_persona`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `ministerio_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `es_lider` | `boolean` | NO | `false` |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_ministerio_persona_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `ministerio_persona_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `ministerio_persona_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `ministerio_persona_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `ministerio_persona_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `ministerio_persona_ministerio_id_fkey`: FOREIGN KEY (ministerio_id) REFERENCES ministerio(id)
- FK `ministerio_persona_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `ministerio_persona_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_ministerio_lider_vigente`: CREATE UNIQUE INDEX uq_ministerio_lider_vigente ON public.ministerio_persona USING btree (ministerio_id) WHERE (es_lider AND (fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_ministerio_persona` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_ministerio_persona_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_ministerio(ministerio_id)))`
- **`pol_ministerio_persona_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_ministerio_persona_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_ministerio(ministerio_id)))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_ministerio(ministerio_id)))`

### `moneda`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character(3)` | NO |  |
| `nombre` | `character varying(50)` | NO |  |
| `simbolo` | `character varying(5)` | NO |  |
| `decimales` | `smallint` | NO | `2` |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `moneda_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `moneda_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `moneda_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `moneda_pkey`: PRIMARY KEY (id)
- UNIQUE `moneda_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `moneda_codigo_key`: CREATE UNIQUE INDEX moneda_codigo_key ON public.moneda USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_moneda` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_moneda_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_moneda_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_moneda_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `motivo_llegada`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(30)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `motivo_llegada_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `motivo_llegada_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `motivo_llegada_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `motivo_llegada_pkey`: PRIMARY KEY (id)
- UNIQUE `motivo_llegada_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `motivo_llegada_codigo_key`: CREATE UNIQUE INDEX motivo_llegada_codigo_key ON public.motivo_llegada USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_motivo_llegada` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_motivo_llegada_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_motivo_llegada_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_motivo_llegada_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `movimiento_red_persona`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `red_origen_id` | `uuid` | NO |  |
| `casa_de_paz_origen_id` | `uuid` | NO |  |
| `red_destino_id` | `uuid` | NO |  |
| `casa_de_paz_destino_id` | `uuid` | NO |  |
| `motivo` | `text` | NO |  |
| `cargos_finalizados` | `jsonb` | NO | `'[]'::jsonb` |
| `fecha_movimiento` | `timestamp with time zone` | NO | `now()` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_movimiento_red_persona_distintas`: CHECK ((red_origen_id <> red_destino_id))
- CHECK `chk_movimiento_red_persona_motivo`: CHECK ((btrim(motivo) <> ''::text))
- FK `movimiento_red_persona_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `movimiento_red_persona_casa_de_paz_destino_id_fkey`: FOREIGN KEY (casa_de_paz_destino_id) REFERENCES casa_de_paz(id)
- FK `movimiento_red_persona_casa_de_paz_origen_id_fkey`: FOREIGN KEY (casa_de_paz_origen_id) REFERENCES casa_de_paz(id)
- FK `movimiento_red_persona_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `movimiento_red_persona_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `movimiento_red_persona_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `movimiento_red_persona_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `movimiento_red_persona_red_destino_id_fkey`: FOREIGN KEY (red_destino_id) REFERENCES red(id)
- FK `movimiento_red_persona_red_origen_id_fkey`: FOREIGN KEY (red_origen_id) REFERENCES red(id)
- PK `movimiento_red_persona_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_movimiento_red_persona` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_movimiento_red_persona_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `multiplicacion_casa_de_paz`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_origen_id` | `uuid` | NO |  |
| `casa_de_paz_nueva_id` | `uuid` | NO |  |
| `cantidad_movidos` | `smallint` | NO |  |
| `fecha_multiplicacion` | `timestamp with time zone` | NO | `now()` |
| `motivo` | `text` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_multiplicacion_cdp_cantidad`: CHECK ((cantidad_movidos > 0))
- CHECK `chk_multiplicacion_cdp_distintas`: CHECK ((casa_de_paz_origen_id <> casa_de_paz_nueva_id))
- CHECK `chk_multiplicacion_cdp_motivo`: CHECK ((btrim(motivo) <> ''::text))
- FK `multiplicacion_casa_de_paz_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `multiplicacion_casa_de_paz_casa_de_paz_nueva_id_fkey`: FOREIGN KEY (casa_de_paz_nueva_id) REFERENCES casa_de_paz(id)
- FK `multiplicacion_casa_de_paz_casa_de_paz_origen_id_fkey`: FOREIGN KEY (casa_de_paz_origen_id) REFERENCES casa_de_paz(id)
- FK `multiplicacion_casa_de_paz_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `multiplicacion_casa_de_paz_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `multiplicacion_casa_de_paz_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `multiplicacion_casa_de_paz_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_multiplicacion_casa_de_paz` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_multiplicacion_cdp_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `multiplicacion_red`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `red_origen_id` | `uuid` | NO |  |
| `red_nueva_id` | `uuid` | NO |  |
| `cantidad_movidas` | `smallint` | NO |  |
| `fecha_multiplicacion` | `timestamp with time zone` | NO | `now()` |
| `motivo` | `text` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_multiplicacion_red_cantidad`: CHECK ((cantidad_movidas > 0))
- CHECK `chk_multiplicacion_red_distintas`: CHECK ((red_origen_id <> red_nueva_id))
- CHECK `chk_multiplicacion_red_motivo`: CHECK ((btrim(motivo) <> ''::text))
- FK `multiplicacion_red_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `multiplicacion_red_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `multiplicacion_red_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `multiplicacion_red_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `multiplicacion_red_red_nueva_id_fkey`: FOREIGN KEY (red_nueva_id) REFERENCES red(id)
- FK `multiplicacion_red_red_origen_id_fkey`: FOREIGN KEY (red_origen_id) REFERENCES red(id)
- PK `multiplicacion_red_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_multiplicacion_red` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_multiplicacion_red_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`

### `notificacion`

RLS activo: sí (forzado: no) | políticas: 2

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `destinatario_persona_id` | `uuid` | NO |  |
| `tipo` | `text` | NO |  |
| `titulo` | `character varying` | NO |  |
| `mensaje` | `text` | NO |  |
| `entidad_tipo` | `text` | sí |  |
| `entidad_id` | `uuid` | sí |  |
| `leida` | `boolean` | NO | `false` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- CHECK `chk_notificacion_tipo`: CHECK ((tipo = ANY (ARRAY['REPORTE_SUBLIDER'::text, 'REPORTE_EDITADO_SUBLIDER'::text, 'SOLICITUD_ESTRUCTURA'::text, 'SOLICITUD_RESUELTA'::text, 'ENVIO_ASIGNACION_CDP'::text])))
- FK `notificacion_destinatario_persona_id_fkey`: FOREIGN KEY (destinatario_persona_id) REFERENCES persona(id)
- FK `notificacion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `notificacion_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_notificacion_no_leidas`: CREATE INDEX idx_notificacion_no_leidas ON public.notificacion USING btree (destinatario_persona_id) WHERE (NOT leida)

**Políticas RLS**

- **`pol_notificacion_select`** (`SELECT`, roles: {authenticated})
  - USING: `(destinatario_persona_id = fn_mi_persona_id())`
- **`pol_notificacion_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(destinatario_persona_id = fn_mi_persona_id())`
  - WITH CHECK: `(destinatario_persona_id = fn_mi_persona_id())`

### `persona`

RLS activo: sí (forzado: no) | políticas: 4

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `usuario_id` | `uuid` | sí |  |
| `primer_nombre` | `character varying(100)` | NO |  |
| `segundo_nombre` | `character varying(100)` | sí |  |
| `primer_apellido` | `character varying(100)` | NO |  |
| `segundo_apellido` | `character varying(100)` | sí |  |
| `apellido_casada` | `character varying(100)` | sí |  |
| `mostrar_apellido_casada` | `boolean` | NO | `true` |
| `sexo` | `sexo_enum` | sí |  |
| `fecha_nacimiento` | `date` | sí |  |
| `ci` | `character varying(20)` | sí |  |
| `correo` | `character varying(150)` | sí |  |
| `oculto` | `boolean` | NO | `false` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `membresia_completada` | `boolean` | NO | `true` |
| `membresia_paso_actual` | `smallint` | sí |  |
| `membresia_borrador` | `jsonb` | sí |  |
| `membresia_correo_bienvenida_enviado` | `boolean` | NO | `false` |
| `telefono_declarado` | `boolean` | NO | `false` |
| `ministerio_declarado` | `boolean` | NO | `false` |
| `foto_perfil_path` | `text` | sí |  |
| `edad_aproximada` | `smallint` | sí |  |
| `ci_no_recuerda` | `boolean` | NO | `false` |

**Constraints / FK**

- CHECK `chk_persona_nacimiento`: CHECK (((fecha_nacimiento IS NULL) OR (fecha_nacimiento <= CURRENT_DATE)))
- CHECK `persona_edad_aproximada_rango`: CHECK (((edad_aproximada IS NULL) OR ((edad_aproximada >= 0) AND (edad_aproximada <= 120))))
- FK `persona_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `persona_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_persona_iglesia`: CREATE INDEX idx_persona_iglesia ON public.persona USING btree (iglesia_id) WHERE (fecha_eliminacion IS NULL)
- `idx_persona_nombre_completo_trgm`: CREATE INDEX idx_persona_nombre_completo_trgm ON public.persona USING gin (fn_normalizar_texto_similitud(fn_nombre_completo(persona.*)) gin_trgm_ops) WHERE (fecha_eliminacion IS NULL)
- `uq_persona_ci`: CREATE UNIQUE INDEX uq_persona_ci ON public.persona USING btree (ci) WHERE ((ci IS NOT NULL) AND (fecha_eliminacion IS NULL) AND ((ci)::text !~ '^0+$'::text))
- `uq_persona_usuario`: CREATE UNIQUE INDEX uq_persona_usuario ON public.persona USING btree (usuario_id) WHERE ((usuario_id IS NOT NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_persona` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_persona_normalizar` BEFORE UPDATE → EXECUTE FUNCTION fn_persona_normalizar()
- `trg_persona_normalizar` BEFORE INSERT → EXECUTE FUNCTION fn_persona_normalizar()
- `trg_restringir_oculto` BEFORE UPDATE → EXECUTE FUNCTION fn_restringir_oculto()
- `trg_validar_campos_membresia_persona` BEFORE INSERT → EXECUTE FUNCTION fn_validar_campos_membresia_persona()
- `trg_validar_campos_membresia_persona` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_campos_membresia_persona()

**Políticas RLS**

- **`pol_persona_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying))`
- **`pol_persona_apoyo_propia_select`** (`SELECT`, roles: {authenticated})
  - USING: `(( SELECT private.fn_cuenta_apoyo_sin_cargo() AS fn_cuenta_apoyo_sin_cargo) AND (usuario_id = ( SELECT auth.uid() AS uid)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_operativo_en_o_par_satelite(iglesia_id) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `persona_cargo`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `cargo_id` | `uuid` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_cargo_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `persona_cargo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_cargo_cargo_id_fkey`: FOREIGN KEY (cargo_id) REFERENCES cargo(id)
- FK `persona_cargo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_cargo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_cargo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_cargo_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_cargo_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_cargo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_persona_cargo` BEFORE INSERT → EXECUTE FUNCTION fn_validar_persona_cargo()
- `trg_validar_persona_cargo` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_persona_cargo()

**Políticas RLS**

- **`pol_persona_cargo_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_persona_cargo_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_cargo_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `persona_censo_membresia`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `efesio_tipo` | `character varying` | sí |  |
| `cargo_ministro` | `boolean` | NO | `false` |
| `cargo_anciano` | `boolean` | NO | `false` |
| `cargo_diacono` | `boolean` | NO | `false` |
| `cargo_mentor` | `boolean` | NO | `false` |
| `cargo_sub_mentor` | `boolean` | NO | `false` |
| `cargo_lider_cdp` | `boolean` | NO | `false` |
| `cargo_sublider_cdp` | `boolean` | NO | `false` |
| `rango_miembro` | `character varying` | sí |  |
| `formulario_version` | `character varying` | NO | `'v1'::character varying` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `cargo_lider_ministerio` | `boolean` | NO | `false` |

**Constraints / FK**

- CHECK `chk_censo_efesio`: CHECK (((efesio_tipo IS NULL) OR ((efesio_tipo)::text = ANY ((ARRAY['APOSTOL'::character varying, 'PROFETA'::character varying, 'PASTOR'::character varying, 'EVANGELISTA'::character varying, 'MAESTRO'::character varying])::text[]))))
- CHECK `chk_censo_rango`: CHECK (((rango_miembro IS NULL) OR ((rango_miembro)::text = ANY ((ARRAY['DISCIPULO'::character varying, 'AFIRMADO'::character varying, 'CREYENTE'::character varying])::text[]))))
- FK `persona_censo_membresia_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_censo_membresia_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_censo_membresia_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_censo_membresia_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_censo_membresia_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_censo_membresia_pkey`: PRIMARY KEY (id)
- UNIQUE `persona_censo_membresia_persona_id_key`: UNIQUE (persona_id)

**Índices parciales / únicos relevantes**

- `idx_persona_censo_membresia_iglesia`: CREATE INDEX idx_persona_censo_membresia_iglesia ON public.persona_censo_membresia USING btree (iglesia_id) WHERE (fecha_eliminacion IS NULL)
- `persona_censo_membresia_persona_id_key`: CREATE UNIQUE INDEX persona_censo_membresia_persona_id_key ON public.persona_censo_membresia USING btree (persona_id)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_censo_membresia` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_censo_membresia_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
- **`pol_persona_censo_membresia_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_censo_membresia_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`

### `persona_detalle`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `persona_id` | `uuid` | NO |  |
| `nacimiento_ciudad` | `character varying(100)` | sí |  |
| `estado_civil` | `estado_civil_enum` | sí |  |
| `grado_instruccion` | `grado_instruccion_enum` | sí |  |
| `ocupacion` | `character varying(150)` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `fecha_bautizo` | `date` | sí |  |
| `fecha_retiro` | `date` | sí |  |
| `discipulado_nivel` | `discipulado_nivel_enum` | sí |  |
| `bautizado` | `boolean` | sí |  |
| `bautizado_en_nuestra_iglesia` | `boolean` | sí |  |
| `bautismo_anio` | `smallint` | sí |  |
| `bautismo_mes` | `smallint` | sí |  |
| `bautismo_dia` | `smallint` | sí |  |
| `bautismo_precision_fecha` | `precision_fecha_enum` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_detalle_bautismo_anio`: CHECK (((bautismo_anio IS NULL) OR ((bautismo_anio >= 1900) AND (bautismo_anio <= 2100))))
- CHECK `chk_persona_detalle_bautismo_dia`: CHECK (((bautismo_dia IS NULL) OR ((bautismo_dia >= 1) AND (bautismo_dia <= 31))))
- CHECK `chk_persona_detalle_bautismo_mes`: CHECK (((bautismo_mes IS NULL) OR ((bautismo_mes >= 1) AND (bautismo_mes <= 12))))
- CHECK `chk_persona_detalle_fecha_bautizo`: CHECK (((fecha_bautizo IS NULL) OR (fecha_bautizo <= CURRENT_DATE)))
- CHECK `chk_persona_detalle_fecha_retiro`: CHECK (((fecha_retiro IS NULL) OR (fecha_retiro <= CURRENT_DATE)))
- FK `persona_detalle_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_detalle_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_detalle_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_detalle_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_detalle_pkey`: PRIMARY KEY (id)
- UNIQUE `uq_persona_detalle`: UNIQUE (persona_id)

**Índices parciales / únicos relevantes**

- `uq_persona_detalle`: CREATE UNIQUE INDEX uq_persona_detalle ON public.persona_detalle USING btree (persona_id)

**Triggers (sin auditoría)**

- `trg_limpiar_apellido_casada` AFTER UPDATE → EXECUTE FUNCTION fn_limpiar_apellido_casada()
- `trg_no_delete_persona_detalle` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_campos_membresia_detalle` BEFORE INSERT → EXECUTE FUNCTION fn_validar_campos_membresia_detalle()
- `trg_validar_campos_membresia_detalle` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_campos_membresia_detalle()

**Políticas RLS**

- **`pol_persona_detalle_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_detalle.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`
- **`pol_persona_detalle_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (persona_id IN ( SELECT persona.id
   FROM persona
  WHERE (persona.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))) AND fn_puede_ver_confidencial(persona_id))`
- **`pol_persona_detalle_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_detalle.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`
  - WITH CHECK: `(EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_detalle.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`

### `persona_discipulado`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `tipo_discipulado_id` | `uuid` | NO |  |
| `anio` | `smallint` | sí |  |
| `mes` | `smallint` | sí |  |
| `dia` | `smallint` | sí |  |
| `precision_fecha` | `precision_fecha_enum` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_discipulado_anio`: CHECK (((anio IS NULL) OR ((anio >= 1900) AND (anio <= 2100))))
- CHECK `chk_persona_discipulado_dia`: CHECK (((dia IS NULL) OR ((dia >= 1) AND (dia <= 31))))
- CHECK `chk_persona_discipulado_mes`: CHECK (((mes IS NULL) OR ((mes >= 1) AND (mes <= 12))))
- FK `persona_discipulado_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_discipulado_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_discipulado_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_discipulado_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_discipulado_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `persona_discipulado_tipo_discipulado_id_fkey`: FOREIGN KEY (tipo_discipulado_id) REFERENCES tipo_discipulado(id)
- PK `persona_discipulado_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_persona_discipulado_persona`: CREATE INDEX idx_persona_discipulado_persona ON public.persona_discipulado USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_discipulado` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_discipulado_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
- **`pol_persona_discipulado_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_discipulado_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`

### `persona_estado`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `estado_id` | `uuid` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `motivo` | `character varying(200)` | sí |  |
| `es_automatico` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `asistencias_base` | `integer` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_estado_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `persona_estado_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_estado_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_estado_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_estado_estado_id_fkey`: FOREIGN KEY (estado_id) REFERENCES estado(id)
- FK `persona_estado_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_estado_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_estado_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_persona_estado_vigente`: CREATE UNIQUE INDEX uq_persona_estado_vigente ON public.persona_estado USING btree (persona_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_persona_estado` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_estado_activo` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_estado_activo()
- `trg_validar_estado_activo` BEFORE INSERT → EXECUTE FUNCTION fn_validar_estado_activo()

**Políticas RLS**

- **`pol_persona_estado_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_persona_estado_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_estado_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `persona_evangelista`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `persona_id` | `uuid` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `creado_por` | `uuid` | sí |  |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `persona_evangelista_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_evangelista_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_evangelista_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_evangelista_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_evangelista_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_evangelista_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `ix_persona_evangelista_iglesia`: CREATE INDEX ix_persona_evangelista_iglesia ON public.persona_evangelista USING btree (iglesia_id) WHERE (fecha_eliminacion IS NULL)
- `uq_persona_evangelista`: CREATE UNIQUE INDEX uq_persona_evangelista ON public.persona_evangelista USING btree (persona_id, iglesia_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_evangelista` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `persona_llegada`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `motivo_llegada_id` | `uuid` | NO |  |
| `fecha_ingreso` | `date` | NO |  |
| `invitado_por_id` | `uuid` | sí |  |
| `invitado_por_txt` | `character varying(200)` | sí |  |
| `comentarios` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `casa_paz_url_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_llegada_fecha`: CHECK ((fecha_ingreso <= CURRENT_DATE))
- CHECK `chk_llegada_invitador`: CHECK ((NOT ((invitado_por_id IS NOT NULL) AND (invitado_por_txt IS NOT NULL))))
- FK `persona_llegada_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_llegada_casa_paz_url_id_fkey`: FOREIGN KEY (casa_paz_url_id) REFERENCES casa_paz_url(id)
- FK `persona_llegada_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_llegada_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_llegada_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_llegada_invitado_por_id_fkey`: FOREIGN KEY (invitado_por_id) REFERENCES persona(id)
- FK `persona_llegada_motivo_llegada_id_fkey`: FOREIGN KEY (motivo_llegada_id) REFERENCES motivo_llegada(id)
- FK `persona_llegada_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_llegada_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_persona_llegada_persona_activa`: CREATE INDEX idx_persona_llegada_persona_activa ON public.persona_llegada USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_llegada` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_llegada_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_persona_llegada_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_llegada_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `persona_mentor`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `mentor_persona_id` | `uuid` | sí |  |
| `mentor_nombre_txt` | `character varying(200)` | sí |  |
| `mentor_es_miembro` | `boolean` | NO | `false` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_mentor_identificacion`: CHECK (((mentor_persona_id IS NOT NULL) OR ((mentor_nombre_txt IS NOT NULL) AND (btrim((mentor_nombre_txt)::text) <> ''::text))))
- FK `persona_mentor_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_mentor_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_mentor_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_mentor_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_mentor_mentor_persona_id_fkey`: FOREIGN KEY (mentor_persona_id) REFERENCES persona(id)
- FK `persona_mentor_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_mentor_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_persona_mentor_persona`: CREATE UNIQUE INDEX uq_persona_mentor_persona ON public.persona_mentor USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_mentor` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_mentor_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
- **`pol_persona_mentor_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_mentor_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`

### `persona_milagro`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `persona_id` | `uuid` | NO |  |
| `categoria` | `milagro_categoria_enum` | NO |  |
| `detalle` | `text` | NO |  |
| `fecha` | `date` | NO | `CURRENT_DATE` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_milagro_detalle`: CHECK ((btrim(detalle) <> ''::text))
- CHECK `chk_persona_milagro_fecha`: CHECK ((fecha <= CURRENT_DATE))
- FK `persona_milagro_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_milagro_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_milagro_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_milagro_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_milagro_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_persona_milagro_persona`: CREATE INDEX idx_persona_milagro_persona ON public.persona_milagro USING btree (persona_id, fecha DESC) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_milagro` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_milagro_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_milagro.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`
- **`pol_persona_milagro_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND (EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_milagro.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))))))`
- **`pol_persona_milagro_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_milagro.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`
  - WITH CHECK: `(EXISTS ( SELECT 1
   FROM persona p
  WHERE ((p.id = persona_milagro.persona_id) AND (p.iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)))))`

### `persona_proceso_afirmacion`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `persona_id` | `uuid` | NO |  |
| `iglesia_id` | `uuid` | NO |  |
| `proceso_codigo` | `proceso_afirmacion_codigo_enum` | NO |  |
| `fecha` | `date` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `creado_por` | `uuid` | sí |  |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `campana_id` | `uuid` | sí |  |

**Constraints / FK**

- FK `persona_proceso_afirmacion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_proceso_afirmacion_campana_id_fkey`: FOREIGN KEY (campana_id) REFERENCES campana_afirmacion(id)
- FK `persona_proceso_afirmacion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_proceso_afirmacion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_proceso_afirmacion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_proceso_afirmacion_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_proceso_afirmacion_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_ppa_campana`: CREATE INDEX idx_ppa_campana ON public.persona_proceso_afirmacion USING btree (campana_id) WHERE (campana_id IS NOT NULL)
- `ix_persona_proceso_afirmacion_creado_por`: CREATE INDEX ix_persona_proceso_afirmacion_creado_por ON public.persona_proceso_afirmacion USING btree (creado_por) WHERE (fecha_eliminacion IS NULL)
- `ix_persona_proceso_afirmacion_iglesia`: CREATE INDEX ix_persona_proceso_afirmacion_iglesia ON public.persona_proceso_afirmacion USING btree (iglesia_id, proceso_codigo, fecha_creacion DESC) WHERE (fecha_eliminacion IS NULL)
- `ix_persona_proceso_afirmacion_persona`: CREATE INDEX ix_persona_proceso_afirmacion_persona ON public.persona_proceso_afirmacion USING btree (persona_id, proceso_codigo) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_proceso_afirmacion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

### `persona_seminario`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `anio` | `smallint` | sí |  |
| `mes` | `smallint` | sí |  |
| `dia` | `smallint` | sí |  |
| `precision_fecha` | `precision_fecha_enum` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_seminario_anio`: CHECK (((anio IS NULL) OR ((anio >= 1900) AND (anio <= 2100))))
- CHECK `chk_persona_seminario_dia`: CHECK (((dia IS NULL) OR ((dia >= 1) AND (dia <= 31))))
- CHECK `chk_persona_seminario_mes`: CHECK (((mes IS NULL) OR ((mes >= 1) AND (mes <= 12))))
- FK `persona_seminario_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_seminario_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_seminario_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_seminario_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_seminario_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_seminario_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_persona_seminario_persona`: CREATE UNIQUE INDEX uq_persona_seminario_persona ON public.persona_seminario USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_seminario` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_seminario_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
- **`pol_persona_seminario_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_seminario_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`

### `persona_universidad_rey_jesus`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `anio` | `smallint` | sí |  |
| `mes` | `smallint` | sí |  |
| `dia` | `smallint` | sí |  |
| `precision_fecha` | `precision_fecha_enum` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_persona_universidad_rey_jesus_anio`: CHECK (((anio IS NULL) OR ((anio >= 1900) AND (anio <= 2100))))
- CHECK `chk_persona_universidad_rey_jesus_dia`: CHECK (((dia IS NULL) OR ((dia >= 1) AND (dia <= 31))))
- CHECK `chk_persona_universidad_rey_jesus_mes`: CHECK (((mes IS NULL) OR ((mes >= 1) AND (mes <= 12))))
- FK `persona_universidad_rey_jesus_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `persona_universidad_rey_jesus_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `persona_universidad_rey_jesus_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `persona_universidad_rey_jesus_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `persona_universidad_rey_jesus_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- PK `persona_universidad_rey_jesus_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_persona_universidad_rey_jesus_persona`: CREATE UNIQUE INDEX uq_persona_universidad_rey_jesus_persona ON public.persona_universidad_rey_jesus USING btree (persona_id) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_persona_universidad_rey_jesus` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_persona_universidad_rey_jesus_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
- **`pol_persona_universidad_rey_jesus_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_persona_universidad_rey_jesus_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR (persona_id = fn_mi_persona_id())))`

### `red`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `nombre` | `character varying(150)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `color` | `character(7)` | NO | `'#FFFFFF'::bpchar` |
| `fecha_borrado_definitivo_programado` | `timestamp with time zone` | sí |  |

**Constraints / FK**

- CHECK `chk_red_color`: CHECK ((color ~ '^#[0-9A-Fa-f]{6}$'::text))
- FK `red_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `red_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `red_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `red_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `red_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_red_iglesia_vigente`: CREATE INDEX idx_red_iglesia_vigente ON public.red USING btree (iglesia_id, activo) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_red` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_red_desactivacion` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_red_desactivacion()

**Políticas RLS**

- **`pol_red_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id))`
- **`pol_red_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fn_puede_ver_red(id) AND ((fecha_eliminacion IS NULL) OR (fecha_eliminacion >= (now() - (((fn_criterio(iglesia_id, 'DIAS_RETENCION_RED'::character varying))::text || ' days'::text))::interval))))`
- **`pol_red_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(id)))`
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(id)))`

### `red_cargo`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `red_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `cargo_id` | `uuid` | NO |  |
| `fecha_inicio` | `date` | NO |  |
| `fecha_fin` | `date` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_red_cargo_fechas`: CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
- FK `red_cargo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `red_cargo_cargo_id_fkey`: FOREIGN KEY (cargo_id) REFERENCES cargo(id)
- FK `red_cargo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `red_cargo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `red_cargo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `red_cargo_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `red_cargo_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- PK `red_cargo_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_red_cargo_persona`: CREATE INDEX idx_red_cargo_persona ON public.red_cargo USING btree (persona_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))
- `idx_red_cargo_red`: CREATE INDEX idx_red_cargo_red ON public.red_cargo USING btree (red_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))
- `idx_red_cargo_vigente_red_cargo`: CREATE INDEX idx_red_cargo_vigente_red_cargo ON public.red_cargo USING btree (red_id, cargo_id) WHERE ((fecha_fin IS NULL) AND (fecha_eliminacion IS NULL))

**Triggers (sin auditoría)**

- `trg_no_delete_red_cargo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_red_cargo_auditar_actor` BEFORE UPDATE → EXECUTE FUNCTION private.fn_cargo_auditar_actor()
- `trg_red_cargo_auditar_actor` BEFORE INSERT → EXECUTE FUNCTION private.fn_cargo_auditar_actor()
- `trg_validar_red_cargo` BEFORE INSERT → EXECUTE FUNCTION fn_validar_red_cargo()
- `trg_validar_red_cargo` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_red_cargo()

**Políticas RLS**

- **`pol_red_cargo_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(red_id)))`
- **`pol_red_cargo_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND fn_puede_ver_red(red_id))`
- **`pol_red_cargo_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(fn_es_super_admin() OR ((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(red_id))))`
  - WITH CHECK: `(fn_es_super_admin() OR ((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fn_es_operativo_en(iglesia_id) OR fn_es_lider_de_red(red_id))))`

### `referencia_familiar`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | NO |  |
| `nombre_familiar` | `character varying(200)` | NO |  |
| `tipo_relacion_id` | `uuid` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `es_miembro_iglesia` | `boolean` | NO | `false` |

**Constraints / FK**

- FK `referencia_familiar_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `referencia_familiar_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `referencia_familiar_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `referencia_familiar_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `referencia_familiar_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `referencia_familiar_tipo_relacion_id_fkey`: FOREIGN KEY (tipo_relacion_id) REFERENCES tipo_relacion(id)
- PK `referencia_familiar_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_referencia_familiar` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_referencia_familiar_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
- **`pol_referencia_familiar_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
- **`pol_referencia_familiar_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `reporte_autorizacion_edicion`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `reporte_id` | `uuid` | NO |  |
| `autorizado_por` | `uuid` | NO |  |
| `justificacion` | `text` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- FK `reporte_autorizacion_edicion_autorizado_por_fkey`: FOREIGN KEY (autorizado_por) REFERENCES auth.users(id)
- FK `reporte_autorizacion_edicion_reporte_id_fkey`: FOREIGN KEY (reporte_id) REFERENCES casa_de_paz_reporte(id)
- PK `reporte_autorizacion_edicion_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_reporte_autorizacion_edicion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_reporte_autorizacion_edicion_select`** (`SELECT`, roles: {public})
  - USING: `((autorizado_por = auth.uid()) OR (EXISTS ( SELECT 1
   FROM casa_de_paz_reporte r
  WHERE ((r.id = reporte_autorizacion_edicion.reporte_id) AND (fn_es_pastor_en(r.iglesia_id) OR fn_es_supervisor_en(r.iglesia_id))))))`

### `solicitud_estructura`

RLS activo: sí (forzado: no) | políticas: 1

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `red_id` | `uuid` | NO |  |
| `tipo` | `text` | NO |  |
| `payload` | `jsonb` | NO |  |
| `solicitante_persona_id` | `uuid` | NO |  |
| `estado` | `text` | NO | `'PENDIENTE'::text` |
| `motivo_rechazo` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_resolucion` | `timestamp with time zone` | sí |  |
| `resuelta_por_persona_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_solicitud_estructura_estado`: CHECK ((estado = ANY (ARRAY['PENDIENTE'::text, 'APROBADA'::text, 'RECHAZADA'::text])))
- CHECK `chk_solicitud_estructura_tipo`: CHECK ((tipo = ANY (ARRAY['FUSIONAR_CDP'::text, 'FUSIONAR_RED'::text, 'MULTIPLICAR_CDP'::text, 'MULTIPLICAR_RED'::text, 'CAMBIAR_LIDER_RED'::text, 'CAMBIAR_LIDER_CDP'::text, 'MOVER_PERSONA_RED'::text])))
- FK `solicitud_estructura_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `solicitud_estructura_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- FK `solicitud_estructura_resuelta_por_persona_id_fkey`: FOREIGN KEY (resuelta_por_persona_id) REFERENCES persona(id)
- FK `solicitud_estructura_solicitante_persona_id_fkey`: FOREIGN KEY (solicitante_persona_id) REFERENCES persona(id)
- PK `solicitud_estructura_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_solicitud_estructura_red_pendiente`: CREATE INDEX idx_solicitud_estructura_red_pendiente ON public.solicitud_estructura USING btree (red_id) WHERE (estado = 'PENDIENTE'::text)

**Políticas RLS**

- **`pol_solicitud_estructura_select`** (`SELECT`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `telefono`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `tipo_telefono_id` | `uuid` | NO |  |
| `numero` | `character varying(20)` | NO |  |
| `observaciones` | `text` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `telefono_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `telefono_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `telefono_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `telefono_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `telefono_tipo_telefono_id_fkey`: FOREIGN KEY (tipo_telefono_id) REFERENCES tipo_telefono(id)
- PK `telefono_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_telefono` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_telefono_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying))`
- **`pol_telefono_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying)) AND (fecha_eliminacion IS NULL))`
- **`pol_telefono_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `telefono_asignacion`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `telefono_id` | `uuid` | NO |  |
| `persona_id` | `uuid` | sí |  |
| `iglesia_ref_id` | `uuid` | sí |  |
| `es_principal` | `boolean` | NO | `false` |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `casa_de_paz_id` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_telefono_una_sola_entidad`: CHECK ((((((persona_id IS NOT NULL))::integer + ((iglesia_ref_id IS NOT NULL))::integer) + ((casa_de_paz_id IS NOT NULL))::integer) = 1))
- FK `telefono_asignacion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `telefono_asignacion_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `telefono_asignacion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `telefono_asignacion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `telefono_asignacion_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `telefono_asignacion_iglesia_ref_id_fkey`: FOREIGN KEY (iglesia_ref_id) REFERENCES iglesia(id)
- FK `telefono_asignacion_persona_id_fkey`: FOREIGN KEY (persona_id) REFERENCES persona(id)
- FK `telefono_asignacion_telefono_id_fkey`: FOREIGN KEY (telefono_id) REFERENCES telefono(id)
- PK `telefono_asignacion_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_telefono_asignacion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_telefono_asignacion_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying))`
- **`pol_telefono_asignacion_select`** (`SELECT`, roles: {authenticated})
  - USING: `(((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) OR fn_es_colaborador_activo_en(iglesia_id, 'AFIRMACION'::character varying)) AND (fecha_eliminacion IS NULL) AND ((persona_id IS NULL) OR fn_puede_ver_confidencial(persona_id)))`
- **`pol_telefono_asignacion_update`** (`UPDATE`, roles: {authenticated})
  - USING: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`
  - WITH CHECK: `(iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))`

### `tipo_discipulado`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(60)` | NO |  |
| `nombre` | `character varying(150)` | NO |  |
| `orden` | `smallint` | NO | `0` |
| `activo` | `boolean` | NO | `true` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `tipo_discipulado_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `tipo_discipulado_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `tipo_discipulado_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `tipo_discipulado_pkey`: PRIMARY KEY (id)
- UNIQUE `tipo_discipulado_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `tipo_discipulado_codigo_key`: CREATE UNIQUE INDEX tipo_discipulado_codigo_key ON public.tipo_discipulado USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_tipo_discipulado` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_tipo_discipulado_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_tipo_discipulado_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_tipo_discipulado_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `tipo_evangelismo`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | sí |  |
| `codigo` | `character varying(30)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `descripcion` | `text` | sí |  |
| `color` | `character(7)` | NO | `'#6B7280'::bpchar` |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_tipo_evangelismo_color`: CHECK ((color ~ '^#[0-9A-Fa-f]{6}$'::text))
- FK `tipo_evangelismo_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `tipo_evangelismo_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `tipo_evangelismo_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `tipo_evangelismo_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `tipo_evangelismo_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_tipo_evangelismo_codigo`: CREATE UNIQUE INDEX uq_tipo_evangelismo_codigo ON public.tipo_evangelismo USING btree (COALESCE(iglesia_id, '00000000-0000-0000-0000-000000000000'::uuid), codigo) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_tipo_evangelismo` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_tipo_evangelismo_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id)) OR ((iglesia_id IS NULL) AND fn_es_super_admin()))`
- **`pol_tipo_evangelismo_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND ((iglesia_id IS NULL) OR (iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))))`
- **`pol_tipo_evangelismo_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`

### `tipo_evento`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | sí |  |
| `codigo` | `character varying(30)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `descripcion` | `text` | sí |  |
| `icono` | `character varying(200)` | sí |  |
| `color` | `character(7)` | NO | `'#6B7280'::bpchar` |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_tipo_evento_color`: CHECK ((color ~ '^#[0-9A-Fa-f]{6}$'::text))
- FK `tipo_evento_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `tipo_evento_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `tipo_evento_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `tipo_evento_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- PK `tipo_evento_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `uq_tipo_evento_codigo`: CREATE UNIQUE INDEX uq_tipo_evento_codigo ON public.tipo_evento USING btree (COALESCE(iglesia_id, '00000000-0000-0000-0000-000000000000'::uuid), codigo) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_tipo_evento` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_tipo_evento_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `(((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id)) OR ((iglesia_id IS NULL) AND fn_es_super_admin()))`
- **`pol_tipo_evento_select`** (`SELECT`, roles: {authenticated})
  - USING: `((fecha_eliminacion IS NULL) AND ((iglesia_id IS NULL) OR (iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias))))`
- **`pol_tipo_evento_update`** (`UPDATE`, roles: {authenticated})
  - USING: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`
  - WITH CHECK: `((iglesia_id IS NOT NULL) AND fn_es_operativo_en(iglesia_id))`

### `tipo_relacion`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(30)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `inverso_id` | `uuid` | sí |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- CHECK `chk_tipo_relacion_inverso`: CHECK ((inverso_id IS NOT NULL))
- FK `tipo_relacion_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `tipo_relacion_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `tipo_relacion_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `tipo_relacion_inverso_id_fkey`: FOREIGN KEY (inverso_id) REFERENCES tipo_relacion(id)
- PK `tipo_relacion_pkey`: PRIMARY KEY (id)
- UNIQUE `tipo_relacion_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `tipo_relacion_codigo_key`: CREATE UNIQUE INDEX tipo_relacion_codigo_key ON public.tipo_relacion USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_tipo_relacion` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_tipo_relacion_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_tipo_relacion_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_tipo_relacion_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `tipo_telefono`

RLS activo: sí (forzado: no) | políticas: 3

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `codigo` | `character varying(30)` | NO |  |
| `nombre` | `character varying(100)` | NO |  |
| `activo` | `boolean` | NO | `true` |
| `orden` | `smallint` | NO | `0` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |

**Constraints / FK**

- FK `tipo_telefono_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `tipo_telefono_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `tipo_telefono_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- PK `tipo_telefono_pkey`: PRIMARY KEY (id)
- UNIQUE `tipo_telefono_codigo_key`: UNIQUE (codigo)

**Índices parciales / únicos relevantes**

- `tipo_telefono_codigo_key`: CREATE UNIQUE INDEX tipo_telefono_codigo_key ON public.tipo_telefono USING btree (codigo)

**Triggers (sin auditoría)**

- `trg_no_delete_tipo_telefono` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_tipo_telefono_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `fn_es_super_admin()`
- **`pol_tipo_telefono_select`** (`SELECT`, roles: {authenticated})
  - USING: `(fecha_eliminacion IS NULL)`
- **`pol_tipo_telefono_update`** (`UPDATE`, roles: {authenticated})
  - USING: `fn_es_super_admin()`
  - WITH CHECK: `fn_es_super_admin()`

### `usuario_otp`

RLS activo: sí (forzado: no) | políticas: 0

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `usuario_id` | `uuid` | NO |  |
| `codigo_hash` | `text` | NO |  |
| `proposito` | `character varying(60)` | NO | `'ACCION_SENSIBLE'::character varying` |
| `expira_en` | `timestamp with time zone` | NO |  |
| `usado_en` | `timestamp with time zone` | sí |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |

**Constraints / FK**

- FK `usuario_otp_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `usuario_otp_pkey`: PRIMARY KEY (id)

### `usuario_rol`

RLS activo: sí (forzado: no) | políticas: 2

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `usuario_id` | `uuid` | NO |  |
| `iglesia_id` | `uuid` | sí |  |
| `rol` | `rol_sistema_enum` | NO |  |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `es_principal` | `boolean` | NO | `false` |

**Constraints / FK**

- CHECK `chk_es_principal_solo_super_admin`: CHECK (((rol = 'SUPER_ADMIN'::rol_sistema_enum) OR (NOT es_principal)))
- CHECK `chk_rol_iglesia`: CHECK ((((rol = 'SUPER_ADMIN'::rol_sistema_enum) AND (iglesia_id IS NULL)) OR ((rol <> 'SUPER_ADMIN'::rol_sistema_enum) AND (iglesia_id IS NOT NULL))))
- FK `usuario_rol_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `usuario_rol_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `usuario_rol_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `usuario_rol_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `usuario_rol_usuario_id_fkey`: FOREIGN KEY (usuario_id) REFERENCES auth.users(id)
- PK `usuario_rol_pkey`: PRIMARY KEY (id)

**Triggers (sin auditoría)**

- `trg_no_delete_usuario_rol` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()
- `trg_validar_rol` BEFORE UPDATE → EXECUTE FUNCTION fn_validar_asignacion_rol()
- `trg_validar_rol` BEFORE INSERT → EXECUTE FUNCTION fn_validar_asignacion_rol()

**Políticas RLS**

- **`pol_usuario_rol_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IS NULL) OR fn_puede_asignar_rol_en(iglesia_id))`
- **`pol_usuario_rol_select`** (`SELECT`, roles: {authenticated})
  - USING: `((usuario_id = auth.uid()) OR ((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_operativo_en(iglesia_id)))`

### `visita_cdp`

RLS activo: sí (forzado: no) | políticas: 2

| columna | tipo | null | default |
|---|---|---|---|
| `id` | `uuid` | NO | `gen_random_uuid()` |
| `iglesia_id` | `uuid` | NO |  |
| `casa_de_paz_id` | `uuid` | NO |  |
| `red_id` | `uuid` | NO |  |
| `lider_red_id` | `uuid` | NO |  |
| `motivo` | `motivo_visita_enum` | NO |  |
| `aspectos` | `ARRAY` | NO | `'{}'::text[]` |
| `aspecto_otro_detalle` | `text` | sí |  |
| `observaciones` | `text` | sí |  |
| `fecha_visita` | `date` | NO |  |
| `hora_registro` | `timestamp with time zone` | NO | `now()` |
| `fecha_creacion` | `timestamp with time zone` | NO | `now()` |
| `fecha_actualizacion` | `timestamp with time zone` | sí |  |
| `creado_por` | `uuid` | sí |  |
| `actualizado_por` | `uuid` | sí |  |
| `fecha_eliminacion` | `timestamp with time zone` | sí |  |
| `eliminado_por` | `uuid` | sí |  |
| `tiene_adn_casa` | `boolean` | sí |  |
| `ensenanza_correcta` | `boolean` | sí |  |

**Constraints / FK**

- CHECK `chk_visita_cdp_aspectos`: CHECK ((aspectos <@ ARRAY['PUNTUALIDAD'::text, 'PARTICIPACION_ASISTENTES'::text, 'AMBIENTE_REUNION'::text, 'ORGANIZACION'::text, 'EVANGELISMO'::text, 'ENSENANZA'::text, 'LIDERAZGO'::text, 'AFIRMACION_NUEVOS'::text, 'OTRO'::text]))
- FK `visita_cdp_actualizado_por_fkey`: FOREIGN KEY (actualizado_por) REFERENCES auth.users(id)
- FK `visita_cdp_casa_de_paz_id_fkey`: FOREIGN KEY (casa_de_paz_id) REFERENCES casa_de_paz(id)
- FK `visita_cdp_creado_por_fkey`: FOREIGN KEY (creado_por) REFERENCES auth.users(id)
- FK `visita_cdp_eliminado_por_fkey`: FOREIGN KEY (eliminado_por) REFERENCES auth.users(id)
- FK `visita_cdp_iglesia_id_fkey`: FOREIGN KEY (iglesia_id) REFERENCES iglesia(id)
- FK `visita_cdp_lider_red_id_fkey`: FOREIGN KEY (lider_red_id) REFERENCES persona(id)
- FK `visita_cdp_red_id_fkey`: FOREIGN KEY (red_id) REFERENCES red(id)
- PK `visita_cdp_pkey`: PRIMARY KEY (id)

**Índices parciales / únicos relevantes**

- `idx_visita_cdp_cdp_fecha`: CREATE INDEX idx_visita_cdp_cdp_fecha ON public.visita_cdp USING btree (casa_de_paz_id, fecha_visita DESC) WHERE (fecha_eliminacion IS NULL)
- `idx_visita_cdp_red_fecha`: CREATE INDEX idx_visita_cdp_red_fecha ON public.visita_cdp USING btree (red_id, fecha_visita DESC) WHERE (fecha_eliminacion IS NULL)

**Triggers (sin auditoría)**

- `trg_no_delete_visita_cdp` BEFORE DELETE → EXECUTE FUNCTION fn_bloquear_delete()

**Políticas RLS**

- **`pol_visita_cdp_insert`** (`INSERT`, roles: {authenticated})
  - WITH CHECK: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND fn_es_lider_de_red(red_id))`
- **`pol_visita_cdp_select`** (`SELECT`, roles: {authenticated})
  - USING: `((iglesia_id IN ( SELECT fn_mis_iglesias() AS fn_mis_iglesias)) AND (fecha_eliminacion IS NULL))`
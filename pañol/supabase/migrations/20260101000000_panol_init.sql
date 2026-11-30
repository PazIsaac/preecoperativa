-- =============================================================================
-- Pañol · Gestión de herramientas — Esquema Supabase (PostgreSQL)
-- Migración inicial: roles, perfiles, catálogo, solicitudes, préstamos,
-- mantenimientos, reglamento, consultas, movimientos (auditoría), tesorería,
-- Row Level Security (RLS) y funciones RPC (security definer).
--
-- Convenciones:
--   * Texto de UI en español (igual que la app).
--   * Estados de herramienta/préstamo como en la v1.
--   * `auth.uid()`  -> uuid del usuario autenticado (Supabase Auth / GoTrue).
--   * Rol de negocio en `public.perfiles.rol` (NO en el JWT), resuelto por
--     `public.rol_actual()`.
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 0. Utilidades
-- ----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end; $$;

-- ----------------------------------------------------------------------------
-- 1. Roles
-- ----------------------------------------------------------------------------
create table public.roles (
  id          text primary key,
  nombre      text not null,
  descripcion text not null
);

comment on table public.roles is 'Catálogo de roles de negocio. Un usuario tiene exactamente uno en perfiles.rol.';

-- Contexto: COOPERATIVA DE ALUMNOS. Los alumnos son socios del pañol.
insert into public.roles (id, nombre, descripcion) values
  ('administrador', 'Administrador',        'Puede hacer todo: editar, gestionar usuarios, ver KPI, informe de seguimiento y tesorería.'),
  ('director',      'Director',             'Miembro de la dirección; puede ver todo (incl. KPI, informe de seguimiento e informe financiero) pero no editar.'),
  ('encargado',     'Encargado del pañol',  'Opera el pañol: edita herramientas, préstamos, mantenimientos y solicitudes; NO ve KPI ni informe de seguimiento.'),
  ('profesor',      'Profesor',             'Usuario docente; consulta disponibilidad, ve sus préstamos y confirma solicitudes de alumnos.'),
  ('alumno',        'Alumno (socio)',       'Socio de la cooperativa; consulta disponibilidad, crea solicitudes y acepta/rechaza las dirigidas a él.'),
  ('tesorero',      'Tesorero',             'Función diferente: cuotas sociales de socios, presupuesto, registro/validación de gastos e informe económico para la asamblea. No ve KPI ni informe de seguimiento.');

-- ----------------------------------------------------------------------------
-- 2. Perfiles (1:1 con auth.users)
-- ----------------------------------------------------------------------------
create table public.perfiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  rol          text not null references public.roles (id) default 'alumno',
  nombre       text not null,
  apellido     text not null default '',
  identificador text,                 -- legajo (profesor D-01), nº de alumno, etc.
  email        text,
  activo       boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

comment on table public.perfiles is 'Datos de negocio del usuario; el rol NO sale del cliente, se resuelve server-side. Contexto: cooperativa de alumnos; los roles alumno son socios.';
comment on column public.perfiles.identificador is 'Identificador institucional no sensible (ej. D-01 profesor, nº de socio del alumno).';

create trigger perfiles_set_updated_at
  before update on public.perfiles
  for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 3. Resolución de rol (security definer para usar dentro de RLS sin recursión)
-- ----------------------------------------------------------------------------
create or replace function public.rol_actual()
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select p.rol from public.perfiles p where p.id = auth.uid() and p.activo;
$$;

create or replace function public.es_administrador() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() = 'administrador', false);
$$;

create or replace function public.es_director() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() = 'director', false);
$$;

create or replace function public.es_encargado() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() = 'encargado', false);
$$;

create or replace function public.es_profesor() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() = 'profesor', false);
$$;

create or replace function public.es_alumno() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() = 'alumno', false);
$$;

create or replace function public.es_tesorero() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() = 'tesorero', false);
$$;

-- administrador + encargado pueden editar operación del pañol
create or replace function public.puede_editar_panol() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() in ('administrador','encargado'), false);
$$;

-- administrador + director ven KPI e informe de seguimiento
create or replace function public.ve_indicadores() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.rol_actual() in ('administrador','director'), false);
$$;

-- quien NO es anónimo
create or replace function public.esta_autenticado() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select auth.uid() is not null;
$$;

-- ----------------------------------------------------------------------------
-- 4. Alta automática de perfil al registrarse (Supabase Auth trigger)
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  -- NUNCA abortar la creación del usuario de auth por un problema de perfil.
  -- (evita GoTrue «Database error querying schema»); el perfil se puede sincronizar luego.
  begin
    insert into public.perfiles (id, rol, nombre, apellido, email)
    values (
      new.id,
      case when exists (select 1 from public.roles r
                        where r.id = coalesce(nullif(new.raw_user_meta_data ->> 'rol',''),'alumno'))
           then coalesce(nullif(new.raw_user_meta_data ->> 'rol',''),'alumno') else 'alumno' end,
      coalesce(nullif(new.raw_user_meta_data ->> 'nombre', ''), split_part(coalesce(new.email,'usuario'), '@', 1)),
      coalesce(new.raw_user_meta_data ->> 'apellido', ''),
      new.email
    )
    on conflict (id) do nothing;
  exception when others then
    raise warning 'handle_new_user: no se pudo crear perfil para % (%)', new.id, sqlerrm;
  end;
  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Protección anti-escalada: solo un administrador puede cambiar `rol` o `activo`.
-- Excepción: roles de SERVIDOR confiables (service_role / secret, superusuario) para
-- operaciones administrativas server-side como `npm run seed-users`. auth.uid() es null
-- con service_role, por eso es_administrador() sería false y bloquearía el seed.
-- NOTA: NO security definer aquí; necesitamos current_user real del llamante.
create or replace function public.protect_perfil_rol()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_role text := current_setting('request.jwt.claim.role', true);
begin
  if (new.rol is distinct from old.rol or new.activo is distinct from old.activo)
     and not public.es_administrador()
     and coalesce(v_role, '') not in ('service_role','supabase_admin')
     and current_user not in ('postgres','service_role','supabase_admin') then
    raise exception 'Solo un administrador puede cambiar el rol o el estado de un usuario';
  end if;
  return new;
end; $$;

create trigger perfiles_protect_rol
  before update on public.perfiles
  for each row execute function public.protect_perfil_rol();

-- ----------------------------------------------------------------------------
-- 5. Categorías y herramientas
-- ----------------------------------------------------------------------------
create table public.categorias (
  id     text primary key,
  nombre text not null unique
);

insert into public.categorias (id, nombre) values
  ('electricas','Eléctricas'), ('maquinas','Máquinas'), ('manuales','Manuales'), ('medicion','Medición');

create type public.estado_herramienta as enum
  ('Disponible','En uso','En mantenimiento','Fuera de servicio');

create table public.herramientas (
  codigo       text primary key,
  nombre       text not null check (char_length(nombre) between 3 and 60),
  categoria_id text not null references public.categorias (id) default 'manuales',
  ubicacion    text not null default 'Sin ubicación',
  estado       public.estado_herramienta not null default 'Disponible',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint herramientas_codigo_formato check (codigo ~ '^H-[0-9]{2,3}$')
);

comment on table public.herramientas is 'Pañol. Baja lógica: estado Fuera de servicio; no se borra el historial.';

create trigger herramientas_set_updated_at
  before update on public.herramientas
  for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 6. Solicitudes (nuevo: alumnos solicitan; profesor confirma; alumno acepta)
-- ----------------------------------------------------------------------------
create type public.estado_solicitud as enum
  ('pendiente','confirmada_profesor','aceptada','rechazada','cancelada','convertida_prestamo');

create table public.solicitudes (
  id                   uuid primary key default gen_random_uuid(),
  herramienta_codigo   text not null references public.herramientas (codigo),
  solicitante_id       uuid not null references public.perfiles (id),
  creado_por           uuid not null references public.perfiles (id) default auth.uid(),
  profesor_confirmador_id uuid references public.perfiles (id),
  estado               public.estado_solicitud not null default 'pendiente',
  motivo               text check (motivo is null or char_length(motivo) <= 500),
  fecha_deseada        date,
  confirmada_en        timestamptz,
  aceptada_en          timestamptz,
  rechazada_en         timestamptz,
  rechazo_motivo       text check (rechazo_motivo is null or char_length(rechazo_motivo) <= 500),
  prestamo_id          text,   -- FK lógica a prestamos.id (se setea al convertir)
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

create index solicitudes_solicitante_idx on public.solicitudes (solicitante_id);
create index solicitudes_estado_idx on public.solicitudes (estado);
create index solicitudes_herramienta_idx on public.solicitudes (herramienta_codigo);

create trigger solicitudes_set_updated_at
  before update on public.solicitudes
  for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 7. Préstamos
-- ----------------------------------------------------------------------------
create type public.estado_prestamo as enum ('activo','devuelto','cancelado');

create table public.prestamos (
  id               text primary key,                 -- P-01, P-02...
  herramienta_codigo text not null references public.herramientas (codigo),
  responsable_id   uuid not null references public.perfiles (id),  -- profesor o alumno
  registrado_por   uuid references public.perfiles (id) default auth.uid(),
  solicitud_id     uuid references public.solicitudes (id),
  prevista         date not null,
  real             date,                              -- fecha real de devolución
  devuelto_en      timestamptz,                       -- cuándo se registró la devolución
  estado           public.estado_prestamo not null default 'activo',
  obs              text check (obs is null or char_length(obs) <= 200),
  creado_en        timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create index prestamos_herramienta_idx on public.prestamos (herramienta_codigo);
create index prestamos_responsable_idx on public.prestamos (responsable_id);
create index prestamos_estado_idx on public.prestamos (estado);

create trigger prestamos_set_updated_at
  before update on public.prestamos
  for each row execute function public.set_updated_at();

-- estado efectivo: 'vencido' se calcula, no se persiste
create or replace view public.prestamos_estado
with (security_invoker = true) as
select p.*,
       case
         when p.estado = 'activo' and p.prevista < current_date then 'vencido'
         else p.estado::text
       end as estado_efectivo,
       case when p.estado = 'activo' and p.prevista < current_date
            then current_date - p.prevista else 0 end as dias_atraso
from public.prestamos p;

alter table public.solicitudes
  add constraint solicitudes_prestamo_fk foreign key (prestamo_id) references public.prestamos (id);

-- ----------------------------------------------------------------------------
-- 8. Mantenimientos
-- ----------------------------------------------------------------------------
create table public.mantenimientos (
  id               bigint generated always as identity primary key,
  herramienta_codigo text not null references public.herramientas (codigo),
  motivo           text not null check (motivo in ('Falla eléctrica','Rotura','Desgaste','Otro')),
  descripcion      text check (descripcion is null or char_length(descripcion) <= 500),
  inicio           date not null default current_date,
  fin              date,
  costo            numeric(12,2) check (costo is null or costo >= 0),
  registrado_por   uuid references public.perfiles (id) default auth.uid(),
  created_at       timestamptz not null default now()
);

create index mantenimientos_herramienta_idx on public.mantenimientos (herramienta_codigo);

-- ----------------------------------------------------------------------------
-- 9. Consultas (KPI "profesores que consultan")
-- ----------------------------------------------------------------------------
create table public.consultas (
  id         bigint generated always as identity primary key,
  usuario_id uuid references public.perfiles (id) default auth.uid(),
  termino    text,
  created_at timestamptz not null default now()
);
create index consultas_usuario_idx on public.consultas (usuario_id);

-- ----------------------------------------------------------------------------
-- 10. Movimientos (auditoría; KPI4 "registro el mismo día")
-- ----------------------------------------------------------------------------
create table public.movimientos (
  id             bigint generated always as identity primary key,
  tabla          text not null,
  registro_id    text not null,
  accion         text not null,
  evento_en      timestamptz not null default now(),
  registrado_en  timestamptz not null default now(),
  usuario_id     uuid,
  datos          jsonb not null default '{}'::jsonb
);
create index movimientos_tabla_idx on public.movimientos (tabla);
create index movimientos_evento_idx on public.movimientos (evento_en);

create or replace function public.fn_movimiento()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_id text; v_datos jsonb; v_usuario uuid;
begin
  v_datos := case when TG_OP = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
  v_id := coalesce(v_datos ->> 'id', v_datos ->> 'codigo', v_datos ->> 'registro_id', '');
  v_usuario := auth.uid();
  insert into public.movimientos (tabla, registro_id, accion, evento_en, registrado_en, usuario_id, datos)
  values (TG_TABLE_NAME, v_id, TG_OP, now(), now(), v_usuario, v_datos);
  return null;
end; $$;

create trigger mov_herramientas after insert or update or delete on public.herramientas
  for each row execute function public.fn_movimiento();
create trigger mov_prestamos after insert or update or delete on public.prestamos
  for each row execute function public.fn_movimiento();
create trigger mov_mantenimientos after insert or update or delete on public.mantenimientos
  for each row execute function public.fn_movimiento();
create trigger mov_solicitudes after insert or update or delete on public.solicitudes
  for each row execute function public.fn_movimiento();

-- ----------------------------------------------------------------------------
-- 11. Reglamento del pañol (texto normativo versionado en DB)
-- ----------------------------------------------------------------------------
create table public.reglamento (
  id       text primary key,
  articulo int  not null,
  titulo   text not null,
  texto    text not null
);

-- ----------------------------------------------------------------------------
-- 12. Tesorería (rol tesorero: función diferente)
-- ----------------------------------------------------------------------------
create type public.tipo_gasto as enum ('compra_herramienta','mantenimiento','insumos','otros');

create table public.presupuestos (
  id     bigint generated always as identity primary key,
  anio   int not null unique,
  monto  numeric(14,2) not null check (monto >= 0),
  notas  text
);

create table public.gastos (
  id               bigint generated always as identity primary key,
  fecha            date not null default current_date,
  tipo             public.tipo_gasto not null default 'otros',
  monto            numeric(12,2) not null check (monto >= 0),
  descripcion      text check (descripcion is null or char_length(descripcion) <= 500),
  herramienta_codigo text references public.herramientas (codigo),
  proveedor        text check (proveedor is null or char_length(proveedor) <= 200),
  registrado_por   uuid references public.perfiles (id) default auth.uid(),
  created_at       timestamptz not null default now()
);
create index gastos_tipo_idx on public.gastos (tipo);

create trigger mov_gastos after insert or update or delete on public.gastos
  for each row execute function public.fn_movimiento();

-- Cuotas sociales de socios (cooperativa de alumnos) — función del tesorero
create type public.estado_cuota as enum ('pendiente','pagada','vencida','exenta');

create table public.cuotas_sociales (
  id             bigint generated always as identity primary key,
  perfil_id      uuid not null references public.perfiles (id),   -- socio (alumno)
  periodo        text not null,                                   -- ej. '2026-01', '2026', 'cuota-ingreso'
  monto          numeric(12,2) not null check (monto >= 0),
  estado         public.estado_cuota not null default 'pendiente',
  fecha_pago     date,
  registrado_por uuid references public.perfiles (id) default auth.uid(),
  created_at     timestamptz not null default now(),
  unique (perfil_id, periodo)
);
create index cuotas_perfil_idx on public.cuotas_sociales (perfil_id);
create index cuotas_estado_idx on public.cuotas_sociales (estado);

-- =============================================================================
-- ROW LEVEL SECURITY
-- =============================================================================

alter table public.roles         enable row level security;
alter table public.perfiles      enable row level security;
alter table public.categorias    enable row level security;
alter table public.herramientas  enable row level security;
alter table public.solicitudes   enable row level security;
alter table public.prestamos     enable row level security;
alter table public.mantenimientos enable row level security;
alter table public.consultas     enable row level security;
alter table public.movimientos   enable row level security;
alter table public.reglamento    enable row level security;
alter table public.presupuestos  enable row level security;
alter table public.gastos        enable row level security;
alter table public.cuotas_sociales enable row level security;

-- roles ------------------------------------------------------------------
create policy roles_select on public.roles for select to authenticated using (true);
create policy roles_admin  on public.roles for all    to authenticated
  using (public.es_administrador()) with check (public.es_administrador());

-- perfiles ---------------------------------------------------------------
create policy perfiles_select on public.perfiles for select to authenticated using (true);
create policy perfiles_update_own on public.perfiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
create policy perfiles_admin on public.perfiles for all to authenticated
  using (public.es_administrador()) with check (public.es_administrador());

-- categorias -------------------------------------------------------------
create policy categorias_select on public.categorias for select to authenticated using (true);
create policy categorias_edit on public.categorias for all to authenticated
  using (public.puede_editar_panol()) with check (public.puede_editar_panol());
create policy categorias_admin_delete on public.categorias for delete to authenticated
  using (public.es_administrador());

-- herramientas -----------------------------------------------------------
create policy herramientas_select on public.herramientas for select to authenticated using (true);
create policy herramientas_insert on public.herramientas for insert to authenticated
  with check (public.puede_editar_panol());
create policy herramientas_update on public.herramientas for update to authenticated
  using (public.puede_editar_panol()) with check (public.puede_editar_panol());
create policy herramientas_delete on public.herramientas for delete to authenticated
  using (public.es_administrador());   -- baja lógica preferida; borrado real solo admin

-- solicitudes ------------------------------------------------------------
create policy solicitudes_select on public.solicitudes for select to authenticated using (
  public.rol_actual() in ('administrador','director','encargado','profesor')
  or solicitante_id = auth.uid()
  or creado_por = auth.uid()
  or profesor_confirmador_id = auth.uid()
);
-- creación segura: estado inicial forzado; no se puede autoconfirmar/autoaceptar
create policy solicitudes_insert on public.solicitudes for insert to authenticated with check (
  estado = 'pendiente'
  and profesor_confirmador_id is null
  and confirmada_en is null and aceptada_en is null and rechazada_en is null
  and prestamo_id is null
  and (
    solicitante_id = auth.uid()
    or public.rol_actual() in ('administrador','encargado','profesor')  -- pedido en nombre de otro
  )
  and creado_por = auth.uid()
);
-- updates de transición se hacen vía funciones RPC security definer; solo admin edita directo
create policy solicitudes_admin on public.solicitudes for all to authenticated
  using (public.es_administrador()) with check (public.es_administrador());
create policy solicitudes_delete_admin on public.solicitudes for delete to authenticated
  using (public.es_administrador());

-- prestamos --------------------------------------------------------------
create policy prestamos_select on public.prestamos for select to authenticated using (
  public.rol_actual() in ('administrador','director','encargado')
  or responsable_id = auth.uid()
  or registrado_por = auth.uid()
);
create policy prestamos_insert on public.prestamos for insert to authenticated
  with check (public.puede_editar_panol());
create policy prestamos_update on public.prestamos for update to authenticated
  using (public.puede_editar_panol()) with check (public.puede_editar_panol());
create policy prestamos_delete on public.prestamos for delete to authenticated
  using (public.es_administrador());

-- mantenimientos ---------------------------------------------------------
create policy mantenimientos_select on public.mantenimientos for select to authenticated using (true);
create policy mantenimientos_insert on public.mantenimientos for insert to authenticated
  with check (public.puede_editar_panol());
create policy mantenimientos_update on public.mantenimientos for update to authenticated
  using (public.puede_editar_panol()) with check (public.puede_editar_panol());
create policy mantenimientos_delete on public.mantenimientos for delete to authenticated
  using (public.es_administrador());

-- consultas --------------------------------------------------------------
create policy consultas_select on public.consultas for select to authenticated using (
  usuario_id = auth.uid() or public.ve_indicadores()
);
create policy consultas_insert on public.consultas for insert to authenticated
  with check (usuario_id = auth.uid());
create policy consultas_delete_admin on public.consultas for delete to authenticated
  using (public.es_administrador());

-- movimientos ------------------------------------------------------------
create policy movimientos_select on public.movimientos for select to authenticated
  using (public.ve_indicadores());   -- auditoría cruda solo admin + director
-- inserción solo por triggers (security definer); sin policy de insert/update/delete

-- reglamento -------------------------------------------------------------
create policy reglamento_select on public.reglamento for select to authenticated using (true);
create policy reglamento_admin on public.reglamento for all to authenticated
  using (public.es_administrador()) with check (public.es_administrador());

-- presupuestos / gastos (tesorero) ---------------------------------------
create policy presupuestos_select on public.presupuestos for select to authenticated using (
  public.es_administrador() or public.es_tesorero() or public.es_director()
);
create policy presupuestos_edit on public.presupuestos for all to authenticated
  using (public.es_administrador() or public.es_tesorero())
  with check (public.es_administrador() or public.es_tesorero());

create policy gastos_select on public.gastos for select to authenticated using (
  public.es_administrador() or public.es_tesorero() or public.es_director()
);
create policy gastos_insert on public.gastos for insert to authenticated
  with check (public.es_administrador() or public.es_tesorero());
create policy gastos_update on public.gastos for update to authenticated
  using (public.es_administrador() or public.es_tesorero())
  with check (public.es_administrador() or public.es_tesorero());
create policy gastos_delete on public.gastos for delete to authenticated
  using (public.es_administrador());

-- cuotas sociales: socio ve su propia cuota; tesorero/admin/director gestionan
create policy cuotas_select on public.cuotas_sociales for select to authenticated using (
  perfil_id = auth.uid() or public.es_administrador() or public.es_tesorero() or public.es_director()
);
create policy cuotas_edit on public.cuotas_sociales for all to authenticated
  using (public.es_administrador() or public.es_tesorero())
  with check (public.es_administrador() or public.es_tesorero());

-- ----------------------------------------------------------------------------
-- RPC tesorería: cuotas sociales (función diferente del tesorero)
-- ----------------------------------------------------------------------------
create or replace function public.registrar_pago_cuota(p_cuota bigint, p_fecha date default null)
returns public.cuotas_sociales
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_c public.cuotas_sociales;
begin
  if not (public.es_administrador() or public.es_tesorero()) then raise exception 'no autorizado'; end if;
  update public.cuotas_sociales
     set estado='pagada', fecha_pago=coalesce(p_fecha, current_date), registrado_por=auth.uid()
   where id = p_cuota returning * into v_c;
  if v_c.id is null then raise exception 'cuota inexistente'; end if;
  return v_c;
end; $$;

create or replace function public.crear_cuota(p_perfil uuid, p_periodo text, p_monto numeric)
returns public.cuotas_sociales
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_c public.cuotas_sociales;
begin
  if not (public.es_administrador() or public.es_tesorero()) then raise exception 'no autorizado'; end if;
  insert into public.cuotas_sociales (perfil_id, periodo, monto, registrado_por)
  values (p_perfil, p_periodo, p_monto, auth.uid()) returning * into v_c;
  return v_c;
end; $$;

-- =============================================================================
-- FUNCIONES RPC (security definer) — transiciones de estado e indicadores
-- =============================================================================

-- Registrar una consulta (KPI profesores que consultan) -------------------
create or replace function public.registrar_consulta(p_termino text default null)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'no autenticado'; end if;
  insert into public.consultas (usuario_id, termino) values (auth.uid(), p_termino);
end; $$;

-- Crear solicitud ---------------------------------------------------------
create or replace function public.crear_solicitud(
  p_herramienta text,
  p_motivo text default null,
  p_fecha_deseada date default null,
  p_solicitante uuid default null
) returns public.solicitudes
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid(); v_solicitante uuid; v_sol public.solicitudes; v_rol_solicitante text;
begin
  if v_uid is null then raise exception 'no autenticado'; end if;
  if not exists (select 1 from public.herramientas where codigo = p_herramienta) then
    raise exception 'herramienta inexistente';
  end if;
  v_solicitante := coalesce(p_solicitante, v_uid);
  if v_solicitante <> v_uid and public.rol_actual() not in ('administrador','encargado','profesor') then
    raise exception 'no autorizado a crear solicitudes en nombre de otro';
  end if;
  insert into public.solicitudes (herramienta_codigo, solicitante_id, creado_por, motivo, fecha_deseada, estado)
  values (p_herramienta, v_solicitante, v_uid, p_motivo, p_fecha_deseada, 'pendiente')
  returning * into v_sol;
  return v_sol;
end; $$;

-- Confirmar solicitud (profesor/admin) ------------------------------------
create or replace function public.confirmar_solicitud(p_id uuid)
returns public.solicitudes
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitudes;
begin
  if public.rol_actual() not in ('profesor','administrador') then
    raise exception 'solo profesores o administradores confirman solicitudes';
  end if;
  update public.solicitudes
     set estado = 'confirmada_profesor',
         profesor_confirmador_id = auth.uid(),
         confirmada_en = now()
   where id = p_id and estado = 'pendiente'
   returning * into v_sol;
  if v_sol.id is null then raise exception 'solicitud inexistente o no está pendiente'; end if;
  return v_sol;
end; $$;

-- Aceptar solicitud (alumno solicitante; o admin) -------------------------
create or replace function public.aceptar_solicitud(p_id uuid)
returns public.solicitudes
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitudes;
begin
  select * into v_sol from public.solicitudes where id = p_id for update;
  if v_sol.id is null then raise exception 'solicitud inexistente'; end if;
  if v_sol.solicitante_id <> auth.uid() and public.rol_actual() <> 'administrador' then
    raise exception 'solo el solicitante (o admin) acepta la solicitud';
  end if;
  if v_sol.estado <> 'confirmada_profesor' then
    raise exception 'la solicitud debe estar confirmada por un profesor antes de aceptarla';
  end if;
  update public.solicitudes set estado = 'aceptada', aceptada_en = now()
   where id = p_id returning * into v_sol;
  return v_sol;
end; $$;

-- Rechazar solicitud (profesor confirma->rechaza; alumno rechaza; admin) --
create or replace function public.rechazar_solicitud(p_id uuid, p_motivo text default null)
returns public.solicitudes
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitudes; v_rol text := public.rol_actual();
begin
  select * into v_sol from public.solicitudes where id = p_id for update;
  if v_sol.id is null then raise exception 'solicitud inexistente'; end if;
  if v_sol.estado not in ('pendiente','confirmada_profesor') then
    raise exception 'no se puede rechazar en este estado';
  end if;
  if not (v_rol in ('profesor','administrador') or v_sol.solicitante_id = auth.uid()) then
    raise exception 'no autorizado';
  end if;
  update public.solicitudes set estado='rechazada', rechazada_en=now(), rechazo_motivo=p_motivo
   where id=p_id returning * into v_sol;
  return v_sol;
end; $$;

-- Cancelar solicitud (solicitante/admin) ----------------------------------
create or replace function public.cancelar_solicitud(p_id uuid)
returns public.solicitudes
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitudes;
begin
  select * into v_sol from public.solicitudes where id = p_id for update;
  if v_sol.id is null then raise exception 'solicitud inexistente'; end if;
  if v_sol.solicitante_id <> auth.uid() and public.rol_actual() <> 'administrador' then
    raise exception 'no autorizado';
  end if;
  if v_sol.estado in ('convertida_prestamo','cancelada','rechazada') then
    raise exception 'no se puede cancelar en este estado';
  end if;
  update public.solicitudes set estado='cancelada' where id=p_id returning * into v_sol;
  return v_sol;
end; $$;

-- Convertir solicitud aceptada en préstamo (encargado/admin) --------------
create or replace function public.convertir_solicitud_en_prestamo(
  p_solicitud uuid,
  p_prevista  date,
  p_obs       text default null
) returns public.prestamos
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitudes; v_pres public.prestamos; v_nid text; v_n int;
begin
  if not public.puede_editar_panol() then raise exception 'no autorizado'; end if;
  select * into v_sol from public.solicitudes where id = p_solicitud for update;
  if v_sol.id is null then raise exception 'solicitud inexistente'; end if;
  if v_sol.estado <> 'aceptada' then raise exception 'la solicitud no está aceptada'; end if;
  -- herramienta disponible?
  if (select estado from public.herramientas where codigo = v_sol.herramienta_codigo) <> 'Disponible' then
    raise exception 'la herramienta no está disponible';
  end if;
  select coalesce(max((substring(id from 'P-([0-9]+)'))::int),0)+1 into v_n from public.prestamos;
  v_nid := 'P-' || lpad(v_n::text, 2, '0');
  insert into public.prestamos (id, herramienta_codigo, responsable_id, registrado_por, solicitud_id, prevista, obs, estado)
  values (v_nid, v_sol.herramienta_codigo, v_sol.solicitante_id, auth.uid(), v_sol.id, p_prevista, p_obs, 'activo')
  returning * into v_pres;
  update public.herramientas set estado='En uso' where codigo = v_sol.herramienta_codigo;
  update public.solicitudes set estado='convertida_prestamo', prestamo_id=v_nid where id = v_sol.id;
  return v_pres;
end; $$;

-- Registrar préstamo directo (encargado/admin; flujo original v1) ---------
create or replace function public.registrar_prestamo(
  p_herramienta text,
  p_responsable uuid,
  p_prevista    date,
  p_obs         text default null
) returns public.prestamos
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_pres public.prestamos; v_nid text; v_n int;
begin
  if not public.puede_editar_panol() then raise exception 'no autorizado'; end if;
  if p_prevista < current_date then raise exception 'la fecha no puede ser anterior a hoy'; end if;
  if (select estado from public.herramientas where codigo = p_herramienta) <> 'Disponible' then
    raise exception 'la herramienta no está disponible';
  end if;
  if not exists (select 1 from public.perfiles where id = p_responsable and activo) then
    raise exception 'responsable inexistente';
  end if;
  select coalesce(max((substring(id from 'P-([0-9]+)'))::int),0)+1 into v_n from public.prestamos;
  v_nid := 'P-' || lpad(v_n::text, 2, '0');
  insert into public.prestamos (id, herramienta_codigo, responsable_id, registrado_por, prevista, obs, estado)
  values (v_nid, p_herramienta, p_responsable, auth.uid(), p_prevista, p_obs, 'activo')
  returning * into v_pres;
  update public.herramientas set estado='En uso' where codigo = p_herramienta;
  return v_pres;
end; $$;

-- Devolver préstamo (encargado/admin) -------------------------------------
create or replace function public.devolver_prestamo(
  p_id text, p_estado_herramienta public.estado_herramienta default 'Disponible', p_real date default null
) returns public.prestamos
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_pres public.prestamos;
begin
  if not public.puede_editar_panol() then raise exception 'no autorizado'; end if;
  update public.prestamos
     set estado='devuelto', real=coalesce(p_real, current_date), devuelto_en=now()
   where id = p_id and estado='activo'
   returning * into v_pres;
  if v_pres.id is null then raise exception 'préstamo inexistente o no activo'; end if;
  update public.herramientas set estado = p_estado_herramienta where codigo = v_pres.herramienta_codigo;
  return v_pres;
end; $$;

-- Cancelar préstamo (encargado/admin) -------------------------------------
create or replace function public.cancelar_prestamo(p_id text)
returns public.prestamos
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_pres public.prestamos;
begin
  if not public.puede_editar_panol() then raise exception 'no autorizado'; end if;
  update public.prestamos set estado='cancelado'
   where id = p_id and estado='activo' returning * into v_pres;
  if v_pres.id is null then raise exception 'préstamo inexistente o no activo'; end if;
  update public.herramientas set estado='Disponible' where codigo = v_pres.herramienta_codigo;
  return v_pres;
end; $$;

-- Mantenimiento: registrar / cerrar (encargado/admin) ---------------------
create or replace function public.registrar_mantenimiento(
  p_herramienta text, p_motivo text, p_descripcion text default null, p_costo numeric default null
) returns public.mantenimientos
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_m public.mantenimientos;
begin
  if not public.puede_editar_panol() then raise exception 'no autorizado'; end if;
  insert into public.mantenimientos (herramienta_codigo, motivo, descripcion, costo, registrado_por)
  values (p_herramienta, p_motivo, p_descripcion, p_costo, auth.uid()) returning * into v_m;
  update public.herramientas set estado='En mantenimiento'
   where codigo = p_herramienta and estado <> 'Fuera de servicio';
  return v_m;
end; $$;

create or replace function public.cerrar_mantenimiento(p_id bigint, p_costo numeric default null)
returns public.mantenimientos
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_m public.mantenimientos;
begin
  if not public.puede_editar_panol() then raise exception 'no autorizado'; end if;
  update public.mantenimientos set fin = current_date, costo = coalesce(p_costo, costo)
   where id = p_id and fin is null returning * into v_m;
  if v_m.id is null then raise exception 'mantenimiento inexistente o ya cerrado'; end if;
  update public.herramientas set estado='Disponible'
   where codigo = v_m.herramienta_codigo
     and estado = 'En mantenimiento'
     and not exists (select 1 from public.mantenimientos m
                     where m.herramienta_codigo = v_m.herramienta_codigo and m.fin is null and m.id <> v_m.id)
     and not exists (select 1 from public.prestamos p
                     where p.herramienta_codigo = v_m.herramienta_codigo and p.estado='activo');
  return v_m;
end; $$;

-- ----------------------------------------------------------------------------
-- INDICADORES (solo administrador + director) — KPI dashboard & seguimiento
-- ----------------------------------------------------------------------------
create or replace function public.color_kpi(p_valor numeric, p_meta numeric, p_alto boolean)
returns text language sql immutable as $$
  select case
    when p_valor is null then 'Gris'
    when (case when p_alto then p_meta - p_valor else p_valor - p_meta end) <= 0 then 'Verde'
    when (case when p_alto then p_meta - p_valor else p_valor - p_meta end) <= 10 then 'Amarillo'
    else 'Rojo' end;
$$;

-- KPI 1..4 igual que v1; KPI4 ahora computado desde `movimientos` (antes simulado).
create or replace function public.kpi_tablero()
returns table(
  orden int, nombre text, valor numeric, meta numeric, meta_texto text,
  detalle text, color text, etiqueta text
) language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_n int; v_disp int; v_dev int; v_tarde int;
  v_prof_total int; v_prof_consulta int;
  v_mov int; v_mov_mismo_dia int;
  v1 numeric; v2 numeric; v3 numeric; v4 numeric;
begin
  if not public.ve_indicadores() then
    raise exception 'no autorizado: tablero de KPI solo para administrador y director';
  end if;

  select count(*), count(*) filter (where estado='Disponible') into v_n, v_disp from public.herramientas;
  v1 := case when v_n>0 then round(v_disp::numeric / v_n * 100, 1) end;

  select count(*) into v_prof_total from public.perfiles where rol='profesor' and activo;
  select count(distinct c.usuario_id) into v_prof_consulta
    from public.consultas c join public.perfiles p on p.id=c.usuario_id
    where p.rol='profesor' and p.activo;
  v2 := case when v_prof_total>0 then round(v_prof_consulta::numeric / v_prof_total * 100, 1) end;

  select count(*), count(*) filter (where real > prevista) into v_dev, v_tarde
    from public.prestamos where estado='devuelto';
  v3 := case when v_dev>0 then round(v_tarde::numeric / v_dev * 100, 1) end;

  select count(*), count(*) filter (where evento_en::date = registrado_en::date) into v_mov, v_mov_mismo_dia
    from public.movimientos;
  v4 := case when v_mov>0 then round(v_mov_mismo_dia::numeric / v_mov * 100, 1) end;

  orden:=1; nombre:='Herramientas disponibles'; valor:=v1; meta:=80; meta_texto:='>= 80 %';
    detalle:=v_disp||' de '||v_n; color:=public.color_kpi(v1,80,true);
    etiqueta:=color||' – '||case color when 'Verde' then 'Cumple' when 'Amarillo' then 'En riesgo' when 'Rojo' then 'Crítico' else 'Sin datos' end;
    return next;
  orden:=2; nombre:='Profesores que consultan'; valor:=v2; meta:=80; meta_texto:='>= 80 %';
    detalle:=v_prof_consulta||' de '||v_prof_total; color:=public.color_kpi(v2,80,true);
    etiqueta:=color||' – '||case color when 'Verde' then 'Cumple' when 'Amarillo' then 'En riesgo' when 'Rojo' then 'Crítico' else 'Sin datos' end;
    return next;
  orden:=3; nombre:='Préstamos devueltos fuera de fecha'; valor:=v3; meta:=10; meta_texto:='<= 10 %';
    detalle:=v_tarde||' de '||v_dev||' cerrados'; color:=public.color_kpi(v3,10,false);
    etiqueta:=color||' – '||case color when 'Verde' then 'Cumple' when 'Amarillo' then 'En riesgo' when 'Rojo' then 'Crítico' else 'Sin datos' end;
    return next;
  orden:=4; nombre:='Registro el mismo día'; valor:=v4; meta:=95; meta_texto:='>= 95 %';
    detalle:=v_mov_mismo_dia||' de '||v_mov||' movimientos'; color:=public.color_kpi(v4,95,true);
    etiqueta:=color||' – '||case color when 'Verde' then 'Cumple' when 'Amarillo' then 'En riesgo' when 'Rojo' then 'Crítico' else 'Sin datos' end;
    return next;
end; $$;

-- Informe de seguimiento (solo administrador + director): por herramienta ---
create or replace function public.informe_seguimiento()
returns table(
  codigo text, nombre text, categoria text, estado text, ubicacion text,
  prestamo_activo boolean, responsable text, prevista date, dias_atraso int,
  prestamos_total int, devueltos_tarde int, mantenimientos_abiertos int,
  mantenimientos_total int, ultima_devolucion date, ultima_actividad timestamptz
) language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not public.ve_indicadores() then
    raise exception 'no autorizado: informe de seguimiento solo para administrador y director';
  end if;
  return query
  select h.codigo, h.nombre, c.nombre, h.estado::text, h.ubicacion,
    exists(select 1 from public.prestamos p where p.herramienta_codigo=h.codigo and p.estado='activo'),
    (select coalesce(per.apellido||', '||per.nombre, per.nombre) from public.prestamos p
       join public.perfiles per on per.id=p.responsable_id
      where p.herramienta_codigo=h.codigo and p.estado='activo' order by p.creado_en desc limit 1),
    (select p.prevista from public.prestamos p where p.herramienta_codigo=h.codigo and p.estado='activo'
       order by p.creado_en desc limit 1),
    coalesce((select max(current_date - p.prevista) from public.prestamos p
       where p.herramienta_codigo=h.codigo and p.estado='activo' and p.prevista < current_date),0)::int,
    (select count(*)::int from public.prestamos p where p.herramienta_codigo=h.codigo),
    (select count(*)::int from public.prestamos p where p.herramienta_codigo=h.codigo and p.estado='devuelto' and p.real>p.prevista),
    (select count(*)::int from public.mantenimientos m where m.herramienta_codigo=h.codigo and m.fin is null),
    (select count(*)::int from public.mantenimientos m where m.herramienta_codigo=h.codigo),
    (select max(p.real) from public.prestamos p where p.herramienta_codigo=h.codigo and p.estado='devuelto'),
    (select max(m.registrado_en) from public.movimientos m where m.tabla='prestamos' and m.datos->>'herramienta_codigo'=h.codigo)
  from public.herramientas h join public.categorias c on c.id=h.categoria_id
  order by h.codigo;
end; $$;

-- Informe financiero / económico para la asamblea (tesorero + admin; director lee)
create or replace function public.informe_financiero(p_anio int default null)
returns table(
  anio int, presupuesto numeric, ingresos_cuotas numeric, gastado numeric,
  disponible numeric, por_tipo jsonb, cuotas_pagadas int, cuotas_pendientes int
) language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_anio int := coalesce(p_anio, extract(year from current_date)::int);
begin
  if not (public.es_administrador() or public.es_tesorero() or public.es_director()) then
    raise exception 'no autorizado: informe financiero solo para administrador y tesorero';
  end if;
  return query
  with g as (
    select coalesce(sum(total_tipo),0) total,
           coalesce(jsonb_object_agg(tipo, total_tipo) filter (where tipo is not null), '{}'::jsonb) as por_tipo
    from (select tipo, sum(monto) total_tipo from public.gastos
          where extract(year from fecha)::int = v_anio group by tipo) t
  ),
  c as (
    select coalesce(sum(monto) filter (where estado='pagada'),0) pagado,
           count(*) filter (where estado='pagada')::int pagadas,
           count(*) filter (where estado in ('pendiente','vencida'))::int pendientes
    from public.cuotas_sociales
  ),
  p as (select coalesce((select pres.monto from public.presupuestos pres where pres.anio=v_anio),0) monto)
  select v_anio,
         p.monto,
         c.pagado,
         g.total,
         p.monto + c.pagado - g.total,
         g.por_tipo,
         c.pagadas,
         c.pendientes
  from g, c, p;
end; $$;

-- ----------------------------------------------------------------------------
-- GRANTS (Supabase expone `anon` y `authenticated`; todo pasa por RLS)
-- ----------------------------------------------------------------------------
grant usage on schema public to anon, authenticated;

grant select on public.roles, public.perfiles, public.categorias, public.herramientas,
  public.mantenimientos, public.reglamento, public.prestamos_estado
  to authenticated;

grant select, insert, update, delete on public.herramientas, public.categorias,
  public.solicitudes, public.prestamos, public.mantenimientos, public.reglamento,
  public.presupuestos, public.gastos, public.cuotas_sociales, public.perfiles, public.roles, public.consultas
  to authenticated;
grant select on public.movimientos to authenticated;

grant execute on function
  public.rol_actual(), public.es_administrador(), public.es_director(), public.es_encargado(),
  public.es_profesor(), public.es_alumno(), public.es_tesorero(), public.puede_editar_panol(),
  public.ve_indicadores(), public.esta_autenticado(), public.registrar_consulta(text),
  public.crear_solicitud(text,text,date,uuid), public.confirmar_solicitud(uuid),
  public.aceptar_solicitud(uuid), public.rechazar_solicitud(uuid,text), public.cancelar_solicitud(uuid),
  public.convertir_solicitud_en_prestamo(uuid,date,text),
  public.registrar_prestamo(text,uuid,date,text), public.devolver_prestamo(text,public.estado_herramienta,date),
  public.cancelar_prestamo(text),
  public.registrar_mantenimiento(text,text,text,numeric),
  public.cerrar_mantenimiento(bigint,numeric), public.kpi_tablero(), public.informe_seguimiento(),
  public.informe_financiero(int), public.registrar_pago_cuota(bigint,date), public.crear_cuota(uuid,text,numeric)
  to authenticated;

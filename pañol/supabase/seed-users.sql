-- =============================================================================
-- [D] FALLBACK SQL — usuarios de prueba, uno por cada rol. NO VERIFICADO.
--
-- ⚠️  La vía RECOMENDADA es `npm run seed-users` (scripts/crear-usuarios.mjs),
--     que usa la Supabase Auth Admin API y funciona contra cualquier versión.
--
-- Este SQL inserta directo en `auth.users` + `auth.identities`. El esquema de
-- `auth` es interno de Supabase y VARÍA entre versiones; revisá columnas NOT NULL
-- en tu proyecto. Requiere pgcrypto en schema `extensions` (Supabase lo trae).
-- Datos FICTICIOS. Contraseña inicial: Pañol-2026!  (cámbiala luego).
-- Contexto: cooperativa de alumnos.
-- =============================================================================

do $$
declare
  pw text := extensions.crypt('Pañol-2026!', extensions.gen_salt('bf'));
  inst uuid := '00000000-0000-0000-0000-000000000000';
begin

with u(uid, email, rol, nombre, apellido, identificador) as (
  values
    ('11111111-1111-1111-1111-111111111101','admin@coop.test',    'administrador','Ada', 'Admin','ADM-01'),
    ('11111111-1111-1111-1111-111111111102','director@coop.test', 'director',     'Dani','Director','DIR-01'),
    ('11111111-1111-1111-1111-111111111103','encargado@coop.test','encargado',    'Elsa','Encargada','ENC-01'),
    ('11111111-1111-1111-1111-111111111104','profesor@coop.test', 'profesor',     'Prof','Gómez','D-01'),
    ('11111111-1111-1111-1111-111111111105','alumno@coop.test',   'alumno',       'Al',  'Alumno','A-01'),
    ('11111111-1111-1111-1111-111111111106','alumno2@coop.test',  'alumno',       'Bea', 'Socia','A-02'),
    ('11111111-1111-1111-1111-111111111107','tesorero@coop.test', 'tesorero',     'Tati','Tesorera','TES-01')
)
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
select inst, uid::uuid, 'authenticated', 'authenticated', email, pw, now(),
       jsonb_build_object('provider','email','providers',array['email']),
       jsonb_build_object('rol',rol,'nombre',nombre,'apellido',apellido,'identificador',identificador,'sub',uid),
       now(), now()
from u
on conflict (id) do nothing;

with u(uid, email, rol, nombre, apellido, identificador) as (
  values
    ('11111111-1111-1111-1111-111111111101','admin@coop.test',    'administrador','Ada', 'Admin','ADM-01'),
    ('11111111-1111-1111-1111-111111111102','director@coop.test', 'director',     'Dani','Director','DIR-01'),
    ('11111111-1111-1111-1111-111111111103','encargado@coop.test','encargado',    'Elsa','Encargada','ENC-01'),
    ('11111111-1111-1111-1111-111111111104','profesor@coop.test', 'profesor',     'Prof','Gómez','D-01'),
    ('11111111-1111-1111-1111-111111111105','alumno@coop.test',   'alumno',       'Al',  'Alumno','A-01'),
    ('11111111-1111-1111-1111-111111111106','alumno2@coop.test',  'alumno',       'Bea', 'Socia','A-02'),
    ('11111111-1111-1111-1111-111111111107','tesorero@coop.test', 'tesorero',     'Tati','Tesorera','TES-01')
)
insert into auth.identities (user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at)
select uid::uuid,
       jsonb_build_object('sub',uid,'email',email,'email_verified',true,'rol',rol),
       'email', email, now(), now(), now()
from u
on conflict do nothing;

-- asegurar perfil/rol (el trigger on_auth_user_created también lo intenta)
with u(uid, email, rol, nombre, apellido, identificador) as (
  values
    ('11111111-1111-1111-1111-111111111101','admin@coop.test',    'administrador','Ada', 'Admin','ADM-01'),
    ('11111111-1111-1111-1111-111111111102','director@coop.test', 'director',     'Dani','Director','DIR-01'),
    ('11111111-1111-1111-1111-111111111103','encargado@coop.test','encargado',    'Elsa','Encargada','ENC-01'),
    ('11111111-1111-1111-1111-111111111104','profesor@coop.test', 'profesor',     'Prof','Gómez','D-01'),
    ('11111111-1111-1111-1111-111111111105','alumno@coop.test',   'alumno',       'Al',  'Alumno','A-01'),
    ('11111111-1111-1111-1111-111111111106','alumno2@coop.test',  'alumno',       'Bea', 'Socia','A-02'),
    ('11111111-1111-1111-1111-111111111107','tesorero@coop.test', 'tesorero',     'Tati','Tesorera','TES-01')
)
insert into public.perfiles (id, rol, nombre, apellido, identificador, email, activo)
select uid::uuid, rol, nombre, apellido, identificador, email, true from u
on conflict (id) do update
  set rol=excluded.rol, nombre=excluded.nombre, apellido=excluded.apellido,
      identificador=excluded.identificador, email=excluded.email, activo=true;

end $$;

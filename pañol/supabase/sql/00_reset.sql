-- =====================================================================
-- 00_reset.sql  ·  OPCIONAL y DESTRUCTIVO.
-- Usar SOLO si `public` quedó a medio aplicar (p.ej. ERROR 42P07 relation already exists).
-- Borra el schema `public`, lo recrea vacío y restablece permisos Supabase.
-- Los datos REALES en `public` se PIERDEN. (`auth` no se toca salvo el trigger nuestro.)
--
-- ORDEN: 00_reset -> 01_schema -> 02_seed -> 03_seed_users
-- =====================================================================

drop trigger if exists on_auth_user_created on auth.users;
drop trigger if exists perfiles_protect_rol on public.perfiles;

drop schema if exists public cascade;
create schema public;

-- permisos estándar de Supabase
grant usage on schema public to anon, authenticated, service_role;
grant all on schema public to postgres, service_role;
alter default privileges in schema public grant all on tables    to postgres, anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to postgres, anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to postgres, anon, authenticated, service_role;

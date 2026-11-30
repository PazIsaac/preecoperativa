-- =====================================================================
-- 04_reparar_auth.sql  ·  Reparar "Database error querying schema" en login.
-- Re-aplicar tras 01_schema (+02_seed). NO destructivo. Idempotente.
-- =====================================================================

-- 1) `handle_new_user`: versión MÍNIMA y a prueba de fallos. NUNCA aborta auth.
drop trigger if exists on_auth_user_created on auth.users;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  begin
    insert into public.perfiles (id, rol, nombre, apellido, email)
    values (
      new.id,
      case when exists (select 1 from public.roles r
                        where r.id = coalesce(nullif(new.raw_user_meta_data ->> 'rol',''),'alumno'))
           then coalesce(nullif(new.raw_user_meta_data ->> 'rol',''),'alumno') else 'alumno' end,
      coalesce(nullif(new.raw_user_meta_data ->> 'nombre',''), split_part(coalesce(new.email,'usuario'),'@',1)),
      coalesce(new.raw_user_meta_data ->> 'apellido',''),
      new.email
    )
    on conflict (id) do nothing;
  exception when others then
    raise warning 'handle_new_user: %', sqlerrm;
  end;
  return new;
end; $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- 2) asegurar roles base (por si 02_seed no corrió; `roles` ya seeded en 01)
insert into public.roles (id,nombre,descripcion)
select 'alumno','Alumno (socio)','rol por defecto' where not exists (select 1 from public.roles where id='alumno');

-- 3) anti-escalada SIN security definer (necesita current_user real)
create or replace function public.protect_perfil_rol()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_role text := current_setting('request.jwt.claim.role', true);
begin
  if (new.rol is distinct from old.rol or new.activo is distinct from old.activo)
     and not public.es_administrador()
     and coalesce(v_role,'') not in ('service_role','supabase_admin')
     and current_user not in ('postgres','service_role','supabase_admin') then
    raise exception 'Solo un administrador puede cambiar el rol o el estado de un usuario';
  end if;
  return new;
end; $$;

drop trigger if exists perfiles_protect_rol on public.perfiles;
create trigger perfiles_protect_rol before update on public.perfiles
  for each row execute function public.protect_perfil_rol();

-- 4) `rol_actual` robusto (no falla si no hay auth.uid ni perfil)
create or replace function public.rol_actual()
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select p.rol from public.perfiles p where p.id = auth.uid() and p.activo;
$$;

-- 5) permisos
grant usage on schema public to anon, authenticated;
grant select on public.roles to authenticated;
grant select, insert, update on public.perfiles to authenticated;
grant execute on function public.handle_new_user() to authenticated, service_role;
grant execute on function public.rol_actual() to authenticated;
grant execute on function public.es_administrador() to authenticated;

-- verificación:
select count(*) from public.roles;                                                -- espera >=6
select tgname from pg_trigger where tgrelid='auth.users'::regclass and not tgisinternal;  -- on_auth_user_created

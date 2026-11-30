# Archivos SQL — orden de ejecución

SQL puro. En **Supabase → SQL Editor**, pegar y ejecutar **uno por uno en este orden**.
O apuntá un `psql`/`supabase db push`. No requiere Supabase CLI + Docker.

**Contexto: cooperativa de alumnos.** La app Vue usa esta DB.

| # | Archivo | Qué hace | Obligatorio |
|---|---|---|---|
| 00 | `00_reset.sql` | **DESTRUCTIVO/OPCIONAL**: `drop schema public cascade`, recrea, restablece permisos. Usar si `public` quedó a medio aplicar (`42P07 relation already exists`). | No (solo re-aplicar limpio; **borra datos reales**) |
| 01 | `01_schema.sql` | Esquema completo + RLS + RPC + triggers + `handle_new_user` + grants. | **Sí** |
| 02 | `02_seed.sql` | Datos semilla **ficticios**: reglamento (10 art.), categorías, 20 herramientas, presupuesto. Idempotente (`on conflict`). | Opcional (recomendado) |
| 03 | `03_seed_users.sql` | **Usuarios de prueba** uno por rol (auth.users + identities + perfiles). `[D]` **No verificado** sin Supabase Auth real. Requiere `pgcrypto` en `extensions`. Contraseña inicial `Panol-2026!`. **Preferí `npm run seed-users`.** | Opcional |
| 04 | `04_reparar_auth.sql` | **OPCIONAL reparación:** re-aplica `handle_new_user` (a prueba de fallos), `protect_perfil_rol`, `rol_actual`, `roles`, grants. Para `Database error querying schema`. No destructivo. | Opcional |

## Orden exacto

1. (si venís de una base rota) ejecutar **`00_reset.sql`**
2. ejecutar **`01_schema.sql`**
3. ejecutar **`02_seed.sql`**
4. ejecutar **`03_seed_users.sql`**  *o*  `npm run seed-users` (service_role/secret; **no** publishable)

## Re-aplicar tras un `42P07`
Si `roles already exists`, **no** re-ejecutes `create table`. Ejecutá **`00_reset.sql`** y luego 01→02→03.  
Si solo cambiaron funciones auth, basta `create or replace function public.handle_new_user(...)` + `public.protect_perfil_rol(...)`.

## Verificación
- `npm test` (repo, PostgreSQL embebido): **67 ok / 0 fallas** (usa `supabase/migrations/...` + `supabase/seed.sql`).
- En tu proyecto:
```sql
select count(*) from public.roles;                                                -- 6
select count(*) from public.herramientas;                                         -- 20 (+seed-users no añade herramientas)
select tgname from pg_trigger where tgname in ('on_auth_user_created','perfiles_protect_rol');  -- 2
```

## `service_role` vs `publishable`
- Frontend Vue: `VITE_SUPABASE_ANON_KEY`/`VITE_SUPABASE_PUBLISHABLE_KEY` (`sb_publishable_...`). RLS manda.
- `npm run seed-users` / `03_seed_users.sql` admin: **service_role / `sb_secret_...`** o `postgres`. **Nunca** `VITE_*`.

## Equivalente Supabase CLI (no pedido, por si acaso)
```
npx supabase db reset                                   # aplica supabase/migrations/* + supabase/seed.sql
npx supabase db push                                    # aplica supabase/migrations/* al remoto
```
Versiones numeradas aquí son **standalone**; `01_schema.sql` = `supabase/migrations/20260101000000_panol_init.sql`; `02_seed.sql` = `supabase/seed.sql`.

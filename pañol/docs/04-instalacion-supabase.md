# Instalación en Supabase

## Requisitos
- Un proyecto **Supabase** (nube https://supabase.com o local con Docker + Supabase CLI).
- Supabase CLI (`npx supabase`) si quieres aplicar migraciones con `db push`. **No hace falta** para usar SQL Editor.
- Node 18+ para scripts.

## 1) Aplicar la base de datos

### Opción A — SQL Editor (sin CLI)
1. Abre tu proyecto → **SQL Editor**.
2. Pega y ejecuta `supabase/migrations/20260101000000_panol_init.sql`.
3. Pega y ejecuta `supabase/seed.sql` (datos semilla **ficticios**; opcional).

### Opción B — CLI
```bash
npx supabase init                 # si no existe supabase/config.toml
npx supabase link --project-ref <ref>
npx supabase db push              # aplica supabase/migrations/*
# seed (local): npx supabase db reset  (aplica migraciones + supabase/seed.sql)
```
### Opción C — verificación sin Docker/cloud (lo que hace este repo)
```bash
npm install
npm test        # PostgreSQL embebido + stubs de auth; 67 checks
```

## 2) Auth: usuarios y roles

La migración crea `auth.users -> perfiles`. **No** se permite a un usuario elegir su rol:
- Al registrarse, `handle_new_user` crea perfil con rol **`alumno`** (socio) por defecto
  (o `rol` en `user_metadata` si lo crea un **admin/service role**).
- Un **administrador** asigna/edita roles en `perfiles.rol` (RLS + `protect_perfil_rol`).
- **Login real por rol**: cada rol es un usuario distinto (email + contraseña).

### Crear usuarios (CLI script, service role)
```bash
SUPABASE_URL=https://xxxx.supabase.co \
SUPABASE_SERVICE_ROLE_KEY=...service_role... \
node scripts/crear-usuarios.mjs
```
Crea `admin@`, `director@`, `encargado@`, `profesor@`, `alumno@`, `alumno2@`, `tesorero@coop.test`
(roles respectivos). Contraseña inicial `Panol-2026!` (o `PANOL_SEED_PASSWORD`). **Cámbiala.**
`service_role` **nunca** va al frontend.

## 3) Frontend

`app/index.html` (Vue 3 + `@supabase/supabase-js@2`, sin build). Sirve la carpeta `app/`
(p.ej. `npx serve app` o cualquier hosting estático).

En la pantalla de login indica:
- **Supabase URL** = `https://xxxx.supabase.co`
- **Supabase anon key** = la **anon/public** key (RLS protege los datos; la anon key no da permisos por sí sola)

Persistido en `localStorage`. El rol se obtiene de `perfiles`, no se ingresa a mano.

## 4) Reglas de seguridad clave (ya en la migración)

- `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` en **todas** las tablas.
- `rol_actual()` `security definer`; rol desde `perfiles`.
- `protect_perfil_rol` anti-escalada; `handle_new_user`.
- KPI/seguimiento: `kpi_tablero()`, `informe_seguimiento()` exigen `ve_indicadores()`
  (**admin + director**); **encargado NO**.
- Tesorería: `informe_financiero()` + RLS `tesorero`/`admin` (+`director` lectura).
- Transiciones de solicitud vía RPC `security definer` (no se confía en la UI).
- `anon` sin grants; no hay acceso a `service_role` desde el cliente.

## 5) Variables de entorno (nunca commitear secretos)
- `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (server/CLI), `SUPABASE_ANON_KEY` (front, pública).
- Frontend no necesita service_role. Ver `.gitignore`.

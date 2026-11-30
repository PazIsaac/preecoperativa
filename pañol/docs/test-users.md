# Usuarios de prueba — uno por cada rol

**Contexto: cooperativa de alumnos.** Estos usuarios son **ficticios**, para desarrollo/QA.
**No** son personas reales y **no** se commitea ningún secreto.

## Crearlos (recomendado)

Aplica primero la migración + seed (`docs/04-instalacion-supabase.md`). Completa en `.env`:
```
VITE_SUPABASE_URL=...
VITE_SUPABASE_ANON_KEY=...        # anon (frontend)
SUPABASE_SERVICE_ROLE_KEY=...     # service_role (SOLO CLI; NUNCA al frontend / VITE_*)
PANOL_SEED_PASSWORD=Panol-2026!   # contraseña inicial de prueba
```
```bash
npm run seed-users      # scripts/crear-usuarios.mjs (Supabase Auth Admin API; idempotente)
```
Crea **un usuario por cada rol**, marca `email_confirm`, y sincroniza `perfiles` con el rol.
**Cámbiales la contraseña** luego. `service_role` **nunca** va al navegador ni a una `VITE_*`.

## Credenciales de prueba

Contraseña inicial (todos): **`Panol-2026!`** (o `PANOL_SEED_PASSWORD`). Dominio `@example.com`.

| Rol | email | qué puede (resumen) |
|---|---|---|
| `administrador` | `admin@example.com` | **todo**: operar, editar, usuarios/roles, KPI, seguimiento, tesorería, borrar. |
| `director` | `director@example.com` | **ver pero no editar**; KPI + seguimiento + informe financiero (lectura). |
| `encargado` | `encargado@example.com` | operar/editar pañol, préstamos, mantenimiento, solicitudes; **NO KPI ni seguimiento**. |
| `profesor` | `profesor@example.com` | disponibilidad, sus préstamos; **confirma solicitudes de alumnos**. |
| `alumno` (socio) | `alumno@example.com` | disponibilidad; **crea solicitud**; **acepta**; ve lo propio; ve su cuota. (socio `A-01`) |
| `alumno` (socio) | `alumno2@example.com` | segundo alumno/socio para probar aislamiento (no ve datos de `alumno@`). (`A-02`) |
| `tesorero` | `tesorero@example.com` | **función diferente**: cuotas sociales, presupuesto, gastos, informe económico; no opera pañol; no ve KPI/seguimiento. |

Matriz completa: `docs/02-roles-permisos.md`.

## Botones «Entrar como…»

La pantalla de login incluye **un botón por usuario de prueba** (`TEST_USERS` en
`src/lib/test-users.js`): `Entrar como <rol> · <email>`. Cada botón prefills email +
contraseña inicial `Panol-2026!` (`DEMO_PASSWORD`, == `PANOL_SEED_PASSWORD` por defecto) e
inicia sesión. **Solo funciona si** la DB está migrada **y** `npm run seed-users` creó los
usuarios. Lista compartida con `scripts/crear-usuarios.mjs`. **Test-only; cambiá contraseñas
en producción.** No expone `service_role`.

## Fallback SQL

`supabase/seed-users.sql` — inserción directa en `auth.users` + `auth.identities` +
`perfiles`. **Depende de la versión de Supabase Auth**; no se puede verificar sin un
proyecto Supabase real. **Preferí `npm run seed-users`.** (Marcado `[D]`, no verificado.)

## Verificación

- `npm test` verifica el modelo/RLS con **un usuario sintético por rol** sobre PostgreSQL
  embebido (no usa estos usuarios `@example.com`, que requieren Supabase Auth real). 67 ok/0 fallas.

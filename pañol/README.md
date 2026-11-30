# Pañol · Gestión de herramientas — cooperativa de alumnos

**Todo esto es para una cooperativa de alumnos.** Bien común: pañol de herramientas.
Gestión con **base de datos Supabase (PostgreSQL)**, **login real por rol**, **RLS**,
solicitudes con confirmación docente + aceptación del socio, tesorería, KPIs e informes.

## Estructura

```
pañol/
├─ Pañol – Gestión de herramientas (v1).html   # v1 ORIGINAL, totalmente SIMULADO (no se toca)
├─ index.html                                  # Vite entry
├─ vite.config.js
├─ .env / .env.example                         # VITE_SUPABASE_URL + VITE_SUPABASE_ANON_KEY (+ service_role solo CLI)
├─ src/                                        # Vue 3 + Vite (SFC)
│  ├─ main.js
│  ├─ App.vue                                  # app completa (roles, solicitudes, KPI, tesorería…)
│  ├─ styles.css
│  └─ lib/supabase.js                          # createClient desde env
├─ supabase/
│  ├─ migrations/20260101000000_panol_init.sql # esquema + RLS + RPC + grants
│  ├─ seed.sql                                 # datos semilla FICTICIOS + reglamento
│  ├─ seed-users.sql                           # [D] fallback SQL usuarios por rol (preferí seed-users)
│  └─ tests/rls.test.mjs                       # verificación PostgreSQL embebido (npm test)
├─ scripts/crear-usuarios.mjs                  # `npm run seed-users`: 1 usuario de prueba por rol (service_role, CLI)
├─ docs/                                        # ver puntos 2 y 3
│  ├─ 00-alcance.md
│  ├─ 01-necesidad-servicio-reglamento.md      # PUNTO 2: trazabilidad necesidad→servicio→reglamento→usuarios→datos→funciones→indicadores
│  ├─ 02-roles-permisos.md                     # 6 roles + matriz RLS
│  ├─ 03-disenado-implementado-simulado.md     # PUNTO 3: diseñado vs implementado vs simulado
│  ├─ 04-instalacion-supabase.md
│  ├─ test-users.md                            # usuarios de prueba por rol
│  └─ reglamento-panol.md
└─ package.json
```

## Requisitos implementados

- **Base de datos Supabase** + **RLS**. [`I`]
- **Login para cada rol.** [`I`]
- **Rol `alumno` (socio).** [`I`]
- **Profesor confirma solicitudes de alumnos.** [`I`]  (`confirmar_solicitud`)
- **Alumno acepta solicitudes.** [`I`]  (`aceptar_solicitud`, exige confirmación docente)
- **Director puede ver pero no editar.** [`I`]
- **Administrador puede hacer todo.** [`I`]
- **Encargado del pañol puede editar pero NO ve KPI ni informe de seguimiento.** [`I`]
- **Esos dos (KPI + informe de seguimiento) solo los ven administrador y director.** [`I`]
- **Rol `tesorero` con función diferente:** cuotas sociales de socios + presupuesto + gastos + informe económico para la asamblea; no opera el pañol; no ve KPI/seguimiento. [`I`]
- **Punto 2:** verificación de relación necesidad→servicio→reglamento→usuarios→datos→funciones→indicadores. [`docs/01`]
- **Punto 3:** distinción explícita **diseñado / implementado / simulado**. [`docs/03`]

## Quickstart

```bash
npm install
# 1) completá .env: VITE_SUPABASE_URL, VITE_SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY
# 2) aplicá DB: docs/04-instalacion-supabase.md (supabase db push / SQL Editor)
npm run seed-users            # crea usuarios de prueba, uno por rol (service_role; ver docs/test-users.md)
npm run dev                   # Vue 3 + Vite -> http://localhost:5173
npm test                      # verifica esquema + RLS + flujo (PostgreSQL embebido): 67 ok
npm run build                 # build de producción
```

Aplicar a Supabase: ver `docs/04-instalacion-supabase.md`.

## La v1 se conserva

`Pañol – Gestión de herramientas (v1).html` **no se modifica**: es la versión original
**simulada** (rol simulado, sin seguridad, datos en memoria, KPI4 simulado). La v2 está en
`src/` + `supabase/`. Ver `docs/03-disenado-implementado-simulado.md`.

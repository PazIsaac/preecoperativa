# Punto 3 · Diferenciar con claridad lo diseñado, lo implementado y lo simulado

Tres estados distintos. **No** mezclarlos. Etiquetas usadas también en
[`01-necesidad-servicio-reglamento.md`](01-necesidad-servicio-reglamento.md).

---

## Definiciones

### `D` — DISEÑADO (documentado, no necesariamente codificado)
Requisitos, arquitectura, decisiones, esquema objetivo, reglas de negocio descritas en
documentos o comentarios, pero **sin** garantía de que exista código/SQL funcionando que lo
cumpla. Es intención verificable contra la implementación.

### `I` — IMPLEMENTADO (código/SQL real, verificado)
Existe en el repositorio y se ejecuta. En este proyecto, lo **implementado** está **verificado
contra PostgreSQL real embebido** por `npm test` (`supabase/tests/rls.test.mjs`,
**67 ok / 0 fallas**): la migración aplica, RLS deniega/permite, los RPC transicionan estados,
la tesorería funciona, anti-escalada, KPIs. 
**Caveat honesto:** está implementado en el repo pero **no aplicado a un proyecto Supabase en
la nube** en este entorno (no hay Docker para `supabase start`, ni credenciales). El paso
`supabase db push` queda documentado ([`04-instalacion-supabase.md`](04-instalacion-supabase.md)).
La app `app/index.html` está implementada y requiere una URL/anon key reales para conectarse.

### `S` — SIMULADO (no es real; demostración/semilla)
- **v1 (`Pañol – Gestión de herramientas (v1).html`):** **todo simulado** — datos en memoria,
  se pierden al recargar, **rol simulado** (selector), **sin seguridad real**, sin Supabase.
  KPI4 "Registro el mismo día" **hardcodeado 78 de 80 (97,5 %)** en v1 → etiquetado `simulado`.
- **v2 seed (`supabase/seed.sql`):** datos **ficticios** (herramientas, reglamento, presupuesto)
  claramente semilla; usuarios de prueba (`scripts/crear-usuarios.mjs`) con contraseña inicial.
  **No son datos reales de la cooperativa.**
- **v2 app sin conectar:** si no se provee Supabase URL/anon key, no hay datos reales.
- **No** se simula RLS en el cliente: la app nunca se considera fuente de verdad de permisos.

---

## Matriz resumen

| Capacidad | v1 | v2 | Estado |
|---|---|---|---|
| Base de datos persistente | no (memoria) | Supabase/PostgreSQL | `I` (código+SQL verificado; aplicar en nube = `D`→`I` con credenciales) |
| Esquema + relaciones | informal | `supabase/migrations/...sql` | `I` |
| Row Level Security | no | políticas por tabla | `I` (testeado) |
| Login real por rol | rol simulado | Supabase Auth + `perfiles.rol` | `I` (app) ; usuarios = script |
| Rol `alumno` (socio) | no | sí | `I` |
| Solicitudes + profesor confirma + alumno acepta | no | `solicitudes` + RPC | `I` (testeado) |
| Director ver-no-editar | simulado | RLS read-only + UI | `I` (testeado) |
| Administrador puede todo | simulado | RLS admin + RPC | `I` (testeado) |
| Encargado edita, NO ve KPI/seguimiento | (ve todo lo editable) | `ve_indicadores()` + UI | `I` (testeado) |
| Rol `tesorero` función diferente | no | cuotas sociales + presupuesto + gastos + informe financiero | `I` (testeado) |
| KPI tablero (4) | calculado cliente; KPI4 **simulado** | `kpi_tablero()` server; KPI4 **computado** | `I` (v2) / `S` (v1 KPI4) |
| Informe de seguimiento | no | `informe_seguimiento()` admin+director | `I` (testeado) |
| Reglamento | no | tabla `reglamento` + doc | `I` |
| Auditoría `movimientos` | no | triggers append-only | `I` |
| Datos reales de la cooperativa | no | (carga posterior) | `D` |
| Aplicar a Supabase nube / `supabase db push` | n/a | documentado | `D` (falta credenciales/Docker aquí) |

---

## Qué queda afuera (diseñado pero no implementado en esta entrega)

- Aplicación a un proyecto Supabase en la nube (no hay Docker/credenciales en este entorno). **`D`**
- MFA / SSO / recuperación de contraseña (Supabase lo ofrece; no configurado). **`D`**
- Roles adicionales, multiempresa, auditoría exportable. **`D`**
- KPI4 "registro el mismo día": en v1 **simulado**; en v2 **implementado** vía `movimientos`. El
  valor concreto depende de datos reales; con solo seed es ilustrativo. **`I`/`S`**
- Carga de datos reales de la cooperativa. **`D`**

## Regla de honestidad

No se afirma "funciona en producción" sin haber aplicado la migración a un proyecto Supabase
real y ejecutado `npm test`. Lo verificado aquí es contra **PostgreSQL embebido** con stubs de
`auth`, no contra el stack Supabase completo (GoTrue + PostgREST). Se indica explícitamente.

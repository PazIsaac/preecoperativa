# Alcance — Pañol · Gestión de herramientas (v2 · Supabase)

## Contexto

**Todo esto es para una cooperativa de alumnos.** Una cooperativa de alumnos es una
organización cuyos **socios son estudiantes**; son ellos quienes deciden, se capacitan y
administran un bien común. En este proyecto el bien común es el **pañol**: un ropero/almacén
de herramientas de un taller. Los alumnos-socios necesitan tomar herramientas prestadas para
sus actividades formativas y de la cooperativa, y el pañol debe operar con reglas claras
(reglamento), responsabilidad y **rendición de cuentas** (KPI + informe a la asamblea de socios).

## Necesidad y servicio (resumen; detalle en `01-necesidad-servicio-reglamento.md`)

- **Necesidad (problema):** los alumnos-socios y docentes necesitan acceso ordenado,
  seguro y trazable a herramientas compartidas; hay riesgo de pérdida, mal uso, demora en
  devolución y falta de control económico; la cooperativa necesita rendir cuentas a sus socios.
- **Servicio:** pañol gestionado por software: disponibilidad en tiempo real, solicitud de
  herramienta, confirmación docente, aceptación del socio, préstamo con devolución, registro
  de mantenimiento, reglamento consultable, control de cuotas sociales/gastos (tesorería) e
  indicadores para la asamblea.

## Qué cambia respecto de la v1

| v1 (`Pañol – Gestión de herramientas (v1).html`) | v2 (este proyecto) |
|---|---|
| Un solo archivo HTML, datos en memoria | Base de datos **Supabase (PostgreSQL)** + RLS |
| **Rol simulado** (selector, sin seguridad) | **Login real por rol** (Supabase Auth) + rol en `perfiles.rol` |
| Sin alumnos | **Rol `alumno` (socio)** + solicitudes |
| Sin solicitudes | **Solicitudes**: alumno crea → **profesor confirma** → **alumno acepta** → encargado crea préstamo |
| Sin tesorero | **Rol `tesorero`** con función diferente (cuotas sociales, presupuesto, gastos, informe económico) |
| KPI calculado en cliente, KPI4 simulado (78/80) | KPI server-side; **KPI4 computado** desde `movimientos`; **KPI + seguimiento solo admin/director** |
| Encargado ve todo lo que puede editar | **Encargado edita pero NO ve KPI ni informe de seguimiento** |
| Datos de prueba ficticios | **Seed ficticio** + **datos reales** en Supabase; clara distinción (punto 3) |

Ver matriz de permisos en [`02-roles-permisos.md`](02-roles-permisos.md).

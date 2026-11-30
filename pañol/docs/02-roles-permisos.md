# Roles y permisos — cooperativa de alumnos

**Login real por rol** (Supabase Auth). El rol **no** lo decide el cliente: se lee de
`public.perfiles.rol` (server-side) por `public.rol_actual()`. La UI oculta lo que no puedes
usar, pero **la seguridad real es Row Level Security (RLS)** + funciones `security definer`.
Un usuario `authenticated` sin perfil/rol activo no tiene rol (`rol_actual()` = null) → sin
permisos de edición; `anon` no puede leer nada.

## Roles (`public.roles`)

| id | nombre | quién es (cooperativa de alumnos) |
|---|---|---|
| `administrador` | Administrador | puede **hacer todo** (operar, editar, gestionar usuarios/roles, ver KPI, ver informe de seguimiento, tesorería, borrar). |
| `director` | Director | dirección; **puede ver pero no editar**. Ve todo lo operativo + KPI + informe de seguimiento + informe financiero. |
| `encargado` | Encargado del pañol | opera el pañol; **puede editar** herramientas/préstamos/mantenimientos/solicitudes; **NO ve KPI ni informe de seguimiento**. |
| `profesor` | Profesor | usuario docente; disponibilidad, sus préstamos; **confirma solicitudes de alumnos**. |
| `alumno` | Alumno (socio) | **socio**; disponibilidad, **crea solicitud**, **acepta solicitudes** dirigidas a él, ve sus propios datos, ve su propia cuota. |
| `tesorero` | Tesorero | **función diferente**: cuotas sociales de socios, presupuesto, registro/validación de gastos, informe económico para la asamblea. **No** opera el pañol, **no** ve KPI ni informe de seguimiento. |

## Matriz de permisos (resumen; fuente de verdad = políticas RLS)

Símbolos: **R** leer · **C** crear · **U** editar · **D** borrar · **—** sin acceso · **auto** propio.

### Operación del pañol

| Tabla / acción | administrador | director | encargado | profesor | alumno | tesorero |
|---|---|---|---|---|---|---|
| `herramientas` leer | R | R | R | R | R | R |
| `herramientas` crear/editar | C U | — | C U | — | — | — |
| `herramientas` borrar | D | — | — (baja lógica U) | — | — | — |
| `categorias` crear/editar | C U | — | C U | — | — | — |
| `mantenimientos` leer | R | R | R | R | R | R |
| `mantenimientos` crear/editar (RPC) | C U | — | C U | — | — | — |
| `prestamos` leer | R | R | R | R auto | R auto | — |
| `prestamos` crear/editar (RPC) | C U | — | C U | — | — | — |
| `prestamos` borrar | D | — | — | — | — | — |
| `reglamento` leer | R | R | R | R | R | R |
| `reglamento` editar | U | — | — | — | — | — |

### Solicitudes

| acción | administrador | director | encargado | profesor | alumno | tesorero |
|---|---|---|---|---|---|---|
| ver solicitudes | R | R | R | R | R auto | — |
| crear solicitud | C | — | C (+en nombre) | C (+en nombre) | C (auto) | — |
| **confirmar** (`confirmar_solicitud`) | sí | no | no | **sí** | no | no |
| **aceptar** (`aceptar_solicitud`) | sí | no | no | no | **sí (solicitante)** | no |
| rechazar / cancelar | sí | no | (rechazo profesor) | sí (rechazo) | sí (auto/solicitante) | no |
| convertir en préstamo | sí | no | **sí** | no | no | no |
| edición directa de `solicitudes` | sí (admin) | no | no | no | no | no |

> Requisito explícito: **los profesores pueden confirmar las solicitudes de los alumnos** y
> **los alumnos pueden aceptar solicitudes**. Un alumno no puede autoconfirmarse ni
> autoaceptarse (la aceptación exige `estado='confirmada_profesor'`; verificado).

### Indicadores (restringidos)

| función | administrador | director | encargado | profesor | alumno | tesorero |
|---|---|---|---|---|---|---|
| `kpi_tablero()` **Tablero de KPI** | sí | **sí** | **NO** | no | no | no |
| `informe_seguimiento()` **Informe de seguimiento** | sí | **sí** | **NO** | no | no | no |
| `informe_financiero()` (tesorería) | sí | sí (lectura) | no | no | no | **sí** |
| `movimientos` (auditoría) | sí | sí | **NO** | no | no | no |

> Requisito explícito: el **encargado del pañol puede editar pero NO ver el tablero de KPI ni
> el informe de seguimiento**; esos dos **solo los ve administrador y director**. Implementado
> con `public.ve_indicadores()` dentro de funciones `security definer` (no son tablas expuestas).

### Tesorería (rol `tesorero`, función diferente)

| tabla | administrador | director | tesorero | encargado/otros |
|---|---|---|---|---|
| `cuotas_sociales` leer propia | R | R | R | auto (socio ve su cuota) |
| `cuotas_sociales` gestionar | C U | — | **C U** (`crear_cuota`,`registrar_pago_cuota`) | no |
| `presupuestos` | C U R | R | **C U R** | no |
| `gastos` leer | R | R | **R** | no |
| `gastos` crear/editar | C U | — | **C U** | no |
| `gastos` borrar | D | — | no | no |

### Usuarios / roles

| acción | administrador | resto |
|---|---|---|
| ver perfiles | R | R (datos no sensibles) |
| editar propio perfil (no `rol`, no `activo`) | sí | **auto** |
| cambiar `rol` / `activo` de usuarios | **sí** | **no** (trigger `protect_perfil_rol` + RLS) |
| gestionar `roles` | sí | no |

## Anti-escalada

- `perfiles.rol` solo lo cambia `administrador`.
- `protect_perfil_rol` rechaza cambios de `rol`/`activo` por no-admin.
- Funciones RPC re-validan rol internamente (no confían en la UI).
- `handle_new_user` asigna `alumno` por defecto; el rol se eleva luego por admin.
- `anon` no tiene grants.

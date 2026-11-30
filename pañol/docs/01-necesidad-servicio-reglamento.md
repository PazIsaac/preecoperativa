# Punto 2 · Verificación de la relación entre necesidad, servicio, reglamento, usuarios, datos, funciones del sistema e indicadores

Este documento **verifica la trazabilidad**: cada necesidad se satisface con un servicio,
que se apoya en un artículo de reglamento, se ejerce por usuarios con un rol, se soporta con
datos concretos, se materializa en funciones del sistema (tablas/RPC/RLS) y se mide con
indicadores. **Contexto: cooperativa de alumnos.**

Leyenda de estado (punto 3): **[D]** diseñado · **[I]** implementado · **[S]** simulado/seed.
Ver [`03-disenado-implementado-simulado.md`](03-disenado-implementado-simulado.md).

---

## Cadena general

```
NECESIDAD  ->  SERVICIO  ->  REGLAMENTO  ->  USUARIO (rol)  ->  DATO  ->  FUNCIÓN DEL SISTEMA  ->  INDICADOR
```

---

## 1. Necesidad de uso seguro del pañol

- **Necesidad:** alumnos-socios y docentes necesitan retirar herramientas sin pisarse, saber
  qué está disponible y con qué cuidado; nadie debe usar el login ajeno ni tomar una
  herramienta no disponible.
- **Servicio:** disponibilidad en tiempo real + solicitud + confirmación + préstamo.
- **Reglamento:** Art. 1 (objeto/adhesión), Art. 2 (socios y roles, login propio), Art. 3 (solicitud y préstamo).
- **Usuarios:** `alumno` (socio), `profesor`, `encargado`.
- **Datos:** `herramientas`, `solicitudes`, `prestamos`, `perfiles`, `roles`. [`I`]
- **Funciones:** `crear_solicitud`, `confirmar_solicitud`, `aceptar_solicitud`,
  `convertir_solicitud_en_prestamo`, `registrar_prestamo`; lectura `herramientas`,
  vista `prestamos_estado`; RLS. [`I`]
- **Indicador:** *Herramientas disponibles* (KPI1, meta ≥ 80 %); *Profesores que consultan* (KPI2, ≥ 80 %). [`I`]

## 2. Confirmación docente + aceptación del socio (requisito explícito)

- **Necesidad:** un socio alumno no debe retirar una herramienta sin respaldo docente ni
  comprometerse sin confirmar.
- **Servicio:** flujo de 4 estados con trazabilidad.
- **Reglamento:** Art. 3.
- **Usuarios:** `alumno` crea/acepta; `profesor` confirma/rechaza; `encargado`/`administrador` convierte; `director` observa.
- **Datos:** `solicitudes.estado`, `solicitante_id`, `creado_por`, `profesor_confirmador_id`, `confirmada_en`, `aceptada_en`, `rechazada_en`, `prestamo_id`. [`I`]
- **Funciones:** `crear_solicitud`, `confirmar_solicitud`, `aceptar_solicitud`, `rechazar_solicitud`, `cancelar_solicitud`, `convertir_solicitud_en_prestamo`. [`I`]
  Estados: `pendiente -> confirmada_profesor -> aceptada -> convertida_prestamo` (+ `rechazada`, `cancelada`). Verificado en `supabase/tests/rls.test.mjs`. [`I`]
- **Indicador:** *Registro el mismo día* (KPI4, meta ≥ 95 %); flujo reflejado en `movimientos`. [`I`]

## 3. Devolución, demora y responsabilidad del socio

- **Necesidad:** evitar pérdidas y demoras; saber quién tiene qué; reparar fallas.
- **Servicio:** préstamo con fecha prevista; devolución normal / con falla; cálculo de vencido; historial.
- **Reglamento:** Art. 4 (devolución), Art. 5 (responsabilidad del socio, baja lógica), Art. 6 (mantenimiento).
- **Usuarios:** `encargado`, `administrador` (registran/devuelven); `alumno`/`profesor` responsables; `director` observa.
- **Datos:** `prestamos.{prevista,real,devuelto_en,estado,obs,responsable_id}`; `mantenimientos`. [`I`]
- **Funciones:** `devolver_prestamo`, `cancelar_prestamo`, `registrar_mantenimiento`, `cerrar_mantenimiento`; vista `prestamos_estado` (`estado_efectivo='vencido'`, `dias_atraso`); estado herramienta `En uso/Disponible/En mantenimiento`. [`I`]
- **Indicador:** *Préstamos devueltos fuera de fecha* (KPI3, meta ≤ 10 %); informe por herramienta `dias_atraso`, `devueltos_tarde`. [`I`]

## 4. Mantenimiento y baja lógica

- **Necesidad:** herramientas en condiciones; no prestar lo roto; conservar historial.
- **Servicio:** registro de mantenimiento con motivo/costo; cierre; baja lógica (`Fuera de servicio`), reactivar.
- **Reglamento:** Art. 5 (responsabilidad/baja lógica), Art. 6.
- **Usuarios:** `encargado`, `administrador`.
- **Datos:** `mantenimientos.{motivo,descripcion,inicio,fin,costo}`; `herramientas.estado`. [`I`]
- **Funciones:** `registrar_mantenimiento`, `cerrar_mantenimiento`; `herramientas.update` (RLS editar); no se presta `En mantenimiento`/`Fuera de servicio`. [`I`]
- **Indicador:** `mantenimientos_abiertos`, `mantenimientos_total` en `informe_seguimiento`. [`I`]

## 5. Trazabilidad / datos y rendición (cooperativa de alumnos)

- **Necesidad:** la asamblea de socios necesita saber qué pasa con el bien común; auditoría; calidad de datos.
- **Servicio:** auditoría automática + informes.
- **Reglamento:** Art. 7 (datos/privacidad), Art. 9 (asamblea y rendición), Art. 10 (registro el mismo día).
- **Usuarios:** `administrador`, `director` (ven); `encargado` opera pero **no** ve KPI/seguimiento; `tesorero` ve lo financiero.
- **Datos:** `movimientos` (auditoría append-only por triggers), `consultas`. [`I`]
- **Funciones:** trigger `fn_movimiento`; `kpi_tablero()`; `informe_seguimiento()`; `registrar_consulta`. [`I`]
- **Indicador:** los 4 KPIs; informe de seguimiento por herramienta. [`I`]

## 6. Tesorería / función diferente del tesorero (cooperativa de alumnos)

- **Necesidad:** una cooperativa necesita control económico: cuotas sociales de socios,
  presupuesto, gastos del pañol, informe para la asamblea. El tesorero **no** opera el pañol
  ni ve indicadores de uso.
- **Servicio:** tesorería diferenciada.
- **Reglamento:** Art. 8 (tesorería), Art. 9.
- **Usuarios:** `tesorero` (gestiona); `administrador`; `director` (lee informe financiero); **`encargado` NO**.
- **Datos:** `cuotas_sociales`, `presupuestos`, `gastos`, `mantenimientos.costo`. [`I`]
- **Funciones:** `crear_cuota`, `registrar_pago_cuota`, `informe_financiero`; insert/update `gastos`/`presupuestos`/`cuotas_sociales` (RLS tesorero/admin). [`I`]
- **Indicador:** `informe_financiero` (presupuesto, ingresos_cuotas, gastado, disponible, por_tipo, cuotas pagadas/pendientes). [`I`]
  **No** es KPI de uso; no reemplaza `kpi_tablero`.

## 7. Seguridad / roles (requisitos explícitos)

- **Necesidad:** permisos por rol; mínima privilegio; sin escalada.
- **Servicio:** login por rol + RLS server-side.
- **Reglamento:** Art. 2, Art. 7.
- **Usuarios:** los 6 roles.
- **Datos:** `roles`, `perfiles`, políticas RLS. [`I`]
- **Funciones:** `rol_actual`, `es_*`, `puede_editar_panol`, `ve_indicadores`, `protect_perfil_rol`, `handle_new_user`. [`I`]
- **Indicador:** n/a (control, no métrica). Verificado en `supabase/tests/rls.test.mjs` (67 checks). [`I`]

---

## Verificación automática

`npm test` (`supabase/tests/rls.test.mjs`) levanta **PostgreSQL embebido real**, aplica la
migración + seed, crea un usuario por rol y verifica la matriz RLS, el flujo de solicitudes,
la tesorería, el anti-escalada y los 4 KPIs. Resultado actual: **67 ok, 0 fallas**. [`I`]

## Lo que está DISEÑADO pero no implementado / lo que es SIMULADO

Ver punto 3. En resumen: la v1 queda intacta como **simulado**; la v2 está **implementada** en
código y **verificada contra PostgreSQL embebido**, pero **no aplicada a un proyecto Supabase
en la nube** en este entorno (no hay Docker ni credenciales) — ver
[`04-instalacion-supabase.md`](04-instalacion-supabase.md). Los datos semilla son **ficticios**. [`D`/`S`]

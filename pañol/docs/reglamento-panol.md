# Reglamento del pañol — cooperativa de alumnos

Versión legible. La versión canónica está en la base de datos (`public.reglamento`) y se
siembra con `supabase/seed.sql`. Los alumnos son **socios**.

**Art. 1 · Objeto y adhesión.** El pañol es un bien de la cooperativa de alumnos. Su uso es
exclusivo para socios y docentes autorizados, para actividades formativas y de la cooperativa.

**Art. 2 · Socios y roles.** Todo socio alumno tiene un login propio. Los roles
(alumno/socio, profesor, encargado del pañol, director, tesorero, administrador) y sus
permisos son los del reglamento interno. Nadie puede usar el login de otro.

**Art. 3 · Solicitud y préstamo.** Para retirar una herramienta el socio crea una solicitud.
Un profesor confirma la solicitud de alumnos; el socio acepta. El encargado del pañol registra
el préstamo con fecha prevista de devolución.

**Art. 4 · Devolución.** Toda herramienta se devuelve antes de la fecha prevista, en el mismo
estado. La demora se registra. Las devoluciones con falla se registran como «devuelto con
falla» y derivan a mantenimiento.

**Art. 5 · Responsabilidad del socio.** El socio que retira una herramienta es responsable de
su cuidado y reposición. El uso indebido se informa a la asamblea. La baja es lógica; el
historial se conserva.

**Art. 6 · Mantenimiento.** El encargado registra mantenimientos con motivo. Una herramienta
«En mantenimiento» no se presta. Cerrar el mantenimiento la vuelve «Disponible» si no tiene
préstamo activo.

**Art. 7 · Datos y privacidad.** Los datos de uso sirven a los indicadores. El tablero de KPI
y el informe de seguimiento son reservados a administrador y director. El encargado no accede
a ellos.

**Art. 8 · Tesorería.** El tesorero administra cuotas sociales de socios, presupuesto y gastos
del pañol, y presenta informe económico a la asamblea. No opera el pañol ni ve indicadores de
uso.

**Art. 9 · Asamblea y rendición.** La asamblea de socios recibe el informe del director y el
informe económico del tesorero. Los KPI son insumo, no sustituyen la rendición.

**Art. 10 · Registro del día.** Todo movimiento se registra el mismo día en que ocurre
(KPI «registro el mismo día», meta >= 95 %). Los registros tardíos se justifican.

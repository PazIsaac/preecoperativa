-- =============================================================================
-- DATOS SEMILLA FICTICIOS — no son registros reales.
-- Contexto: cooperativa de alumnos. Ejecutar tras la migración.
-- Los usuarios de auth.users se crean con scripts/crear-usuarios.mjs (Admin API).
-- =============================================================================

-- REGLAMENTO DE LA COOPERATIVA DE ALUMNOS · PAÑOL DE HERRAMIENTAS
insert into public.reglamento (id, articulo, titulo, texto) values
  ('art-1', 1, 'Objeto y adhesión',
   'El pañol es un bien de la cooperativa de alumnos. Su uso es exclusivo para socios y docentes autorizados, para actividades formativas y de la cooperativa.'),
  ('art-2', 2, 'Socios y roles',
   'Todo socio alumno tiene un login propio. Los roles (alumno/socio, profesor, encargado del pañol, director, tesorero, administrador) y sus permisos son los del reglamento interno. Nadie puede usar el login de otro.'),
  ('art-3', 3, 'Solicitud y préstamo',
   'Para retirar una herramienta el socio crea una solicitud. Un profesor confirma la solicitud de alumnos; el socio acepta. El encargado del pañol registra el préstamo con fecha prevista de devolución.'),
  ('art-4', 4, 'Devolución',
   'Toda herramienta se devuelve antes de la fecha prevista, en el mismo estado. La demora se registra. Las devoluciones con falla se registran como «devuelto con falla» y derivan a mantenimiento.'),
  ('art-5', 5, 'Responsabilidad del socio',
   'El socio que retira una herramienta es responsable de su cuidado y reposición. El uso indebido se informa a la asamblea. La baja es lógica; el historial se conserva.'),
  ('art-6', 6, 'Mantenimiento',
   'El encargado registra mantenimientos con motivo. Una herramienta «En mantenimiento» no se presta. Cerrar el mantenimiento la vuelve «Disponible» si no tiene préstamo activo.'),
  ('art-7', 7, 'Datos y privacidad',
   'Los datos de uso sirven a los indicadores. El tablero de KPI y el informe de seguimiento son reservados a administrador y director. El encargado no accede a ellos.'),
  ('art-8', 8, 'Tesorería',
   'El tesorero administra cuotas sociales de socios, presupuesto y gastos del pañol, y presenta informe económico a la asamblea. No opera el pañol ni ve indicadores de uso.'),
  ('art-9', 9, 'Asamblea y rendición',
   'La asamblea de socios recibe el informe del director y el informe económico del tesorero. Los KPI son insumo, no sustituyen la rendición.'),
  ('art-10',10,'Registro del día',
   'Todo movimiento se registra el mismo día en que ocurre (KPI «registro el mismo día», meta >= 95 %). Los registros tardíos se justifican.')
on conflict (id) do update set articulo=excluded.articulo, titulo=excluded.titulo, texto=excluded.texto;

-- CATEGORÍAS (idempotente; ya sembradas en la migración)
insert into public.categorias (id, nombre) values
  ('electricas','Eléctricas'), ('maquinas','Máquinas'), ('manuales','Manuales'), ('medicion','Medición')
on conflict (id) do nothing;

-- HERRAMIENTAS (20; datos ficticios; réplica de la v1)
insert into public.herramientas (codigo, nombre, categoria_id, ubicacion, estado) values
  ('H-01','Taladro de banco','maquinas','Estante A1','Disponible'),
  ('H-02','Amoladora angular','electricas','Estante B2','Disponible'),
  ('H-03','Soldadora eléctrica','maquinas','Estante C3','Disponible'),
  ('H-04','Torno paralelo','maquinas','Estante D4','En uso'),
  ('H-05','Sierra caladora','electricas','Estante A2','Disponible'),
  ('H-06','Multímetro','medicion','Estante B3','Disponible'),
  ('H-07','Pinza amperométrica','medicion','Estante C4','Disponible'),
  ('H-08','Lijadora orbital','electricas','Estante D5','Disponible'),
  ('H-09','Atornillador inalámbrico','electricas','Estante A3','En uso'),
  ('H-10','Calibre digital','medicion','Estante B4','Disponible'),
  ('H-11','Escuadra metálica','manuales','Estante C5','Disponible'),
  ('H-12','Martillo de bola','manuales','Estante D1','En mantenimiento'),
  ('H-13','Juego de llaves','manuales','Estante A4','Disponible'),
  ('H-14','Pulidora','electricas','Estante B5','Disponible'),
  ('H-15','Compresor de aire','maquinas','Estante C1','Disponible'),
  ('H-16','Fresadora','maquinas','Estante D2','Disponible'),
  ('H-17','Morsa de banco','manuales','Estante A5','En uso'),
  ('H-18','Soplete','manuales','Estante B1','Disponible'),
  ('H-19','Cortadora de pared','electricas','Estante C2','Disponible'),
  ('H-20','Pistola de calor','electricas','Estante D3','Fuera de servicio')
on conflict (codigo) do nothing;

-- PRESUPUESTO del año (tesorería)
insert into public.presupuestos (anio, monto, notas) values
  (extract(year from current_date)::int, 500000, 'Presupuesto anual del pañol (dato ficticio).')
on conflict (anio) do nothing;

-- NOTA KPI4: la v1 mostraba «78 de 80 (simulado)». En la v2 KPI4 se calcula
-- desde `movimientos`. Los movimientos de seed son ficticios.

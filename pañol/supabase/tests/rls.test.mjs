// =============================================================================
// Verificación de esquema + Row Level Security contra PostgreSQL REAL embebido.
// No requiere Docker ni proyecto Supabase: crea stubs de `auth` (auth.uid,
// auth.users) como hace Supabase, aplica la migración + seed, y prueba la
// matriz de permisos y el flujo de solicitudes.
//   node supabase/tests/rls.test.mjs
// =============================================================================
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import EmbeddedPostgres from 'embedded-postgres';

const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(__dirname, '..', '..');
const MIGRATION = readFileSync(resolve(ROOT, 'supabase/migrations/20260101000000_panol_init.sql'), 'utf8');
const SEED = readFileSync(resolve(ROOT, 'supabase/seed.sql'), 'utf8');

const tmpDir = resolve(process.env.OPENCODE_TMP || 'C:/Users/Wisiri/AppData/Local/Temp/opencode', 'pgtest-data');

let passed = 0, failed = 0;
function ok(cond, name, extra) {
  if (cond) { passed++; console.log('  ✓', name); }
  else { failed++; console.log('  ✗', name, extra ? ('\n      ' + JSON.stringify(extra)) : ''); }
}
async function expectError(client, sql, name, params) {
  try { await client.query(sql, params); ok(false, name, 'no lanzó error'); }
  catch (e) { ok(true, name + '  ->  ' + String(e.message).split('\n')[0]); }
}
async function expectOk(client, sql, name, params) {
  try { const r = await client.query(sql, params); ok(true, name); return r; }
  catch (e) { ok(false, name, String(e.message)); return null; }
}

const pg = new EmbeddedPostgres({
  databaseDir: tmpDir, user: 'postgres', password: 'postgres', port: 55499, persistent: false,
  autoRehydrateSymlinks: true, onLog: () => {}, onError: () => {},
});

const USERS = {
  admin:     { email: 'admin@coop.test',     rol: 'administrador', nombre: 'Ada',      apellido: 'Admin' },
  director:  { email: 'director@coop.test',  rol: 'director',      nombre: 'Dani',     apellido: 'Director' },
  encargado: { email: 'encargado@coop.test', rol: 'encargado',     nombre: 'Elsa',     apellido: 'Encargada' },
  profesor:  { email: 'profesor@coop.test',  rol: 'profesor',      nombre: 'Prof',     apellido: 'Gómez', identificador: 'D-01' },
  alumno:    { email: 'alumno@coop.test',    rol: 'alumno',        nombre: 'Al',       apellido: 'Alumno', identificador: 'A-01' },
  alumno2:   { email: 'alumno2@coop.test',   rol: 'alumno',        nombre: 'Bea',      apellido: 'Socia', identificador: 'A-02' },
  tesorero:  { email: 'tesorero@coop.test',  rol: 'tesorero',      nombre: 'Tati',     apellido: 'Tesorera' },
};

async function main() {
  await pg.initialise();
  await pg.start();
  const db = pg.getPgClient();
  await db.connect();

  // ---- stubs de Supabase Auth + roles de seguridad --------------------------
  await db.query(`create schema if not exists auth;`);
  await db.query(`create table if not exists auth.users (
      id uuid primary key default gen_random_uuid(),
      email text, raw_user_meta_data jsonb not null default '{}'::jsonb);`);
  await db.query(`create or replace function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;`);
  await db.query(`create role authenticated nologin;`).catch(() => {});
  await db.query(`create role anon nologin;`).catch(() => {});
  await db.query(`grant usage on schema auth to authenticated, anon;`);

  // ---- aplicar migración + seed -------------------------------------------
  console.log('\n== Aplicar migración ==');
  await expectOk(db, MIGRATION, 'migración aplica sin errores');
  await expectOk(db, SEED, 'seed aplica sin errores');

  // ---- crear usuarios (dispara on_auth_user_created) ----------------------
  console.log('\n== Crear usuarios por rol ==');
  const ids = {};
  for (const [k, u] of Object.entries(USERS)) {
    const r = await db.query(
      `insert into auth.users (email, raw_user_meta_data) values ($1, $2::jsonb) returning id`,
      [u.email, JSON.stringify({ rol: u.rol, nombre: u.nombre, apellido: u.apellido, identificador: u.identificador || '' })]);
    ids[k] = r.rows[0].id;
    await db.query(`update public.perfiles set identificador=$2 where id=$1`, [ids[k], u.identificador || null]);
  }
  const prof = (await db.query(`select count(*)::int n from public.perfiles where rol='profesor'`)).rows[0].n;
  ok(prof >= 1, 'trigger on_auth_user_created crea perfiles con rol', { prof });

  // helper: ejecutar como rol `role` (por defecto authenticated) + usuario
  const runAs = async (role, uid, sql, params) => {
    await db.query(`set role ${role};`);
    await db.query(`select set_config('request.jwt.claim.sub', $1, false);`, [uid || '']);
    try { return await db.query(sql, params); }
    finally { await db.query(`reset role;`).catch(() => {}); await db.query(`select set_config('request.jwt.claim.sub','',false);`); }
  };
  const as = async (uid, sql, params) => runAs('authenticated', uid, sql, params);
  const asErr = async (uid, sql, name, params) => {
    try { await runAs('authenticated', uid, sql, params); ok(false, name, 'no lanzó error'); }
    catch (e) { ok(true, name + '  ->  ' + String(e.message).split('\n')[0]); }
  };
  const asAnonErr = async (sql, name, params) => {
    try { await runAs('anon', null, sql, params); ok(false, name, 'no lanzó error'); }
    catch (e) { ok(true, name + '  ->  ' + String(e.message).split('\n')[0]); }
  };

  // ---- RLS: lectura -------------------------------------------------------
  console.log('\n== RLS lectura ==');
  let r = await as(ids.alumno, `select count(*)::int n from public.herramientas;`);
  ok(r.rows[0].n === 20, 'alumno lee catálogo (20 herramientas)', r.rows[0]);
  r = await as(ids.alumno, `select count(*)::int n from public.reglamento;`);
  ok(r.rows[0].n >= 10, 'todos leen reglamento', r.rows[0]);
  await asAnonErr(`select * from public.herramientas;`, 'anónimo (rol anon) NO lee herramientas');
  r = await as(ids.encargado, `select count(*)::int n from public.movimientos;`);
  ok(r.rows[0].n === 0, 'encargado NO lee auditoría movimientos (0 filas)', r.rows[0]);

  // ---- RLS: edición de herramientas --------------------------------------
  console.log('\n== RLS edición herramientas ==');
  await asErr(ids.alumno, `insert into public.herramientas(codigo,nombre,categoria_id) values('H-90','X test','manuales');`, 'alumno NO inserta herramienta');
  // UPDATE bloqueado por RLS no lanza error: afecta 0 filas y el valor no cambia
  await as(ids.director, `update public.herramientas set nombre='HACK' where codigo='H-01';`);
  r = await as(ids.admin, `select nombre from public.herramientas where codigo='H-01';`);
  ok(r.rows[0].nombre !== 'HACK', 'director NO edita (ver pero no editar)', r.rows[0]);
  await as(ids.profesor, `update public.herramientas set nombre='HACK' where codigo='H-01';`);
  r = await as(ids.admin, `select nombre from public.herramientas where codigo='H-01';`);
  ok(r.rows[0].nombre !== 'HACK', 'profesor NO edita herramienta', r.rows[0]);
  await asErr(ids.tesorero, `insert into public.herramientas(codigo,nombre,categoria_id) values('H-91','X','manuales');`, 'tesorero NO edita pañol');
  r = await as(ids.encargado, `insert into public.herramientas(codigo,nombre,categoria_id,ubicacion) values('H-90','Taladro prueba','electricas','X') returning codigo;`);
  ok(r && r.rows[0].codigo === 'H-90', 'encargado inserta herramienta');
  await as(ids.encargado, `delete from public.herramientas where codigo='H-90';`); // bloqueado por RLS: 0 filas
  r = await as(ids.admin, `select count(*)::int n from public.herramientas where codigo='H-90';`);
  ok(r.rows[0].n === 1, 'encargado NO borra (baja lógica)', r.rows[0]);
  // encargado UPDATE puede no lanzar pero afecta 0 filas si RLS filtra... verificamos efecto
  await as(ids.encargado, `update public.herramientas set estado='Fuera de servicio' where codigo='H-90';`);
  r = await as(ids.admin, `select estado::text from public.herramientas where codigo='H-90';`);
  ok(r.rows[0].estado === 'Fuera de servicio', 'encargado edita estado');
  r = await as(ids.admin, `delete from public.herramientas where codigo='H-90' returning codigo;`);
  ok(r.rows.length === 1, 'administrador borra (todo)');
  // admin edita
  await as(ids.admin, `update public.herramientas set nombre='Taladro de banco X' where codigo='H-01';`);
  r = await as(ids.admin, `select nombre from public.herramientas where codigo='H-01';`);
  ok(r.rows[0].nombre === 'Taladro de banco X', 'administrador edita');

  // ---- KPI / informe de seguimiento: restricción --------------------------
  console.log('\n== KPI tablero + informe seguimiento: SOLO admin + director ==');
  for (const [role, uid] of [['encargado', ids.encargado], ['alumno', ids.alumno], ['profesor', ids.profesor], ['tesorero', ids.tesorero]]) {
    await asErr(uid, `select * from public.kpi_tablero();`, `${role} NO ve kpi_tablero()`);
    await asErr(uid, `select * from public.informe_seguimiento();`, `${role} NO ve informe_seguimiento()`);
  }
  r = await as(ids.encargado, `select 1;`); // sanity
  const kEnc = await as(ids.encargado, `select count(*)::int n from public.perfiles;`); // sanity
  ok(kEnc.rows[0].n >= 1, 'encargado sigue autenticado');
  r = await as(ids.director, `select * from public.kpi_tablero();`);
  ok(r.rows.length === 4, 'director ve 4 KPIs', r.rows.map(x => x.nombre));
  r = await as(ids.admin, `select * from public.kpi_tablero();`);
  ok(r.rows.length === 4, 'administrador ve 4 KPIs');
  r = await as(ids.director, `select * from public.informe_seguimiento();`);
  ok(r.rows.length >= 20, 'director ve informe de seguimiento', { n: r.rows.length });
  // encargado NO puede saltarse leyendo movimientos? puede leer movimientos pero no KPI...
  // pero la función restringe. KPI no expuesto como tabla. OK.

  // ---- Tesorería ----------------------------------------------------------
  console.log('\n== Tesorería (función diferente del tesorero) ==');
  r = await as(ids.tesorero, `select * from public.informe_financiero();`);
  ok(r.rows.length === 1, 'tesorero ve informe financiero', r.rows[0]);
  r = await as(ids.admin, `select * from public.informe_financiero();`);
  ok(r.rows.length === 1, 'admin ve informe financiero');
  r = await as(ids.director, `select * from public.informe_financiero();`);
  ok(r.rows.length === 1, 'director lee informe financiero');
  await asErr(ids.encargado, `select * from public.informe_financiero();`, 'encargado NO ve informe financiero');
  await asErr(ids.alumno, `insert into public.gastos(tipo,monto) values('otros',10);`, 'alumno NO registra gastos');
  await asErr(ids.encargado, `insert into public.gastos(tipo,monto) values('otros',10);`, 'encargado NO registra gastos');
  r = await as(ids.tesorero, `insert into public.gastos(tipo,monto,descripcion) values('mantenimiento',1500,'test') returning id;`);
  ok(r && r.rows.length === 1, 'tesorero registra gasto');
  r = await as(ids.alumno, `select count(*)::int n from public.gastos;`);
  ok(r.rows[0].n === 0, 'alumno NO lee gastos (0 filas)', r.rows[0]);
  // cuota social
  r = await as(ids.tesorero, `select * from public.crear_cuota($1,'2026',1000);`, [ids.alumno]);
  ok(r && r.rows[0].estado === 'pendiente', 'tesorero crea cuota social', r && r.rows[0]);
  const cuotaId = r.rows[0].id;
  r = await as(ids.tesorero, `select * from public.registrar_pago_cuota($1);`, [cuotaId]);
  ok(r.rows[0].estado === 'pagada', 'tesorero registra pago de cuota');
  r = await as(ids.alumno, `select count(*)::int n from public.cuotas_sociales where perfil_id=$1;`, [ids.alumno]);
  ok(r.rows[0].n === 1, 'socio ve su propia cuota');
  // socio con cuota pendiente NO puede marcarse pagado (RLS filtra a 0 filas)
  r = await as(ids.tesorero, `select * from public.crear_cuota($1,'2026-02',1000);`, [ids.alumno]);
  const cuota2 = r.rows[0].id;
  await as(ids.alumno, `update public.cuotas_sociales set estado='pagada' where id=$1;`, [cuota2]);
  r = await as(ids.admin, `select estado::text from public.cuotas_sociales where id=$1;`, [cuota2]);
  ok(r.rows[0].estado === 'pendiente', 'socio NO puede marcar su cuota como pagada', r.rows[0]);

  // ---- Flujo de solicitudes ----------------------------------------------
  console.log('\n== Flujo solicitud: alumno crea -> profesor confirma -> alumno acepta -> encargado convierte ==');
  // herramienta H-05 disponible
  r = await as(ids.alumno, `select * from public.crear_solicitud('H-05','trabajo de taller', current_date + 3);`);
  const solId = r.rows[0].id; const solEstado = r.rows[0].estado;
  ok(solEstado === 'pendiente', 'alumno crea solicitud (pendiente)', r.rows[0]);
  // alumno no puede autoconfirmar/aceptar directo
  await asErr(ids.alumno, `select * from public.aceptar_solicitud($1);`, 'alumno NO acepta antes de confirmación de profesor', [solId]);
  await as(ids.alumno, `update public.solicitudes set estado='aceptada' where id=$1;`, [solId]); // bloqueado por RLS
  r = await as(ids.admin, `select estado::text from public.solicitudes where id=$1;`, [solId]);
  ok(r.rows[0].estado === 'pendiente', 'alumno NO edita solicitud directo (sigue pendiente)', r.rows[0]);
  // profesor confirma
  r = await as(ids.profesor, `select * from public.confirmar_solicitud($1);`, [solId]);
  ok(r.rows[0].estado === 'confirmada_profesor', 'profesor confirma solicitud de alumno', r.rows[0]);
  ok(r.rows[0].profesor_confirmador_id === ids.profesor, 'registra profesor confirmador');
  // otro alumno no puede aceptar
  await asErr(ids.alumno2, `select * from public.aceptar_solicitud($1);`, 'otro alumno NO acepta solicitud ajena', [solId]);
  // alumno solicitante acepta
  r = await as(ids.alumno, `select * from public.aceptar_solicitud($1);`, [solId]);
  ok(r.rows[0].estado === 'aceptada', 'alumno acepta solicitud', r.rows[0]);
  // alumno NO convierte a préstamo
  await asErr(ids.alumno, `select * from public.convertir_solicitud_en_prestamo($1, current_date+3);`, 'alumno NO convierte en préstamo', [solId]);
  // encargado convierte
  r = await as(ids.encargado, `select * from public.convertir_solicitud_en_prestamo($1, current_date+3);`, [solId]);
  const presId = r.rows[0].id;
  ok(presId && r.rows[0].estado === 'activo', 'encargado convierte solicitud en préstamo', r.rows[0]);
  r = await as(ids.encargado, `select estado::text from public.herramientas where codigo='H-05';`);
  ok(r.rows[0].estado === 'En uso', 'herramienta pasa a En uso');
  r = await as(ids.alumno, `select estado::text from public.solicitudes where id=$1;`, [solId]);
  ok(r.rows[0].estado === 'convertida_prestamo', 'solicitud marcada convertida_prestamo');
  // préstamo visible para responsable y encargado, no para otro alumno
  r = await as(ids.alumno, `select count(*)::int n from public.prestamos where id=$1;`, [presId]);
  ok(r.rows[0].n === 1, 'responsable ve su préstamo');
  r = await as(ids.alumno2, `select count(*)::int n from public.prestamos where id=$1;`, [presId]);
  ok(r.rows[0].n === 0, 'otro alumno NO ve préstamo ajeno');
  // devolver
  r = await as(ids.encargado, `select * from public.devolver_prestamo($1,'Disponible');`, [presId]);
  ok(r.rows[0].estado === 'devuelto', 'encargado registra devolución');
  r = await as(ids.encargado, `select estado::text from public.herramientas where codigo='H-05';`);
  ok(r.rows[0].estado === 'Disponible', 'herramienta vuelve a Disponible');

  // profesor-created request for student + student accepts (solicitud dirigida)
  console.log('\n== Solicitud creada por profesor en nombre de alumno ==');
  r = await as(ids.profesor, `select * from public.crear_solicitud('H-06','necesita multímetro', current_date+2, $1);`, [ids.alumno]);
  const sol2 = r.rows[0].id;
  r = await as(ids.profesor, `select * from public.confirmar_solicitud($1);`, [sol2]);
  ok(r.rows[0].estado === 'confirmada_profesor', 'profesor confirma solicitud que creó');
  r = await as(ids.alumno, `select * from public.aceptar_solicitud($1);`, [sol2]);
  ok(r.rows[0].estado === 'aceptada', 'alumno acepta solicitud dirigida a él');

  // rechazo
  r = await as(ids.alumno, `select * from public.crear_solicitud('H-08','x', current_date+1);`);
  const sol3 = r.rows[0].id;
  r = await as(ids.profesor, `select * from public.rechazar_solicitud($1,'no procede');`, [sol3]);
  ok(r.rows[0].estado === 'rechazada', 'profesor rechaza solicitud');

  // ---- préstamo directo + mantenimiento + KPI integrales ------------------
  console.log('\n== Préstamo directo + mantenimiento + KPI ==');
  r = await as(ids.encargado, `select * from public.registrar_prestamo('H-06',$1,current_date+5,'ok');`, [ids.alumno]);
  const pres2 = r.rows[0].id;
  ok(pres2 === 'P-02' || pres2.startsWith('P-'), 'préstamo directo encargado', r.rows[0]);
  await asErr(ids.encargado, `select * from public.registrar_prestamo('H-06',$1,current_date+5);`, 'no prestar herramienta no disponible', [ids.alumno]);
  await asErr(ids.alumno, `select * from public.registrar_prestamo('H-08',$1,current_date+5);`, 'alumno NO registra préstamo', [ids.alumno]);
  r = await as(ids.encargado, `select * from public.registrar_mantenimiento('H-12','Desgaste','rodamientos',500);`);
  ok(r.rows[0].herramienta_codigo === 'H-12', 'encargado registra mantenimiento');
  // KPI integrales como admin
  r = await as(ids.admin, `select orden,nombre,valor,color from public.kpi_tablero() order by orden;`);
  ok(r.rows.length === 4 && r.rows.every(x => x.color), 'KPIs calculados (4)', r.rows);

  // ---- anti-escalada de rol ----------------------------------------------
  console.log('\n== Anti-escalada de rol ==');
  await asErr(ids.alumno, `update public.perfiles set rol='administrador' where id=$1;`, 'alumno NO se asciende a administrador', [ids.alumno]);
  r = await as(ids.alumno, `select rol from public.perfiles where id=$1;`, [ids.alumno]);
  ok(r.rows[0].rol === 'alumno', 'rol sigue siendo alumno');
  // admin sí cambia rol
  await as(ids.admin, `update public.perfiles set rol='encargado' where id=$1;`, [ids.alumno2]);
  r = await as(ids.admin, `select rol from public.perfiles where id=$1;`, [ids.alumno2]);
  ok(r.rows[0].rol === 'encargado', 'administrador cambia rol de un usuario');

  // movimientos auditados
  r = await as(ids.admin, `select count(*)::int n from public.movimientos;`);
  ok(r.rows[0].n > 0, 'movimientos auditados', r.rows[0]);

  console.log(`\n===== RESULTADO: ${passed} ok, ${failed} fallas =====`);
  await db.end();
  await pg.stop();
  process.exit(failed ? 1 : 0);
}

main().catch(async (e) => { console.error('ERROR FATAL', e); try { await pg.stop(); } catch {} process.exit(2); });

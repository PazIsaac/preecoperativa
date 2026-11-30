// =============================================================================
// Crea USUARIOS DE PRUEBA (uno por cada rol) en Supabase Auth + perfiles.
// Contexto: cooperativa de alumnos.
//
//   npm run seed-users
//
// Lee `.env` (y `.env.local`) además de variables de entorno reales:
//   VITE_SUPABASE_URL  (o SUPABASE_URL)
//   SUPABASE_SERVICE_ROLE_KEY   <-- service_role, SOLO CLI/server. NUNCA al frontend.
//   PANOL_SEED_PASSWORD         (default Panol-2026!)
//
// service_role key NUNCA va al navegador ni a una variable VITE_*.
// Idempotente. Cámbiala/cambia contraseñas luego en Supabase.
// =============================================================================
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { createClient } from '@supabase/supabase-js';
import { TEST_USERS, DEMO_PASSWORD } from '../src/lib/test-users.js';

// --- mini cargador de .env (sin dependencias) -------------------------------
function loadEnvFile(file) {
  try {
    const txt = readFileSync(resolve(process.cwd(), file), 'utf8');
    for (const line of txt.split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
      if (!m) continue;
      let val = m[2].trim();
      if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) val = val.slice(1, -1);
      if (process.env[m[1]] === undefined) process.env[m[1]] = val; // no pisar env real
    }
  } catch { /* archivo opcional */ }
}
loadEnvFile('.env.local');
loadEnvFile('.env');

const URL = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL;
const KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SUPABASE_SECRET_KEY;
if (!URL || !KEY) {
  console.error('Faltan VITE_SUPABASE_URL/SUPABASE_URL y/o SUPABASE_SERVICE_ROLE_KEY (revisá .env).');
  process.exit(1);
}
const sb = createClient(URL, KEY, { auth: { autoRefreshToken: false, persistSession: false } });

// contraseña inicial de PRUEBA; cámbiala luego. NO usar en producción real.
// Mismo valor que DEMO_PASSWORD (src/lib/test-users.js) para que los botones "Entrar como…" funcionen.
const PASSWORD = process.env.PANOL_SEED_PASSWORD || DEMO_PASSWORD;

async function main() {
  for (const u of TEST_USERS) {
    const { data: created, error: createErr } = await sb.auth.admin.createUser({
      email: u.email, password: PASSWORD, email_confirm: true,
      user_metadata: { rol: u.rol, nombre: u.nombre, apellido: u.apellido, identificador: u.identificador },
    });
    let id = created?.user?.id;
    if (createErr) {
      const { data: list } = await sb.auth.admin.listUsers();
      id = list?.users?.find((x) => x.email === u.email)?.id;
      if (!id) { console.error('No se pudo crear', u.email, createErr.message); continue; }
    }
    const { error: upErr } = await sb.from('perfiles').upsert(
      { id, rol: u.rol, nombre: u.nombre, apellido: u.apellido, identificador: u.identificador, email: u.email, activo: true },
      { onConflict: 'id' });
    if (upErr) console.error('perfil', u.email, upErr.message);
    else console.log('✓', u.rol.padEnd(14), u.email);
  }
  console.log('\nListo. Contraseña inicial de prueba:', PASSWORD);
}

main().catch((e) => { console.error(e); process.exit(1); });

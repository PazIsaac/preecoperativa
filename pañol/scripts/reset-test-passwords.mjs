// Reset contraseña de usuarios de prueba (@example.com) a Panol-2026! (o PANOL_SEED_PASSWORD).
//   npm run reset-test-passwords
// Requiere SUPABASE_SERVICE_ROLE_KEY / SUPABASE_SECRET_KEY (service_role; NO publishable).
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { createClient } from '@supabase/supabase-js';
import { TEST_USERS, DEMO_PASSWORD } from '../src/lib/test-users.js';

function loadEnvFile(file) {
  try { for (const l of readFileSync(resolve(process.cwd(), file), 'utf8').split(/\r?\n/)) {
    const m = l.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/); if (!m) continue;
    let v = m[2].trim(); if ((v.startsWith('"') && v.endsWith('"')) || (v.startsWith("'") && v.endsWith("'"))) v = v.slice(1, -1);
    if (process.env[m[1]] === undefined) process.env[m[1]] = v; } } catch {}
}
loadEnvFile('.env.local'); loadEnvFile('.env');

const URL = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL;
const KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SUPABASE_SECRET_KEY;
if (!URL || !KEY) { console.error('Faltan URL y service_role/secret.'); process.exit(1); }
const PASSWORD = process.env.PANOL_SEED_PASSWORD || DEMO_PASSWORD;
const sb = createClient(URL, KEY, { auth: { persistSession: false, autoRefreshToken: false } });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function updateWithRetry(id, payload, tries = 4) {
  for (let i = 0; i < tries; i++) {
    try { const { error } = await sb.auth.admin.updateUserById(id, payload); if (!error) return null; if (i === tries - 1) return error.message; }
    catch (e) { if (i === tries - 1) return e.message; }
    await sleep(400 * (i + 1));
  }
}

// resolver id por email vía public.perfiles (PostgREST sobre `public`, no requiere listUsers de auth)
async function findId(email) {
  const { data } = await sb.from('perfiles').select('id').eq('email', email).maybeSingle();
  return data?.id || null;
}

for (const u of TEST_USERS) {
  const id = await findId(u.email);
  if (!id) { console.error('✗ no encontrado', u.email); continue; }
  const err = await updateWithRetry(id, { password: PASSWORD, email_confirm: true });
  console.log(err ? '✗' : '✓', u.rol.padEnd(14), u.email, err || '');
}
console.log('\nContraseña restablecida:', PASSWORD);

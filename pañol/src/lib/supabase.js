import { createClient } from '@supabase/supabase-js';

// Configuración desde .env (Vite expone solo VITE_*). Ver .env / .env.example.
const url = import.meta.env.VITE_SUPABASE_URL || '';

// anon/public key. Supabase clásico: ANON_KEY (JWT anon). Supabase nuevo:
// PUBLISHABLE_KEY (`sb_publishable_...`). Aceptamos ambos nombres.
const anonKey =
  import.meta.env.VITE_SUPABASE_ANON_KEY ||
  import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY ||
  '';

// la key pública no da permisos por sí sola; la seguridad real es RLS.
// service_role / secret key NUNCA aquí.
export const supabaseConfigured = Boolean(url && anonKey);

export const supabase = supabaseConfigured
  ? createClient(url, anonKey, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } })
  : null;

export const supabaseUrl = url;

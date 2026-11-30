// Usuarios de PRUEBA (ficticios) — uno por cada rol. Contexto: cooperativa de alumnos.
// Se crean con `npm run seed-users` (Supabase Auth Admin API). NO son personas reales.
// Contraseña inicial = DEMO_PASSWORD (o PANOL_SEED_PASSWORD al sembrar). CÁMBIALA en producción.
// Nada de service_role aquí: esto solo prefilla email/contraseña de login.

export const DEMO_PASSWORD = 'Panol-2026!';

export const TEST_USERS = [
  { email: 'admin@example.com',     rol: 'administrador', nombre: 'Ada',   apellido: 'Admin',     identificador: 'ADM-01' },
  { email: 'director@example.com',  rol: 'director',      nombre: 'Dani',  apellido: 'Director',  identificador: 'DIR-01' },
  { email: 'encargado@example.com', rol: 'encargado',     nombre: 'Elsa',  apellido: 'Encargada', identificador: 'ENC-01' },
  { email: 'profesor@example.com',  rol: 'profesor',      nombre: 'Prof',  apellido: 'Gómez',     identificador: 'D-01' },
  { email: 'alumno@example.com',    rol: 'alumno',        nombre: 'Al',    apellido: 'Alumno',    identificador: 'A-01' },
  { email: 'alumno2@example.com',   rol: 'alumno',        nombre: 'Bea',   apellido: 'Socia',     identificador: 'A-02' },
  { email: 'tesorero@example.com',  rol: 'tesorero',      nombre: 'Tati',  apellido: 'Tesorera',  identificador: 'TES-01' },
];

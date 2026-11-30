<template>
<!-- ============================== LOGIN ============================== -->
<section v-if="!sesion" class="login card">
  <h1 style="margin-bottom:4px">Pañol · Gestión de herramientas</h1>
  <p class="muted" style="margin:4px 0 14px">Cooperativa de alumnos · acceso por rol</p>
  <form @submit.prevent="ingresar" novalidate>
    <label class="f">Email<input v-model="email" type="email" autocomplete="username" required></label>
    <label class="f">Contraseña<input v-model="password" type="password" autocomplete="current-password" required></label>
    <p class="err" v-if="errorLogin">{{ errorLogin }}</p>
    <p v-if="!supabaseConfigured" class="err">
      Supabase no está configurado. Completá <code>VITE_SUPABASE_URL</code> y <code>VITE_SUPABASE_ANON_KEY</code> en <code>.env</code> y reiniciá <code>npm run dev</code>.
    </p>
    <p style="margin-top:14px"><button class="btn" :disabled="!supabaseConfigured||entrando">{{ entrando ? 'Ingresando…' : 'Iniciar sesión' }}</button></p>

    <!-- USUARIOS DE PRUEBA (test-only) -->
    <div class="card" style="margin-top:14px;background:var(--bg);box-shadow:none">
      <p class="muted" style="margin:0 0 8px;font-size:.82rem">
        <b>Usuarios de prueba</b> · uno por rol · ficticios · contraseña inicial <code>{{ DEMO_PASSWORD }}</code>.
        Requieren haber aplicado la DB y <code>npm run seed-users</code>. <b>Cambiá las contraseñas en producción.</b>
      </p>
      <div class="acts">
        <button v-for="u in TEST_USERS" :key="u.email" type="button" class="btn sec sm"
                :disabled="!supabaseConfigured||entrando" @click="entrarComo(u)">
          Entrar como {{ rolLabelOf(u.rol) }}<span style="font-weight:400"> · {{ u.email }}</span>
        </button>
      </div>
    </div>

    <p class="muted" style="margin-top:12px;font-size:.82rem">
      Cada rol tiene su propio usuario. No hay rol simulado: el rol sale de <code>perfiles.rol</code> en Supabase.
      Los permisos se aplican en la base de datos (Row Level Security), no solo en esta pantalla.
    </p>
  </form>
</section>

<!-- ============================== APP ============================== -->
<div v-else>
  <header>
    <h1>Pañol · Gestión de herramientas</h1>
    <div class="muted" style="color:var(--bg)">
      <b>{{ perfil?.nombre }} {{ perfil?.apellido }}</b> · {{ rolLabel }} ·
      <button class="btn sec sm" style="border-color:var(--bg);color:var(--bg)" @click="salir">Salir</button>
    </div>
  </header>
  <div class="banner"><b>Cooperativa de alumnos.</b> Conectado a Supabase. Tu rol: <b>{{ rolLabel }}</b>. {{ soloLectura ? 'Solo lectura.' : '' }}</div>
  <nav aria-label="Secciones">
    <button v-for="n in menu" :key="n.id" :aria-current="vista===n.id?'page':null" @click="vista=n.id;cargar(n.id)">{{ n.t }}</button>
  </nav>
  <main>
    <p v-if="soloLectura" class="card ro">Tu rol puede consultar esta pantalla, pero no modificar registros.</p>

    <!-- DISPONIBILIDAD -->
    <section v-if="vista==='disp'">
      <h2>Disponibilidad de herramientas</h2>
      <div class="card"><div class="row">
        <label class="f">Buscar por código o nombre<input v-model="q" placeholder="Ej.: taladro o H-04" @input="registrarConsulta"></label>
        <label class="f">Estado<select v-model="fEstado"><option value="">Todos</option><option v-for="e in estados">{{ e }}</option></select></label>
        <label class="f">Categoría<select v-model="fCat"><option value="">Todas</option><option v-for="c in cats" :value="c.id">{{ c.nombre }}</option></select></label>
      </div></div>
      <div class="card wrap">
        <p class="empty" v-if="!listaHerr.length">No hay herramientas que coincidan.</p>
        <table class="t" v-else><thead><tr><th>Código</th><th>Herramienta</th><th>Categoría</th><th>Ubicación</th><th>Estado</th></tr></thead>
          <tbody><tr v-for="h in listaHerr" :key="h.codigo"><td data-l="Código">{{ h.codigo }}</td><td data-l="Herramienta">{{ h.nombre }}</td><td data-l="Categoría">{{ catName(h.categoria_id) }}</td><td data-l="Ubicación">{{ h.ubicacion }}</td><td data-l="Estado"><span class="badge" :class="'s-'+cls(h.estado)">{{ h.estado }}</span></td></tr></tbody></table>
      </div>
    </section>

    <!-- HERRAMIENTAS -->
    <section v-if="vista==='herr'">
      <h2>Herramientas</h2>
      <form class="card" v-if="puedeEditar" @submit.prevent="altaHerr" novalidate>
        <h3>Registrar herramienta</h3><div class="row" style="margin-top:10px">
          <label class="f">Código *<input v-model="fh.codigo" placeholder="H-21"><span class="err" v-if="eh.codigo">{{ eh.codigo }}</span></label>
          <label class="f">Nombre *<input v-model="fh.nombre"><span class="err" v-if="eh.nombre">{{ eh.nombre }}</span></label>
          <label class="f">Categoría<select v-model="fh.categoria_id"><option v-for="c in cats" :value="c.id">{{ c.nombre }}</option></select></label>
          <label class="f">Ubicación<input v-model="fh.ubicacion" placeholder="Estante A1"></label>
        </div><p><button class="btn" type="submit">Guardar herramienta</button></p></form>
      <div class="card wrap"><table class="t"><thead><tr><th>Código</th><th>Herramienta</th><th>Ubicación</th><th>Estado</th><th v-if="puedeEditar">Acciones</th></tr></thead>
        <tbody><tr v-for="h in herr" :key="h.codigo"><td data-l="Código">{{ h.codigo }}</td><td data-l="Herramienta">{{ h.nombre }}</td><td data-l="Ubicación">{{ h.ubicacion }}</td>
          <td data-l="Estado"><span class="badge" :class="'s-'+cls(h.estado)">{{ h.estado }}</span></td>
          <td data-l="Acciones" v-if="puedeEditar"><div class="acts">
            <button class="btn sec sm" v-if="h.estado==='Fuera de servicio'" @click="setEstado(h,'Disponible')">Reactivar</button>
            <template v-else-if="h.estado!=='En uso'"><button class="btn dng sm" v-if="conf!==h.codigo" @click="conf=h.codigo">Dar de baja</button>
              <template v-else><button class="btn dng sm" @click="setEstado(h,'Fuera de servicio');conf=''">Confirmar baja</button><button class="btn sec sm" @click="conf=''">Volver</button></template></template>
          </div></td></tr></tbody></table>
        <p class="muted" style="margin-top:8px">La baja es lógica: la herramienta queda «Fuera de servicio» y conserva su historial.</p></div>
    </section>

    <!-- SOLICITUDES -->
    <section v-if="vista==='sol'">
      <h2>Solicitudes</h2>
      <form class="card" @submit.prevent="crearSolicitud" novalidate>
        <h3>Nueva solicitud de herramienta</h3><div class="row" style="margin-top:10px">
          <label class="f">Herramienta disponible *<select v-model="fs.herr"><option value="">Elegí una…</option><option v-for="h in disponibles" :value="h.codigo">{{ h.codigo }} · {{ h.nombre }}</option></select></label>
          <label class="f">Fecha deseada<input type="date" v-model="fs.fecha" :min="hoy"></label>
          <label class="f" style="flex:2 1 240px">Motivo (máx. 500)<input v-model="fs.motivo" maxlength="500" placeholder="Trabajo de taller…"></label>
        </div><p><button class="btn" type="submit">Crear solicitud</button></p>
      </form>
      <div class="card wrap"><table class="t"><thead><tr><th>Herramienta</th><th>Solicitante</th><th>Creado por</th><th>Estado</th><th>Fecha deseada</th><th>Acciones</th></tr></thead>
        <tbody><tr v-for="s in solicitudes" :key="s.id"><td data-l="Herramienta">{{ s.herramienta_codigo }}</td><td data-l="Solicitante">{{ nombrePerfil(s.solicitante_id) }}</td><td data-l="Creado por">{{ nombrePerfil(s.creado_por) }}</td>
          <td data-l="Estado"><span class="badge" :class="'s-'+s.estado">{{ s.estado }}</span></td><td data-l="Fecha">{{ s.fecha_deseada || '—' }}</td>
          <td data-l="Acciones"><div class="acts">
            <template v-if="rol==='profesor'||rol==='administrador'"><button class="btn sm" v-if="s.estado==='pendiente'" @click="accionSol('confirmar_solicitud',s)">Confirmar</button><button class="btn sec sm" v-if="s.estado==='pendiente'" @click="accionSol('rechazar_solicitud',s,'no procede')">Rechazar</button></template>
            <template v-if="s.solicitante_id===perfil.id||rol==='administrador'">
              <button class="btn sm" v-if="s.estado==='confirmada_profesor'" @click="accionSol('aceptar_solicitud',s)">Aceptar</button>
              <button class="btn sec sm" v-if="s.estado==='confirmada_profesor'" @click="accionSol('rechazar_solicitud',s,'rechazada por el alumno')">Rechazar</button>
              <button class="btn sec sm" v-if="['pendiente','confirmada_profesor','aceptada'].includes(s.estado)" @click="accionSol('cancelar_solicitud',s)">Cancelar</button></template>
            <template v-if="puedeEditar&&s.estado==='aceptada'"><button class="btn sm" @click="convertir(s)">Crear préstamo</button></template>
          </div></td></tr></tbody></table>
        <p class="empty" v-if="!solicitudes.length">Sin solicitudes.</p></div>
      <p class="muted">Flujo: el alumno (socio) crea la solicitud → un profesor la confirma → el alumno la acepta → el encargado/admin la convierte en préstamo. Ver reglamento (art. 3).</p>
    </section>

    <!-- PRÉSTAMOS -->
    <section v-if="vista==='pres'">
      <h2>Préstamos</h2>
      <form class="card" v-if="puedeEditar" @submit.prevent="altaPres" novalidate><h3>Registrar préstamo</h3><div class="row" style="margin-top:10px">
        <label class="f">Herramienta disponible *<select v-model="fp.herr"><option value="">Elegí una…</option><option v-for="h in disponibles" :value="h.codigo">{{ h.codigo }} · {{ h.nombre }}</option></select></label>
        <label class="f">Responsable *<select v-model="fp.resp"><option value="">Elegí uno…</option><option v-for="p in responsables" :value="p.id">{{ p.apellido }}, {{ p.nombre }} ({{ rolLabelOf(p.rol) }})</option></select></label>
        <label class="f">Fecha prevista de devolución *<input type="date" v-model="fp.fecha" :min="hoy"></label>
        <label class="f">Observaciones (máx. 200)<input v-model="fp.obs" maxlength="200"></label>
      </div><p><button class="btn" type="submit">Registrar préstamo</button></p></form>
      <div class="card"><label class="f" style="max-width:260px">Filtrar por estado<select v-model="fEP"><option value="">Todos</option><option>activo</option><option>vencido</option><option>devuelto</option><option>cancelado</option></select></label></div>
      <div class="card wrap"><table class="t"><thead><tr><th>N.º</th><th>Herramienta</th><th>Responsable</th><th>Prevista</th><th>Devuelta</th><th>Estado</th><th v-if="puedeEditar">Acciones</th></tr></thead>
        <tbody><tr v-for="p in listaPres" :key="p.id"><td data-l="N.º">{{ p.id }}</td><td data-l="Herramienta">{{ p.herramienta_codigo }}</td><td data-l="Responsable">{{ nombrePerfil(p.responsable_id) }}</td><td data-l="Prevista">{{ p.prevista }}</td><td data-l="Devuelta">{{ p.real || '—' }}</td>
          <td data-l="Estado"><span class="badge" :class="'s-'+p.estado_efectivo">{{ p.estado_efectivo }}{{ p.estado==='devuelto'&&p.real>p.prevista?' (tarde)':'' }}</span></td>
          <td data-l="Acciones" v-if="puedeEditar"><div class="acts" v-if="p.estado==='activo'">
            <button class="btn sm" @click="devolver(p,'Disponible')">Devolver</button><button class="btn sec sm" @click="devolver(p,'En mantenimiento')">Devolver con falla</button>
            <button class="btn dng sm" v-if="conf!==p.id" @click="conf=p.id">Cancelar</button>
            <template v-else><button class="btn dng sm" @click="cancelar(p)">Confirmar cancelación</button><button class="btn sec sm" @click="conf=''">Volver</button></template></div></td></tr></tbody></table>
        <p class="empty" v-if="!listaPres.length">No hay préstamos con ese filtro.</p></div>
    </section>

    <!-- MANTENIMIENTOS -->
    <section v-if="vista==='mant'">
      <h2>Mantenimientos</h2>
      <form class="card" v-if="puedeEditar" @submit.prevent="altaMant" novalidate><h3>Registrar mantenimiento</h3><div class="row" style="margin-top:10px">
        <label class="f">Herramienta *<select v-model="fm.herr"><option value="">Elegí una…</option><option v-for="h in paraMant" :value="h.codigo">{{ h.codigo }} · {{ h.nombre }}</option></select></label>
        <label class="f">Motivo *<select v-model="fm.motivo"><option value="">Elegí uno…</option><option>Falla eléctrica</option><option>Rotura</option><option>Desgaste</option><option>Otro</option></select></label>
        <label class="f">Descripción<input v-model="fm.desc"></label><label class="f">Costo<input type="number" min="0" step="0.01" v-model="fm.costo"></label>
      </div><p><button class="btn" type="submit">Registrar mantenimiento</button></p></form>
      <div class="card wrap"><table class="t"><thead><tr><th>Herramienta</th><th>Motivo</th><th>Descripción</th><th>Inicio</th><th>Fin</th><th>Costo</th><th v-if="puedeEditar">Acciones</th></tr></thead>
        <tbody><tr v-for="m in mant" :key="m.id"><td data-l="Herramienta">{{ m.herramienta_codigo }}</td><td data-l="Motivo">{{ m.motivo }}</td><td data-l="Descripción">{{ m.descripcion || '—' }}</td><td data-l="Inicio">{{ m.inicio }}</td><td data-l="Fin">{{ m.fin || 'En curso' }}</td><td data-l="Costo">{{ m.costo!=null?m.costo:'—' }}</td>
          <td data-l="Acciones" v-if="puedeEditar"><button class="btn sm" v-if="!m.fin" @click="cerrarMant(m)">Cerrar mantenimiento</button></td></tr></tbody></table>
        <p class="empty" v-if="!mant.length">Todavía no hay mantenimientos.</p></div>
    </section>

    <!-- KPI -->
    <section v-if="vista==='tab'">
      <h2>Tablero de KPI</h2><p class="muted">Se calcula con datos reales de Supabase. Reservado a administrador y director.</p>
      <div class="kpis"><div class="card kpi" v-for="k in kpis" :key="k.nombre"><span>{{ k.nombre }}</span><b>{{ k.valor===null?'—':k.valor }}</b><small class="muted">Meta {{ k.meta_texto }} · {{ k.detalle }}</small><p style="margin:8px 0 0"><span class="badge" :class="'s-'+k.color">{{ k.etiqueta }}</span></p></div></div>
    </section>

    <!-- INFORME DE SEGUIMIENTO -->
    <section v-if="vista==='seg'">
      <h2>Informe de seguimiento</h2><p class="muted">Por herramienta. Reservado a administrador y director.</p>
      <div class="card wrap"><table class="t"><thead><tr><th>Código</th><th>Herramienta</th><th>Estado</th><th>Activo</th><th>Responsable</th><th>Atraso</th><th>Préstamos</th><th>Tarde</th><th>Mant. abiertos</th><th>Última devolución</th></tr></thead>
        <tbody><tr v-for="s in seguimiento" :key="s.codigo"><td data-l="Código">{{ s.codigo }}</td><td data-l="Herramienta">{{ s.nombre }}</td><td data-l="Estado"><span class="badge" :class="'s-'+cls(s.estado)">{{ s.estado }}</span></td>
          <td data-l="Activo">{{ s.prestamo_activo?'Sí':'—' }}</td><td data-l="Responsable">{{ s.responsable || '—' }}</td><td data-l="Atraso">{{ s.dias_atraso||0 }}</td><td data-l="Préstamos">{{ s.prestamos_total }}</td><td data-l="Tarde">{{ s.devueltos_tarde }}</td><td data-l="Mant.">{{ s.mantenimientos_abiertos }}</td><td data-l="Última devolución">{{ s.ultima_devolucion || '—' }}</td></tr></tbody></table></div>
    </section>

    <!-- TESORERÍA -->
    <section v-if="vista==='tes'">
      <h2>Tesorería · cooperativa</h2>
      <div class="card kpis" v-if="fin"><div class="kpi"><span>Presupuesto</span><b>{{ fin.presupuesto }}</b></div><div class="kpi"><span>Ingresos cuotas</span><b>{{ fin.ingresos_cuotas }}</b></div><div class="kpi"><span>Gastado</span><b>{{ fin.gastado }}</b></div><div class="kpi"><span>Disponible</span><b>{{ fin.disponible }}</b></div><div class="kpi"><span>Cuotas pagadas / pend.</span><b>{{ fin.cuotas_pagadas }} / {{ fin.cuotas_pendientes }}</b></div></div>
      <form class="card" v-if="puedeTesoria" @submit.prevent="registrarGasto" novalidate><h3>Registrar gasto</h3><div class="row" style="margin-top:10px">
        <label class="f">Tipo<select v-model="fg.tipo"><option>compra_herramienta</option><option>mantenimiento</option><option>insumos</option><option>otros</option></select></label>
        <label class="f">Monto *<input type="number" min="0" step="0.01" v-model="fg.monto" required></label>
        <label class="f" style="flex:2 1 220px">Descripción<input v-model="fg.descripcion"></label><label class="f">Proveedor<input v-model="fg.proveedor"></label>
      </div><p><button class="btn" type="submit">Registrar gasto</button></p></form>
      <div class="card wrap"><h3>Cuotas sociales</h3><table class="t"><thead><tr><th>Socio</th><th>Período</th><th>Monto</th><th>Estado</th><th>Fecha pago</th><th v-if="puedeTesoria">Acciones</th></tr></thead>
        <tbody><tr v-for="c in cuotas" :key="c.id"><td data-l="Socio">{{ nombrePerfil(c.perfil_id) }}</td><td data-l="Período">{{ c.periodo }}</td><td data-l="Monto">{{ c.monto }}</td><td data-l="Estado"><span class="badge" :class="'s-'+c.estado">{{ c.estado }}</span></td><td data-l="Fecha">{{ c.fecha_pago || '—' }}</td>
          <td data-l="Acciones" v-if="puedeTesoria"><button class="btn sm" v-if="c.estado!=='pagada'" @click="pagarCuota(c)">Registrar pago</button></td></tr></tbody></table></div>
      <div class="card wrap"><h3>Gastos</h3><table class="t"><thead><tr><th>Fecha</th><th>Tipo</th><th>Monto</th><th>Descripción</th><th>Proveedor</th></tr></thead>
        <tbody><tr v-for="g in gastos" :key="g.id"><td data-l="Fecha">{{ g.fecha }}</td><td data-l="Tipo">{{ g.tipo }}</td><td data-l="Monto">{{ g.monto }}</td><td data-l="Descripción">{{ g.descripcion || '—' }}</td><td data-l="Proveedor">{{ g.proveedor || '—' }}</td></tr></tbody></table></div>
    </section>

    <!-- USUARIOS (admin) -->
    <section v-if="vista==='usr'">
      <h2>Usuarios y roles</h2><p class="muted">Solo administrador. El rol se guarda en <code>perfiles.rol</code> y se aplica por RLS.</p>
      <div class="card wrap"><table class="t"><thead><tr><th>Nombre</th><th>Email</th><th>Identificador</th><th>Rol</th><th>Activo</th></tr></thead>
        <tbody><tr v-for="u in usuarios" :key="u.id"><td data-l="Nombre">{{ u.apellido }}, {{ u.nombre }}</td><td data-l="Email">{{ u.email || '—' }}</td><td data-l="Id">{{ u.identificador || '—' }}</td>
          <td data-l="Rol"><select :value="u.rol" @change="cambiarRol(u,$event.target.value)"><option v-for="r in roles" :value="r.id">{{ r.nombre }}</option></select></td>
          <td data-l="Activo"><input type="checkbox" :checked="u.activo" @change="toggleActivo(u,$event.target.checked)"></td></tr></tbody></table></div>
    </section>

    <!-- REGLAMENTO -->
    <section v-if="vista==='reg'">
      <h2>Reglamento del pañol</h2><p class="muted">Cooperativa de alumnos. Versión en base de datos (<code>reglamento</code>).</p>
      <div class="card" v-for="a in reglamento" :key="a.id"><h3>Art. {{ a.articulo }} · {{ a.titulo }}</h3><p style="margin:6px 0 0">{{ a.texto }}</p></div>
    </section>
  </main>
  <div v-if="toast.m" class="toast" :class="toast.t==='ok'?'ok':'err2'" role="status">{{ toast.m }}</div>
</div>
</template>

<script>
import { ref, reactive, computed } from 'vue';
import { supabase, supabaseConfigured } from './lib/supabase.js';
import { TEST_USERS, DEMO_PASSWORD } from './lib/test-users.js';

const hoy = new Date().toISOString().slice(0, 10);
const ROL_LABEL = { administrador: 'Administrador', director: 'Director', encargado: 'Encargado del pañol', profesor: 'Profesor', alumno: 'Alumno (socio)', tesorero: 'Tesorero' };
const PERMS = {
  administrador: ['disp','herr','sol','pres','mant','tab','seg','tes','usr','reg'],
  director: ['disp','herr','sol','pres','mant','tab','seg','tes','reg'],
  encargado: ['disp','herr','sol','pres','mant','reg'],
  profesor: ['disp','sol','pres','reg'],
  alumno: ['disp','sol','pres','reg'],
  tesorero: ['disp','tes','reg'],
};
const TODAS = [
  { id: 'disp', t: 'Disponibilidad' }, { id: 'herr', t: 'Herramientas' }, { id: 'sol', t: 'Solicitudes' },
  { id: 'pres', t: 'Préstamos' }, { id: 'mant', t: 'Mantenimientos' }, { id: 'tab', t: 'Tablero de KPI' },
  { id: 'seg', t: 'Informe de seguimiento' }, { id: 'tes', t: 'Tesorería' }, { id: 'usr', t: 'Usuarios' }, { id: 'reg', t: 'Reglamento' },
];
const estados = ['Disponible', 'En uso', 'En mantenimiento', 'Fuera de servicio'];

export default {
  name: 'App',
  setup() {
    const sb = supabase;
    const sesion = ref(null), perfil = ref(null), rol = ref(''), vista = ref('disp');
    const email = ref(''), password = ref(''), entrando = ref(false), errorLogin = ref('');
    const q = ref(''), fEstado = ref(''), fCat = ref(''), fEP = ref(''), conf = ref('');
    const herr = ref([]), cats = ref([]), solicitudes = ref([]), pres = ref([]), mant = ref([]), kpis = ref([]), seguimiento = ref([]);
    const usuarios = ref([]), roles = ref([]), reglamento = ref([]), perfilesMap = ref({});
    const cuotas = ref([]), gastos = ref([]), fin = ref(null);
    const toast = reactive({ m: '', t: 'ok' }); let tm;
    const fs = reactive({ herr: '', motivo: '', fecha: '' });
    const fp = reactive({ herr: '', resp: '', fecha: '', obs: '' });
    const fm = reactive({ herr: '', motivo: '', desc: '', costo: null });
    const fh = reactive({ codigo: '', nombre: '', categoria_id: 'manuales', ubicacion: '' }), eh = reactive({});
    const fg = reactive({ tipo: 'otros', monto: null, descripcion: '', proveedor: '' });

    const aviso = (m, t = 'ok') => { toast.m = m; toast.t = t; clearTimeout(tm); tm = setTimeout(() => (toast.m = ''), 3500); };
    const cls = (s) => String(s).replace(/ /g, '-');
    const rolLabel = computed(() => ROL_LABEL[rol.value] || rol.value);
    const rolLabelOf = (r) => ROL_LABEL[r] || r;
    const menu = computed(() => TODAS.filter((n) => (PERMS[rol.value] || []).includes(n.id)));
    const puedeEditar = computed(() => rol.value === 'administrador' || rol.value === 'encargado');
    const puedeTesoria = computed(() => rol.value === 'administrador' || rol.value === 'tesorero');
    const soloLectura = computed(() => !puedeEditar.value && ['herr','pres','mant'].includes(vista.value) && rol.value !== 'profesor' && rol.value !== 'alumno');
    const listaHerr = computed(() => herr.value.filter((h) => (!fEstado.value || h.estado === fEstado.value) && (!fCat.value || h.categoria_id === fCat.value) && (h.codigo + ' ' + h.nombre).toLowerCase().includes(q.value.trim().toLowerCase())));
    const disponibles = computed(() => herr.value.filter((h) => h.estado === 'Disponible'));
    const paraMant = computed(() => herr.value.filter((h) => ['Disponible','En uso'].includes(h.estado)));
    const responsables = computed(() => Object.values(perfilesMap.value).filter((p) => p.activo && ['profesor','alumno'].includes(p.rol)));
    const listaPres = computed(() => pres.value.filter((p) => !fEP.value || p.estado_efectivo === fEP.value).slice().reverse());
    const catName = (id) => (cats.value.find((c) => c.id === id) || {}).nombre || id;
    const nombrePerfil = (id) => { const p = perfilesMap.value[id]; return p ? (p.apellido ? p.apellido + ', ' + p.nombre : p.nombre) : '—'; };

    async function cargarPerfil(uid) {
      const { data, error } = await sb.from('perfiles').select('*').eq('id', uid).single();
      if (error) { aviso('No se pudo cargar tu perfil: ' + error.message, 'err'); return false; }
      perfil.value = data; rol.value = data.rol; return true;
    }
    async function ingresar() {
      errorLogin.value = ''; entrando.value = true;
      try {
        if (!sb) throw new Error('Supabase no configurado (.env)');
        const { data, error } = await sb.auth.signInWithPassword({ email: email.value.trim(), password: password.value });
        if (error) throw error;
        sesion.value = data.session;
        const okk = await cargarPerfil(data.user.id);
        if (!okk) { await sb.auth.signOut(); sesion.value = null; return; }
        await cargarPerfiles(); await cargarBase(); vista.value = 'disp'; await cargar('disp');
      } catch (e) { errorLogin.value = e.message || String(e); }
      finally { entrando.value = false; }
    }
    async function salir() { if (sb) await sb.auth.signOut(); sesion.value = null; perfil.value = null; rol.value = ''; }
    // botón test-only: prefill credenciales del usuario de prueba e ingresar
    async function entrarComo(u) { email.value = u.email; password.value = DEMO_PASSWORD; return ingresar(); }

    async function cargarPerfiles() { const { data } = await sb.from('perfiles').select('*'); perfilesMap.value = Object.fromEntries((data || []).map((p) => [p.id, p])); }
    async function cargarBase() {
      const [{ data: h }, { data: c }, { data: r }, { data: reg }] = await Promise.all([
        sb.from('herramientas').select('*').order('codigo'), sb.from('categorias').select('*').order('nombre'),
        sb.from('roles').select('*').order('id'), sb.from('reglamento').select('*').order('articulo')]);
      herr.value = h || []; cats.value = c || []; roles.value = r || []; reglamento.value = reg || [];
    }
    async function cargar(v) {
      if (!sb) return;
      try {
        if (v === 'disp' || v === 'herr') { const { data } = await sb.from('herramientas').select('*').order('codigo'); herr.value = data || []; }
        if (v === 'sol') { const { data } = await sb.from('solicitudes').select('*').order('created_at', { ascending: false }); solicitudes.value = data || []; await cargarPerfiles(); }
        if (v === 'pres') { const { data } = await sb.from('prestamos_estado').select('*').order('creado_en', { ascending: false }); pres.value = data || []; await cargarPerfiles(); const { data: h } = await sb.from('herramientas').select('*'); herr.value = h || []; }
        if (v === 'mant') { const { data } = await sb.from('mantenimientos').select('*').order('inicio', { ascending: false }); mant.value = data || []; const { data: h } = await sb.from('herramientas').select('*'); herr.value = h || []; }
        if (v === 'tab') { const { data, error } = await sb.rpc('kpi_tablero'); if (error) throw error; kpis.value = data || []; }
        if (v === 'seg') { const { data, error } = await sb.rpc('informe_seguimiento'); if (error) throw error; seguimiento.value = data || []; }
        if (v === 'tes') {
          await cargarPerfiles();
          const [{ data: c }, { data: g }, { data: f, error }] = await Promise.all([
            sb.from('cuotas_sociales').select('*').order('created_at', { ascending: false }),
            sb.from('gastos').select('*').order('fecha', { ascending: false }), sb.rpc('informe_financiero')]);
          cuotas.value = c || []; gastos.value = g || []; fin.value = (f && f[0]) || null; if (error) aviso(error.message, 'err');
        }
        if (v === 'usr') { const { data } = await sb.from('perfiles').select('*').order('apellido'); usuarios.value = data || []; }
      } catch (e) { aviso('Error al cargar: ' + (e.message || e), 'err'); }
    }

    let consultaT;
    const registrarConsulta = () => { clearTimeout(consultaT); consultaT = setTimeout(() => { if (q.value.trim().length >= 2 && sb) sb.rpc('registrar_consulta', { p_termino: q.value.trim() }); }, 600); };

    async function altaHerr() {
      eh.codigo = !/^H-[0-9]{2,3}$/.test(fh.codigo.trim()) ? 'Usá el formato H-21.' : herr.value.some((h) => h.codigo === fh.codigo.trim()) ? 'Ese código ya existe.' : '';
      eh.nombre = fh.nombre.trim().length < 3 || fh.nombre.trim().length > 60 ? 'El nombre debe tener entre 3 y 60 caracteres.' : '';
      if (eh.codigo || eh.nombre) return aviso('Revisá los campos marcados.', 'err');
      const { error } = await sb.from('herramientas').insert({ codigo: fh.codigo.trim(), nombre: fh.nombre.trim(), categoria_id: fh.categoria_id, ubicacion: fh.ubicacion || 'Sin ubicación', estado: 'Disponible' });
      if (error) return aviso(error.message, 'err');
      aviso('Herramienta ' + fh.codigo.trim() + ' registrada.'); fh.codigo = fh.nombre = fh.ubicacion = ''; await cargar('herr');
    }
    async function setEstado(h, e) { const { error } = await sb.from('herramientas').update({ estado: e }).eq('codigo', h.codigo); if (error) return aviso(error.message, 'err'); aviso(h.codigo + ': estado actualizado a «' + e + '».'); await cargar('herr'); }

    async function crearSolicitud() {
      if (!fs.herr) return aviso('Elegí una herramienta.', 'err');
      const { error } = await sb.rpc('crear_solicitud', { p_herramienta: fs.herr, p_motivo: fs.motivo || null, p_fecha_deseada: fs.fecha || null });
      if (error) return aviso(error.message, 'err'); aviso('Solicitud creada.'); fs.herr = ''; fs.motivo = ''; fs.fecha = ''; await cargar('sol');
    }
    async function accionSol(fn, s, motivo) { const args = { p_id: s.id }; if (fn === 'rechazar_solicitud') args.p_motivo = motivo || null; const { error } = await sb.rpc(fn, args); if (error) return aviso(error.message, 'err'); aviso('Solicitud actualizada.'); await cargar('sol'); }
    async function convertir(s) { const { error } = await sb.rpc('convertir_solicitud_en_prestamo', { p_solicitud: s.id, p_prevista: s.fecha_deseada || hoy }); if (error) return aviso(error.message, 'err'); aviso('Préstamo creado.'); await cargar('sol'); }

    async function altaPres() {
      if (!fp.herr || !fp.resp || !fp.fecha) return aviso('Completá herramienta, responsable y fecha.', 'err');
      if (fp.fecha < hoy) return aviso('La fecha no puede ser anterior a hoy.', 'err');
      const { error } = await sb.rpc('registrar_prestamo', { p_herramienta: fp.herr, p_responsable: fp.resp, p_prevista: fp.fecha, p_obs: fp.obs || null });
      if (error) return aviso(error.message, 'err'); aviso('Préstamo registrado.'); fp.herr = fp.resp = fp.fecha = fp.obs = ''; await cargar('pres');
    }
    async function devolver(p, e) { const { error } = await sb.rpc('devolver_prestamo', { p_id: p.id, p_estado_herramienta: e }); if (error) return aviso(error.message, 'err'); aviso('Devolución de ' + p.id + ' registrada.'); await cargar('pres'); }
    async function cancelar(p) { const { error } = await sb.rpc('cancelar_prestamo', { p_id: p.id }); conf.value = ''; if (error) return aviso(error.message, 'err'); aviso('Préstamo ' + p.id + ' cancelado. Queda en el historial.'); await cargar('pres'); }

    async function altaMant() {
      if (!fm.herr || !fm.motivo) return aviso('Elegí herramienta y motivo.', 'err');
      const { error } = await sb.rpc('registrar_mantenimiento', { p_herramienta: fm.herr, p_motivo: fm.motivo, p_descripcion: fm.desc || null, p_costo: fm.costo != null && fm.costo !== '' ? Number(fm.costo) : null });
      if (error) return aviso(error.message, 'err'); aviso('Mantenimiento registrado.'); fm.herr = fm.motivo = fm.desc = ''; fm.costo = null; await cargar('mant');
    }
    async function cerrarMant(m) { const { error } = await sb.rpc('cerrar_mantenimiento', { p_id: m.id }); if (error) return aviso(error.message, 'err'); aviso('Mantenimiento cerrado.'); await cargar('mant'); }

    async function registrarGasto() {
      if (fg.monto == null || fg.monto < 0) return aviso('Monto inválido.', 'err');
      const { error } = await sb.from('gastos').insert({ tipo: fg.tipo, monto: Number(fg.monto), descripcion: fg.descripcion || null, proveedor: fg.proveedor || null });
      if (error) return aviso(error.message, 'err'); aviso('Gasto registrado.'); fg.monto = null; fg.descripcion = ''; fg.proveedor = ''; await cargar('tes');
    }
    async function pagarCuota(c) { const { error } = await sb.rpc('registrar_pago_cuota', { p_cuota: c.id }); if (error) return aviso(error.message, 'err'); aviso('Pago registrado.'); await cargar('tes'); }
    async function cambiarRol(u, nuevo) { const { error } = await sb.from('perfiles').update({ rol: nuevo }).eq('id', u.id); if (error) return aviso(error.message, 'err'); aviso('Rol actualizado.'); await cargar('usr'); }
    async function toggleActivo(u, val) { const { error } = await sb.from('perfiles').update({ activo: val }).eq('id', u.id); if (error) return aviso(error.message, 'err'); aviso('Estado actualizado.'); await cargar('usr'); }

    // restaurar sesión
    (async () => {
      if (!sb) return;
      const { data } = await sb.auth.getSession();
      if (data.session) { sesion.value = data.session; if (await cargarPerfil(data.session.user.id)) { await cargarPerfiles(); await cargarBase(); vista.value = 'disp'; await cargar('disp'); } }
    })();

    return {
      supabaseConfigured, sesion, perfil, rol, vista, email, password, entrando, errorLogin,
      q, fEstado, fCat, fEP, conf, herr, cats, solicitudes, pres, mant, kpis, seguimiento, usuarios, roles, reglamento, cuotas, gastos, fin, toast,
      fs, fp, fm, fh, eh, fg, estados, hoy, rolLabel, rolLabelOf, menu, puedeEditar, puedeTesoria, soloLectura, listaHerr, disponibles, paraMant, responsables, listaPres, catName, nombrePerfil, cls,
      TEST_USERS, DEMO_PASSWORD, ingresar, entrarComo, salir, cargar, registrarConsulta, altaHerr, setEstado, crearSolicitud, accionSol, convertir, altaPres, devolver, cancelar, altaMant, cerrarMant, registrarGasto, pagarCuota, cambiarRol, toggleActivo,
    };
  },
};
</script>

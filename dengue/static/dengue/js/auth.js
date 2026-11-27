(function(){
const $=id=>document.getElementById(id);

/* ---- utilidades API ---- */
function getCsrf(){const m=document.cookie.match(/csrftoken=([^;]+)/);return m?decodeURIComponent(m[1]):''}
async function api(method,url,body){
  const opts={method,headers:{'X-CSRFToken':getCsrf(),'Content-Type':'application/json'},credentials:'same-origin'};
  if(body!==undefined)opts.body=JSON.stringify(body);
  const r=await fetch(url,opts);
  const data=await r.json();
  if(!r.ok)throw Object.assign(new Error(data.error||'Error'),{status:r.status,data});
  return data;
}

/* ---- estado de sesión ---- */
let ME=null,forced=false;
window.appShow=w=>show(w);
function show(which){
  const tgt=which==='appMain'?(window.__mainView||'appMain'):which;
  ['authView','pwView','adminView','appMain','vadeView','gotaView','frascoView','tapView','normaView'].forEach(v=>$(v).classList.toggle('hidden',v!==tgt));
  $('gearWrap').classList.toggle('hidden',!ME);
  $('menuBtn').classList.toggle('hidden',!ME);
  if(window.__closeMenu)window.__closeMenu();
  if(tgt!=='gotaView'&&window.__stopMetro)window.__stopMetro();
  if(window.__markNav)window.__markNav(['adminView','pwView'].includes(which)?'':tgt);
  $('gmenu').classList.add('hidden');$('gear').setAttribute('aria-expanded','false');
  $('gApp').classList.toggle('hidden',which==='appMain');
  $('gAdm').classList.toggle('hidden',!(ME&&ME.rol==='admin')||which==='adminView');
  window.scrollTo(0,0);
}
function setMsg(el,t,k){el.innerHTML=t?'<div class="msg '+k+'">'+t+'</div>':''}
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));

function enter(user){
  ME=Object.assign({},user,{dni:user.username,mustChange:user.must_change_password});
  $('gwho').innerHTML='<b>'+esc(user.username)+'</b>'+(user.rol==='admin'?'Administrador':'Usuario');
  if(user.must_change_password){openPw(true)}else show('appMain');
}

/* ---- ingreso ---- */
$('loginForm').addEventListener('submit',async e=>{
  e.preventDefault();
  const u=$('lgUser').value.trim(),p=$('lgPass').value;
  const m=$('lgMsg');
  if(!u||!p){setMsg(m,'Ingrese usuario y clave.','err');return}
  $('lgBtn').disabled=true;
  try{
    const data=await api('POST','/api/auth/login/',{username:u,password:p});
    $('lgPass').value='';$('lgUser').value='';setMsg(m,'','info');
    enter(data.user);
  }catch(err){setMsg(m,err.data&&err.data.error?err.data.error:'Usuario o clave incorrectos.','err')}
  $('lgBtn').disabled=false;
});

/* ---- cambio de clave ---- */
function openPw(isForced){
  forced=!!isForced;
  $('pwTitle').textContent=forced?'Cambie su clave':'Cambiar clave';
  $('pwForced').classList.toggle('hidden',!forced);
  $('pwOldBox').classList.toggle('hidden',forced);
  $('pwCancel').classList.toggle('hidden',forced);
  ['pwOld','pwNew','pwNew2'].forEach(i=>$(i).value='');setMsg($('pwMsg'),'');
  show('pwView');
}
$('pwForm').addEventListener('submit',async e=>{
  e.preventDefault();
  const o=$('pwOld').value,n=$('pwNew').value,n2=$('pwNew2').value;
  try{
    await api('POST','/api/auth/change-password/',{clave_actual:o,clave_nueva:n,clave_confirmacion:n2});
    ME.mustChange=false;ME.must_change_password=false;forced=false;
    setMsg($('pwMsg'),'Clave actualizada.','ok');
    setTimeout(()=>show('appMain'),700);
  }catch(err){setMsg($('pwMsg'),err.data&&err.data.error?err.data.error:'No se pudo guardar la clave.','err')}
});
$('pwCancel').onclick=()=>show('appMain');

/* ---- menú de la tuerca ---- */
$('gear').onclick=e=>{e.stopPropagation();const h=$('gmenu').classList.toggle('hidden');$('gear').setAttribute('aria-expanded',String(!h))};
document.addEventListener('click',e=>{if(!$('gearWrap').contains(e.target)){$('gmenu').classList.add('hidden');$('gear').setAttribute('aria-expanded','false')}});
$('gPw').onclick=()=>openPw(false);
$('gApp').onclick=()=>show('appMain');
$('gAdm').onclick=()=>{renderAdmin();show('adminView')};
$('gOut').onclick=async()=>{
  try{$('newBtn').click()}catch(e){}
  try{await api('POST','/api/auth/logout/',{})}catch(e){}
  ME=null;setMsg($('lgMsg'),'','info');show('authView');
};

/* ---- administración ---- */
let pend=null;
const okDni=d=>/^\d{8}$/.test(d);
$('adGo').onclick=async()=>{
  setMsg($('adMsg'),'');$('adConfirm').classList.add('hidden');
  const d=$('adDni').value.trim(),r=$('adRol').value;
  if(!okDni(d)){setMsg($('adMsg'),'El DNI debe tener 8 dígitos.','err');return}
  pend={d,r};
  $('adConfirm').innerHTML='<div class="msg info"><b>Confirme el dato:</b> DNI <b>'+esc(d)+'</b> · Rol <b>'+(r==='admin'?'Administrador':'Usuario')+'</b>.<br>Al confirmar, la cuenta se activa con clave inicial igual al Código Único del establecimiento HISMINSA.</div><div class="bar" style="margin-top:8px"><button class="btn" id="adOk" type="button">Confirmar y activar</button><button class="btn sec" id="adNo" type="button">Corregir</button></div>';
  $('adConfirm').classList.remove('hidden');
  $('adOk').onclick=confirmCreate;
  $('adNo').onclick=()=>{pend=null;$('adConfirm').classList.add('hidden')};
};
async function confirmCreate(){
  if(!pend)return;const{d,r}=pend;pend=null;
  try{
    await api('POST','/api/auth/accounts/create/',{dni:d,rol:r});
    $('adConfirm').classList.add('hidden');$('adDni').value='';
    setMsg($('adMsg'),'Cuenta activada para el DNI '+esc(d)+'.','ok');
    renderAdmin();
  }catch(err){setMsg($('adMsg'),err.data&&err.data.error?err.data.error:'No se pudo crear la cuenta.','err')}
}
async function renderAdmin(){
  const t=$('adTable');t.innerHTML='<tr><td>Cargando…</td></tr>';
  try{
    const data=await api('GET','/api/auth/accounts/');
    const rows=data.accounts;
    rows.sort((a,b)=>(a.rol===b.rol?a.username.localeCompare(b.username):(a.rol==='admin'?-1:1)));
    let h='<tr><th>Usuario</th><th>Rol</th><th>Estado</th><th>Último acceso</th><th>Acciones</th></tr>';
    rows.forEach(a=>{
      const me=a.username===(ME&&(ME.username||ME.dni));
      h+='<tr><td><b>'+esc(a.username)+'</b>'+(a.must_change_password?'<div class="small" style="color:var(--mut)">cambio de clave pendiente</div>':'')+'</td>'
        +'<td><span class="pill '+(a.rol==='admin'?'adm':'on')+'">'+(a.rol==='admin'?'Administrador':'Usuario')+'</span></td>'
        +'<td><span class="pill '+(a.activo?'on':'off')+'">'+(a.activo?'Activa':'Desactivada')+'</span></td>'
        +'<td>'+(a.ultimo_acceso?esc(new Date(a.ultimo_acceso).toLocaleString('es-PE')):'—')+'</td>'
        +'<td>'+(me?'':'<button class="smallbtn warn" data-act="reset" data-id="'+esc(a.username)+'" type="button">Resetear clave</button>')
        +(me?'':'<button class="smallbtn" data-act="toggle" data-id="'+esc(a.username)+'" type="button">'+(a.activo?'Desactivar':'Activar')+'</button>')+'</td></tr>';
    });
    t.innerHTML=h;
    t.querySelectorAll('button[data-act]').forEach(b=>b.onclick=()=>adminAct(b));
  }catch(err){t.innerHTML='<tr><td>Error al cargar cuentas.</td></tr>'}
}
async function adminAct(b){
  const id=b.dataset.id,act=b.dataset.act;
  if(b.dataset.arm!=='1'){b.dataset.arm='1';b.dataset.t=b.textContent;b.textContent='¿Confirmar?';setTimeout(()=>{if(b.isConnected){b.dataset.arm='';b.textContent=b.dataset.t}},4000);return}
  try{
    if(act==='reset'){
      await api('POST','/api/auth/accounts/'+encodeURIComponent(id)+'/reset/',{});
      setMsg($('adMsg2'),'Clave de '+esc(id)+' restablecida al Código Único del establecimiento.','ok');
    }else{
      await api('POST','/api/auth/accounts/'+encodeURIComponent(id)+'/toggle/',{});
      setMsg($('adMsg2'),'Cuenta '+esc(id)+' actualizada.','ok');
    }
    renderAdmin();
  }catch(err){setMsg($('adMsg2'),err.data&&err.data.error?err.data.error:'No se pudo completar la acción.','err')}
}

/* ---- arranque ---- */
(async function(){
  setMsg($('lgMsg'),'','info');
  $('lgBtn').disabled=false;
  try{
    const data=await api('GET','/api/auth/session/');
    if(data.authenticated&&data.user){enter(data.user)}
  }catch(e){}
})();
})();

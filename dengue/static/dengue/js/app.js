(function(){
const $=id=>document.getElementById(id);
const f=(n,d=0)=>{if(n===null||isNaN(n))return'—';const p=Math.pow(10,d);return(Math.round(n*p)/p).toLocaleString('es-ES',{minimumFractionDigits:0,maximumFractionDigits:d})};
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));

/* =================== MENÚ =================== */
const drawer=$('drawer'),scrim=$('scrim'),mbtn=$('menuBtn');
function setMenu(open){
  if(open){const t=Math.max(0,document.querySelector('header').getBoundingClientRect().bottom);drawer.style.top=t+'px';scrim.style.top=t+'px'}
  document.body.style.overflow=open?'hidden':'';
  drawer.classList.toggle('open',open);drawer.setAttribute('aria-hidden',String(!open));
  scrim.classList.toggle('hidden',!open);mbtn.setAttribute('aria-expanded',String(open));
}
mbtn.addEventListener('click',()=>setMenu(!drawer.classList.contains('open')));
scrim.addEventListener('click',()=>setMenu(false));
document.addEventListener('keydown',e=>{if(e.key==='Escape'){setMenu(false);closeLb()}});
window.__closeMenu=()=>setMenu(false);
function markNav(v){drawer.querySelectorAll('nav button').forEach(b=>b.classList.toggle('on',b.dataset.v===v))}
window.__mainView='appMain';
function nav(v){
  const prev=window.__mainView;
  if(prev!==v)resetView(prev);
  window.__mainView=v;markNav(v);setMenu(false);
  window.appShow('appMain');
  if(v==='vadeView')openVade();
  if(v==='normaView')openNorma();
  if(v==='frascoView')openFrasco();
  if(v!=='gotaView'&&window.__stopMetro)window.__stopMetro();
}
window.__markNav=markNav;
drawer.querySelectorAll('nav button').forEach(b=>b.addEventListener('click',()=>nav(b.dataset.v)));
markNav('appMain');

/* =================== VADEMÉCUM =================== */
const T=()=>$('vdTipo').value;
const W=()=>{const v=parseFloat(String($('vdPeso').value).replace(',','.'));return v>0?v:null};
const need='<p class="small">Ingrese el peso arriba para calcular.</p>';
const tbl=(head,rows)=>'<div class="tw"><table><tr>'+head.map(h=>'<th>'+h+'</th>').join('')+'</tr>'+rows.map(r=>'<tr>'+r.map(c=>'<td>'+c+'</td>').join('')+'</tr>').join('')+'</table></div>';

/* --- Calculadoras por principio activo (sin cambios de lógica) --- */
function _calcParaOral(w,t){
  if(t==='nino'){if(!w)return need;
    let lo=10*w,hi=15*w,cap=false;if(hi>1000){hi=1000;cap=true}if(lo>1000)lo=1000;
    const mx=Math.min(75*w,4000);
    return '<div>Dosis por toma: <span class="big">'+f(lo)+'–'+f(hi)+' mg</span> cada 4 a 6 horas</div>'+
      tbl(['Presentación','Volumen por toma'],[['Jarabe 120 mg/5 mL',f(lo/24,1)+'–'+f(hi/24,1)+' mL'],['Gotas 100 mg/mL',f(lo/100,1)+'–'+f(hi/100,1)+' mL']])+
      '<p>Máximo en 24 horas: <b>'+f(mx)+' mg</b> y no más de 5 tomas.'+(cap?' La dosis por toma se limitó a 1000 mg, la dosis máxima de adulto.':'')+'</p>';}
  return '<div>Dosis por toma: <span class="big">500–1000 mg</span> (1 a 2 tabletas de 500 mg) cada 6 a 8 horas</div><p>Máximo 4000 mg (8 tabletas) en 24 horas.</p>';}
function _calcParaIV(w){
  if(!w)return need;
  let mg,mx;
  if(w<=10){mg=7.5*w;mx=30*w}else if(w<=33){mg=15*w;mx=Math.min(60*w,2000)}else if(w<=50){mg=15*w;mx=Math.min(60*w,3000)}else{mg=1000;mx=4000}
  let h='<div class="alert amber" style="font-size:.85em"><b>Revise la etiqueta:</b> debe decir 1000 mg/100 mL (10 mg/mL). No confunda mg con mL.</div>';
  h+='<div>Dosis por vez: <span class="big">'+f(mg)+' mg = '+f(mg/10,1)+' mL</span> del frasco 1000 mg/100 mL, en 15 minutos</div>';
  h+='<p>No más de 4 dosis en 24 h. Máximo diario: <b>'+f(mx)+' mg</b>'+(w>50?' (3000 mg si hay riesgo hepático)':'')+'.</p>';
  if(w<=10)h+='<div class="alert amber"><b>≤10 kg: no colgar el frasco; extraer la dosis con jeringa</b> y diluir '+f(mg/10,1)+' mL hasta '+f(mg,0)+' mL con ClNa 0,9 % o dextrosa 5 %.</div>';
  else if(mg<1000)h+='<p>Extraiga los '+f(mg/10,1)+' mL con jeringa (o retire el excedente del frasco).</p>';
  return h;}
function _calcCristal(w,t){
  if(!w&&t!=='am')return need;
  const r=[];
  if(t==='nino'){r.push(['B1 mantenimiento','2–3 mL/kg/h',f(2*w)+'–'+f(3*w)+' mL/h']);r.push(['B2 carga','5–7 mL/kg en 1 h',f(5*w)+'–'+f(7*w)+' mL en 1 h']);r.push(['C bolo','20 mL/kg en 15–30 min',f(20*w)+' mL ('+f(40*w)+'–'+f(80*w)+' mL/h)'])}
  else if(t==='gest'){r.push(['B1 mantenimiento','2–4 mL/kg/h',f(2*w)+'–'+f(4*w)+' mL/h']);r.push(['B2 carga','10 mL/kg en 1 h',f(10*w)+' mL en 1 h']);r.push(['C bolo','10 mL/kg en 15–30 min',f(10*w)+' mL ('+f(20*w)+'–'+f(40*w)+' mL/h)'])}
  else if(t==='am'){r.push(['B1 mantenimiento','2–4 mL/kg/h',w?f(2*w)+'–'+f(4*w)+' mL/h':'ingrese el peso']);r.push(['B2 carga','5 mL/kg en 1 h',w?f(5*w)+' mL en 1 h':'ingrese el peso']);r.push(['C bolo','250 mL en 15–30 min','250 mL (500–1000 mL/h)'])}
  else{r.push(['B1 mantenimiento','2–4 mL/kg/h',f(2*w)+'–'+f(4*w)+' mL/h']);r.push(['B2 carga','10 mL/kg en 1 h',f(10*w)+' mL en 1 h']);r.push(['C bolo','20 mL/kg en 15–30 min',f(20*w)+' mL ('+f(40*w)+'–'+f(80*w)+' mL/h)'])}
  return tbl(['Situación','Dosis','Para este paciente'],r)+'<p class="small">En sobrepeso u obesidad, Manejo Dengue usa el peso ideal para los líquidos.</p>';}
function _calcIns(w){if(!w)return need;return '<div>Infusión: <span class="big">'+f(0.1*w,1)+' U/h</span></div>';}
function _calcDex(w){if(!w)return need;return '<div>Bolo: <span class="big">'+f(2*w)+' mL</span> de dextrosa al 10 % ('+f(0.2*w,1)+' g de glucosa)</div>';}

/* Mapeo principio_activo → función calculadora */
function _getCalcFn(med){
  const p=(med.principio_activo||'').toLowerCase(),v=med.via;
  if(p.includes('paracetamol')&&v==='IV') return (w,t)=>_calcParaIV(w);
  if(p.includes('paracetamol'))            return _calcParaOral;
  if(p.includes('cloruro de sodio')||p.includes('lactato')||p.includes('ringer')||p.includes('cristaloide')) return _calcCristal;
  if(p.includes('insulina'))               return (w,t)=>_calcIns(w);
  if(p.includes('dextrosa'))               return (w,t)=>_calcDex(w);
  return null;}

/* Chips de tipo */
const _CHIP={
  INDICADO:'<span class="chipn ind">Indicado</span>',
  PRECAUCION:'<span class="chipn esp">Precaución</span>',
  CONTRAINDICADO:'<span class="chipn no">No usar</span>'};
const _CHIP_ORIG='<span class="chipn esp" title="Agregado por el establecimiento">Personalizado</span>';

/* --- Caché de la BD --- */
let _vadeCache=null;
async function _fetchVade(){
  if(_vadeCache!==null)return _vadeCache;
  try{
    const r=await fetch('/api/vademecum/?activo=true');
    if(!r.ok)throw new Error('HTTP '+r.status);
    _vadeCache=(await r.json()).medicamentos||[];
  }catch(e){
    console.warn('Vademécum: no se pudo cargar desde la BD.',e);
    _vadeCache=[];
  }
  return _vadeCache;}

/* Normaliza texto para búsqueda */
const _norm=s=>s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'');

/* Renderiza la lista a partir de los datos de la BD */
function _renderVadeFromData(meds){
  const w=W(),t=T();
  const q=_norm($('vdBus').value.trim());
  const open=new Set([...document.querySelectorAll('#vdList details[open]')].map(d=>d.dataset.id));

  /* Filtro por búsqueda */
  const filtrados=meds.filter(m=>{
    if(!q)return true;
    return _norm(m.nombre+' '+m.principio_activo+' '+m.indicacion+' '+m.dosis_descripcion).includes(q);});

  const indicados=filtrados.filter(m=>m.tipo_uso!=='CONTRAINDICADO');
  const contras  =filtrados.filter(m=>m.tipo_uso==='CONTRAINDICADO');

  let h='';

  /* ---- Sección: Medicamentos y soluciones ---- */
  if(indicados.length){
    h+='<div class="vdsec">Medicamentos y soluciones</div>';
    indicados.forEach(m=>{
      const calcFn=_getCalcFn(m);
      const mid='bd'+m.id;
      const abierto=open.has(mid)||(q&&q.length>1)?'open':'';
      h+='<details class="drug" data-id="'+mid+'" '+abierto+'>';
      h+='<summary><b class="dn">'+esc(m.nombre)+'</b>'+(_CHIP[m.tipo_uso]||'');
      if(m.origen==='CUSTOM')h+=_CHIP_ORIG;
      h+='<span class="dc">'+esc(m.principio_activo)+'</span></summary>';
      h+='<div class="dbody">';
      if(m.indicacion)h+='<h4>Cuándo usarlo</h4><p>'+esc(m.indicacion).replace(/\n/g,'<br>')+'</p>';
      if(m.dosis_descripcion){
        h+='<h4>Dosis'+(m.origen==='NTS'?' según la norma':'')+'</h4>';
        h+='<p>'+esc(m.dosis_descripcion).replace(/\n/g,'<br>')+'</p>';}
      if(calcFn)h+='<div class="calc"><b>Calculadora</b>'+calcFn(w,t)+'</div>';
      if(m.contraindicaciones_texto)h+='<h4>Contraindicaciones</h4><p>'+esc(m.contraindicaciones_texto).replace(/\n/g,'<br>')+'</p>';
      if(m.precauciones_texto)h+='<h4>Precauciones</h4><p>'+esc(m.precauciones_texto).replace(/\n/g,'<br>')+'</p>';
      h+='<p class="small" style="margin-top:8px">Fuente: '+(m.origen==='NTS'?'NTS N.° 211-MINSA/DGIESP-2024.':'Agregado por el establecimiento.')+'</p>';
      h+='</div></details>';});
  }

  /* ---- Sección: No usar ---- */
  if(contras.length){
    h+='<div class="vdsec">No usar o evitar en dengue</div><div class="card"><ul class="nolist">';
    contras.forEach(m=>{
      h+='<li><b>'+esc(m.nombre)+'</b><span class="chipn no">No</span>';
      if(m.origen==='CUSTOM')h+=_CHIP_ORIG;
      h+='<br>'+esc(m.indicacion).replace(/\n/g,'<br>');
      if(m.contraindicaciones_texto)h+=' '+esc(m.contraindicaciones_texto).replace(/\n/g,' ');
      if(m.precauciones_texto)h+='<br><span class="small">Precaución: '+esc(m.precauciones_texto)+'</span>';
      h+='</li>';});
    h+='</ul></div>';}

  if(!indicados.length&&!contras.length){
    if(q)h+='<div class="card">No hay resultados para <b>'+esc($('vdBus').value.trim())+'</b>.</div>';
    else h+='<div class="card">El Vademécum no tiene medicamentos activos. Contacte al administrador.</div>';}

  h+='<p class="small">Fuente: NTS N.° 211-MINSA/DGIESP-2024. Las dosis son orientativas; verifique siempre la indicación y la presentación disponible.</p>';
  $('vdList').innerHTML=h;}

async function renderVade(){
  if(!_vadeCache)$('vdList').innerHTML='<p class="small">Cargando medicamentos…</p>';
  const meds=await _fetchVade();
  _renderVadeFromData(meds);}

$('vdList').addEventListener('click',e=>{const b=e.target.closest('.reflink');if(b)goNorma(+b.dataset.p)});
['vdPeso','vdTipo','vdBus'].forEach(id=>$(id).addEventListener('input',renderVade));
function fromManejo(force){
  const s=manejoSnap||{peso:$('peso').value,edad:$('edad').value,edadU:$('edadU').value,gest:$('gest').checked,sexo:$('sexo').value};
  const p=parseFloat(s.peso),e=parseFloat(s.edad),u=s.edadU;
  if(!(p>0)&&!(e>=0)){if(force)$('vdNota').textContent='No hay datos del paciente en Manejo Dengue.';return}
  if(p>0&&(force||!$('vdPeso').value))$('vdPeso').value=p;
  if(e>=0){const y=u==='a'?e:u==='m'?e/12:e/365;
    let t=y<18?'nino':(y>=60?'am':'adulto');
    if(s.gest&&s.sexo==='F')t='gest';
    if(force||!$('vdPeso').dataset.set)$('vdTipo').value=t;}
  $('vdPeso').dataset.set='1';
  $('vdNota').textContent='Se usaron los datos de Manejo Dengue (peso real). Puede cambiarlos.';}
$('vdUsar').addEventListener('click',()=>{fromManejo(true);renderVade()});
function openVade(){_vadeCache=null;renderVade();}

/* =================== NORMA =================== */
let nLoaded=false,nHtml='',marks=[],cur=-1,fs=16;
const nb=$('normaBody');
function openNorma(){
  if(nLoaded)return;nLoaded=true;
  nHtml=$('normaTpl').innerHTML.replace(/src="norma\//g,'src="'+IMGBASE);
  nb.innerHTML=nHtml;
  let toc=[];try{toc=JSON.parse($('normaToc').textContent)}catch(e){}
  $('toc').innerHTML=toc.map(([l,t,i])=>'<a href="#'+i+'" class="l'+l+'" data-id="'+i+'">'+esc(t)+'</a>').join('');
}
const IMGBASE=(window.NORMA_IMG_BASE||'norma/');
$('toc').addEventListener('click',e=>{const a=e.target.closest('a');if(!a)return;e.preventDefault();
  const el=document.getElementById(a.dataset.id);$('toc').classList.add('hidden');$('nTocBtn').setAttribute('aria-expanded','false');
  if(el)scrollToEl(el)});
$('nTocBtn').addEventListener('click',()=>{const h=$('toc').classList.toggle('hidden');$('nTocBtn').setAttribute('aria-expanded',String(!h))});
function scrollToEl(el){const y=el.getBoundingClientRect().top+window.scrollY-70;window.scrollTo({top:y,behavior:'smooth'})}
function goNorma(p){
  window.__mainView='normaView';markNav('normaView');window.appShow('appMain');openNorma();
  setTimeout(()=>{const el=nb.querySelector('.pg[data-p="'+p+'"]');if(el)scrollToEl(el)},60);
}
const fold=s=>s.split('').map(ch=>ch.normalize('NFD').charAt(0).toLowerCase()).join('');
let st=null;
$('nBus').addEventListener('input',()=>{clearTimeout(st);st=setTimeout(search,300)});
$('nBus').addEventListener('keydown',e=>{if(e.key==='Enter'){e.preventDefault();step(e.shiftKey?-1:1)}});
function search(){
  const q=fold($('nBus').value.trim());
  nb.innerHTML=nHtml;marks=[];cur=-1;
  if(q.length<3){$('nCnt').textContent='';return}
  nb.querySelectorAll('details').forEach(d=>d.open=true);
  const walker=document.createTreeWalker(nb,NodeFilter.SHOW_TEXT,null);
  const nodes=[];while(walker.nextNode())nodes.push(walker.currentNode);
  for(const node of nodes){
    const txt=node.nodeValue,ft=fold(txt);let i=ft.indexOf(q);if(i<0)continue;
    const frag=document.createDocumentFragment();let last=0;
    while(i>=0&&marks.length<800){
      frag.appendChild(document.createTextNode(txt.slice(last,i)));
      const m=document.createElement('mark');m.textContent=txt.slice(i,i+q.length);frag.appendChild(m);marks.push(m);
      last=i+q.length;i=ft.indexOf(q,last);
    }
    frag.appendChild(document.createTextNode(txt.slice(last)));node.parentNode.replaceChild(frag,node);
    if(marks.length>=800)break;
  }
  $('nCnt').textContent=marks.length?marks.length+(marks.length>=800?'+':'')+' resultados':'Sin resultados';
  if(marks.length)step(1);
}
function step(d){if(!marks.length)return;if(cur>=0)marks[cur].classList.remove('cur');cur=(cur+d+marks.length)%marks.length;
  marks[cur].classList.add('cur');scrollToEl(marks[cur]);$('nCnt').textContent=(cur+1)+' de '+marks.length}
$('nNext').addEventListener('click',()=>step(1));$('nPrev').addEventListener('click',()=>step(-1));
$('nMas').addEventListener('click',()=>{fs=Math.min(22,fs+1);nb.style.fontSize=fs+'px'});
$('nMenos').addEventListener('click',()=>{fs=Math.max(13,fs-1);nb.style.fontSize=fs+'px'});
/* visor de imágenes */
const lb=$('lb');
function openLb(src){lb.querySelector('img').src=src;lb.classList.remove('hidden','zoom');document.body.style.overflow='hidden'}
function closeLb(){if(lb.classList.contains('hidden'))return;lb.classList.add('hidden');document.body.style.overflow=''}
nb.addEventListener('click',e=>{
  const im=e.target.closest('figure.pimg img');if(im){openLb(im.src);return}
  const b=e.target.closest('.orig');if(b)openLb(IMGBASE+b.dataset.img);
});
lb.addEventListener('click',e=>{if(e.target.classList.contains('x')||e.target===lb)closeLb();else if(e.target.tagName==='IMG')lb.classList.toggle('zoom')});
/* =================== HERRAMIENTAS DE ENFERMERÍA =================== */
const num=id=>{const v=parseFloat(String($(id).value).replace(',','.'));return isFinite(v)?v:null};
const hhmm=d=>String(d.getHours()).padStart(2,'0')+':'+String(d.getMinutes()).padStart(2,'0');
const ddmm=d=>String(d.getDate()).padStart(2,'0')+'/'+String(d.getMonth()+1).padStart(2,'0')+'/'+d.getFullYear();
const dur=h=>{let m=Math.round(h*60);return Math.floor(m/60)+' h '+String(m%60).padStart(2,'0')+' min'};
/* --- calculador de goteo --- */
let G=null;
function eqVal(){return +document.querySelector('input[name=gEq]:checked').value}
$('gEq').addEventListener('change',()=>{$('gEq').querySelectorAll('label').forEach(l=>l.classList.toggle('on',l.querySelector('input').checked));gCalc()});
['gVol','gTie','gTieU'].forEach(id=>$(id).addEventListener('input',gCalc));
function gCalc(){
  const v=num('gVol'),t=num('gTie'),eq=eqVal();
  if(!(v>0)||!(t>0)){G=null;$('gRes').innerHTML='';$('gMetroCard').classList.add('hidden');stopMetro();return}
  const min=$('gTieU').value==='h'?t*60:t, mlh=v/(min/60), gtt=v*eq/min;
  G={v,min,mlh,gtt,eq};
  let h='<div class="res"><div class="gx">'+f(gtt)+' <small>gotas/min</small></div><div class="sx">'+f(mlh,1)+' ml/h · 1 gota cada '+f(60/gtt,1)+' s</div></div>';
  if(mlh>500)h+='<div class="alert"><b>Sugerencia: Usar Catéter N° 18G o 16G.</b> El flujo supera los 500 ml/h.</div>';
  if(gtt>180)h+='<div class="alert amber">Más de 180 gotas/min es difícil de contar a simple vista'+(eq===60?'.':'; considere usar macrogotero.')+'</div>';
  h+='<div class="bar"><button class="btn" type="button" id="gMetro">Calibrar con metrónomo</button><button class="btn sec" type="button" id="gToF">Planificar frascos</button><button class="btn sec" type="button" id="gToT">Verificar goteo</button></div>';
  $('gRes').innerHTML=h;
  $('mTxt').textContent=f(gtt)+' gotas/min';
  if(metroOn)startMetro();
}
$('gRes').addEventListener('click',e=>{
  if(!G)return;
  if(e.target.id==='gMetro'){$('gMetroCard').classList.remove('hidden');$('gMetroCard').scrollIntoView({behavior:'smooth',block:'center'});if(!metroOn)startMetro()}
  if(e.target.id==='gToF'){const mlh=Math.round(G.mlh*10)/10,eq=String(G.eq);nav('frascoView');$('fFlu').value=mlh;$('fFluU').value='mlh';$('fEq').value=eq;fCalc()}
  if(e.target.id==='gToT'){const gt=Math.round(G.gtt),eq=String(G.eq);nav('tapView');$('tMeta').value=gt;$('tEq').value=eq;tapRender()}
});
/* metrónomo */
let metroOn=false,mTimer=null,actx=null,mNext=0;
function tick(){
  if(!$('mSnd').checked)return;
  try{actx=actx||new (window.AudioContext||window.webkitAudioContext)();if(actx.state==='suspended')actx.resume();
    const o=actx.createOscillator(),g=actx.createGain(),t=actx.currentTime;
    o.frequency.value=1200;g.gain.setValueAtTime(0.0001,t);g.gain.exponentialRampToValueAtTime(0.4,t+0.004);g.gain.exponentialRampToValueAtTime(0.0001,t+0.05);
    o.connect(g);g.connect(actx.destination);o.start(t);o.stop(t+0.06);}catch(e){}
}
function beat(){
  if(!metroOn||!G)return;
  const dot=$('mDot');dot.classList.add('on');setTimeout(()=>dot.classList.remove('on'),Math.min(120,30000/G.gtt));tick();
  const per=60000/G.gtt;mNext+=per;const now=performance.now();if(mNext<now)mNext=now+per;
  mTimer=setTimeout(beat,mNext-now);
}
function startMetro(){if(!G)return;clearTimeout(mTimer);metroOn=true;mNext=performance.now();$('mBtn').textContent='Detener metrónomo';
  try{actx=actx||new (window.AudioContext||window.webkitAudioContext)();actx.resume&&actx.resume()}catch(e){}beat()}
function stopMetro(){metroOn=false;clearTimeout(mTimer);const b=$('mBtn');if(b)b.textContent='Iniciar metrónomo';$('mDot').classList.remove('on')}
$('mBtn').addEventListener('click',()=>metroOn?stopMetro():startMetro());
document.addEventListener('visibilitychange',()=>{if(document.hidden)stopMetro()});
window.__stopMetro=stopMetro;

/* --- planificador de frascos --- */
function nowFill(force){const d=new Date();if(force||!$('fFec').value)$('fFec').value=d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');if(force||!$('fIni').value)$('fIni').value=hhmm(d)}
$('fAhora').addEventListener('click',()=>{nowFill(true);fCalc()});
['fFlu','fFluU','fEq','fFra','fFec','fIni','fTur'].forEach(id=>$(id).addEventListener('input',fCalc));
let rotTxt='';
function fCalc(){
  const fl=num('fFlu'),eq=+$('fEq').value,sz=+$('fFra').value,tur=+$('fTur').value;
  if(!(fl>0)){$('fOut').innerHTML='';return}
  const mlh=$('fFluU').value==='mlh'?fl:fl*60/eq, gtt=mlh*eq/60, h=sz/mlh;
  let o='';
  const fe=$('fFec').value,hi=$('fIni').value;
  if(fe&&hi){
    const st=new Date(fe+'T'+hi+':00'),en=new Date(st.getTime()+h*3600000);
    const otroDia=en.toDateString()!==st.toDateString();
    o+='<div class="res"><div class="sx">El frasco de '+f(sz)+' ml se termina a las</div><div class="gx">'+hhmm(en)+'</div><div class="sx">'+(otroDia?'del '+ddmm(en)+' · ':'')+'Duración: '+dur(h)+'</div></div>';
    rotTxt='FECHA: '+ddmm(st)+'\nHORA INICIO: '+hhmm(st)+'\nHORA TÉRMINO: '+hhmm(en)+(otroDia?' ('+ddmm(en)+')':'')+'\nGOTAS/MIN: '+f(gtt)+' ('+(eq===20?'macrogotero':'microgotero')+')\nVOLUMEN: '+f(sz)+' ml · '+f(mlh,1)+' ml/h';
  }else{
    o+='<div class="res"><div class="sx">Duración del frasco de '+f(sz)+' ml</div><div class="gx">'+dur(h)+'</div><div class="sx">Ingrese la hora de inicio para saber a qué hora se termina.</div></div>';rotTxt='';
  }
  const vt=mlh*tur,nf=vt/sz;
  o+='<div class="alert info">Para un turno de '+tur+' horas necesitarás <b>'+f(nf,1)+' frascos ('+f(vt)+' ml)</b>: deje listos '+Math.ceil(nf-1e-9)+' frasco'+(Math.ceil(nf-1e-9)===1?'':'s')+' de '+f(sz)+' ml.</div>';
  o+='<div class="small">Flujo: '+f(mlh,1)+' ml/h = '+f(gtt)+' gotas/min con '+(eq===20?'macrogotero':'microgotero')+'.</div>';
  if(rotTxt)o+='<h3 style="margin:14px 0 4px;color:var(--navy)">Rótulo para el frasco</h3><div class="rotulo" id="fRot">'+esc(rotTxt)+'</div><div class="bar"><button class="btn sec" type="button" id="fCopy">Copiar rótulo</button><span id="fCopyMsg" class="small"></span></div>';
  $('fOut').innerHTML=o;
}
$('fOut').addEventListener('click',async e=>{
  if(e.target.id!=='fCopy')return;
  let ok=false;try{await navigator.clipboard.writeText(rotTxt);ok=true}catch(err){}
  if(!ok){const r=document.createRange();r.selectNodeContents($('fRot'));const s=getSelection();s.removeAllRanges();s.addRange(r);try{ok=document.execCommand('copy')}catch(err){}}
  $('fCopyMsg').textContent=ok?'Copiado.':'Seleccione el texto del recuadro y cópielo.';
});
function openFrasco(){nowFill(false);fCalc()}

/* --- verificador tap-to-drop --- */
let taps=[];
function tapRender(){
  const n=taps.length;$('tapN').textContent=n?n:'';
  const meta=num('tMeta'),eq=+$('tEq').value;
  if(n<5){$('tOut').innerHTML=n?'<p style="text-align:center">Siga tocando: faltan '+(5-n)+' toque'+(5-n===1?'':'s')+'.</p>':'';return}
  const L=taps.slice(-8),rate=60000*(L.length-1)/(L[L.length-1]-L[0]),mlh=rate*60/eq;
  let cls='',msg='';
  if(meta>0){const d=(rate-meta)/meta*100;
    if(Math.abs(d)<=10)msg='<div class="alert info"><b>Dentro de la meta</b> ('+(d>=0?'+':'')+f(d)+' % frente a '+f(meta)+' gotas/min).</div>';
    else if(d<0){cls='amber';msg='<div class="alert amber"><b>Más lento que la meta ('+f(d)+' %).</b> Revise si hay obstrucción, acodadura de la línea o vía infiltrada, y ajuste la llave reguladora.</div>'}
    else{cls='warn';msg='<div class="alert"><b>Más rápido que la meta (+'+f(d)+' %).</b> Reduzca el goteo con la llave reguladora.</div>'}}
  $('tOut').innerHTML='<div class="res '+cls+'"><div class="sx">Goteo real medido</div><div class="gx">'+f(rate)+' <small>gotas/min</small></div><div class="sx">'+f(mlh)+' ml/h</div></div>'+msg+'<p class="small">Se usan los últimos '+L.length+' toques. Se considera dentro de la meta una diferencia de hasta 10 %.</p>';
}
function doTap(){
  const t=performance.now();if(taps.length&&t-taps[taps.length-1]>10000)taps=[];
  taps.push(t);const b=$('tapBtn');b.classList.add('hit');setTimeout(()=>b.classList.remove('hit'),90);tapRender();
}
$('tapBtn').addEventListener('pointerdown',e=>{e.preventDefault();doTap()});
$('tapBtn').addEventListener('keydown',e=>{if(e.key===' '||e.key==='Enter'){e.preventDefault();if(!e.repeat)doTap()}});
$('tReset').addEventListener('click',()=>{taps=[];tapRender()});
['tMeta','tEq'].forEach(id=>$(id).addEventListener('input',tapRender));

/* =================== LIMPIEZA AL CAMBIAR DE OPCIÓN =================== */
let manejoSnap=null;
function resetView(v){
  if(v==='appMain'){manejoSnap={peso:$('peso').value,edad:$('edad').value,edadU:$('edadU').value,gest:$('gest').checked,sexo:$('sexo').value};try{$('newBtn').click()}catch(e){}}
  if(v==='vadeView'){$('vdPeso').value='';delete $('vdPeso').dataset.set;$('vdTipo').value='adulto';$('vdBus').value='';$('vdNota').textContent='';$('vdList').innerHTML=''}
  if(v==='gotaView'){$('gVol').value='';$('gTie').value='';$('gTieU').value='h';document.querySelector('input[name=gEq][value="20"]').checked=true;
    $('gEq').querySelectorAll('label').forEach(l=>l.classList.toggle('on',l.querySelector('input').checked));gCalc()}
  if(v==='frascoView'){['fFlu','fFec','fIni'].forEach(id=>$(id).value='');$('fFluU').value='mlh';$('fEq').value='20';$('fFra').value='1000';$('fTur').value='6';$('fOut').innerHTML='';rotTxt=''}
  if(v==='tapView'){$('tMeta').value='';$('tEq').value='20';taps=[];tapRender()}
  if(v==='normaView'){$('nBus').value='';if(nLoaded&&marks.length)nb.innerHTML=nHtml;marks=[];cur=-1;$('nCnt').textContent='';$('toc').classList.add('hidden');$('nTocBtn').setAttribute('aria-expanded','false');closeLb()}
}
function resetAll(){['appMain','vadeView','gotaView','frascoView','tapView','normaView'].forEach(resetView);manejoSnap=null;window.__mainView='appMain';markNav('appMain')}
$('gOut').addEventListener('click',resetAll);
})();

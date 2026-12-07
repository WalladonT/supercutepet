const $=s=>document.querySelector(s), el=(tag,attrs={
},...children)=>{
  const n=document.createElement(tag);
  for(const [k,v]of Object.entries(attrs)){
    if(k.startsWith('on'))n.addEventListener(k.slice(2),v);
    else if(k==='class')n.className=v;
    else if(k==='text')n.textContent=v;
    else if(k in n)n[k]=v;
    else n.setAttribute(k,v)
  }for(const c of children.flat())if(c!==null&&c!==undefined)n.append(typeof c==='string'?document.createTextNode(c):c);
  return n
};
const clone=o=>structuredClone(o), tabs={
  pets:'Pets',seals:'Seals',relics:'Relics',relic_rewards:'Relic Rewards',abilities:'Abilities',registry:'Triggers / Effects',shop:'Shop',balance:'Global Balance',validation:'Validation'
};
let bundle,saved,revision,token,assetPaths=[],schemas={
},tab='pets',selected='',query='',filter='',sort='name',undo=[],compared=new Set(),report={
  errors:[],warnings:[]
};
const DRAFT='supercutepet.balance.draft.v1';
const rows=()=>bundle[tab]?.items||[], idmap=items=>Object.fromEntries(items.map(x=>[x.id,x]));
const effects=()=>idmap(bundle.effects.items), triggers=()=>idmap(bundle.triggers.items), conditions=()=>idmap(bundle.effects.conditions);
const img=path=>path?.replace('res://','/')||'', title=s=>s.replaceAll('_',' ').replace(/\b\w/g,c=>c.toUpperCase());
const isDirty=()=>JSON.stringify(bundle)!==JSON.stringify(saved);
function message(text,error=false){
  $('#message').textContent=text;
  $('#message').className=error?'error':''
}
function mark(){
  const dirty=isDirty();
  $('#dirty').textContent=dirty?'Unsaved changes':'Saved to project';
  $('#dirty').className=dirty?'unsaved':'';
  $('#undo').disabled=!undo.length;
  if(dirty)localStorage.setItem(DRAFT,JSON.stringify({
    revision,bundle
  }));
  else localStorage.removeItem(DRAFT)
}
function change(fn,rerender=true){
  undo.push(clone(bundle));
  if(undo.length>40)undo.shift();
  fn();
  mark();
  if(rerender)render()
}
async function api(path,body){
  const r=await fetch(path,{
    method:body?'POST':'GET',headers:body?{
      'Content-Type':'application/json','X-Editor-Token':token
    }:{
    },body:body?JSON.stringify(body):undefined
  });
  const d=await r.json();
  if(!r.ok)throw Error(d.error||r.statusText);
  return d
}
function confirmAction(heading,text,fn){
  $('#confirm-title').textContent=heading;
  $('#confirm-text').textContent=text;
  $('#confirm').showModal();
  $('#accept-confirm').onclick=()=>{
    $('#confirm').close();
    fn()
  }
}
$('#cancel-confirm').onclick=()=>$('#confirm').close();
async function load(restoreDraft=false){
  try{
    const d=await api('/api/data');
    bundle=d.bundle;
    saved=clone(bundle);
    revision=d.revision;
    token=d.token;
    assetPaths=d.assets;
    schemas=d.schemas;
    undo=[];
    if(restoreDraft){
      try{
        const draft=JSON.parse(localStorage.getItem(DRAFT));
        if(draft&&draft.revision===revision){
          bundle=draft.bundle;
          message('Your unsaved draft was restored. Validate and Save to project when ready.')
        }else if(draft)message('An older local draft exists, but project data changed. It was not applied.',true)
      }catch{
        message('Could not restore the browser draft.',true)
      }
    }else localStorage.removeItem(DRAFT);
    if(d.interrupted)message('An interrupted data transaction was detected. Use Validation → Restore last valid version.',true);
    render();
    mark()
  }catch(e){
    message(e.message,true)
  }
}
window.addEventListener('beforeunload',e=>{
  if(bundle&&isDirty()){
    e.preventDefault();
    e.returnValue='Unsaved balance edits'
  }
});
$('#undo').onclick=()=>{
  if(undo.length){
    bundle=undo.pop();
    mark();
    render()
  }
};
$('#reload').onclick=()=>isDirty()?confirmAction('Discard unsaved edits?','This reloads the canonical project JSON and discards your browser draft.',()=>load()):load();
$('#validate').onclick=()=>validate();
// Save the submitted snapshot, not edits made while Godot validation is in flight.
let saving = false;
$('#save').onclick = async () => {
  if (saving) return;
  saving = true;
  $('#save').disabled = true;
  const submitted = clone(bundle);
  try {
    message('Validating with Godot…');
    const r = await api('/api/save', {
      bundle: submitted, revision
    });
    report = r;
    if (r.errors.length) {
      tab = 'validation';
      render();
      message('Save blocked. Fix the validation errors below.', true);
      return;
    }
    saved = submitted;
    revision = r.revision;
    if (!isDirty()) undo = [];
    mark();
    message(isDirty() ? 'Submitted changes saved. Newer edits remain unsaved.' : 'Saved to project. Previous valid configuration backed up. Restart the game or use Reload data in the main menu.');
    render();
  } catch (e) {
    message(e.message, true);
  }
  finally {
    saving = false;
    $('#save').disabled = false;
  }
};
async function validate(){
  try{
    message('Validating references, assets, probabilities, and registered effects…');
    report=await api('/api/validate',{
      bundle
    });
    tab='validation';
    render();
    message(report.errors.length?'Configuration has errors. Nothing was saved.':'Validation passed. '+report.warnings.length+' warning(s).',!!report.errors.length)
  }catch(e){
    message(e.message,true)
  }
}
function options(values,value,onchange){
  return el('select',{
    value,onchange:e=>onchange(e.target.value)
  },values.map(v=>el('option',{
    value:typeof v==='object'?v.value:v,text:typeof v==='object'?v.label:v,selected:(typeof v==='object'?v.value:v)==value
  })))
}
function field(label,value,onchange,{
  type='text',wide=false,hint='',choices=null,min=null,max=null,step=null,readonly=false
}={
}){
  let input;
  if(choices)input=options(choices,value,onchange);
  else if(type==='textarea')input=el('textarea',{
    value,onchange:e=>onchange(e.target.value)
  });
  else input=el('input',{
    type,value:type==='checkbox'?'':value,checked:type==='checkbox'?value:false,readOnly:readonly,onchange:e=>onchange(type==='checkbox'?e.target.checked:type==='number'?(e.target.value===''?null:Number(e.target.value)):e.target.value)
  });
  if(min!==null)input.min=min;
  if(max!==null)input.max=max;
  if(step!==null)input.step=step;
  return el('label',{
    class:'field'+(wide?' wide':'')
  },label,input,hint?el('span',{
    class:'hint',text:hint
  }):null)
}
function itemField(item,key,label,config={
}){
  return field(label,item[key],v=>change(()=>item[key]=v),config)
}
function heading(text,button){
  return el('div',{
    class:'section-head'
  },el('h3',{
    text
  }),button||null)
}
function render(){
  if(!bundle)return;
  $('#title').textContent=tabs[tab];
  $('#subtitle').textContent={
    relics:'Permanent run treasures. Shared, unscaled abilities.',relic_rewards:'Configure milestones and weighted reward choices.',pets:'Tune little friends. Keep the big picture.',seals:'Permanent choices. Endless combinations.',abilities:'Build behavior from registered, reusable pieces.',registry:'The supported vocabulary of the game engine.',shop:'Shape the choices offered each round.',balance:'Tune the run, economy, and progression.',validation:'Check changes before they reach the game.'
  }[tab];
  $('#nav').replaceChildren(...Object.entries(tabs).map(([k,v])=>el('button',{
    class:k===tab?'active':'',text:v,onclick:()=>{
      tab=k;
      selected='';
      query='';
      filter='';
      compared.clear();
      render()
    }
  })));
  const w=$('#workspace');
  w.replaceChildren();
  if(['pets','seals','relics','abilities'].includes(tab))renderRoster(w);
  else if(tab==='registry')renderRegistry(w);
  else if(tab==='balance')renderBalance(w);
  else if(tab==='shop')renderShop(w);
  else if(tab==='relic_rewards')renderRelicRewards(w);
  else renderValidation(w);
  mark()
}
function addItem(duplicate=false){
  const source=rows().find(x=>x.id===selected);
  let id=$('#new-id').value.trim();
  if(!id){
    const base=duplicate?source.id+'_copy':'new_'+tab.slice(0,-1);
    id=base;
    let i=2;
    while(rows().some(x=>x.id===id))id=base+'_'+i++
  }if(!/^[a-z][a-z0-9_]*$/.test(id)||rows().some(x=>x.id===id)){
    message('Choose a unique stable ID using lowercase letters, digits, and underscores.',true);
    return
  }change(()=>{
    let p;
    if(duplicate)p=clone(source);
    else if(tab==='pets')p={
      id,name:'New Pet',description:'',enabled:true,sprite:assetPaths.find(x=>x.includes('/pets/'))||'',rarity:'Common',min_shop_level:1,weight:1,atk:3,hp:5,abilities:[]
    };
    else if(tab==='relics')p={id,name:'New Relic',description:'',enabled:true,tier:1,weight:1,icon_path:'res://assets/seals/seal_tier_1_gray.png',abilities:[],modes:['roguelike'],tags:[]};
    else if(tab==='seals')p={
      id,name:'New Seal',description:'',enabled:true,tier:1,price:3,weight:1,icon:'',icon_path:'res://assets/seals/seal_tier_1_gray.png',abilities:[]
    };
    else p={
      id,name:'New Ability',description:'',enabled:true,trigger:'after_attack',priority:0,conditions:[{
        type:'alive',parameters:{
        }
      }],effects:[defaultEffect('modify_stat')],limits:{
        times_per_battle:null,times_per_exchange:null
      }
    };
    p.id=id;
    if(duplicate)p.name+=' copy';
    rows().push(p);
    selected=id;
    query='';
    filter=''
  })
}
function references(id){
  const refs=[];
  for(const cat of ['pets','seals','relics'])for(const p of bundle[cat].items)if(p.abilities.includes(id))refs.push(cat+': '+p.name);
  for(const a of bundle.abilities.items)for(const c of a.conditions)if(c.parameters.id===id)refs.push('Condition in '+a.name);
  for(const g of bundle.ghosts.items)if(g.team.some(p=>p[0]===id))refs.push('Ghost: '+g.name);
  if(bundle.ghosts.seal_loadouts.flat().includes(id))refs.push('Ghost Seal loadout');
  return refs
}
function removeItem(item){
  if(tab==='relics' && saved.relics.items.some(r=>r.id===item.id)){message('Saved Relic IDs may be owned by existing runs. Disable this Relic instead of deleting it.',true);return;}
  const refs=references(item.id);
  if(refs.length){
    message('Deletion blocked. Referenced by: '+refs.join(', ')+'. Disable this definition or remove its references first.',true);
    return
  }confirmAction('Delete '+item.name+'?','Prefer disabling content used by saved teams. Deleted stable IDs can make older saves unavailable.',()=>change(()=>{
    bundle[tab].items=rows().filter(x=>x.id!==item.id);
    selected=''
  }))
}
function renderRoster(w){
  let list=rows().filter(p=>(p.name+' '+p.id+' '+p.description).toLowerCase().includes(query.toLowerCase())&&(!filter||filter==='disabled'&&!p.enabled||filter==='enabled'&&p.enabled||p.rarity===filter||String(p.tier)===filter));
  list.sort((a,b)=>['seals','relics'].includes(tab)&&a.tier!==b.tier?a.tier-b.tier:typeof a[sort]==='number'?b[sort]-a[sort]:String(a[sort]||a.name).localeCompare(String(b[sort]||b.name)));
  if(!rows().some(x=>x.id===selected))selected=list[0]?.id||'';
  const panel=el('section',{
    class:'panel list-panel'
  });
  const filterOptions=['','enabled','disabled',...(tab==='pets'?['Common','Rare','Epic','Legendary','Mythical']:['seals','relics'].includes(tab)?['1','2','3']:[])];
  panel.append(el('div',{
    class:'filters'
  },el('input',{
    placeholder:'Search '+tabs[tab].toLowerCase(),value:query,oninput:e=>{
      const pos=e.target.selectionStart;
      query=e.target.value;
      render();
      const input=$('.filters input');
      input.focus();
      input.setSelectionRange(pos,pos)
    }
  }),options(filterOptions.map(x=>({
    value:x,label:x?x==='1'||x==='2'||x==='3'?'Tier '+x:title(x):'All definitions'
  })),filter,v=>{
    filter=v;
    render()
  }),options(['name','id',...(tab==='pets'?['atk','hp','weight']:['seals','relics'].includes(tab)?['weight']:['priority'])],sort,v=>{
    sort=v;
    render()
  })));
  panel.append(el('div',{
    class:'toolbar'
  },el('input',{
    id:'new-id',placeholder:'New stable ID (optional)'
  }),el('button',{
    text:'+ Add',onclick:()=>addItem()
  })));
  const roster=el('div',{
    class:'roster'
  });
  let lastTier=null;
  for(const p of list){
    if(['seals','relics'].includes(tab)&&p.tier!==lastTier){
      roster.append(el('div',{
        class:'subhead',text:'TIER '+['I','II','III'][p.tier-1]
      }));
      lastTier=p.tier
    }roster.append(el('div',{
      class:'checks'
    },el('input',{
      type:'checkbox',checked:compared.has(p.id),'aria-label':'Compare '+p.name,onchange:e=>{
        e.target.checked?compared.add(p.id):compared.delete(p.id);
        render()
      }
    }),el('button',{
      class:selected===p.id?'selected':'',onclick:()=>{
        selected=p.id;
        render()
      }
    },p.sprite||p.icon_path?el('img',{
      src:img(p.sprite||p.icon_path),alt:''
    }):null,el('div',{
    },el('span',{
      class:'row-name',text:p.name
    }),el('span',{
      class:'row-sub',text:p.rarity||p.trigger||'Tier '+p.tier
    }),!p.enabled?el('span',{
      class:'badge',text:'Disabled'
    }):null))))
  }panel.append(roster,el('p',{
    class:'hint',text:list.length+' / '+rows().length+' definitions · check rows to compare'
  }));
  const item=rows().find(x=>x.id===selected);
  const detail=el('section',{
    class:'panel'
  });
  if(item)renderItem(detail,item);
  else detail.append(el('div',{
    class:'empty',text:'Add a definition to begin.'
  }));
  w.append(el('div',{
    class:'split'
  },panel,detail));
  if(compared.size)renderComparisons(w);
  w.append(el('div',{
    class:'toolbar comparison'
  },el('button',{
    text:'Export complete JSON',onclick:()=>download('balance.json',bundle)
  }),el('button',{
    text:'Export abilities JSON',onclick:()=>download('abilities.json',bundle.abilities)
  }),el('button',{
    text:'Pet roster CSV',onclick:()=>exportCSV('pets')
  }),el('button',{
    text:'Seal roster CSV',onclick:()=>exportCSV('seals')
  })))
}
function renderItem(panel,p){
  panel.append(el('div',{
    class:'form-top'
  },p.sprite||p.icon_path?el('img',{
    class:'portrait',src:img(p.sprite||p.icon_path),alt:p.name
  }):null,el('div',{
  },el('div',{
    class:'eyebrow',text:p.id
  }),el('h2',{
    text:p.name
  }),el('p',{
    text:tab==='pets'?'A tiny friend with a big role.':tab==='seals'?'One permanent socket. One lasting choice.':'Trigger → Conditions → Ordered effects'
  }))),el('div',{
    class:'toolbar'
  },el('button',{
    text:'Duplicate',onclick:()=>addItem(true)
  }),el('button',{
    text:p.enabled?'Disable':'Enable',onclick:()=>change(()=>p.enabled=!p.enabled)
  }),el('button',{
    class:'danger',text:'Delete',onclick:()=>removeItem(p)
  })),el('div',{
    class:'divider'
  }));
  const grid=el('div',{
    class:'form-grid'
  });
  grid.append(itemField(p,'id','Stable ID',{
    readonly:true,hint:'Stable references are immutable. Duplicate to create a new ID.'
  }),itemField(p,'name','Display name'),itemField(p,'description','Description',{
    type:'textarea',wide:true
  }));
  if(tab==='pets'){
    for(const c of bundle.balance.pet_classes||[])grid.append(field('Class: '+c.name,(p.classes||[]).includes(c.id),v=>change(()=>p.classes=v?[...new Set([...(p.classes||[]),c.id])]:(p.classes||[]).filter(id=>id!==c.id)),{type:'checkbox'}));
    grid.append(itemField(p,'sprite','Sprite asset',{
      choices:assetPaths,wide:true
    }),itemField(p,'rarity','Rarity',{
      choices:['Common','Rare','Epic','Legendary','Mythical']
    }),itemField(p,'min_shop_level','Minimum shop level',{
      type:'number',min:1,max:bundle.shop.offer_counts.length
    }),itemField(p,'atk','Base ATK',{
      type:'number',min:0
    }),itemField(p,'hp','Base HP',{
      type:'number',min:1
    }),itemField(p,'weight','Appearance weight',{
      type:'number',min:0,step:0.1
    }));
    panel.append(grid,el('p',{class:'hint',text:'Permanent stats are instance-based. Each merge adds '+Math.round(bundle.balance.chaos.donor_fraction*100)+'% of the donor’s CURRENT permanent stats, rounded '+bundle.balance.chaos.rounding+'. Completing stars does not multiply stats.'}));
  }else if(['seals','relics'].includes(tab)){
    grid.append(itemField(p,'tier',tab==='relics'?'Relic tier':'Seal tier',{
      type:'number',min:1,max:3
    }),...(tab==='seals'?[itemField(p,'price','Price in gold',{type:'number',min:0})]:[]),itemField(p,'weight','Appearance weight',{
      type:'number',min:0,step:0.1
    }),itemField(p,'icon_path','Icon asset',{
      choices:assetPaths,wide:true
    }));
    if(tab==='relics') {
      grid.append(field('Roguelike mode',p.modes.includes('roguelike'),v=>change(()=>p.modes=v?[...new Set([...p.modes,'roguelike'])]:p.modes.filter(m=>m!=='roguelike')),{type:'checkbox'}),field('Arena combat mode',p.modes.includes('arena'),v=>change(()=>p.modes=v?[...new Set([...p.modes,'arena'])]:p.modes.filter(m=>m!=='arena')),{type:'checkbox'}),field('Tags (comma separated)',(p.tags||[]).join(', '),v=>change(()=>p.tags=v.split(',').map(x=>x.trim()).filter(Boolean))));
    }
    panel.append(grid)
  }else{
    grid.append(itemField(p,'trigger','Trigger',{
      choices:bundle.triggers.items.map(t=>({
        value:t.id,label:triggerLabel(t)
      }))
    }),itemField(p,'priority','Execution priority',{
      type:'number',min:-1000,max:1000,hint:'Lower numbers execute first; equal priority keeps source order.'
    }));
    panel.append(grid);
    grid.append(field('Relic counter scope',p.relic_scope||'pet',v=>change(()=>p.relic_scope=v),{choices:['pet','team']}),field('Eligible for innate battle-start repeat',p.repeatable||false,v=>change(()=>p.repeatable=v),{type:'checkbox'}));
    renderBuilder(panel,p);
    return
  }panel.append(heading('Assigned abilities'));
  for(const ref of p.abilities){
    const a=bundle.abilities.items.find(a=>a.id===ref);
    panel.append(el('div',{
      class:'effect'
    },el('strong',{
      text:a?.name||ref
    }),el('p',{
      text:a?.description||'Missing reference'
    }),a?abilityPreview(a,tab==='relics'?'relic':tab==='seals'?'seal':'innate'):null,el('button',{
      text:'Remove reference',onclick:()=>change(()=>p.abilities=p.abilities.filter(x=>x!==ref))
    })))
  }const available=bundle.abilities.items.filter(a=>!p.abilities.includes(a.id));
  if(available.length){
    const pick=options(available.map(a=>({
      value:a.id,label:a.name
    })),available[0].id,()=>{
    });
    panel.append(el('div',{
      class:'toolbar'
    },pick,el('button',{
      text:'Assign ability',onclick:()=>change(()=>p.abilities.push(pick.value))
    })))
  }panel.append(el('p',{
    class:'hint',text:'Abilities are reusable. Editing one changes every pet, Seal and Relic that references it.'
  }))
}
function defaultParams(spec){
  return Object.fromEntries(Object.entries(spec).map(([k,v])=>[k,v.default]))
}
function defaultEffect(type){
  const e=effects()[type];
  return {
    type,target:e.targets[0],parameters:defaultParams(e.parameters),
    scaling:Object.fromEntries(Object.entries(e.parameters).filter(([,p])=>["integer","number"].includes(p.type)).map(([key,p])=>[key,{mode:abilitySource()!=="innate"?"none":p.innate_scaling_default||"none"}]))
  }
}
function paramFields(node,spec,callback){
  const grid=el('div',{
    class:'form-grid'
  });
  for(const [key,s]of Object.entries(spec))grid.append(field(title(key),node[key],v=>change(()=>{
    node[key]=v;
    callback?.()
  }),{
    type:s.type==='integer'||s.type==='number'?'number':'text',min:s.minimum,max:s.maximum,step:s.type==='number'?0.01:1,choices:s.enum||null
  }));
  return grid
}
function renderBuilder(panel,p){
  renderSkillCode(panel,p);
  panel.append(field('Ability preview / new effect source',abilitySource(),v=>{previewSource=v;render()},{choices:[{value:'innate',label:'Innate pet ability'},{value:'seal',label:'Seal (no star scaling)'},{value:'relic',label:'Relic (no star scaling)'}]}),abilityPreview(p,abilitySource()));
  const t=triggers()[p.trigger];
  panel.append(el('p',{
    class:'hint',text:t?.timing||'Unsupported trigger'
  }));
  panel.append(heading('Conditions · all must match',el('button',{
    text:'+ Condition',onclick:()=>change(()=>p.conditions.push({
      type:'alive',parameters:{
      }
    }))
  })));
  p.conditions.forEach((c,i)=>{
    const spec=conditions()[c.type];
    panel.append(el('div',{
      class:'effect'
    },field('Condition',c.type,v=>change(()=>{
      c.type=v;
      c.parameters=defaultParams(conditions()[v].parameters)
    }),{
      choices:bundle.effects.conditions.map(c=>({
        value:c.id,label:title(c.id)
      }))
    }),el('p',{
      class:'hint',text:spec?.description||'Unknown condition'
    }),spec?paramFields(c.parameters,spec.parameters):null,el('div',{
      class:'toolbar'
    },el('button',{
      text:'Remove',onclick:()=>change(()=>p.conditions.splice(i,1))
    }))))
  });
  const allowed=(t?.effects||[]).filter(x=>effects()[x]);
  panel.append(heading('Effects · execute top to bottom',el('button',{
    text:'+ Effect',disabled:!allowed.length,onclick:()=>change(()=>{
      const e=defaultEffect(allowed[0]);
      if(e.type==='modify_stat')e.parameters.duration=t.phase==='shop'?'permanent':'battle';
      p.effects.push(e)
    })
  })));
  p.effects.forEach((e,i)=>{
    const spec=effects()[e.type];
    if(['modify_stat','heal','deal_damage','retaliate'].includes(e.type))panel.append(field('Target class filter',e.target_class||'',v=>change(()=>e.target_class=v),{choices:[{value:'',label:'All classes'},...(bundle.balance.pet_classes||[]).map(c=>({value:c.id,label:c.name}))]}));
    panel.append(el('div',{
      class:'effect'
    },el('div',{
      class:'form-grid'
    },field('Effect '+(i+1),e.type,v=>change(()=>{
      const next=defaultEffect(v);
      if(v==='modify_stat')next.parameters.duration=t.phase==='shop'?'permanent':'battle';
      p.effects[i]=next
    }),{
      choices:[...new Set([...allowed,e.type])].map(id=>({
        value:id,label:title(id)+(allowed.includes(id)?'':' — incompatible')
      }))
    }),field('Target',e.target,v=>change(()=>e.target=v),{
      choices:spec?.targets||[]
    })),el('p',{
      class:'hint',text:spec?.description||'Unsupported effect'
    }),spec?paramFields(e.parameters,spec.parameters):null,spec?scalingFields(e,spec,i):null,el('div',{
      class:'toolbar'
    },el('button',{
      text:'↑',disabled:i===0,onclick:()=>change(()=>[p.effects[i-1],p.effects[i]]=[p.effects[i],p.effects[i-1]])
    }),el('button',{
      text:'↓',disabled:i===p.effects.length-1,onclick:()=>change(()=>[p.effects[i+1],p.effects[i]]=[p.effects[i],p.effects[i+1]])
    }),el('button',{
      text:'Remove',onclick:()=>change(()=>p.effects.splice(i,1))
    }))))
  });
  panel.append(heading('Activation limits'),el('div',{
    class:'form-grid'
  },field('Per battle / shop phase (blank = unlimited)',p.limits.times_per_battle??'',v=>change(()=>p.limits.times_per_battle=v),{
    type:'number',min:1,max:1000
  }),field('Per exchange / shop round (blank = unlimited)',p.limits.times_per_exchange??'',v=>change(()=>p.limits.times_per_exchange=v),{
    type:'number',min:1,max:1000
  })),heading('Generated summary'),el('div',{
    class:'description',text:summary(p)
  }),el('button',{
    text:'Use summary as description',onclick:()=>change(()=>p.description=summary(p))
  }))
}
function summary(a){
  const parts=a.effects.map(e=>{
    const p=e.parameters,t=title(e.target).toLowerCase()+(e.target_class?" of class "+e.target_class:"");
    switch(e.type){
      case'modify_stat':return `give ${t} +${p.attack} ATK / +${p.health} HP (${p.duration}${p.scale==='seal_count'?', per equipped Seal':''})`;
      case'heal':return `heal ${t} by ${p.amount} HP${p.damage_ratio?' plus '+Math.round(p.damage_ratio*100)+'% effective damage, rounded up':''}`;
      case'deal_damage':case'retaliate':return `deal ${p.amount} damage to ${t}`;
      case'reduce_damage':return `reduce incoming damage by ${p.amount}`;
      case'prevent_lethal':return `prevent lethal damage and retain ${p.remaining_hp} HP`;
      case'revive':return `revive at ${Math.round(p.ratio*100)}% maximum HP`;
      case'extra_attack':return `perform a bonus attack at ${Math.round(p.ratio*100)}% ATK`;
      case'increase_healing':return `increase healing by ${p.amount}`;
      case'grant_gold':return `gain ${p.amount} gold`;
      case'intercept':return 'intercept the attack on the ally behind';
      default:return title(e.type)
    }
  });
  return `${triggers()[a.trigger]?.name||a.trigger}: ${parts.join('; then ')}.${a.conditions.length?' Requires '+a.conditions.map(c=>title(c.type)).join(' and ')+'.':''}${a.limits.times_per_battle?' Up to '+a.limits.times_per_battle+' time(s) per battle/phase.':''}${a.limits.times_per_exchange?' Up to '+a.limits.times_per_exchange+' time(s) per exchange/round.':''}`
}
function renderRegistry(w){
  w.append(el('p',{
    text:'Read-only implementation registry. To add a new mechanic, implement it in GDScript and register its metadata and tests. Unknown types cannot be saved.'
  }));
  const grid=el('div',{
    class:'registry'
  });
  for(const t of bundle.triggers.items)grid.append(el('section',{
    class:'panel'
  },el('h3',{
    text:t.name
  }),el('code',{
    text:t.id
  }),el('p',{
    text:t.timing
  }),el('small',{
    text:t.phase+' · '+(t.mutable?'Can modify pending event':'Notification')
  }),el('details',{
  },el('summary',{
    text:'Context and supported effects'
  }),el('p',{
    text:t.context.join(', ')
  }),el('p',{
    text:t.effects.join(', ')
  }))));
  for(const e of bundle.effects.items)grid.append(el('section',{
    class:'panel'
  },el('h3',{
    text:title(e.id)
  }),el('code',{
    text:e.id
  }),el('p',{
    text:e.description
  }),el('details',{
  },el('summary',{
    text:'Parameter schema'
  }),el('pre',{
    text:JSON.stringify(e.parameters,null,2)
  }))));
  w.append(grid)
}
function renderBalance(w){
  renderClasses(w);
  const b=bundle.balance;
  const groups={
    'Run':['starting_gold','gold_per_round','team_size','starting_hearts','required_wins'],'Economy':['pet_price','sell_refund','reroll_cost'],'Combat limits':['max_exchanges','max_trigger_depth','max_ability_activations'],'Versioning':['balance_version','combat_ruleset_version']
  };
  const grid=el('div',{
    class:'config-grid'
  });
  for(const [name,keys]of Object.entries(groups)){
    const p=el('section',{
      class:'panel'
    },el('h2',{
      text:name
    }));
    const form=el('div',{
      class:'form-grid'
    });
    for(const key of keys){
      if(Array.isArray(b[key])){
        b[key].forEach((v,i)=>form.append(field(title(key)+' · '+(i+1),v,n=>change(()=>b[key][i]=n),{
          type:'number',min:0,step:key==='star_multipliers'?0.01:1
        })));
        form.append(el('div',{
          class:'toolbar'
        },el('button',{
          text:'+ '+title(key),disabled:b[key].length>=3,onclick:()=>change(()=>b[key].push(key==='star_multipliers'?3.375:9))
        }),el('button',{
          text:'Remove last',disabled:b[key].length<=1,onclick:()=>change(()=>b[key].pop())
        })))
      }else{
        const spec=schemas.balance.properties[key];
        form.append(itemField(b,key,title(key),{
          type:'number',min:spec.minimum,max:spec.maximum
        }))
      }
    }p.append(form);
    if(name==='Star progression')p.append(el('p',{
      class:'hint',text:'Keep arrays aligned with maximum stars. Stats = ceil(base × multiplier). Copy thresholds are cumulative. Existing saved teams may require the previous settings.'
    }));
    if(name==='Run')p.append(el('p',{
      class:'hint',text:'The current game UI supports 1–5 team slots. Future larger teams require a layout change.'
    }));
    grid.append(p)
  }w.append(grid);
  const chaos=el('section',{class:'panel'},heading('Chaos Run'));
  function settings(obj,spec,parent,path=''){
    for(const [key,value] of Object.entries(obj)){
      const definition=spec.properties?.[key]||{};
      if(value && typeof value==='object' && !Array.isArray(value)){
        const group=el('section',{class:'effect'},heading(title(key)));
        settings(value,definition,group,path+key+'.');parent.append(group);
      }else if(Array.isArray(value)){
        if(key==='reward_order'){parent.append(el('p',{text:'Reward flow: Battle Spoils → scheduled Relic → retirement.'}));continue;}
        parent.append(field(title(key)+' (comma-separated)',value.join(', '),v=>change(()=>obj[key]=String(v).split(',').map(x=>Number(x.trim())).filter(Number.isFinite))));
      }else if(typeof value==='boolean'){
        parent.append(field(title(key),value,v=>change(()=>obj[key]=v),{type:'checkbox'}));
      }else if(typeof value==='number'){
        parent.append(field(title(key),value,v=>change(()=>obj[key]=v),{type:'number',min:definition.minimum,max:definition.maximum,step:definition.type==='integer'?1:0.01}));
      }else if(key==='rounding'){
        parent.append(field(title(key),value,v=>change(()=>obj[key]=v),{choices:['ceil','floor','nearest']}));
      }else parent.append(el('p',{text:title(key)+': '+value}));
    }
  }
  settings(b.chaos,schemas.balance.properties.chaos,chaos);w.append(chaos);
  const market=el('section',{class:'panel'},heading('Local Pet Marketplace'));
  market.append(field("Maximum gold capacity",b.maximum_gold_capacity,v=>change(()=>b.maximum_gold_capacity=v),{type:"number",min:1,max:1000,step:1}));
  settings(b.marketplace,schemas.balance.properties.marketplace,market);w.append(market);
}
function weightFields(obj){
  return el('div',{
    class:'form-grid'
  },Object.keys(obj).map(k=>field(title(k)+' (%)',obj[k],v=>change(()=>obj[k]=v),{
    type:'number',min:0,max:100,step:0.1
  })),el('p',{
    class:'hint',text:'Total: '+Object.values(obj).reduce((a,b)=>a+Number(b),0).toFixed(1)+'% · must equal 100%'
  }))
}
function renderShop(w){
  const s=bundle.shop;
  const grid=el('div',{
    class:'config-grid'
  });
  const progression=el('section',{
    class:'panel'
  },el('h2',{
    text:'Shop progression'
  }),el('div',{
    class:'form-grid'
  },itemField(s,'upgrade_discount_per_round','Discount per round',{
    type:'number',min:0
  }),itemField(s,'minimum_upgrade_cost','Minimum upgrade cost',{
    type:'number',min:0
  })));
  s.offer_counts.forEach((v,i)=>progression.append(field('Level '+(i+1)+' · offer count',v,n=>change(()=>s.offer_counts[i]=n),{
    type:'number',min:1,max:5
  })));
  s.upgrade_base_costs.forEach((v,i)=>progression.append(field('Upgrade '+(i+1)+' → '+(i+2)+' · base gold',v,n=>change(()=>s.upgrade_base_costs[i]=n),{
    type:'number',min:0
  })));
  progression.append(el('div',{
    class:'toolbar'
  },el('button',{
    text:'+ Shop level',onclick:()=>change(()=>{
      s.offer_counts.push(s.offer_counts.at(-1));
      s.upgrade_base_costs.push(14);
      s.rarity_weights.push(clone(s.rarity_weights.at(-1)));
      s.seal_tier_weights.push(clone(s.seal_tier_weights.at(-1)))
    })
  }),el('button',{
    text:'Remove last level',disabled:s.offer_counts.length<=1,onclick:()=>change(()=>{
      s.offer_counts.pop();
      s.upgrade_base_costs.pop();
      s.rarity_weights.pop();
      s.seal_tier_weights.pop()
    })
  })));
  grid.append(progression,el('section',{
    class:'panel'
  },el('h2',{
    text:'Offer category'
  }),weightFields(s.category_weights),el('p',{
    text:'First choose pet or Seal. Then choose rarity or tier, then an eligible definition.'
  })));
  for(let i=0;
  i<s.offer_counts.length;
  i++)grid.append(el('section',{
    class:'panel'
  },el('h2',{
    text:'Level '+(i+1)+' · pet rarity'
  }),weightFields(s.rarity_weights[i])),el('section',{
    class:'panel'
  },el('h2',{
    text:'Level '+(i+1)+' · Seal tier'
  }),weightFields(s.seal_tier_weights[i])));
  w.append(grid,el('div',{
    class:'panel comparison'
  },el('h2',{
    text:'Approximate appearance probability per offer'
  }),el('p',{
    text:'Category × eligible rarity/tier share × appearance weight. Frozen offers are not rerolled. Empty pools are excluded at runtime; validation flags them before saving.'
  }),...s.offer_counts.map((_,i)=>el('details',{
  },el('summary',{
    text:'Shop level '+(i+1)
  }),probabilityTable(i)))))
}
function probabilityTable(i){
  const s=bundle.shop,entries=[];
  for(const category of ['pets','seals']){
    const cat=category==='pets'?'pet':'seal';
    const pools={
    };
    for(const p of bundle[category].items){
      if(!p.enabled||p.weight<=0||(cat==='pet'?p.min_shop_level>i+1:p.tier>i+1))continue;
      const key=cat==='pet'?p.rarity:p.tier;
      (pools[key]??=[]).push(p)
    }const weights=cat==='pet'?s.rarity_weights[i]:s.seal_tier_weights[i];
    const denominator=Object.keys(pools).reduce((a,k)=>a+(weights[k]||0),0);
    for(const [k,pool]of Object.entries(pools)){
      const total=pool.reduce((a,p)=>a+p.weight,0);
      for(const p of pool)entries.push([p.name,title(cat),cat==='pet'?k:'Tier '+k,(denominator? s.category_weights[cat]*(weights[k]||0)/denominator*p.weight/total:0).toFixed(3)+'%'])
    }
  }return table(['Name','Category','Pool','Per offer'],entries)
}
function table(head,rows){
  return el('div',{
    class:'table-wrap'
  },el('table',{
  },el('thead',{
  },el('tr',{
  },head.map(x=>el('th',{
    text:x
  })))),el('tbody',{
  },rows.map(row=>el('tr',{
  },row.map(x=>el('td',{
    text:String(x)
  })))))))
}
function renderComparisons(w){
  const selectedRows=rows().filter(p=>compared.has(p.id));
  const b=bundle.balance;
  const a=idmap(bundle.abilities.items);
  let head=['Name','ID'],values;
  if(tab==='pets'){
    head.push('Rarity','Shop','Base ATK / HP','Abilities');
    values=selectedRows.map(p=>[p.name,p.id,p.rarity,p.min_shop_level,p.atk+' / '+p.hp,p.abilities.map(id=>a[id]?.name||id).join(', ')])
  }else if(['seals','relics'].includes(tab)){
    head.push('Tier','Price','Triggers','Effects');
    values=selectedRows.map(p=>[p.name,p.id,p.tier,p.price??'—',p.abilities.map(id=>a[id]?.trigger).join(', '),p.abilities.flatMap(id=>a[id]?.effects.map(e=>e.type)||[]).join(', ')])
  }else{
    head.push('Trigger','Summary');
    values=selectedRows.map(p=>[p.name,p.id,p.trigger,summary(p)])
  }w.append(el('section',{
    class:'panel comparison'
  },el('h2',{
    text:'Compare selected '+tabs[tab].toLowerCase()
  }),table(head,values)))
}
function renderValidation(w){
  w.append(el('div',{
    class:'summary-cards'
  },...['pets','seals','relics','abilities'].map(k=>el('section',{
    class:'panel'
  },tabs[k],el('strong',{
    text:bundle[k].items.length
  })))),el('section',{
    class:'panel'
  },el('h2',{
    text:'Validation report'
  }),report.errors.length?el('ul',{
    class:'error-list'
  },report.errors.map(e=>el('li',{
    text:e
  }))):el('p',{
    class:'success',text:'No errors in the most recent validation. Click Validate to check your current draft.'
  }),el('ul',{
  },report.warnings.map(e=>el('li',{
    text:e
  }))),el('div',{
    class:'toolbar'
  },el('button',{
    text:'Validate current draft',onclick:validate
  }),el('button',{
    text:'Restore last valid version',onclick:()=>confirmAction('Restore previous valid data?','Current project data will be replaced with its last valid backup. Your unsaved draft will be discarded.',async()=>{
      try{
        const r=await api('/api/restore',{
          revision
        });
        if(r.errors?.length)throw Error(r.errors.join('\n'));
        await load();
        message('Previous valid configuration restored.')
      }catch(e){
        message(e.message,true)
      }
    })
  }),el('button',{
    text:'Export draft JSON',onclick:()=>download('balance-draft.json',bundle)
  }))),el('p',{
    text:'Save is blocked for invalid IDs, references, assets, triggers, effects, parameters, targets, limits, and probability distributions. New effect implementations require GDScript; arbitrary code is never executed from data.'
  }))
}
function download(name,value,mime='application/json'){
  const blob=new Blob([typeof value==='string'?value:JSON.stringify(value,null,2)],{
    type:mime
  });
  const url=URL.createObjectURL(blob);
  const a=el('a',{
    href:url,download:name
  });
  a.click();
  setTimeout(()=>URL.revokeObjectURL(url),1000)
}
function exportCSV(category){
  const items=bundle[category].items;
  const keys=category==='pets'?['id','name','rarity','min_shop_level','atk','hp','weight','enabled','sprite','abilities']:['id','name','tier','price','weight','enabled','icon_path','abilities'];
  const quote=v=>'"'+String(Array.isArray(v)?v.join(';'):v??'').replaceAll('"','""')+'"';
  download(category+'.csv',[keys.map(quote).join(','),...items.map(p=>keys.map(k=>quote(p[k])).join(','))].join('\r\n'),'text/csv')
}


// Numerical scaling lives in Godot; this UI only edits metadata and displays its result.
let previewSource = null;
function abilitySource() {
  if (previewSource) return previewSource;
  if(bundle.relics.items.some(p=>p.abilities.includes(selected)))return 'relic';
  const usedByPet = bundle.pets.items.some(p => p.abilities.includes(selected));
  const usedBySeal = bundle.seals.items.some(p => p.abilities.includes(selected));
  return usedBySeal && !usedByPet ? 'seal' : 'innate';
}
function scalingFields(effect, definition, index) {
  const box = el('section', {class:'scaling-fields'});
  box.append(el('h4',{text:'Star scaling · effect '+(index+1)}),el('p',{class:'hint',text:'Rules apply only to innate pet abilities, using the caster’s stars. Seal effects always keep their base values. Missing legacy rules mean No Scaling.'}));
  for (const [key, spec] of Object.entries(definition.parameters)) {
    if (!['integer','number'].includes(spec.type)) continue;
    const rule = effect.scaling?.[key] || {mode:'none'};
    box.append(field(title(key)+' scaling',rule.mode,mode=>change(()=>{
      effect.scaling ??= {};
      effect.scaling[key] = mode === 'custom'
        ? {mode,values:{'1':effect.parameters[key],'2':effect.parameters[key],'3':effect.parameters[key]}}
        : {mode};
    }),{choices:[{value:'multiply',label:'Multiply by Star Level'},{value:'none',label:'No Scaling'},{value:'custom',label:'Custom Values'}]}));
    if (rule.mode === 'custom') {
      const fields = el('div',{class:'form-grid'});
      for (const star of [1,2,3]) fields.append(field(title(key)+' · '+star+' star',rule.values[String(star)],value=>change(()=>rule.values[String(star)]=value),{type:'number',min:spec.minimum,max:spec.maximum,step:spec.type==='integer'?1:0.01}));
      box.append(fields);
    }
  }
  return box;
}
function abilityPreview(ability, source='innate') {
  const box = el('section',{class:'runtime-preview'});
  box.append(el('h4',{text:'Live star preview · '+(source==='innate'?'innate':source==='relic'?'Relic':'Seal')}),el('p',{class:'hint',text:'Base parameters: '+ability.effects.map(e=>JSON.stringify(e.parameters)).join(' · ')}),el('p',{text:'Calculating with Godot…'}));
  const snapshot = clone(bundle);
  setTimeout(async()=>{
    if (!box.isConnected) return;
    try {
      const answer = await api('/api/preview',{bundle:snapshot,ability_id:ability.id});
      if (!box.isConnected) return;
      if (answer.errors.length) {box.lastChild.textContent='Preview unavailable until validation errors are fixed: '+answer.errors.join('; ');return;}
      const rows = answer.previews?.[source];
      if (!rows) throw Error('No preview returned for '+ability.id);
      box.lastChild.remove();
      box.append(table(['Star','Effect (Godot runtime rules)'],rows.map(row=>['★ × '+row.stars,row.description])));
    } catch(error) {if(box.isConnected) box.lastChild.textContent='Preview unavailable: '+error.message;}
  },250);
  return box;
}

load(true);

function renderRelicRewards(w){
 const r=bundle.relic_rewards, panel=el('section',{class:'panel'});
 panel.append(heading('Relic rewards by completed battles'),el('p',{text:'Uncapped ownership; unique IDs. Losses and draws count. Exhausted pools can be skipped.'}),field('Completed battles per reward',r.interval_battles,v=>change(()=>r.interval_battles=v),{type:'number',min:1,max:100}),field('Choices per reward',r.choice_count,v=>change(()=>r.choice_count=v),{type:'number',min:1,max:3}));
 for(const [index,m] of r.progression.entries()){
  const card=el('section',{class:'effect'});
  card.append(field('Starting battle',m.battle,v=>change(()=>m.battle=v),{type:'number',min:1,max:10000}));
  for(const tier of ['1','2','3'])card.append(field('Tier '+tier+' probability (%)',m.tier_weights[tier],v=>change(()=>m.tier_weights[tier]=v),{type:'number',min:0,max:100,step:1}));
  card.append(field('Guaranteed tier (0 = none)',m.guaranteed_tier,v=>change(()=>m.guaranteed_tier=v),{type:'number',min:0,max:3}),el('button',{text:'Remove stage',disabled:r.progression.length<=1,onclick:()=>change(()=>r.progression.splice(index,1))}));
  panel.append(card);
 }
 panel.append(el('button',{text:'Add stage',onclick:()=>change(()=>r.progression.push({battle:r.progression.at(-1).battle+10,tier_weights:{'1':0,'2':20,'3':80},guaranteed_tier:0}))}));
 w.append(panel);
}

// Structured skill code is data, never executable JavaScript or GDScript.
const skillCodeDrafts = new Map();
function triggerLabel(t){
  const names={after_damage:'Take damage (including a lethal hit)',after_survive_damage:'Take damage and survive',after_ally_attack:'Friend attacks',before_receive_attack:'Before receiving an attack',after_deal_damage:'Deal damage',after_ally_faint:'Friend faints'};
  return (names[t.id]||t.name)+' · '+t.id;
}
function renderSkillCode(panel,p){
  const box=el('details',{class:'skill-code'});
  const key=p.id, current=JSON.stringify(p,null,2);
  const draft=skillCodeDrafts.get(key)||{text:current,base:JSON.stringify(bundle)};
  skillCodeDrafts.set(key,draft);
  const area=el('textarea',{value:draft.text,rows:22,spellcheck:false,'aria-label':'Skill JSON code',oninput:e=>{draft.text=e.target.value;}});
  const status=el('p',{class:'hint',role:'status'});
  const example=(trigger)=>{
    const next=clone(p);
    next.trigger=trigger;
    next.conditions=[{type:'alive',parameters:{}}];
    if(trigger==='after_survive_damage')next.conditions.push({type:'hp_below',parameters:{ratio:0.5}});
    const effect=defaultEffect('modify_stat');
    effect.target='self';effect.parameters.attack=2;effect.parameters.health=0;effect.parameters.duration='battle';
    next.effects=[effect];next.limits={times_per_battle:3,times_per_exchange:1};
    draft.text=JSON.stringify(next,null,2);draft.base=JSON.stringify(bundle);area.value=draft.text;
    status.textContent='Example loaded into code only. Adjust it, then Validate & apply to draft.';
  };
  box.append(el('summary',{text:'Skill code · editable JSON / IF conditions'}),el('p',{text:'WHEN trigger fires → IF every condition passes → THEN effects execute in order. HP ratio 0.5 means 50%. Multiple abilities can express separate branches. This is structured JSON, not executable script.'}),el('p',{class:'hint',text:'Take damage and Friend attacks are supported now. Friend attacks excludes the owner. Take damage requires actual HP damage; a fully blocked hit does not trigger it. Use Alive when the owner must survive.'}),el('div',{class:'toolbar'},el('button',{text:'Example: hurt below 50% HP → gain ATK',onclick:()=>example('after_survive_damage')}),el('button',{text:'Example: friend attacks → gain ATK',onclick:()=>example('after_ally_attack')})),area,el('div',{class:'toolbar'},el('button',{text:'Reload code from form',onclick:()=>{
    if(area.value!==JSON.stringify(p,null,2)&&!confirm('Replace the code buffer with the current form?'))return;
    draft.text=JSON.stringify(p,null,2);draft.base=JSON.stringify(bundle);area.value=draft.text;status.textContent='Code refreshed.';
  }}),el('button',{text:'Validate & apply to draft',onclick:async e=>{
    const button=e.currentTarget;button.disabled=true;
    try{
      const parsed=JSON.parse(area.value);
      if(!parsed||Array.isArray(parsed)||parsed.id!==p.id)throw Error('Keep the existing skill ID. Use Add or Duplicate to create a different skill.');
      if(JSON.stringify(bundle)!==draft.base)throw Error('The form or bundle changed. Copy your code, reload from form, and reconcile before applying.');
      const before=JSON.stringify(bundle),submitted=area.value,snapshot=clone(bundle);
      snapshot.abilities.items[snapshot.abilities.items.findIndex(a=>a.id===p.id)]=parsed;
      const result=await api('/api/validate',{bundle:snapshot});
      if(result.errors.length)throw Error(result.errors.join('\n'));
      if(JSON.stringify(bundle)!==before||area.value!==submitted)throw Error('Edits changed during validation. Validate again.');
      skillCodeDrafts.delete(key);
      change(()=>{bundle=snapshot;});
      message('Skill code applied to the draft. Use Save to project to write it to disk.');
    }catch(error){status.textContent=error.message;status.className='error';}
    finally{button.disabled=false;}
  }})),status,el('p',{class:'hint',text:'Code buffers remain in this tab while you switch views, but are not saved across browser reloads. Apply first. Applying supports Undo; Save to project still validates the whole bundle.'}));
  panel.append(box);
}

function renderClasses(w){
 const panel=el('section',{class:'panel'},el('h2',{text:'Pet classes & team bonuses'}),el('p',{text:'Active pets only; each pet counts once per class. Highest reached tier replaces lower tiers. Different classes stack. Bonuses apply to the whole team before innate battle-start skills and last for this battle only.'}));
 for(const c of bundle.balance.pet_classes||[]){
  const card=el('section',{class:'effect'},el('h3',{text:c.id}),field('Name',c.name,v=>change(()=>c.name=v)),field('Enabled',c.enabled,v=>change(()=>c.enabled=v),{type:'checkbox'}));
  c.bonuses.forEach((b,i)=>card.append(el('div',{class:'form-grid'},...['count','attack','health'].map(k=>field(k==='count'?'Required active pets':k==='attack'?'Team ATK bonus':'Team HP bonus',b[k],v=>change(()=>b[k]=v),{type:'number',min:k==='count'?1:0,max:k==='count'?5:1000,step:1})),el('button',{text:'Remove threshold',onclick:()=>change(()=>c.bonuses.splice(i,1))}))));
  card.append(el('button',{text:'Add threshold',disabled:c.bonuses.length>=5,onclick:()=>change(()=>c.bonuses.push({count:[1,2,3,4,5].find(n=>!c.bonuses.some(b=>b.count===n)),attack:0,health:0}))}));panel.append(card);
 }
 const id=el('input',{placeholder:'new_class_id','aria-label':'New class ID'});
 panel.append(id,el('button',{text:'Add class',onclick:()=>{
  const value=id.value.trim();if(!/^[a-z][a-z0-9_]*$/.test(value)|| (bundle.balance.pet_classes||[]).some(c=>c.id===value)){message('Use a unique lowercase class ID.',true);return;}
  change(()=>{bundle.balance.pet_classes??=[];bundle.balance.pet_classes.push({id:value,name:title(value),enabled:true,bonuses:[]});});
 }}));w.append(panel);
}

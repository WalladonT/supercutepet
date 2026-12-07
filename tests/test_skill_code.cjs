const fs=require('fs'),vm=require('vm'),assert=require('assert');
const nodes=[];
function el(tag,attrs={},...children){const n={tag,...attrs,children:children.flat(),append(...x){this.children.push(...x)}};nodes.push(n);return n;}
const ability={id:'test',name:'Test',trigger:'after_attack',conditions:[],effects:[],limits:{}};
const ctx={el,clone:structuredClone,Map,JSON,Error,confirm:()=>true,bundle:{abilities:{items:[ability]}},defaultEffect:()=>({type:'modify_stat',target:'self',parameters:{attack:1,health:0,scale:'fixed',duration:'battle'}}),change:fn=>fn(),message:()=>{},api:async()=>({errors:[]})};
vm.createContext(ctx);const source=fs.readFileSync('tools/balance-editor/app.js','utf8');vm.runInContext(source.slice(source.indexOf('// Structured skill code')),ctx);
async function run(){
 const panel=el('div');ctx.renderSkillCode(panel,ability);
 const button=text=>nodes.find(n=>n.text===text);
 button('Example: hurt below 50% HP → gain ATK').onclick();
 const area=nodes.find(n=>n.tag==='textarea');let data=JSON.parse(area.value);
 assert.equal(data.trigger,'after_survive_damage');assert.equal(data.conditions[1].parameters.ratio,.5);
 const apply=button('Validate & apply to draft');await apply.onclick({currentTarget:apply});assert.equal(ctx.bundle.abilities.items[0].trigger,'after_survive_damage');
 nodes.length=0;ctx.renderSkillCode(panel,ctx.bundle.abilities.items[0]);const a=nodes.find(n=>n.tag==='textarea');a.value='{bad';const b=button('Validate & apply to draft');const before=JSON.stringify(ctx.bundle);await b.onclick({currentTarget:b});assert.equal(JSON.stringify(ctx.bundle),before);assert(nodes.some(n=>n.className==='error'));
 button('Example: friend attacks → gain ATK').onclick();assert.equal(JSON.parse(a.value).trigger,'after_ally_attack');ctx.api=async()=>({errors:['invalid effect']});await b.onclick({currentTarget:b});assert.equal(JSON.stringify(ctx.bundle),before);
 console.log('SKILL CODE: both recipes, apply, invalid JSON and rejected validation PASS');
}run().catch(e=>{console.error(e);process.exit(1)});

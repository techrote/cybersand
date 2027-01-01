'use strict';
// Fictional game-only passive backing contract; no native World mutations.
const assert=require('node:assert/strict');
const faces=['up','down','left','right','diagonal','missing'];
const materials=['RedBrick','IndustrialBrick','PendantBrick','Slate','Empty','Wall'];
const species=['SaltVine','DockMoss','AshFern','Other'];
const legacy=m=>m==='RedBrick'||m==='IndustrialBrick';
let checks=0,rows=0,newlyEligible=0;
const eq=(a,b)=>{++checks;assert.deepEqual(a,b);};
const oldBacking=(plant,face,m)=>species.indexOf(plant)<2&&face===(plant==='SaltVine'?'up':'down')&&legacy(m);
function candidateBacking(plant,face,sample){
    if(oldBacking(plant,face,sample.visible))return true; // existing legacy gate unchanged
    return plant==='SaltVine'&&face==='up'&&sample.visible==='PendantBrick'&&sample.stored==='PendantBrick'&&
        sample.foreground&&sample.stationary&&sample.coherent&&sample.accessible&&sample.a===0&&sample.b===0;
}
function observe(plant,root,face,support,ctx){
    if(plant!=='SaltVine'&&plant!=='DockMoss'||root.a!==0)return {root:{...root},support:{...support},delegated:true};
    const supplied=candidateBacking(plant,face,support)&&ctx.wet&&!ctx.held;
    let b=root.b,wantsChild=false;
    if(ctx.due&&ctx.accepted){
        if(!supplied)b=Math.max(0,b-32);
        else if(b<255)b=Math.min(255,b+64);
        else wantsChild=true;
    }
    return {root:{...root,b},support:{...support},supplied,wantsChild,delegated:false};
}
for(const plant of species)for(const face of faces)for(const visible of materials)for(const stored of materials)
for(let authority=0;authority<16;++authority)for(const a of [0,1])for(const b of [0,255]){
    const sample={visible,stored,a,b,foreground:!!(authority&1),stationary:!!(authority&2),
        coherent:!!(authority&4),accessible:!!(authority&8),temperature:73,finish:12,epoch:42};
    const old=oldBacking(plant,face,visible);
    const extra=plant==='SaltVine'&&face==='up'&&visible==='PendantBrick'&&stored===visible&&authority===15&&!a&&!b;
    eq(candidateBacking(plant,face,sample),old||extra);++rows;newlyEligible+=extra;
    for(const bits of [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15]){
        const ctx={wet:!!(bits&1),held:!!(bits&2),due:!!(bits&4),accepted:!!(bits&8)};
        const root={a:0,b:192,temperature:34,epoch:18},copy={...sample},rootCopy={...root};
        const result=observe(plant,root,face,sample,ctx);
        eq(sample,copy);eq(root,rootCopy);eq(result.support,copy);
        if(plant==='SaltVine'||plant==='DockMoss'){
            const expectedSupplied=(old||extra)&&ctx.wet&&!ctx.held;
            const expectedB=ctx.due&&ctx.accepted?(expectedSupplied?255:160):192;
            eq(result.supplied,expectedSupplied);eq(result.root,{...root,b:expectedB});
            eq(result.wantsChild,false);
        }else eq(result.delegated,true);
    }
}
const stock=(m)=>({visible:m,stored:m,foreground:true,stationary:true,coherent:true,accessible:true,a:0,b:0,temperature:55,finish:9,epoch:6});
const ctx={wet:true,held:false,due:true,accepted:true};
for(const plant of ['SaltVine','DockMoss'])for(const m of ['RedBrick','IndustrialBrick','PendantBrick','Slate']){
    const face=plant==='SaltVine'?'up':'down',support=stock(m);
    let root={a:0,b:0};let ready=0;
    for(let i=0;i<6;++i){const r=observe(plant,root,face,support,ctx);root=r.root;ready+=r.wantsChild;eq(r.support,support);}
    const allowed=legacy(m)||plant==='SaltVine'&&m==='PendantBrick';
    eq(root.b,allowed?255:0);eq(ready,allowed?2:0);
    for(let i=0;i<8;++i)root=observe(plant,root,face,stock('Empty'),ctx).root;
    eq(root.b,0); // ordinary eight accepted missing-supply visits
}
const adult={a:7,b:255};
eq(observe('SaltVine',adult,'up',stock('PendantBrick'),ctx).delegated,true);
eq(observe('DockMoss',adult,'down',stock('PendantBrick'),ctx).delegated,true);
const ready={a:0,b:255};
eq(observe('SaltVine',ready,'up',stock('PendantBrick'),{...ctx,wet:false}).wantsChild,false);
eq(observe('SaltVine',ready,'up',stock('PendantBrick'),{...ctx,accepted:false}).root,ready);
eq(newlyEligible,1);
console.log(JSON.stringify({symbolicRows:rows,checks,newlyEligible,matchedRootSequences:8}));

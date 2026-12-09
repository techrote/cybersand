// Read-only bounded decoder for the original owner ZIP log carrier.
// Provider run/job/attempt/source SUCCESS and uploaded archive custody must be
// authenticated separately before calling this function. Pass the exact inner
// ZIP bytes/SHA and observer/application identities from that verified receipt.
// This decoder executes no PowerShell, archive contents, Git or network action.
// The returned Base64 encodes the original ZIP unchanged for Git blob storage.

function sha256Bytes(input) {
 const k=[0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2];
 const b=Array.from(input),n=b.length; b.push(128);while(b.length%64!==56)b.push(0);
 const hi=Math.floor(n/0x20000000),lo=(n*8)>>>0;for(let i=3;i>=0;i--)b.push((hi>>>(8*i))&255);for(let i=3;i>=0;i--)b.push((lo>>>(8*i))&255);
 let h=[0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19];const r=(x,n)=>(x>>>n)|(x<<(32-n));
 for(let o=0;o<b.length;o+=64){const w=Array(64);for(let i=0;i<16;i++)w[i]=(b[o+i*4]<<24)|(b[o+i*4+1]<<16)|(b[o+i*4+2]<<8)|b[o+i*4+3];for(let i=16;i<64;i++){const x=w[i-15],y=w[i-2];w[i]=(w[i-16]+(r(x,7)^r(x,18)^(x>>>3))+w[i-7]+(r(y,17)^r(y,19)^(y>>>10)))|0;}
 let [a,c,d,e,f,g,j,l]=h;for(let i=0;i<64;i++){const t1=(l+(r(f,6)^r(f,11)^r(f,25))+((f&g)^(~f&j))+k[i]+w[i])|0,t2=((r(a,2)^r(a,13)^r(a,22))+((a&c)^(a&d)^(c&d)))|0;l=j;j=g;g=f;f=(e+t1)|0;e=d;d=c;c=a;a=(t1+t2)|0;}h=h.map((v,i)=>(v+[a,c,d,e,f,g,j,l][i])|0);}
 return h.map(x=>(x>>>0).toString(16).padStart(8,"0")).join("");
}

function decodeBase64(s) {
 if(typeof s!=="string"||s.length%4!==0||!/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(s))throw new Error("Malformed Base64");
 const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",out=[];
 for(let i=0;i<s.length;i+=4){const a=alphabet.indexOf(s[i]),b=alphabet.indexOf(s[i+1]),c=s[i+2]==="="?0:alphabet.indexOf(s[i+2]),d=s[i+3]==="="?0:alphabet.indexOf(s[i+3]);if(s[i+2]==="="&&(b&15))throw new Error("Noncanonical padding");if(s[i+3]==="="&&s[i+2]!=="="&&(c&3))throw new Error("Noncanonical padding");out.push((a<<2)|(b>>4));if(s[i+2]!=="=")out.push(((b&15)<<4)|(c>>2));if(s[i+3]!=="=")out.push(((c&3)<<6)|d);}
 return out;
}

function decodeOwnerKitCarrier(log, expected, observer, application) {
 const fail=m=>{throw new Error(m);};
 const canonical=x=>x===null?"null":Array.isArray(x)?"["+x.map(canonical).join(", ")+"]":typeof x==="object"?"{"+Object.keys(x).sort().map(k=>JSON.stringify(k)+": "+canonical(x[k])).join(", ")+"}":JSON.stringify(x);
 const lines=log.split(/\r?\n/).map(s=>s.replace(/^\d{4}-\d\d-\d\dT[0-9:.]+Z /,"")).filter(s=>s.startsWith("OWNER_KIT_CARRIER_"));
 if(lines.length<3||!lines[0].startsWith("OWNER_KIT_CARRIER_BEGIN ")||!lines.at(-1).startsWith("OWNER_KIT_CARRIER_END "))fail("Carrier boundary missing");
 const raw=lines[0].slice("OWNER_KIT_CARRIER_BEGIN ".length),head=JSON.parse(raw);
 if(canonical(head)!==raw||lines.at(-1)!=="OWNER_KIT_CARRIER_END "+raw)fail("Carrier header/footer or canonical JSON differs");
 if(Object.keys(head).sort().join("|")!=="application|bytes|chunk_characters|chunks|observer|physical_acceptance|schema|sha256")fail("Carrier header fields differ");
 if(head.schema!=="cybersand.owner-kit-log-carrier.v1"||head.physical_acceptance!==false||head.chunk_characters!==4096||!Number.isInteger(head.bytes)||head.bytes<=0||head.bytes>262144||head.bytes!==expected.bytes||head.sha256!==expected.sha256||canonical(head.observer)!==canonical(observer)||canonical(head.application)!==canonical(application))fail("Carrier identity differs");
 if(!Number.isInteger(head.chunks)||head.chunks!==Math.ceil((Math.ceil(head.bytes/3)*4)/4096)||lines.length!==head.chunks+2)fail("Carrier population differs");
 let encoded="";
 for(let i=0;i<head.chunks;i++){const line=lines[i+1];if(!line.startsWith("OWNER_KIT_CARRIER_CHUNK "))fail("Carrier chunk missing");const text=line.slice("OWNER_KIT_CARRIER_CHUNK ".length),row=JSON.parse(text);if(canonical(row)!==text||Object.keys(row).sort().join("|")!=="base64|index"||row.index!==i||typeof row.base64!=="string"||row.base64.length!==Math.min(4096,Math.ceil(head.bytes/3)*4-i*4096))fail("Carrier chunk order/size differs");encoded+=row.base64;}
 const bytes=decodeBase64(encoded);if(bytes.length!==head.bytes||sha256Bytes(bytes)!==head.sha256)fail("Carrier decoded original hash differs");
 return {header:head,base64:encoded,bytes};
}

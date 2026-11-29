// Read-only in-memory artifact codec for relay evidence.
// No Node, filesystem, network, image mutation, or application execution.
// Evaluate this source, then use wbArtifactCodec.decodeBase64/sha256/pngInfo/utf8.
// Validation establishes byte identity/dimensions, not graphical qualification.
const wbArtifactCodec = (() => {

function decodeBase64(text, limit=16777216) {
 if(typeof text!=="string"||text.length%4!==0||!/^[A-Za-z0-9+/]*={0,2}$/.test(text)) throw Error("Invalid base64");
 const padding=text.endsWith("==")?2:text.endsWith("=")?1:0;
 const size=text.length/4*3-padding;
 if(size>limit) throw Error("Byte limit exceeded");
 const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
 const out=new Uint8Array(size);
 let at=0;
 for(let i=0;i<text.length;i+=4) {
  const a=alphabet.indexOf(text[i]),b=alphabet.indexOf(text[i+1]);
  const c=text[i+2]==="="?0:alphabet.indexOf(text[i+2]),d=text[i+3]==="="?0:alphabet.indexOf(text[i+3]);
  if(a<0||b<0||c<0||d<0) throw Error("Invalid alphabet");
  const n=(a<<18)|(b<<12)|(c<<6)|d;
  if(at<size)out[at++]=(n>>>16)&255;
  if(at<size)out[at++]=(n>>>8)&255;
  if(at<size)out[at++]=n&255;
  if(i+4===text.length&&((padding===2&&(b&15)!==0)||(padding===1&&(c&3)!==0)))throw Error("Noncanonical base64 tail");
 }
 return out;
}
function sha256(bytes) {
 const K=[0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2];
 const H=[0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19];
 const length=Math.ceil((bytes.length+9)/64)*64;
 const data=new Uint8Array(length);data.set(bytes);data[bytes.length]=128;
 const bits=bytes.length*8,hi=Math.floor(bits/4294967296),lo=bits>>>0;
 for(let j=0;j<4;j++){data[length-8+j]=(hi>>>(24-j*8))&255;data[length-4+j]=(lo>>>(24-j*8))&255;}
 const w=new Int32Array(64),ro=(x,n)=>(x>>>n)|(x<<(32-n));
 for(let offset=0;offset<length;offset+=64){
  for(let t=0;t<16;t++){const p=offset+t*4;w[t]=(data[p]<<24)|(data[p+1]<<16)|(data[p+2]<<8)|data[p+3];}
  for(let t=16;t<64;t++){const a=w[t-15],b=w[t-2],s0=ro(a,7)^ro(a,18)^(a>>>3),s1=ro(b,17)^ro(b,19)^(b>>>10);w[t]=(w[t-16]+s0+w[t-7]+s1)|0;}
  let[a,b,c,d,e,f,g,h]=H;
  for(let t=0;t<64;t++){const s1=ro(e,6)^ro(e,11)^ro(e,25),ch=(e&f)^(~e&g),t1=(h+s1+ch+K[t]+w[t])|0,s0=ro(a,2)^ro(a,13)^ro(a,22),maj=(a&b)^(a&c)^(b&c),t2=(s0+maj)|0;h=g;g=f;f=e;e=(d+t1)|0;d=c;c=b;b=a;a=(t1+t2)|0;}
  const next=[a,b,c,d,e,f,g,h];for(let i=0;i<8;i++)H[i]=(H[i]+next[i])|0;
 }
 return H.map(x=>(x>>>0).toString(16).padStart(8,"0")).join("");
}
function pngInfo(bytes) {
 const magic=[137,80,78,71,13,10,26,10];if(bytes.length<45||magic.some((v,i)=>bytes[i]!==v))throw Error("Not a complete PNG");
 const u32=p=>((bytes[p]*16777216)+(bytes[p+1]<<16)+(bytes[p+2]<<8)+bytes[p+3])>>>0;
 if(u32(8)!==13||String.fromCharCode(...bytes.slice(12,16))!=="IHDR")throw Error("Invalid PNG header");
 const width=u32(16),height=u32(20);if(width<1||width>8192||height<1||height>8192)throw Error("Invalid PNG dimensions");
 let p=8,ended=false,count=0;
 while(p<bytes.length){if(p+12>bytes.length)throw Error("Truncated PNG chunk");const n=u32(p),type=String.fromCharCode(...bytes.slice(p+4,p+8));if(p+12+n>bytes.length)throw Error("Truncated PNG bytes");count++;p+=12+n;if(type==="IEND"){if(n!==0||p!==bytes.length)throw Error("Trailing PNG bytes");ended=true;break;}}
 if(!ended)throw Error("No PNG terminator");
 return {width,height,bytes:bytes.length,chunks:count};
}

function utf8(text) {
 const out=[];
 for(const letter of text){
  const n=letter.codePointAt(0);
  if(n>=0xD800&&n<=0xDFFF)throw Error("Unpaired UTF-16 surrogate");
  if(n<128)out.push(n);
  else if(n<2048)out.push(192|(n>>>6),128|(n&63));
  else if(n<65536)out.push(224|(n>>>12),128|((n>>>6)&63),128|(n&63));
  else out.push(240|(n>>>18),128|((n>>>12)&63),128|((n>>>6)&63),128|(n&63));
 }
 return Uint8Array.from(out);
}
return {decodeBase64,sha256,pngInfo,utf8};

})();

import {fill} from './tiny.js';
const keep=[];
onmessage=(e)=>{ const t=performance.now(); const r=fill(e.data.n,keep); r.ms=performance.now()-t; postMessage(r); };

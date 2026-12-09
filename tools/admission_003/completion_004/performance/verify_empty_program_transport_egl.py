#!/usr/bin/env python3
"""Source-extracted Empty-row stage transport screen; no Godot/ANGLE claim."""
import argparse, ctypes as C, hashlib, json, re, subprocess, time
from pathlib import Path
import numpy as np
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[4])
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args()
ROOT=args.root.resolve()
E=C.CDLL('libEGL.so.1'); E.eglGetProcAddress.argtypes=[C.c_char_p];E.eglGetProcAddress.restype=C.c_void_p

def egl(name, rest, *types):
 f=getattr(E,name);f.argtypes=list(types);f.restype=rest;return f

def gl(name, rest, *types):
 p=E.eglGetProcAddress(name.encode());assert p,name
 return C.CFUNCTYPE(rest,*types)(p)

D=C.CFUNCTYPE(C.c_void_p,C.c_uint,C.c_void_p,C.POINTER(C.c_int))(E.eglGetProcAddress(b'eglGetPlatformDisplayEXT'))(0x31DD,None,None)
a=C.c_int();b=C.c_int();assert egl('eglInitialize',C.c_uint,C.c_void_p,C.POINTER(C.c_int),C.POINTER(C.c_int))(D,C.byref(a),C.byref(b))
assert egl('eglBindAPI',C.c_uint,C.c_uint)(0x30A2)
attrs=(C.c_int*11)(0x3033,1,0x3040,8,0x3024,8,0x3023,8,0x3022,8,0x3038);config=C.c_void_p();num=C.c_int()
assert egl('eglChooseConfig',C.c_uint,C.c_void_p,C.POINTER(C.c_int),C.POINTER(C.c_void_p),C.c_int,C.POINTER(C.c_int))(D,attrs,C.byref(config),1,C.byref(num)) and num.value
pa=(C.c_int*5)(0x3057,1,0x3056,1,0x3038)
surf=egl('eglCreatePbufferSurface',C.c_void_p,C.c_void_p,C.c_void_p,C.POINTER(C.c_int))(D,config,pa)
ca=(C.c_int*7)(0x3098,3,0x30FB,3,0x30FD,1,0x3038)
ctx=egl('eglCreateContext',C.c_void_p,C.c_void_p,C.c_void_p,C.c_void_p,C.POINTER(C.c_int))(D,config,None,ca)
assert ctx and surf
assert egl('eglMakeCurrent',C.c_uint,C.c_void_p,C.c_void_p,C.c_void_p,C.c_void_p)(D,surf,surf,ctx)
gs=gl('glGetString',C.c_char_p,C.c_uint)
geterr=gl('glGetError',C.c_uint)
create=gl('glCreateShader',C.c_uint,C.c_uint);source=gl('glShaderSource',None,C.c_uint,C.c_int,C.POINTER(C.c_char_p),C.POINTER(C.c_int));compile_=gl('glCompileShader',None,C.c_uint);getiv=gl('glGetShaderiv',None,C.c_uint,C.c_uint,C.POINTER(C.c_int));getlog=gl('glGetShaderInfoLog',None,C.c_uint,C.c_int,C.POINTER(C.c_int),C.c_char_p)
progcreate=gl('glCreateProgram',C.c_uint);attach=gl('glAttachShader',None,C.c_uint,C.c_uint);link=gl('glLinkProgram',None,C.c_uint);getp=gl('glGetProgramiv',None,C.c_uint,C.c_uint,C.POINTER(C.c_int));getplog=gl('glGetProgramInfoLog',None,C.c_uint,C.c_int,C.POINTER(C.c_int),C.c_char_p);use=gl('glUseProgram',None,C.c_uint)
getloc=gl('glGetUniformLocation',C.c_int,C.c_uint,C.c_char_p);u1=gl('glUniform1i',None,C.c_int,C.c_int)
genva=gl('glGenVertexArrays',None,C.c_int,C.POINTER(C.c_uint));bindva=gl('glBindVertexArray',None,C.c_uint)
gentex=gl('glGenTextures',None,C.c_int,C.POINTER(C.c_uint));bindtex=gl('glBindTexture',None,C.c_uint,C.c_uint);acttex=gl('glActiveTexture',None,C.c_uint);param=gl('glTexParameteri',None,C.c_uint,C.c_uint,C.c_int);image=gl('glTexImage2D',None,C.c_uint,C.c_int,C.c_int,C.c_int,C.c_int,C.c_int,C.c_uint,C.c_uint,C.c_void_p)
genfb=gl('glGenFramebuffers',None,C.c_int,C.POINTER(C.c_uint));bindfb=gl('glBindFramebuffer',None,C.c_uint,C.c_uint);fbt=gl('glFramebufferTexture2D',None,C.c_uint,C.c_uint,C.c_uint,C.c_uint,C.c_int);fbstatus=gl('glCheckFramebufferStatus',C.c_uint,C.c_uint)
viewport=gl('glViewport',None,C.c_int,C.c_int,C.c_int,C.c_int);draw=gl('glDrawArrays',None,C.c_uint,C.c_int,C.c_int);read=gl('glReadPixels',None,C.c_int,C.c_int,C.c_int,C.c_int,C.c_uint,C.c_uint,C.c_void_p);finish=gl('glFinish',None)
def shader(kind,text):
 s=create(kind);raw=text.encode();p=C.c_char_p(raw);source(s,1,C.byref(p),None);compile_(s);ok=C.c_int();getiv(s,0x8B81,C.byref(ok))
 if not ok.value:
  log=C.create_string_buffer(65536);getlog(s,len(log),None,log);raise RuntimeError(log.value.decode())
 return s


from verify_empty_program_transport import prove, VERTEX_BLOCK
proof=prove(ROOT)
def function(code,name):
 match=re.search(r'^(?:vec[234]|float|void) '+name+r'\(',code,re.M);assert match,name
 begin=match.start();op=code.index('{',begin);depth=1;i=op+1
 while depth:
  depth+=(code[i]=='{')-(code[i]=='}');i+=1
 return code[begin:i]
def make_program(vs,fs):
 p=progcreate();attach(p,shader(0x8B31,vs));attach(p,shader(0x8B30,fs));link(p);ok=C.c_int();getp(p,0x8B82,C.byref(ok))
 if not ok.value:
  log=C.create_string_buffer(65536);getplog(p,len(log),None,log);raise RuntimeError(log.value.decode())
 return p
old=subprocess.check_output(['git','-C',str(ROOT),'show','4ef3b80abec9ffb29186467ba11258abb538ef3b:godot/shaders/material_palette.gdshader'],text=True)
new=(ROOT/'godot/shaders/material_palette.gdshader').read_text()
assert new.count(VERTEX_BLOCK)==1
varyings='\n'.join(line for line in VERTEX_BLOCK.splitlines() if line.startswith('varying flat '))+'\n'
base_vertex='#version 330 core\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0.,1.);}'
new_vertex='#version 330 core\nuniform sampler2D material_program_lut;\n'+varyings.replace('varying flat ','flat out ')+function(new,'vertex')+'\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0.,1.);vertex();}'
header='#version 330 core\n#define CYBER_BOUNDED_CROSSFADE\nuniform usampler2D ids;uniform sampler2D conditions;uniform sampler2D positions;uniform sampler2D material_lut;uniform sampler2D material_program_lut;uniform vec2 material_lut_size;layout(location=0)out vec4 result;layout(location=1)out int flair_result;layout(location=2)out uint transport_hit;\n'
main='\nvoid main(){ivec2 p=ivec2(gl_FragCoord.xy);int m=int(texelFetch(ids,p,0).r);int flair;result=material_base_colour(m,texelFetch(conditions,p,0).r,texelFetch(positions,p,0).rg,flair);flair_result=flair;TRANSPORT_HIT}\n'
programs=[];program_hashes=[];program_texts=[]
for index,code in enumerate([old,new,new]):
 vertex=base_vertex if index==0 else new_vertex
 if index==2:
  vertex=vertex.replace('vec2(0.125, empty_program_v)','vec2(0.125, empty_program_v + 1.0 / 256.0)',1)
 fragment=header+('' if index==0 else varyings.replace('varying flat ','flat in '))+'\n'.join(function(code,n) for n in ['cheap_hash','stable_pixel_hash','material_base_colour'])+main.replace('TRANSPORT_HIT','transport_hit=0u;' if index==0 else 'transport_hit=uint(m==0 && palette_empty_program_available>0.5);')
 program_texts.append((vertex,fragment));programs.append(make_program(vertex,fragment));program_hashes.append({'vertex':hashlib.sha256(vertex.encode()).hexdigest(),'fragment':hashlib.sha256(fragment.encode()).hexdigest()})
W=512;H=512;N=W*H
ids=np.arange(N,dtype=np.uint32)%256
conditions=((np.arange(N,dtype=np.uint32)//256)%256).astype(np.float32)/np.float32(255.)
conditions[::511]=np.float32(-0.0)
positions=np.stack([np.arange(N,dtype=np.float32)%1024-128,np.floor(np.arange(N,dtype=np.float32)/1024)-16],axis=1)
rng=np.random.default_rng(479662005)
material=rng.uniform(-4.,16.,(256,64,4)).astype(np.float32)
material[:,:,3]=rng.uniform(0.,1.,(256,64)).astype(np.float32)
material[0,::7]=np.array([0.,-0.,np.finfo(np.float32).tiny,1.],dtype=np.float32)
texs={}
def texture(unit,internal,fmt,typ,width,height,data):
 t=C.c_uint();gentex(1,C.byref(t));acttex(0x84C0+unit);bindtex(0x0DE1,t.value);param(0x0DE1,0x2801,0x2600);param(0x0DE1,0x2800,0x2600);param(0x0DE1,0x2802,0x812F);param(0x0DE1,0x2803,0x812F)
 image(0x0DE1,0,internal,width,height,0,fmt,typ,data.ctypes.data_as(C.c_void_p) if data is not None else None);texs[unit]=t.value;return t.value
texture(0,0x8236,0x8D94,0x1405,W,H,ids)
texture(1,0x822E,0x1903,0x1406,W,H,conditions)
texture(2,0x8230,0x8227,0x1406,W,H,positions)
texture(3,0x8814,0x1908,0x1406,64,256,material)
texture(4,0x8814,0x1908,0x1406,4,256,np.zeros((256,4,4),dtype=np.float32))
dest=texture(5,0x8814,0x1908,0x1406,W,H,None)
flair_dest=texture(6,0x8235,0x8D94,0x1404,W,H,None)
hit_dest=texture(7,0x8236,0x8D94,0x1405,W,H,None)
f=C.c_uint();genfb(1,C.byref(f));bindfb(0x8D40,f.value)
for index,t in enumerate([dest,flair_dest,hit_dest]):fbt(0x8D40,0x8CE0+index,0x0DE1,t,0)
draw_buffers=gl('glDrawBuffers',None,C.c_int,C.POINTER(C.c_uint));buffers=(C.c_uint*3)(0x8CE0,0x8CE1,0x8CE2);draw_buffers(3,buffers)
assert fbstatus(0x8D40)==0x8CD5
sub_image=gl('glTexSubImage2D',None,C.c_uint,C.c_int,C.c_int,C.c_int,C.c_int,C.c_int,C.c_uint,C.c_uint,C.c_void_p)
read_buffer=gl('glReadBuffer',None,C.c_uint);uniform2=gl('glUniform2f',None,C.c_int,C.c_float,C.c_float)
v=C.c_uint();genva(1,C.byref(v));bindva(v.value);viewport(0,0,W,H)
def render(program):
 use(program)
 for unit,name in enumerate([b'ids',b'conditions',b'positions',b'material_lut',b'material_program_lut']):u1(getloc(program,name),unit)
 uniform2(getloc(program,b'material_lut_size'),64.,256.)
 draw(4,0,3)
 colour=np.empty((N,4),dtype=np.float32);flair=np.empty(N,dtype=np.int32);hit=np.empty(N,dtype=np.uint32)
 read_buffer(0x8CE0);read(0,0,W,H,0x1908,0x1406,colour.ctypes.data_as(C.c_void_p))
 read_buffer(0x8CE1);read(0,0,W,H,0x8D94,0x1404,flair.ctypes.data_as(C.c_void_p))
 read_buffer(0x8CE2);read(0,0,W,H,0x8D94,0x1405,hit.ctypes.data_as(C.c_void_p));assert geterr()==0
 return colour,flair,hit
rows=[];previous=None
for label,width,height,internal in [('live-original',4,256,0x8814),('live-row-edit',4,256,0x8814),('live-half-format',4,256,0x881A),('live-rebound-object',4,256,0x8814),('unknown-width',8,256,0x8814),('unknown-height',4,128,0x8814),('unknown-single',1,1,0x8814)]:
 lut=rng.uniform(-2.,8.,(height,width,4)).astype(np.float32)
 if width>=4:
  lut[:,0,3]=rng.uniform(0.,1.,height)
  lut[:,1,0]=rng.uniform(-.25,.25,height);lut[:,1,1]=rng.uniform(.75,1.25,height)
  lut[:,3,3]=rng.integers(0,62,height).astype(np.float32)
 else:
  lut[:,:,0]=0.;lut[:,:,1]=1.;lut[:,:,3]=3.
 if label=='live-row-edit':
  acttex(0x84C0+4);bindtex(0x0DE1,texs[4]);sub_image(0x0DE1,0,0,0,width,height,0x1908,0x1406,lut.ctypes.data_as(C.c_void_p))
 elif label=='live-rebound-object':
  texture(4,internal,0x1908,0x1406,width,height,lut)
 else:
  acttex(0x84C0+4);bindtex(0x0DE1,texs[4]);image(0x0DE1,0,internal,width,height,0,0x1908,0x1406,lut.ctypes.data_as(C.c_void_p))
 outputs=[render(p) for p in programs]
 same=np.all(outputs[0][0].view(np.uint32)==outputs[1][0].view(np.uint32),axis=1)
 flair_same=outputs[0][1]==outputs[1][1]
 adverse=np.any(outputs[0][0].view(np.uint32)!=outputs[2][0].view(np.uint32),axis=1)|(outputs[0][1]!=outputs[2][1])
 hits=int(outputs[1][2].sum());expected_hits=int((ids==0).sum()) if (width,height)==(4,256) else 0
 assert hits==expected_hits
 assert same.all() and flair_same.all(),(label,int((~same).sum()),int((~flair_same).sum()))
 assert adverse.any() if expected_hits else not adverse.any()
 current_empty=outputs[1][0][ids==0].tobytes()
 changed=None if previous is None else current_empty!=previous
 if label=='live-row-edit':assert changed
 previous=current_empty
 rows.append({'name':label,'program_size':[width,height],'format':'RGBA16F' if internal==0x881A else 'RGBA32F','pixels':N,'eligible_pixels':hits,'colour_differences':int((~same).sum()),'flair_differences':int((~flair_same).sum()),'adverse_different_pixels':int(adverse.sum()),'empty_output_changed_from_previous_draw':changed,'program_input_sha256':hashlib.sha256(lut.tobytes()).hexdigest(),'colour_sha256':[hashlib.sha256(o[0].tobytes()).hexdigest() for o in outputs],'flair_sha256':[hashlib.sha256(o[1].tobytes()).hexdigest() for o in outputs]})
# The two original base-colour callers use one bound live program. Exercise
# distinct current/previous IDs and conditions, including Empty on each side,
# retaining separate flair identities and several original blend endpoints.
history_programs=[];history_program_hashes=[]
for index,(vs,fs) in enumerate(program_texts):
 fs=fs.replace('layout(location=0)out vec4 result;','uniform float history_blend;layout(location=0)out vec4 result;')
 begin=fs.index('\nvoid main(){')
 hit='transport_hit=0u;' if index==0 else 'transport_hit=uint(m==0 && palette_empty_program_available>0.5)+uint(pm==0 && palette_empty_program_available>0.5);'
 fs=fs[:begin]+'\nvoid main(){ivec2 p=ivec2(gl_FragCoord.xy);int m=int(texelFetch(ids,p,0).r);int pm=(m+127)%256;float c=texelFetch(conditions,p,0).r;vec2 pixel=texelFetch(positions,p,0).rg;int cf;int pf;vec4 current=material_base_colour(m,c,pixel,cf);vec4 previous=material_base_colour(pm,1.-c,pixel,pf);result=mix(previous,current,history_blend);flair_result=cf+256*pf;'+hit+'}\n'
 history_programs.append(make_program(vs,fs));history_program_hashes.append({'vertex':hashlib.sha256(vs.encode()).hexdigest(),'fragment':hashlib.sha256(fs.encode()).hexdigest()})
uniform1f=gl('glUniform1f',None,C.c_int,C.c_float)
history_rows=[]
for blend in [0.,0.375,1.,1.25]:
 lut=rng.uniform(0.,4.,(256,4,4)).astype(np.float32);lut[:,1,0]=0.;lut[:,1,1]=1.;lut[:,3,3]=rng.integers(0,62,256).astype(np.float32)
 texture(4,0x8814,0x1908,0x1406,4,256,lut)
 outputs=[]
 for program in history_programs:
  use(program);uniform1f(getloc(program,b'history_blend'),blend);outputs.append(render(program))
 different=int(np.any(outputs[0][0].view(np.uint32)!=outputs[1][0].view(np.uint32),axis=1).sum())
 flair_different=int((outputs[0][1]!=outputs[1][1]).sum())
 adverse_different=int(np.any(outputs[0][0].view(np.uint32)!=outputs[2][0].view(np.uint32),axis=1).sum())
 assert different==flair_different==0 and adverse_different>0
 hits=int(outputs[1][2].sum());assert hits==2*int((ids==0).sum())
 history_rows.append({'blend':blend,'pixels':N,'eligible_base_colour_calls':hits,'colour_differences':different,'packed_current_previous_flair_differences':flair_different,'adverse_different_pixels':adverse_different,'program_input_sha256':hashlib.sha256(lut.tobytes()).hexdigest(),'colour_sha256':[hashlib.sha256(o[0].tobytes()).hexdigest() for o in outputs]})
# Balanced component-only timings on one valid, live bound program and all Empty
# cells. This excludes compilation and cannot establish complete-renderer gain.
ids[:]=0;acttex(0x84C0);bindtex(0x0DE1,texs[0]);image(0x0DE1,0,0x8236,W,H,0,0x8D94,0x1405,ids.ctypes.data_as(C.c_void_p))
lut=rng.uniform(0.,4.,(256,4,4)).astype(np.float32);lut[:,1,0]=0.;lut[:,1,1]=1.;lut[:,3,3]=0.
acttex(0x84C0+4);bindtex(0x0DE1,texs[4]);image(0x0DE1,0,0x8814,4,256,0,0x1908,0x1406,lut.ctypes.data_as(C.c_void_p))
timings=[]
for index in [0,1,1,0]:
 render(programs[index]);samples=[]
 for sample in range(40):
  start=time.perf_counter_ns();draw(4,0,3);finish();samples.append((time.perf_counter_ns()-start)/1e6)
 timings.append({'arm':'P' if index==0 else 'Empty-program','samples_ms':samples,'p50_ms':float(np.percentile(samples,50)),'p95_ms':float(np.percentile(samples,95)),'p99_ms':float(np.percentile(samples,99)),'worst_ms':max(samples)})
receipt={'schema':'cybersand.completion004.empty-program-egl-component.v1','scope':'Source-extracted material_base_colour and actual vertex flat transport on software Mesa EGL RGBA32F targets. Not Godot, ANGLE, complete shader, Main, Mature, original numerical qualification or physical GPU acceptance. Component timings exclude compile.','renderer':gs(0x1F01).decode(),'vendor':gs(0x1F00).decode(),'version':gs(0x1F02).decode(),'base_source':'4ef3b80abec9ffb29186467ba11258abb538ef3b','candidate_shader_sha256':hashlib.sha256(new.encode()).hexdigest(),'program_sha256':program_hashes,'rows':rows,'history_rows':history_rows,'history_program_sha256':history_program_hashes,'timings':timings,'observer_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'passed':True}
args.output.parent.mkdir(parents=True,exist_ok=True);args.output.write_text(json.dumps(receipt,indent=2)+'\n')
print(json.dumps({'passed':True,'rows':[{k:v for k,v in row.items() if k in ['name','eligible_pixels','colour_differences','flair_differences','adverse_different_pixels']} for row in rows],'history_rows':[{k:v for k,v in row.items() if k not in ['colour_sha256','program_input_sha256']} for row in history_rows],'timings':[{k:v for k,v in t.items() if k!='samples_ms'} for t in timings]}))

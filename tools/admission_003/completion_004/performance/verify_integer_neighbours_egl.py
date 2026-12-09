#!/usr/bin/env python3
"""Source-extracted integer neighbour sampler screen; no Godot/ANGLE claim."""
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

from verify_integer_neighbours import prove, function_range, VERTEX_BLOCK, INTEGER_BLOCK
proof=prove(ROOT)
def function(code,name):
 first,_,last=function_range(code,name)
 return code[first:last]
def program(vs,fs):
 p=progcreate();attach(p,shader(0x8B31,vs));attach(p,shader(0x8B30,fs));link(p);ok=C.c_int();getp(p,0x8B82,C.byref(ok))
 if not ok.value:
  log=C.create_string_buffer(65536);getplog(p,len(log),None,log);raise RuntimeError(log.value.decode())
 return p
old=subprocess.check_output(['git','-C',str(ROOT),'show','4ef3b80abec9ffb29186467ba11258abb538ef3b:godot/shaders/material_palette.gdshader'],text=True)
new=(ROOT/'godot/shaders/material_palette.gdshader').read_text()
varying='flat out ivec2 palette_neighbour_ready;\n'
common='uniform sampler2D current_world_texture;uniform sampler2D previous_world_texture;uniform vec2 world_size_px;\n'
draw_main='void main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0.,1.);VERTEX_CALL}'
vs0='#version 330 core\n'+draw_main.replace('VERTEX_CALL','')
vs1='#version 330 core\n'+common+varying+function(new,'vertex')+'\n'+draw_main.replace('VERTEX_CALL','vertex();')
fsheader='#version 330 core\n#define CYBER_BOUNDED_CROSSFADE\n'+common+'uniform sampler2D positions;uniform bool previous_mode;uniform vec4 offsets_x;uniform vec4 offsets_y;layout(location=0)out ivec4 result;\n'
test_main='\nvoid main(){vec2 pixel=texelFetch(positions,ivec2(gl_FragCoord.xy),0).rg;result=ivec4(sampled_material_id(pixel+vec2(offsets_x.x,offsets_y.x),previous_mode),sampled_material_id(pixel+vec2(offsets_x.y,offsets_y.y),previous_mode),sampled_material_id(pixel+vec2(offsets_x.z,offsets_y.z),previous_mode),sampled_material_id(pixel+vec2(offsets_x.w,offsets_y.w),previous_mode));WITNESS}\n'
sources=[];programs=[];perf_programs=[]
for ordinal in range(3):
 code=old if ordinal==0 else new
 fn=function(code,'sampled_material_id')
 if ordinal==2:fn=fn.replace('return int(floor(addressed * 255.0 + 0.5));','return int(floor(addressed * 255.0 + 0.5)) + 1;')
 vs=vs0 if ordinal==0 else vs1
 vary='' if ordinal==0 else varying.replace('flat out','flat in')
 fs=fsheader+vary+fn+test_main.replace('WITNESS','')
 perf_programs.append(program(vs,fs));sources.append({'vertex':vs,'fragment':fs})
 if ordinal>0:fn=fn.replace('if (integer_neighbour) {','if (integer_neighbour) { hit_count += 1u;')
 fs=fsheader+vary+'uint hit_count=0u;layout(location=1)out uvec4 witness;\n'+fn+test_main.replace('WITNESS','witness=uvec4(floatBitsToUint(pixel),hit_count,0u);')
 programs.append(program(vs,fs));sources[-1]['instrumented_fragment']=fs

W=512;H=512;N=W*H;rng=np.random.default_rng(479662007)
texs={};texture_sizes={}
pixelstore=gl('glPixelStorei',None,C.c_uint,C.c_int);pixelstore(0x0CF5,1)
def texture(unit,internal,fmt,typ,width,height,data,reuse=False):
 if reuse:t=texs[unit]
 else:
  out=C.c_uint();gentex(1,C.byref(out));t=out.value
 acttex(0x84C0+unit);bindtex(0x0DE1,t);param(0x0DE1,0x2801,0x2600);param(0x0DE1,0x2800,0x2600);param(0x0DE1,0x2802,0x812F);param(0x0DE1,0x2803,0x812F)
 image(0x0DE1,0,internal,width,height,0,fmt,typ,data.ctypes.data_as(C.c_void_p) if data is not None else None)
 assert geterr()==0,('texture',unit,width,height)
 texs[unit]=t;texture_sizes[unit]=(width,height);return t
def material(unit,width,height,channels,seed,reuse=False):
 yy,xx=np.indices((height,width),dtype=np.uint32)
 a=((xx*37+yy*17+seed)%256).astype(np.uint8)
 if channels==2:a=np.stack([a,((xx*19+yy*29+seed)%256).astype(np.uint8)],axis=-1)
 texture(unit,0x8229 if channels==1 else 0x822B,0x1903 if channels==1 else 0x8227,0x1401,width,height,a,reuse)
 return a
positions=np.zeros((N,2),dtype=np.float32)
texture(2,0x8230,0x8227,0x1406,W,H,positions)
dest=texture(3,0x8D82,0x8D99,0x1404,W,H,None)
bits=texture(4,0x8D70,0x8D99,0x1405,W,H,None)
f=C.c_uint();genfb(1,C.byref(f));bindfb(0x8D40,f.value)
for i,t in enumerate((dest,bits)):fbt(0x8D40,0x8CE0+i,0x0DE1,t,0)
draw_buffers=gl('glDrawBuffers',None,C.c_int,C.POINTER(C.c_uint));buffers=(C.c_uint*2)(0x8CE0,0x8CE1);draw_buffers(2,buffers);assert fbstatus(0x8D40)==0x8CD5
read_buffer=gl('glReadBuffer',None,C.c_uint);uniform2=gl('glUniform2f',None,C.c_int,C.c_float,C.c_float)
sub_image=gl('glTexSubImage2D',None,C.c_uint,C.c_int,C.c_int,C.c_int,C.c_int,C.c_int,C.c_uint,C.c_uint,C.c_void_p)
v=C.c_uint();genva(1,C.byref(v));bindva(v.value);viewport(0,0,W,H)
metadata=(1.,1.)
offsets=((0.,-1.),(0.,1.),(-1.,0.),(1.,0.))
uniform4=gl('glUniform4f',None,C.c_int,C.c_float,C.c_float,C.c_float,C.c_float)
def bind_program(p,previous):
 use(p)
 uniform4(getloc(p,b'offsets_x'),*[x for x,y in offsets]);uniform4(getloc(p,b'offsets_y'),*[y for x,y in offsets])
 for unit,name in enumerate((b'current_world_texture',b'previous_world_texture',b'positions')):u1(getloc(p,name),unit)
 u1(getloc(p,b'previous_mode'),int(previous));uniform2(getloc(p,b'world_size_px'),*metadata)
def render(p,previous):
 bind_program(p,previous);draw(4,0,3)
 result=np.empty((N,4),dtype=np.int32);witness=np.empty((N,4),dtype=np.uint32)
 read_buffer(0x8CE0);read(0,0,W,H,0x8D99,0x1404,result.ctypes.data_as(C.c_void_p))
 read_buffer(0x8CE1);read(0,0,W,H,0x8D99,0x1405,witness.ctypes.data_as(C.c_void_p))
 assert geterr()==0
 return result,witness
def set_positions(width,height,nonfinite=False):
 global positions
 positions=rng.uniform([-4.,-4.],[width+4.,height+4.],(N,2)).astype(np.float32)
 anchors=np.array([-1.,-0.,0.,1.,float(width-1),float(width),16777216.,-16777216.,np.finfo(np.float32).max,-np.finfo(np.float32).max],dtype=np.float32)
 probes=[]
 for x in anchors:
  for y in (np.float32(0.),np.float32(height-1),np.float32(height)):
   for d in (np.float32(-np.inf),np.float32(np.inf)):
    probes.append([np.nextafter(x,d),np.nextafter(y,d)])
 positions[:len(probes)]=np.array(probes,np.float32)
 if nonfinite:
  bad=np.array([[np.nan,0.],[0.,np.nan],[np.inf,0.],[-np.inf,0.],[0.,np.inf],[0.,-np.inf]],np.float32)
  positions=np.resize(bad,(N,2)).copy()
 texture(2,0x8230,0x8227,0x1406,W,H,positions,True)

cases=[
 ('single',1,1,1,1,1,2,None,False),
 ('odd-small',7,13,7,13,1,2,None,False),
 ('non-power-two',127,257,127,257,2,1,None,False),
 ('mature-dimensions',2048,1024,2048,1024,2,2,None,False),
 ('maximum-wide',16384,1,16384,1,1,2,None,False),
 ('maximum-high',1,16384,1,16384,2,1,None,False),
 ('different-history-sizes',97,53,101,59,1,2,(97.,53.),False),
 ('previous-size-selected',97,53,101,59,1,2,(101.,59.),False),
 ('fractional-metadata',97,53,97,53,2,2,(97.25,53.),False),
 ('outside-dimension-bound',97,53,97,53,2,2,(16385.,53.),False),
 ('zero-metadata',97,53,97,53,2,2,(0.,53.),False),
 ('negative-metadata',97,53,97,53,2,2,(-97.,53.),False),
 ('nan-metadata',97,53,97,53,2,2,(float('nan'),53.),False),
 ('infinite-metadata',97,53,97,53,2,2,(float('inf'),53.),False),
 ('nonfinite-coordinates',97,53,97,53,2,2,None,True),
 ('same-object-resize',113,61,117,67,2,1,(113.,61.),False),
 ('rebound-images',131,71,131,71,1,2,None,False),
]
rows=[];raw={}
offset_families=[('cardinal',((0.,-1.),(0.,1.),(-1.,0.),(1.,0.))),('liquid',((0.,-3.),(0.,-6.),(0.,-10.),(0.,0.)))]+[('extent-'+str(n),((-float(n),0.),(float(n),0.),(0.,-float(n)),(0.,float(n)))) for n in (2,3,5,8)]
for offset_family,offsets in offset_families:
 for label,cw,ch,pw,ph,cc,pc,requested,bad in cases:
  reuse=label=='same-object-resize';before=dict(texs)
  cur=material(0,cw,ch,cc,11,reuse);prev=material(1,pw,ph,pc,149,reuse)
  metadata=requested if requested is not None else (float(cw),float(ch))
  set_positions(cw,ch,bad)
  for previous in (False,True):
   outputs=[render(p,previous) for p in programs]
   differences=int(np.any(outputs[0][0]!=outputs[1][0],axis=1).sum())
   adverse=int(np.any(outputs[0][0]!=outputs[2][0],axis=1).sum())
   finite=np.isfinite(positions).all(axis=1)
   selected=(pw,ph) if previous else (cw,ch)
   eligible=bool(np.isfinite(metadata).all() and metadata==tuple(map(float,selected)) and max(selected)<=16384)
   expected_hits=(finite.astype(np.uint32)*4) if eligible else np.zeros(N,np.uint32)
   assert np.array_equal(outputs[1][1][:,:2],positions.view(np.uint32)),('input-bit-transport',label)
   assert np.array_equal(outputs[1][1][:,2],expected_hits),('hit-witness',label,previous,int(outputs[1][1][:,2].sum()),int(expected_hits.sum()))
   assert differences==0,('physical-sample-parity',label,previous,differences)
   assert adverse==int((expected_hits>0).sum()),('adverse-witness',label,previous,adverse)
   row={'case':label,'offset_family':offset_family,'offsets':offsets,'previous':previous,'actual_current_size':[cw,ch],'actual_previous_size':[pw,ph],
        'world_size_px':[str(x) if not np.isfinite(x) else x for x in metadata],
        'current_channels':cc,'previous_channels':pc,'pixels':N,'eligible_calls':int(expected_hits.sum()),
        'result_differences':differences,'adverse_changed_pixels':adverse,'input_words_preserved':True,
        'same_object_resize':reuse,'texture_names_preserved':not reuse or (before[0]==texs[0] and before[1]==texs[1]),
        'source_input_sha256':[hashlib.sha256(cur.tobytes()).hexdigest(),hashlib.sha256(prev.tobytes()).hexdigest()],
        'output_sha256':[hashlib.sha256(x[0].tobytes()).hexdigest() for x in outputs]}
   assert row['texture_names_preserved'];rows.append(row)
   if offset_family in ('liquid','extent-8') and label in ('non-power-two','same-object-resize'):
    key=offset_family.replace('-','_')+'_'+label.replace('-','_')+('_previous' if previous else '_current')
    raw[key+'_positions']=positions.copy();raw[key+'_baseline']=outputs[0][0];raw[key+'_candidate']=outputs[1][0];raw[key+'_witness']=outputs[1][1]

# Live data updates change the first returned results on the same actual names.
offsets=offset_families[0][1];metadata=(131.,71.);set_positions(131,71);before=render(programs[1],False)[0]
cur=material(0,131,71,1,12,True)
after=[render(p,False) for p in programs[:2]]
assert np.array_equal(after[0][0],after[1][0]) and np.any(before!=after[1][0])
live={'same_texture_name':True,'first_return_equal':True,'changed_pixels':int(np.any(before!=after[1][0],axis=1).sum())}

# This exhaustive CPU screen supplements, not replaces, the analytical
# highp/rcp point-sampling bound and actual GPU cases above.
checked=0;worst_error=0.
for n in range(1,16385):
 p=np.arange(n,dtype=np.float32);centres=p+np.float32(.5)
 uv=(centres/np.float32(n)).astype(np.float32)
 scaled=(uv*np.float32(n)).astype(np.float32)
 assert np.array_equal(np.floor(scaled),p)
 worst_error=max(worst_error,float(np.max(np.abs(scaled-centres))));checked+=n

# Same-context balanced component timings include both vertex textureSize
# queries, all guards and the exact four returned neighbour IDs. No prewarming
# of any application's project or GPU-driver cache is performed by this screen.
material(0,2048,1024,2,11);material(1,2048,1024,2,149);metadata=(2048.,1024.);set_positions(2048,1024)
draw_buffers(1,(C.c_uint*1)(0x8CE0));timings=[]
for previous in (False,True):
 for ordinal in (0,1,1,0):
  bind_program(perf_programs[ordinal],previous)
  draw(4,0,3);finish()
  samples=[]
  for _ in range(80):
   start=time.perf_counter_ns();draw(4,0,3);finish();samples.append((time.perf_counter_ns()-start)/1e6)
  timings.append({'previous':previous,'arm':'P' if ordinal==0 else 'integer','samples_ms':samples,
                  'p50_ms':float(np.percentile(samples,50)),'p95_ms':float(np.percentile(samples,95)),
                  'p99_ms':float(np.percentile(samples,99)),'worst_ms':max(samples)})
args.output.parent.mkdir(parents=True,exist_ok=True);npz=args.output.with_suffix('.samples.npz');np.savez_compressed(npz,**raw)
receipt={'schema':'cybersand.completion004.integer-neighbour-egl-component.v2','passed':True,
 'scope':'Source-extracted integer-ID function with all cardinal, liquid and relief extent offsets, and actual per-draw integer eligibility on Mesa EGL. No Godot/ANGLE, full shader, original numerical population, Main, Mature or physical acceptance.',
 'renderer':gs(0x1F01).decode(),'vendor':gs(0x1F00).decode(),'version':gs(0x1F02).decode(),
 'shader_sha256':hashlib.sha256(new.encode()).hexdigest(),'observer_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
 'source_programs':[{k:hashlib.sha256(v.encode()).hexdigest() for k,v in x.items()} for x in sources],
 'rows':rows,'live_update':live,'cpu_coordinate_screen':{'centres':checked,'dimensions':16384,'wrong_nearest_texels':0,'maximum_binary32_scaled_error_texels':worst_error,'scope':'CPU correctly rounded binary32 supplement; not the wider permitted D3D11 reciprocal bound.'},
 'raw_samples':{'path':str(npz),'bytes':npz.stat().st_size,'sha256':hashlib.sha256(npz.read_bytes()).hexdigest()},'timings':timings}
args.output.write_text(json.dumps(receipt,indent=2,allow_nan=False)+'\n')
print(json.dumps({'passed':True,'cases':len(rows),'eligible_calls':sum(r['eligible_calls'] for r in rows),'cpu_centres':checked,'timings':[{k:v for k,v in x.items() if k!='samples_ms'} for x in timings]}))


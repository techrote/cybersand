#!/usr/bin/env python3
"""Source-extracted integer predicate / relief screen; no Godot/ANGLE claim."""
import argparse, ctypes as C, hashlib, json, re, subprocess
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

def function(code,name):
 begin=code.index(('vec4 ' if name in ('apply_neighbour_relief',) else 'float ' if name=='boundary_strength' else 'bool ')+name+'(');op=code.index('{',begin);depth=1;i=op+1
 while depth:
  depth+=(code[i]=='{')-(code[i]=='}');i+=1
 return code[begin:i]
old=subprocess.check_output(['git','-C',str(ROOT),'show','4ef3b80abec9ffb29186467ba11258abb538ef3b:godot/shaders/material_palette.gdshader'],text=True)
new=(ROOT/'godot/shaders/material_palette.gdshader').read_text()
vert=shader(0x8B31,'#version 330 core\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0.,1.);}')
head='#version 330 core\nconst int LAST_MATERIAL_ID=131;\nuniform usampler2D ids;uniform usampler2D neighbours;uniform sampler2D colours;out vec4 result;\n'
body='\nvoid main(){ivec2 p=ivec2(gl_FragCoord.xy);result=apply_neighbour_relief(texelFetch(colours,p,0),int(texelFetch(ids,p,0).r),ivec4(texelFetch(neighbours,p,0)));}\n'
programs=[];program_hashes=[]
for code in [old,new,new.replace('colour.rgb *= 0.68;','colour.rgb *= 0.69;',1)]:
 fs=head+'\n'.join(function(code,n) for n in ('is_relief_solid','is_liquid_surface','boundary_strength','apply_neighbour_relief'))+body
 s=shader(0x8B30,fs);p=progcreate();attach(p,vert);attach(p,s);link(p);ok=C.c_int();getp(p,0x8B82,C.byref(ok))
 if not ok.value:
  log=C.create_string_buffer(65536);getplog(p,len(log),None,log);raise RuntimeError(log.value.decode())
 programs.append(p);program_hashes.append(hashlib.sha256(fs.encode()).hexdigest())
W=1024;H=1024;N=W*H
ids=np.arange(N,dtype=np.uint32)%256
# Every material faces all4096 combinations of eight neighbour representatives;
# eighth representative is the actual current material, preserving equality.
q=np.arange(N,dtype=np.uint32)//256
choices=np.array([0,1,3,4,131,132,255,0],dtype=np.uint32)
nei=np.empty((N,4),dtype=np.uint32)
for i in range(4):
 idx=(q//(8**i))%8;nei[:,i]=choices[idx];nei[idx==7,i]=ids[idx==7]
rng=np.random.default_rng(479662004)
col=rng.uniform(-8.,32.,(N,4)).astype(np.float32)
col[::257]=np.array([0.,-0.,np.finfo(np.float32).tiny,65504.],dtype=np.float32)
texs=[]
def texture(unit,internal,fmt,typ,data):
 t=C.c_uint();gentex(1,C.byref(t));acttex(0x84C0+unit);bindtex(0x0DE1,t.value);param(0x0DE1,0x2801,0x2600);param(0x0DE1,0x2800,0x2600)
 image(0x0DE1,0,internal,W,H,0,fmt,typ,data.ctypes.data_as(C.c_void_p) if data is not None else None);texs.append(t.value);return t.value
texture(0,0x8236,0x8D94,0x1405,ids);texture(1,0x8D70,0x8D99,0x1405,nei);texture(2,0x8814,0x1908,0x1406,col);dest=texture(3,0x8814,0x1908,0x1406,None)
f=C.c_uint();genfb(1,C.byref(f));bindfb(0x8D40,f.value);fbt(0x8D40,0x8CE0,0x0DE1,dest,0);assert fbstatus(0x8D40)==0x8CD5
v=C.c_uint();genva(1,C.byref(v));bindva(v.value);viewport(0,0,W,H)
def render(program):
 use(program)
 for unit,name in enumerate([b'ids',b'neighbours',b'colours']):u1(getloc(program,name),unit)
 draw(4,0,3)
 arr=np.empty((N,4),dtype=np.float32);read(0,0,W,H,0x1908,0x1406,arr.ctypes.data_as(C.c_void_p));assert geterr()==0
 return arr
outputs=[render(p) for p in programs]
diff=np.any(outputs[0].view(np.uint32)!=outputs[1].view(np.uint32),axis=1);adverse=np.any(outputs[0].view(np.uint32)!=outputs[2].view(np.uint32),axis=1)

relief_outputs=outputs
require_same=not diff.any()
require_adverse=adverse.any()
# Exercise signed-int32 conversion, boundaries and unknown IDs in an actual
# shader. The source proof separately partitions the complete integer domain.
values=set(range(-257,513)) | {-2**31,-2**31+1,2**31-2,2**31-1}
for bit in range(31):
 for offset in (-2,-1,0,1,2):
  values.add(2**bit+offset); values.add(-2**bit+offset)
values=sorted(v for v in values if -2**31 <= v <= 2**31-1)
signed=np.resize(np.array(values,dtype=np.int32),N)
ids=signed.view(np.uint32)
acttex(0x84C0);bindtex(0x0DE1,texs[0]);image(0x0DE1,0,0x8236,W,H,0,0x8D94,0x1405,ids.ctypes.data_as(C.c_void_p))
expected=np.empty((N,4),dtype=np.float32)
expected[:,0]=np.isin(signed,[1,7,9,13,28,29,31,35]) | ((signed>=38)&(signed<=131))
expected[:,1]=np.isin(signed,[3,8,12,16,20,21,24,30,32,33,36])
expected[:,2]=0;expected[:,3]=1
predicate_programs=[];predicate_program_hashes=[]
for code in [old,new,new.replace('uint(0xb0002282)','uint(0xb0002283)',1)]:
 fs=head+'\n'.join(function(code,n) for n in ('is_relief_solid','is_liquid_surface'))+'\nvoid main(){int m=int(texelFetch(ids,ivec2(gl_FragCoord.xy),0).r);result=vec4(float(is_relief_solid(m)),float(is_liquid_surface(m)),0.,1.);}\n'
 s=shader(0x8B30,fs);p=progcreate();attach(p,vert);attach(p,s);link(p);ok=C.c_int();getp(p,0x8B82,C.byref(ok))
 if not ok.value:
  log=C.create_string_buffer(65536);getplog(p,len(log),None,log);raise RuntimeError(log.value.decode())
 predicate_programs.append(p);predicate_program_hashes.append(hashlib.sha256(fs.encode()).hexdigest())
predicate_outputs=[render(p) for p in predicate_programs]
counts=[int(np.any(a.view(np.uint32)!=expected.view(np.uint32),axis=1).sum()) for a in predicate_outputs]
receipt={'schema':'cybersand.completion004.integer-predicate-egl-component.v1',
 'scope':'Extracted original/candidate predicates and unchanged apply_neighbour_relief on software Mesa EGL RGBA32F. Not Godot, ANGLE, complete shader, Main, Mature, performance or physical GPU qualification.',
 'renderer':gs(0x1F01).decode(),'vendor':gs(0x1F00).decode(),'version':gs(0x1F02).decode(),
 'base_source':'4ef3b80abec9ffb29186467ba11258abb538ef3b',
 'checkout_commit':subprocess.check_output(['git','-C',str(ROOT),'rev-parse','HEAD'],text=True).strip(),
 'candidate_shader_sha256':hashlib.sha256(new.encode()).hexdigest(),
 'relief':{'input_count':N,'material_ids':256,'neighbour_combinations_per_material':4096,
  'different_candidate_pixels':int(diff.sum()),'different_adverse_pixels':int(adverse.sum()),
  'program_sha256':program_hashes,'output_sha256':[hashlib.sha256(a.tobytes()).hexdigest() for a in relief_outputs],
  'input_sha256':{'colours':hashlib.sha256(col.tobytes()).hexdigest(),'neighbours':hashlib.sha256(nei.tobytes()).hexdigest()}},
 'predicates':{'signed_int32_distinct_inputs':values,'rendered_pixels':N,
  'different_original_pixels_from_literal_oracle':counts[0],
  'different_candidate_pixels_from_literal_oracle':counts[1],
  'different_adverse_pixels_from_literal_oracle':counts[2],
  'program_sha256':predicate_program_hashes,
  'output_sha256':[hashlib.sha256(a.tobytes()).hexdigest() for a in predicate_outputs]},
 'observer_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
 'passed':bool(require_same and require_adverse and counts[0]==0 and counts[1]==0 and counts[2]>0)}
args.output.parent.mkdir(parents=True,exist_ok=True)
args.output.write_text(json.dumps(receipt,indent=2)+'\n')
print(json.dumps({'passed':receipt['passed'],'relief_candidate_differences':int(diff.sum()),'relief_adverse_differences':int(adverse.sum()),'predicate_differences':counts,'int32_distinct_inputs':len(values),'renderer':receipt['renderer']}))
assert receipt['passed']

import os,subprocess,sys
A='C:/Users/_/CyberSand-Assessments/ReactionAtlas22';g=sys.argv[1]
e={k:v for k,v in os.environ.items() if not k.startswith('CYBERSAND_')}
for k in('APPDATA','LOCALAPPDATA','TEMP','TMP'):
    p=f'{A}/runs/verify/{g}/{k}';os.makedirs(p,exist_ok=True);e[k]=p
e.update(REACTION_ATLAS_ROOT=A,REACTION_ATLAS_GRID=g,REACTION_ATLAS_OUT=f'{A}/Captures/{g}',CYBERSAND_MATERIAL_PUBLICATION='blit',CYBERSAND_SOURCE_REVISION='e5b4795ceb178714fa6cc25f18474eb4e433c878')
s=open(A+'/Data/verify.gd').read()
r=subprocess.run([A+'/player/Godot_v4.7-stable_win64.exe','--rendering-driver','opengl3','--windowed','--resolution','1600x900','--path',A+'/player/godot','--script',A+'/Data/verify.gd'],env=e,capture_output=True,text=True,errors='replace',timeout=85)
print(g,r.returncode,'\n'.join(l for l in (r.stdout+r.stderr).splitlines() if 'REACTION' in l or 'rror' in l)[:1500])

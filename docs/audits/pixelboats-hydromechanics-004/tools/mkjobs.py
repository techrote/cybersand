import itertools,sys
arms={'off':[],'calm':['HYDRO3_CALM=0.4'],'x50':['HYDRO3_EXCHANGE=0.5'],'both':['HYDRO3_CALM=0.4','HYDRO3_EXCHANGE=0.25']}
seeds={'s0':['HYDRO3_X=166'],'s1':['HYDRO3_X=168'],'s2':['HYDRO3_X=170']}
vessels={'m':'pixelboat_motor','p':'pixelboat_platform'}; models={'1':'wet-surface-v1','2':'maritime-v2'}
scen={'neu':[],'drv':['HYDRO3_DRIVE=300:600:1']}
jobs=[]
for (vk,v),(mk,m),(sk,s),(ak,a),(dk,dd) in itertools.product(vessels.items(),models.items(),scen.items(),arms.items(),seeds.items()):
    jobs.append((f"M-{vk}{mk}-{sk}-{ak}-{dk}",[f"HYDRO3_VESSEL={v}",f"HYDRO3_MODEL={m}"]+s+a+dd))
extra={'load':['HYDRO3_MASS=1.6'],'trim':['HYDRO3_BALLAST=1','HYDRO3_TRIM=0.8'],'kick':['HYDRO3_KICK=600:0:60'],
       'hyb':['HYDRO3_OPT_KEYS=workbench_wave_spill,workbench_wave_hybrid','HYDRO3_OPT_workbench_wave_spill=true','HYDRO3_OPT_workbench_wave_hybrid=true'],
       'bow':['HYDRO3_DRIVE=300:600:1','HYDRO3_THRUST_PITCH=2.5']}
for (ek,e),(ak,a),(dk,dd) in itertools.product(extra.items(),arms.items(),seeds.items()):
    jobs.append((f"M-m1-{ek}-{ak}-{dk}",['HYDRO3_VESSEL=pixelboat_motor','HYDRO3_MODEL=wet-surface-v1']+e+a+dd))
for i,(l,env) in enumerate(jobs): print(i,l,*env)

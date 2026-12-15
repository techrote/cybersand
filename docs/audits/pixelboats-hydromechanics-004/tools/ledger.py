import json,sys,statistics as st
R='/home/i/hydro-003/runs/'
def load(l):
    d=json.load(open(R+l+'/probe.json')); c={k:i for i,k in enumerate(d['columns'])}; return d,c
def summary(l,late=240):
    d,c=load(l); rows=d['rows']; n=len(rows); L=rows[-late:] if n>=late else rows
    col=lambda k,rs=rows:[r[c[k]] for r in rs]
    y=col('y',L); rot=col('rotation',L); vy=col('vy',L)
    out={'label':l,'vessel':d['vessel'][10:],'model':d['model'][:6],'ticks':d['ticks'],
      'late_heave':max(y)-min(y),'late_peak_vy':max(abs(v) for v in vy),'late_pitch':max(rot)-min(rot),
      'drift':rows[-1][c['x']]-rows[0][c['x']],'mean_x':st.mean(col('x')),
      'W_total':sum(col('work_total')),'W_buoy':sum(col('work_buoyancy')),'W_resist':sum(col('work_resistance')),'W_disp':sum(col('work_displacement')),
      'PE_reloc':sum(col('water_pe_relocation')),'E_spray':sum(col('water_energy_spray')),
      'reloc_q':sum(col('relocated_quantity')),'lift':sum(col('lift')),'shift':sum(col('shift_x')),'refused':sum(col('targets_refused')),
      'spray_n':sum(col('spray_launches')),'disp_Jx':sum(col('disp_applied_x')),'disp_Jy':sum(col('disp_applied_y')),
      'excl_Jx':sum(col('disp_excluded_x')),'excl_Jy':sum(col('disp_excluded_y')),
      'late_W_buoy_rate':sum(col('work_buoyancy',L))/(len(L)/60),'late_PE_rate':sum(col('water_pe_relocation',L))/(len(L)/60),
      'late_W_resist_rate':sum(col('work_resistance',L))/(len(L)/60),
      'us_total':st.median(col('us_total')),'us_native':st.median(col('us_native_tick')),'us_coupling':st.median(col('us_coupling_prepare')),
      'us_rapier':st.median(col('us_rapier_controller')),'us_apply':st.median(col('us_apply_response')),'us_p99':sorted(col('us_total'))[int(n*0.99)],
      'wet_mean':st.mean(col('wet_area',L)),'hull_mass':rows[-1][c['hull_mass']],'water_equal':d['water_start']==d['water_end'],'hash':d['physical_hash'][:12]}
    g=[r[c['gauges']] for r in rows if r[c['gauges']]]
    if g:
        late_g=g[-60:]
        out['gauge_late_std']=[round(st.pstdev([x[i] for x in late_g]),2) for i in range(len(late_g[0]))]
    return out
if __name__=='__main__':
    keys=sys.argv[1].split(',') if len(sys.argv)>2 and sys.argv[1].startswith('keys=') else None
    for l in sys.argv[1:]:
        s=summary(l)
        print(json.dumps({k:(round(v,3) if isinstance(v,float) else v) for k,v in s.items()}))

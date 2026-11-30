#!/usr/bin/env python3
"""Plot verified COM/support observations against a source-derived prediction.

No curve is fitted. Only native-compatible Cargo fixtures are included; the
diagnostic controls and admitted-state scope remain explicit.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--analysis',type=Path,action='append',required=True)
    p.add_argument('--output-dir',type=Path,required=True)
    args=p.parse_args()
    if args.output_dir.exists():p.error('output directory exists; retain earlier figures')
    rows=[];inputs=[]
    for path in args.analysis:
        raw=path.read_bytes();data=json.loads(gzip.decompress(raw) if path.name.endswith('.gz') else raw)
        if not data.get('archive_verified'):raise ValueError('need checksum-verified analysis')
        inputs.append({'file':path.name,'sha256':hashlib.sha256(raw).hexdigest()})
        for row in data['groups']:
            if row['family'] not in ('cargo_shift','cargo_frame'):continue
            if row['variant'] not in ('full_replace_wake','exact_diff_filter_hook','exact_diff_refresh_transforms'):continue
            if row['processes']!=3:continue
            if len(row['COM_y_change_values'])!=1:raise ValueError('COM differs within declared replicate group')
            rows.append(row)
    if not rows:raise ValueError('no formal Cargo groups')
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    from matplotlib.lines import Line2D
    plt.rcParams.update({'font.family':'DejaVu Sans','font.size':10,'svg.hashsalt':'rr002-structural-contact-quality'})
    colours={'full_replace_wake':'#ad3e35','exact_diff_filter_hook':'#236b97','exact_diff_refresh_transforms':'#328253'}
    labels={'full_replace_wake':'Unmodified mass-only bridge','exact_diff_filter_hook':'Diagnostic filter hook',
            'exact_diff_refresh_transforms':'Unchanged-transform refresh'}
    fig,ax=plt.subplots(figsize=(9.3,7.2))
    extent=max(abs(x['COM_y_change_values'][0]) for x in rows)*1.16
    ax.plot([-extent,extent],[-extent,extent],color='#a3a9af',linestyle='--',linewidth=1.2,zorder=1)
    ax.axhline(0,color='#465967',linewidth=1,zorder=1)
    shown=[]
    for row in rows:
        x=row['COM_y_change_values'][0];stat=row['final_floor_gap'];y=stat['median']
        marker='s' if row['initial_shapes']==4 else 'o';colour=colours[row['variant']]
        ax.errorbar([x],[y],yerr=[[y-stat['min']],[stat['max']-y]],marker=marker,
                    markersize=7,color=colour,markerfacecolor=colour if row['variant']=='full_replace_wake' else 'white',
                    capsize=3,linestyle='none',zorder=3)
        if row['variant']=='full_replace_wake':
            dx=-9 if x>0 else 9;ha='right' if x>0 else 'left'
            ax.annotate(f"{row['initial_shapes']} shapes: {y:+.6f}",(x,y),xytext=(dx,13 if y<0 else -19),
                        textcoords='offset points',ha=ha,fontsize=9,color=colour)
        shown.append({'experiment':row['experiment'],'family':row['family'],'variant':row['variant'],
                      'initial_shapes':row['initial_shapes'],'processes':row['processes'],
                      'COM_y_change':x,'final_floor_gap':stat})
    ax.set_xlim(-extent,extent);ax.set_ylim(-extent,extent)
    ax.set_xlabel('Installed local COM-y change (cells)')
    ax.set_ylabel('Final geometric floor gap (cells)\nPositive: separation; negative: penetration')
    ax.grid(alpha=.16);ax.set_axisbelow(True);ax.spines[['top','right']].set_visible(False)
    handles=[Line2D([0],[0],color=c,marker='o',linestyle='none',label=labels[v],
                    markerfacecolor=c if v=='full_replace_wake' else 'white') for v,c in colours.items()]
    handles.append(Line2D([0],[0],color='#a3a9af',linestyle='--',label='COM-frame prediction: gap = COM change'))
    ax.legend(handles=handles,loc='upper left',frameon=True,framealpha=.96,fontsize=9)
    fig.suptitle('Retained geometry needs coherent contact anchors',x=.11,y=.97,ha='left',fontweight='bold',fontsize=15)
    fig.text(.11,.085,'Three fresh processes per point; error lines show observed min–max and overlap at this scale. No fitted model.\n'
             'Circle: 512 rectangles. Square, if present: four-rectangle fixed-inertia reduction.\n'
             'Godot 4.7 · accepted repaired addon v0.35.2 · public M4 bridge eac25f8f. Constructed admitted Cargo states; no live transport.\n'
             'Diagnostic refresh arms are causal controls, not a production repair or complete application qualification.',
             fontsize=8.3,color='#3b5265',va='bottom')
    fig.subplots_adjust(left=.11,right=.97,top=.9,bottom=.23)
    args.output_dir.mkdir(parents=True)
    for suffix in ('svg','png'):
        fig.savefig(args.output_dir/('contact-quality.'+suffix),dpi=180,
                    metadata={'Date':None,'Creator':'RR002 structural research'} if suffix=='svg' else {'Software':'RR002 structural research'})
    plt.close(fig)
    meta={'schema':'rr002.structural.contact-quality-figure.v1','inputs':inputs,'rows':shown,
          'plot_source_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'matplotlib_version':matplotlib.__version__,
          'prediction_class':'source-derived contact-frame explanation, not a fit or observed internal branch counter'}
    (args.output_dir/'contact-quality.metadata.json').write_text(json.dumps(meta,indent=2)+'\n')
    print(json.dumps({'output':str(args.output_dir),'points':len(rows)}))


if __name__=='__main__':main()

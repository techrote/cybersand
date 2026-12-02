#!/usr/bin/env python3
"""Plot verified bounded mutation transitions; no fitted scaling curve."""
import argparse
import hashlib
import json
from pathlib import Path


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--analysis",required=True,type=Path)
    parser.add_argument("--output-dir",required=True,type=Path)
    args=parser.parse_args()
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.ticker import MaxNLocator
    raw=args.analysis.read_bytes();data=json.loads(raw)
    if not data.get("evidence_verified"):raise ValueError("analysis must verify trace/capsule identities first")
    args.output_dir.mkdir(parents=True,exist_ok=True)
    plt.rcParams.update({"font.family":"DejaVu Sans","font.size":10,"svg.hashsalt":"rr002-structural-mutation"})
    variants=[("full_replace_wake","Original full replacement","#485d72"),
              ("exact_diff_wake","Exact rectangle delta (research)","#bf7228"),
              ("detached_full_replace_wake","Detached replacement (research)","#167e92")]
    figure,axes=plt.subplots(1,2,figsize=(12.2,6.2),gridspec_kw={"width_ratios":[1.55,1]})
    shown=[]
    for axis,family,counts,experiment in [(axes[0],"partitioned_solid",[64,256,512],"physics-rest-recovered.json"),
                                         (axes[1],"canonical_perforated",[512],"physics-natural512-recovered.json")]:
        width=.22
        for vi,(variant,label,colour) in enumerate(variants):
            records=[]
            for count in counts:
                selected=[row for row in data["groups"] if row["experiment"]==experiment and row["family"]==family
                          and row["motion"]=="rest" and row["initial_shapes"]==count and row["variant"]==variant]
                if len(selected)!=1:raise ValueError("ambiguous/missing experiment group")
                records.extend(selected)
            positions=[i+(vi-1)*width for i in range(len(counts))]
            medians=[row["transition8_usec"]["median"]/1000 for row in records]
            lower=[(row["transition8_usec"]["median"]-row["transition8_usec"]["min"])/1000 for row in records]
            upper=[(row["transition8_usec"]["max"]-row["transition8_usec"]["median"])/1000 for row in records]
            axis.bar(positions,medians,width,label=label,color=colour,yerr=[lower,upper],capsize=3,
                     error_kw={"elinewidth":1,"ecolor":"#182f43"})
            for x,value in zip(positions,medians):axis.annotate(f"{value:.2f}",(x,value),xytext=(0,5),textcoords="offset points",
                                                              ha="center",va="bottom",fontsize=8,color=colour)
            shown.extend({"family":family,"initial_shapes":row["initial_shapes"],"variant":variant,
                          "trials":row["trials"],"transition8_usec":row["transition8_usec"],
                          "rapier_sha256":row["rapier_sha256"],"apparatus_manifest_sha256":row["apparatus_manifest_sha256"]} for row in records)
        axis.set_xticks(range(len(counts)),[str(n) for n in counts]);axis.set_xlabel("Initial rectangles on one body")
        axis.yaxis.set_major_locator(MaxNLocator(nbins=5));axis.grid(axis="y",alpha=.18);axis.set_axisbelow(True)
        axis.spines[["top","right"]].set_visible(False)
        axis.set_ylim(0,max(row["transition8_usec"]["max"]/1000 for row in shown if row["family"]==family)*1.16)
    axes[0].set_title("Controlled exact covers\nSame 32 × 16 solid union",loc="left",fontweight="bold")
    axes[1].set_title("Canonical native-source cover\nConnected 64 × 32 perforated plate",loc="left",fontweight="bold")
    axes[0].set_ylabel("Installation + first eight bridge steps (ms)")
    handles,labels=axes[0].get_legend_handles_labels()
    figure.legend(handles,labels,loc="upper center",bbox_to_anchor=(.5,.885),ncol=3,frameon=False,fontsize=9)
    figure.suptitle("Collider mutation cost with subsequent stepping included",x=.065,y=.98,ha="left",fontweight="bold",fontsize=16)
    figure.text(.065,.07,"Bars: median of three fresh processes; error lines: observed min–max. No fitted scaling law.\n"
        "Godot 4.7 · accepted repaired Rapier v0.35.2 · public ObjectShard source eac25f8f. Hosted Linux; no owner-hardware claim.\n"
        "Single-edit unconstrained support only. Later joint/COM controls expose quality faults in these research alternatives; timing is not qualification.",
        fontsize=8.5,color="#3b5265",va="bottom")
    figure.subplots_adjust(left=.065,right=.985,top=.76,bottom=.24,wspace=.30)
    for suffix in ["svg","png"]:
        target=args.output_dir/("mutation-transitions."+suffix)
        if target.exists():raise ValueError("plot output exists")
        figure.savefig(target,dpi=180,metadata={"Date":None,"Creator":"RR002 structural research"} if suffix=="svg" else {"Software":"RR002 structural research"})
    plt.close(figure)
    metadata={"schema":"cybersand.rr002.structural.figure.v1","analysis_file":args.analysis.name,
        "analysis_sha256":hashlib.sha256(raw).hexdigest(),"plot_source_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "matplotlib_version":matplotlib.__version__,"rows":shown,
        "limitations":["Separate geometries are not pooled.","Three-process ranges are descriptive, not confidence intervals.",
                       "No asymptotic model, owner threshold or production speedup is inferred."]}
    (args.output_dir/"mutation-transitions.metadata.json").write_text(json.dumps(metadata,indent=2)+"\n")
    print(json.dumps({"output":str(args.output_dir),"points":len(shown)}))


if __name__=="__main__":main()

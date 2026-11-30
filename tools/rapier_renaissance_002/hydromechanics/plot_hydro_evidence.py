#!/usr/bin/env python3
"""Create a scientific figure from retained trajectories and the source model."""
from __future__ import annotations
import argparse, gzip, hashlib, json, pathlib
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import integration_model as model


def sha(data): return hashlib.sha256(data).hexdigest()


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--trajectories",type=pathlib.Path,required=True)
    parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args();args.output.mkdir(parents=True,exist_ok=False)
    compressed=args.trajectories.read_bytes();raw=gzip.decompress(compressed) if args.trajectories.suffix==".gz" else compressed
    records={r["fixture"]:r for r in map(json.loads,raw.splitlines())}
    labels={"single":"Single / vertical 1+23","horizontal_1_11":"Horizontal 1+11","horizontal_3_9":"Horizontal 3+9"}
    colours={"single":"#16718b","horizontal_1_11":"#c66b1d","horizontal_3_9":"#7753a3"}
    plt.rcParams.update({"font.family":"DejaVu Sans","font.size":10,"axes.spines.top":False,"axes.spines.right":False,
                         "svg.hashsalt":"rr002-hydromechanics-cover-figure"})
    fig,axes=plt.subplots(1,2,figsize=(12.5,4.8),layout="constrained")
    ys=[95.5+i*.01 for i in range(301)]
    for cover,label in labels.items():
        force=[-model.midpoint(model.COVERS[cover],0,y-96,2)["buoyancy_impulse_y"] for y in ys]
        axes[0].plot(ys,force,label=label,color=colours[cover],linewidth=1.8)
        row=records["frozen_float_"+cover]
        # Display every second observation; the complete raw trajectory remains archived.
        states=row["trajectory"][::2]
        axes[1].plot([s["step"]*row["dt"] for s in states],[s["position"][1] for s in states],
                     label=label,color=colours[cover],linewidth=1.2)
    plane=[.02*156/60*24*(y-96+6) for y in ys]
    axes[0].plot(ys,plane,label="Flat-plane exact reference",color="#30363d",linestyle="--",linewidth=1.6)
    axes[0].axhline(9.1,color="#75808b",linestyle=":",linewidth=1.4,label="Weight impulse = 9.1")
    oracle=records["oracle_float_single"];states=oracle["trajectory"][::2]
    axes[1].plot([s["step"]*oracle["dt"] for s in states],[s["position"][1] for s in states],
                 color="#30363d",linestyle="--",linewidth=1.5,label="Buoyancy-only oracle")
    axes[1].axhline(97.2916666667,color="#75808b",linestyle=":",linewidth=1.1)
    axes[0].set(title="A  Source-model support versus immersion",xlabel="Centre-of-mass y (cells; down is positive)",ylabel="Upward buoyancy impulse per 1/60 s step")
    axes[1].set(title="B  Accepted Rapier + supplementary native",xlabel="Simulated time (seconds)",ylabel="Centre-of-mass y (cells; down is positive)",xlim=(0,30))
    for ax in axes:
        ax.grid(color="#d6dde3",alpha=.65,linewidth=.65)
        ax.legend(loc="best",fontsize=8,framealpha=.95)
    fig.suptitle("Equivalent solid geometry, different buoyancy quadrature",fontsize=15,fontweight="bold")
    fig.text(.5,-.035,"24×12 solid, mass 3.5, inertia 210. Frozen Current Water; donor 59913b22 native resistance retained. Research only.",
             ha="center",fontsize=9,color="#475569")
    names=[]
    for suffix in ("svg","png"):
        path=args.output/("cover-force-and-trajectories."+suffix)
        fig.savefig(path,dpi=160,bbox_inches="tight",metadata={"Creator":"RR002 research apparatus","Date":None} if suffix=="svg" else {})
        if suffix=="svg": path.write_text("\n".join(line.rstrip() for line in path.read_text().splitlines())+"\n")
        names.append(path)
    plt.close(fig)
    metadata={"schema":"rr002.hydro-scientific-figure.v1","raw_uncompressed_sha256":sha(raw),
        "plotter_sha256":sha(pathlib.Path(__file__).read_bytes()),"model_sha256":sha(pathlib.Path(model.__file__).read_bytes()),
        "matplotlib":matplotlib.__version__,"display_stride":2,"source_donor":model.DONOR,
        "artifacts":{p.name:sha(p.read_bytes()) for p in names}}
    (args.output/"figure-metadata.json").write_text(json.dumps(metadata,indent=2,sort_keys=True)+"\n")
    print(json.dumps(metadata))


if __name__=="__main__": main()

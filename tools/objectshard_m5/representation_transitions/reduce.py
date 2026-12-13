"""Independent exact-custody replay for comparison evidence v1.

No candidate implementation imports. This checks inventory and event causality,
not collision, physical acknowledgement, or overall PASS. Transformations are
refused until an independent transformation register is defined.
"""
import json, sys
from collections import Counter

STATUSES={"PASS","FAIL","DEGRADED","INCONCLUSIVE","NOT_RUN"}
REPS={"rigid","micro","debris","lattice","in_flight"}
FIELDS={"material","state_a","state_b","temperature","role","incarnation","birth","due","lineage_x","lineage_y"}

def require(condition, message):
    if not condition:
        raise ValueError(message)

def owner_key(owner):
    require(isinstance(owner,dict) and set(owner)=={"session","id","generation","representation"}, "bad owner")
    require(all(type(owner[k]) is int and owner[k]>0 for k in ("session","id","generation")), "invalid owner generation")
    require(owner["representation"] in REPS, "invalid representation")
    return tuple(owner[k] for k in ("session","id","generation","representation"))

def check_entry(entry,live):
    require(isinstance(entry,dict) and set(entry)=={"id","payload","owner"}, "bad inventory entry")
    require(isinstance(entry["id"],str) and bool(entry["id"]), "bad material identity")
    p=entry["payload"]
    require(isinstance(p,dict) and set(p)==FIELDS, "incomplete material tuple")
    require(p["role"] in {"structural","product","cargo","native"}, "bad role")
    require(all(type(v) is int for k,v in p.items() if k!="role"), "noninteger material tuple")
    require(0<p["material"]<=65535 and 0<=p["state_a"]<=65535 and 0<=p["state_b"]<=255, "payload range")
    require(-32768<=p["temperature"]<=32767 and p["incarnation"]>0 and p["birth"]>=0 and p["due"]>=0, "payload range")
    require(owner_key(entry["owner"]) in live, "non-live owner")
    return entry["id"]

def inventory(entries, live):
    out={}
    for entry in entries:
        key=check_entry(entry,live)
        require(key not in out, "duplicate material identity")
        out[key]=entry
    return out

def replay(record):
    require(record["schema"]=="cybersand.m5.evidence.v1", "schema")
    require(record["status"] in STATUSES, "invalid status")
    require(record["scope"] in {"reference","native_registry","actual_world","physical"}, "scope")
    require(record["status"]!="NOT_RUN", "no executed evidence")
    owners=set(); generation={}
    def open_owner(owner):
        key=owner_key(owner); stem=key[:2]
        require(not any(x[:2]==stem for x in owners), "live owner ID reuse")
        require(key[2]>generation.get(stem,0), "stale owner generation")
        generation[stem]=key[2];owners.add(key)
    for owner in record["initial_owners"]: open_owner(owner)
    current=inventory(record["initial"],owners)
    sequence=0
    ever=set(current)
    for event in record["events"]:
        require(event["seq"]==sequence+1,"noncanonical event sequence");sequence+=1
        kind=event["kind"]
        if kind=="owner_open":
            open_owner(event["owner"]);continue
        if kind=="owner_close":
            key=owner_key(event["owner"])
            require(key in owners and not any(owner_key(x["owner"])==key for x in current.values()),"retirement with inventory")
            owners.remove(key);continue
        # v1 intentionally qualifies only closed material-custody transitions.
        require(kind=="transfer","unqualified source, sink or transformation")
        before,after=event["before"],event["after"]
        key=check_entry(before,owners);next_key=check_entry(after,owners)
        require(key==next_key and current.get(key)==before, "stale or substituted source")
        require(before["payload"]==after["payload"] and before["owner"]!=after["owner"],"nonconservative transfer")
        require(isinstance(event.get("transaction"),str) and bool(event["transaction"]), "missing transaction")
        current[key]=after
    final=inventory(record["final"],owners)
    require(set(final)==ever and current==final,"final inventory mismatch")
    final_keys=[owner_key(x) for x in record["final_owners"]]
    require(len(final_keys)==len(set(final_keys)) and set(final_keys)==owners,"final owner roster mismatch")
    return {"case_id":record["case_id"],"scope":record["scope"],"ledger":"PASS",
            "reported_status":record["status"],"inventory":len(final),"events":sequence,
            "material_counts":dict(Counter(x["payload"]["material"] for x in final.values()))}

def self_test():
    import copy
    a={"session":1,"id":1,"generation":1,"representation":"rigid"}
    b={"session":1,"id":2,"generation":1,"representation":"micro"}
    p={"material":7,"state_a":1,"state_b":0,"temperature":200,"role":"structural",
       "incarnation":1,"birth":0,"due":1,"lineage_x":0,"lineage_y":0}
    x={"id":"a","payload":p,"owner":a};y={"id":"a","payload":p,"owner":b}
    r={"schema":"cybersand.m5.evidence.v1","case_id":"self-test","scope":"reference","status":"PASS",
       "initial_owners":[a],"initial":[x],"events":[{"seq":1,"kind":"owner_open","owner":b},
       {"seq":2,"kind":"transfer","transaction":"1","before":x,"after":y},
       {"seq":3,"kind":"owner_close","owner":a}],"final":[y],"final_owners":[b]}
    assert replay(r)["ledger"]=="PASS"
    negatives=[]
    for mutate in (
        lambda z:z["final"].append(copy.deepcopy(z["final"][0])),
        lambda z:z["final"].clear(),
        lambda z:z["final"][0].update(payload={**p,"state_b":9}),
        lambda z:z["events"][1].update(before={**x,"owner":b}),
        lambda z:z["events"][1].update(kind="transform"),
        lambda z:z["final_owners"].append(a),
        lambda z:z["events"][0].update(owner={**b,"generation":0}),
        lambda z:z.update(status="NOT_RUN"),
        lambda z:z["events"].insert(2,{"seq":3,"kind":"owner_close","owner":b}),
    ):
        z=copy.deepcopy(r);mutate(z);negatives.append(z)
    for z in negatives:
        try: replay(z)
        except ValueError: continue
        raise AssertionError("negative control accepted")
    print("reducer self-test: 1 positive, 9 negative controls")

if __name__=="__main__":
    if sys.argv[1:]==["--self-test"]:
        self_test()
    else:
        failed=False
        for path in sys.argv[1:]:
            with open(path,encoding="utf-8") as f:
                for line in f:
                    if not line.strip():continue
                    try: print(json.dumps(replay(json.loads(line)),sort_keys=True))
                    except (ValueError,KeyError,TypeError) as e:
                        failed=True;print(json.dumps({"ledger":"FAIL","path":path,"reason":str(e)}))
        if not sys.argv[1:]:raise SystemExit("provide JSONL evidence or --self-test")
        raise SystemExit(int(failed))

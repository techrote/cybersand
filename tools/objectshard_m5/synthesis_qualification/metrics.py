"""Measured duration summaries with explicit non-overlapping or nested scopes."""
import math
from canonical import require


def timing(values, scope):
    require(isinstance(values,list) and values and isinstance(scope,str) and scope,
            "Measured timing population and explicit scope required")
    require(all(type(v) in (int,float) and math.isfinite(v) and v>=0 for v in values),"Invalid measured microsecond duration")
    ordered=sorted(values)
    def percentile(p):return ordered[max(0,math.ceil(len(ordered)*p)-1)]/1000
    return {"samples":len(values),"p50_ms":percentile(.5),"p95_ms":percentile(.95),"p99_ms":percentile(.99),
            "worst_ms":max(values)/1000,"sum_ms":sum(values)/1000,"scope":scope}

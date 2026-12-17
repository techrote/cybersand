#!/usr/bin/env python3
"""Scratch-only witness for OBJECTSHARD-DENSE-CONTACT-RESEARCH-001.

Applies a read-only stderr dump of every chain-response quantization refusal
(and an optional sample of accepted ones) to a COPY of
native/src/object_shard_coordinator.cpp. Never run on the production checkout.
Usage: apply_scratch_witness.py <copy-root>
"""
import pathlib, sys
root = pathlib.Path(sys.argv[1])
p = root / "native/src/object_shard_coordinator.cpp"
s = p.read_text(encoding="utf-8")
anchor = "    using Quantization=native_contact::QuantizationOutcome;\n    switch(quantized.outcome) {"
assert s.count(anchor) == 1, "anchor"
dump = r'''    {
        // SCRATCH WITNESS (not production): chain response inputs/outputs.
        static unsigned dense_accepted_samples=0;
        const bool dense_refused=quantized.outcome!=native_contact::QuantizationOutcome::Accepted;
        if(dense_refused || (std::getenv("CYBERSAND_DENSE_ALL") && dense_accepted_samples++<4000)) {
            std::fprintf(stderr,"DENSE_CHAIN {\"tick\":%llu,\"outcome\":%u,\"owner\":%llu,\"compact\":%d,\"source\":[%d,%d],"
                "\"mass\":[%.17g,%.17g,%.17g,%.17g],\"body\":[%.17g,%.17g,%.17g],\"com\":[%.17g,%.17g],\"center\":[%.17g,%.17g],"
                "\"normal\":[%.17g,%.17g],\"axis\":[%g,%g],\"fraction\":%.17g,\"continuous_energy\":[%.17g,%.17g],\"active\":%u,"
                "\"quantized_energy\":[%.17g,%.17g,%.17g,%.17g,%.17g],\"nearest_energy\":[%.17g,%.17g,%.17g],\"candidates\":%u,\"chain\":[",
                (unsigned long long)world_->completed_tick_index(),unsigned(quantized.outcome),(unsigned long long)owner.after.shard.id,
                owner.compact_slot==UINT32_MAX?-1:int(owner.compact_slot),initial.x,initial.y,
                mass.mass,mass.com_x,mass.com_y,mass.inertia,before.vx,before.vy,before.angular_velocity,com.x,com.y,center.x,center.y,
                hit.normal.x,hit.normal.y,chain_axis.x,chain_axis.y,hit.fraction,response.energy_before,response.energy_after,
                response.active_constraints,quantized.energy.before,quantized.energy.after,quantized.energy.unrounded_after,
                quantized.energy.backend_rounding_bound,quantized.energy.numerical_bound,quantized.nearest_energy.before,
                quantized.nearest_energy.after,quantized.nearest_energy.unrounded_after,quantized.candidates);
            for(std::size_t i=0;i<selected_count;++i) {
                const auto& claim=protected_motion_claims_[selected[i]];
                std::fprintf(stderr,"%s{\"cell\":[%d,%d],\"q\":[%d,%d,%d],\"v\":[%.17g,%.17g],\"desired\":[%.17g,%.17g],\"lambda\":%.17g}",
                    i?",":"",claim.x,claim.y,int(claim.velocity_qx),int(claim.velocity_qy),int(claim.velocity_residual),
                    velocities[i].x,velocities[i].y,response.native_velocities[i].x,response.native_velocities[i].y,response.impulses[i]);
            }
            std::fprintf(stderr,"]}\n");
        }
    }
'''
s = s.replace(anchor, dump + anchor)
if "#include <cstdio>" not in s:
    s = "#include <cstdio>\n#include <cstdlib>\n" + s
p.write_text(s, encoding="utf-8")
print("scratch witness applied to", p)

"""PERF-ENGINE-001E candidate LC1: release resident chunks in descending address order.

Applies to native/src/world.cpp of accepted main 2e8d81dd9 (independent of the
other candidates).

World::~World() was defaulted, so chunks_ (an unordered_map of unique_ptr<Chunk>)
freed every chunk in hash-bucket order. Each chunk owns a 128 KiB cell vector
and, where reserved, a 32 KiB temperature vector (plus optional sidecars). On the
Windows heap, freeing tens of thousands of these interleaved blocks in
effectively random address order is superlinear: a 24576^2 World with
temperature took 9.5 s to destroy (16384^2: 1.7 s); Linux glibc is linear.

LC1 releases the chunks explicitly, highest Chunk address first, before the
members are destroyed. Destruction has no observable simulation effect: no
chunk destructor reads World state, no other member dereferences a Chunk
while being destroyed, and the remaining members are destroyed exactly as
before (chunks_ then only holds null pointers). Memory returned to the host is
the same.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world.cpp"
s = p.read_text()
old = "World::~World() = default;"
new = """World::~World() {
    // LC1: free chunk storage highest address first. Hash-bucket order makes
    // large Worlds superlinear to free on the Windows heap; the order has no
    // simulation effect (destruction only releases memory).
    std::vector<std::unique_ptr<Chunk>*> order;
    try {
        order.reserve(chunks_.size());
    } catch (...) {
        return;  // No scratch memory: fall back to the default member order.
    }
    for (auto& [coord, chunk] : chunks_) {
        (void)coord;
        order.push_back(&chunk);
    }
    std::sort(order.begin(), order.end(), [](const std::unique_ptr<Chunk>* a, const std::unique_ptr<Chunk>* b) {
        return std::greater<const Chunk*>()(a->get(), b->get());
    });
    for (auto* chunk : order) chunk->reset();
}"""
assert s.count(old) == 1
s = s.replace(old, new)
inc = "#include <algorithm>\n"
assert s.count(inc) == 1
if "#include <functional>\n" not in s:
    s = s.replace(inc, inc + "#include <functional>\n")
p.write_bytes(s.encode())
print("LC1 destroy order patched")

"""Construct an explicitly auxiliary native-only composition from a real merge."""
from pathlib import Path
import hashlib
import io
import json
import re
import subprocess
import tarfile

REPOSITORY = '/tmp/cybersand-mrc002/native-compat.git'
MERGED_TREE = 'be9714a20ed5349b47f44816d78f0fe715b38c61'
ROOT = Path('/tmp/cybersand-mrc002/native-compat-work')
ROOT.mkdir(parents=True, exist_ok=True)
original = subprocess.check_output(['git', '--git-dir=' + REPOSITORY, 'show', MERGED_TREE + ':native/src/world.cpp']).decode()
pattern = re.compile(r'^<<<<<<<[^\n]*\n(.*?)^=======\n(.*?)^>>>>>>>[^\n]*\n', re.M | re.S)
blocks = list(pattern.finditer(original))
assert len(blocks) == 7

begin_metadata = '''    // Preserve the material epoch witness before the native sleeping-summary
    // shortcut. The earliest-deadline summary may safely skip future deadlines;
    // the material certificate remains a narrower, independently checked proof.
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    stats.native_work.metadata_chunks += chunks_.size();
#endif
    refresh_resident_order();
    for (auto& [coord, chunk] : resident_order_) {
        const bool skip_sleeping_metadata = !transition && !chunk->active &&
            !chunk->changed_this_tick && (chunk->earliest_interaction_tick == 0 ||
                                         chunk->earliest_interaction_tick > tick_index_);
        if (!epoch_wrapped && chunk->changed_this_tick)
            chunk->epochs_may_be_nonzero = true;
        if (skip_sleeping_metadata) {
#if defined(CYBERSAND_VERIFY_ACTIVITY_SUMMARIES)
            for (const auto& block : chunk->activity_blocks)
                if (block.changed_this_tick || block.active ||
                    (block.next_interaction_tick != 0 && block.next_interaction_tick <= tick_index_))
                    std::terminate();
#endif
#if defined(CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE)
            if (chunk->resting_metadata_certified)
                for (const auto& block : chunk->activity_blocks)
                    if (block.active || block.changed_this_tick || block.next_interaction_tick != 0)
                        std::terminate();
#endif
            continue;
        }
        chunk->changed_this_tick = false;
        std::uint64_t earliest = 0;
'''

finish_prefix = blocks[5].group(1).rsplit('\n    for (auto& [coord, chunk] : chunks_) {', 1)[0] + '\n'
finish_metadata = finish_prefix + '''    refresh_resident_order();
    for (auto& [coord, chunk] : resident_order_) {
        if (!chunk->active) {
#if defined(CYBERSAND_VERIFY_ACTIVITY_SUMMARIES)
            for (const auto& block : chunk->activity_blocks)
                if (block.active) std::terminate();
#endif
#if defined(CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE)
            if (chunk->resting_metadata_certified && !chunk->changed_this_tick) {
                for (const auto& block : chunk->activity_blocks)
                    if (block.active || block.changed_this_tick || block.next_interaction_tick != 0)
                        std::terminate();
                if (chunk->quiet_ticks != config_.sleep_after_quiet_ticks) std::terminate();
            }
#endif
            chunk->quiet_ticks = config_.sleep_after_quiet_ticks;
'''

replacements = [
    blocks[0].group(1) + blocks[0].group(2),
    blocks[1].group(1) + blocks[1].group(2),
    blocks[2].group(1),  # Replaced below by one combined epoch phase.
    begin_metadata,
    blocks[4].group(1).split('    for (const auto& [coord, chunk] : chunks_) {')[0] + blocks[4].group(2),
    finish_metadata,
    blocks[6].group(1) + blocks[6].group(2),
]
text = original
for match, replacement in reversed(list(zip(blocks, replacements))):
    text = text[:match.start()] + replacement + text[match.end():]
assert not any(marker in text for marker in ('<<<<<<<', '=======', '>>>>>>>'))

epoch = '''    const bool epoch_wrapped = update_epoch_ == 0;
    if (epoch_wrapped) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        NativePhaseTimer epoch_timer(stats.native_work.epoch_clear_ns);
#endif
        struct EpochCounts {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
            std::uint64_t cleared = 0, cells = 0, skipped = 0;
#endif
        };
        const auto clear_epochs = +[](Chunk* chunk, EpochCounts* counts) noexcept {
            if (chunk->epochs_may_be_nonzero || chunk->changed_this_tick) {
                for (auto& cell : chunk->cells) cell.set_epoch(0);
                chunk->epochs_may_be_nonzero = false;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                ++counts->cleared;
                counts->cells += chunk->cells.size();
#endif
            }
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
            else ++counts->skipped;
#else
            (void)counts;
#endif
#if defined(CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE)
            for (const auto& cell : chunk->cells)
                if (cell.epoch_value() != 0U) std::terminate();
#endif
        };
        const auto in_directory = [this](ChunkCoord coord) noexcept {
            const auto dx = static_cast<std::uint64_t>(coord.x) - static_cast<std::uint64_t>(chunk_directory_x_);
            const auto dy = static_cast<std::uint64_t>(coord.y) - static_cast<std::uint64_t>(chunk_directory_y_);
            return dx < static_cast<std::uint64_t>(chunk_directory_width_) &&
                   dy < static_cast<std::uint64_t>(chunk_directory_height_);
        };
        constexpr std::size_t epoch_clear_tasks = 16U;
        constexpr std::size_t minimum_parallel_directory = 4U * epoch_clear_tasks;
        EpochCounts task_counts[epoch_clear_tasks]{};
        EpochCounts owner_counts{};
        const auto directory_size = chunk_directory_.size();
        if (parallel_ != nullptr && parallel_->pool != nullptr && directory_size >= minimum_parallel_directory) {
            // Each directory entry names one distinct chunk. Epoch-phase tasks
            // exclusively own their chunks and join before metadata or rules.
            struct EpochContext {
                Chunk* const* directory;
                std::size_t size, tasks;
                void (*clear)(Chunk*, EpochCounts*) noexcept;
                EpochCounts* counts;
            } context{chunk_directory_.data(), directory_size, epoch_clear_tasks, clear_epochs, task_counts};
            const auto clear_slice = +[](void* raw, std::size_t task) noexcept {
                const auto& c = *static_cast<EpochContext*>(raw);
                const auto first = c.size * task / c.tasks, last = c.size * (task + 1U) / c.tasks;
                for (auto i = first; i < last; ++i)
                    if (c.directory[i] != nullptr) c.clear(c.directory[i], &c.counts[task]);
            };
            parallel_->pool->dispatch(context.tasks, &context, clear_slice);
            for (auto& [coord, chunk] : chunks_)
                if (!in_directory(coord)) clear_epochs(chunk.get(), &owner_counts);
#if defined(CYBERSAND_EPOCH_CLEAR_VERIFY)
            std::size_t in_window = 0, listed = 0;
            for (const auto* entry : chunk_directory_) listed += entry != nullptr ? 1U : 0U;
            for (const auto& [coord, chunk] : chunks_) {
                if (in_directory(coord)) {
                    ++in_window;
                    if (find_chunk(coord) != chunk.get()) std::terminate();
                }
                for (const auto& cell : chunk->cells)
                    if (cell.epoch_value() != 0U) std::terminate();
            }
            if (in_window != listed) std::terminate();
#endif
        } else {
            for (auto& [coord, chunk] : chunks_) {
                (void)coord;
                clear_epochs(chunk.get(), &owner_counts);
            }
        }
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        for (const auto& counts : task_counts) {
            owner_counts.cleared += counts.cleared;
            owner_counts.cells += counts.cells;
            owner_counts.skipped += counts.skipped;
        }
        stats.native_work.epoch_clear_chunks += owner_counts.cleared;
        stats.native_work.epoch_clear_cells += owner_counts.cells;
        stats.native_work.epoch_skip_chunks += owner_counts.skipped;
#endif
        update_epoch_ = 1;
    }
'''
start = text.index('    const bool epoch_wrapped = update_epoch_ == 0;', text.index('void World::begin_tick'))
end = text.index('    stats.tick = tick_index_;', start)
text = text[:start] + epoch + text[end:]
text = text.replace('harvests the existing serialized mutation witness; workers never write\n    // this shared header.',
                    'harvests the existing serialized mutation witness. Active-rule workers\n    // never write this shared header; the joined epoch phase owns distinct chunks.')

archive = subprocess.check_output(['git', '--git-dir=' + REPOSITORY, 'archive', MERGED_TREE, 'native'])
with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
    bundle.extractall(ROOT, filter='data')
target = ROOT / 'native/src/world.cpp'
target.write_text(text)
manifest = {
    'schema': 'cybersand.material-convergence.native-compatibility-source.v1',
    'material_source': '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b',
    'native_source': '20f7486413eae49c62dc81b59a6f006b1daac6d9',
    'merge_base': '7b991938a2b66e3d82e062873eac654eada02282',
    'unresolved_whole_merge_tree': MERGED_TREE,
    'scope': 'Auxiliary native-only composition; no production or application selection.',
    'resolved_native_conflict_blocks': 7,
    'files': {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
              for p in sorted((ROOT/'native').rglob('*')) if p.is_file()},
}
receipt = Path(__file__).parent / 'combined-source.json'
receipt.write_text(json.dumps(manifest, indent=2) + '\n')
print(json.dumps({'root': str(ROOT), 'files': len(manifest['files']), 'world_cpp_sha256': manifest['files']['native/src/world.cpp']}))

// Owner-thread publication. Read only the resolved CPU image: overlapping or
// padded source patches have already been applied in order. Each record is one
// destination pixel offset and 32 or 128 bytes of source pixels. Equal records
// may be omitted only against the actual recycled texture's retained image.
// A four-byte count of zero is a valid empty update. An empty array refuses
// the fast path, leaving both GPU histories untouched for the tile publisher.
PackedByteArray CyberNativeCellWorld::material_span_pack(
        const PackedByteArray& pixels, const PackedByteArray& retained,
        const PackedInt32Array& rectangles, std::int32_t width, std::int32_t channels) {
    // With no retained image we transfer all spans inside the union. Pack
    // longer runs there to reduce the number of scatter addresses.
    const std::size_t bytes = retained.is_empty() ? 128 : 32;
    const std::size_t record = bytes + 4;
    constexpr std::size_t capacity = 4 * 1024 * 1024;
    if ((channels != 2 && channels != 4) || width < 1 || width > 16384 || width % 64 != 0
            || pixels.is_empty() || pixels.size() % (width * channels) != 0
            || pixels.size() / (width * channels) > 16384 || rectangles.size() % 6 != 0
            || (!retained.is_empty() && retained.size() != pixels.size())) return {};
    const auto height = pixels.size() / (width * channels);
    const auto stride = static_cast<std::size_t>(width) * channels / bytes;
    const auto length = static_cast<std::size_t>(pixels.size()) / bytes;
    const auto* data = pixels.ptr();
    const auto* old = retained.is_empty() ? nullptr : retained.ptr();

    // Bound work to the union, including the preceding missed publication.
    // Marking spans first prevents write/write races on overlapping rectangles.
    PackedInt64Array marked;
    if (marked.resize(static_cast<std::int64_t>((length + 63) / 64)) != OK) return {};
    marked.fill(0);
    auto* words = reinterpret_cast<std::uint64_t*>(marked.ptrw());
    const auto* patches = rectangles.ptr();
    for (std::int64_t i = 0; i < rectangles.size(); i += 6) {
        const auto x = patches[i], y = patches[i+1], w = patches[i+2], h = patches[i+3];
        if (x < 0 || y < 0 || w < 1 || h < 1 || w > width - x || h > height - y) return {};
        const auto first = static_cast<std::size_t>(x * channels) / bytes;
        const auto last = (static_cast<std::size_t>((x+w) * channels)-1) / bytes;
        for (auto row = y; row < y+h; ++row) {
            const auto left = row * stride + first, right = row * stride + last;
            const auto head = ~std::uint64_t{0} << (left % 64);
            const auto tail = ~std::uint64_t{0} >> (63 - right % 64);
            if (left / 64 == right / 64) {
                words[left / 64] |= head & tail;
            } else {
                words[left / 64] |= head;
                for (auto k = left / 64 + 1; k < right / 64; ++k) words[k] = ~std::uint64_t{0};
                words[right / 64] |= tail;
            }
        }
    }
    std::size_t count = 0;
    for (std::size_t i = 0; i < (length + 63) / 64; ++i) {
        auto mask = words[i];
        if (old != nullptr) {
            for (auto bits = mask; bits; bits &= bits - 1) {
                const auto bit = std::countr_zero(bits);
                const auto offset = (i * 64 + bit) * bytes;
                if (std::memcmp(data + offset, old + offset, 32) == 0)
                    mask &= ~(std::uint64_t{1} << bit);
            }
            words[i] = mask;
        }
        count += std::popcount(mask);
        if (count > (capacity - 4) / record) return {};
    }
    PackedByteArray result;
    if (result.resize(static_cast<std::int64_t>(4 + count * record)) != OK) return {};
    auto* out = result.ptrw();
    const auto n = static_cast<std::uint32_t>(count);
    std::memcpy(out, &n, 4);
    out += 4;
    for (std::size_t i = 0; i < (length + 63) / 64; ++i) {
        for (auto bits = words[i]; bits; bits &= bits - 1) {
            const auto offset = (i * 64 + std::countr_zero(bits)) * bytes;
            const auto pixel = static_cast<std::uint32_t>(offset / channels);
            std::memcpy(out, &pixel, 4);
            if (old) std::memcpy(out + 4, data + offset, 32);
            else std::memcpy(out + 4, data + offset, 128);
            out += record;
        }
    }
    return result;
}

// Small RGBA8 Workbench Worlds already keep the old CPU bytes for exact
// presentation tests. Fork them once, then copy each row directly to its
// final location. Never expose or mutate the retained previous publication.
PackedByteArray CyberNativeCellWorld::material_patch_pixels(
        const PackedByteArray& before, const PackedByteArray& payload,
        const PackedInt32Array& rectangles, std::int32_t width) {
    if (width < 1 || width > 16384 || before.is_empty() || before.size() >= 4 * 1024 * 1024
            || before.size() % (width * 4) != 0 || rectangles.is_empty()
            || rectangles.size() % 6 != 0 || payload.is_empty()) return {};
    const auto height = before.size() / (width * 4);
    const auto* meta = rectangles.ptr();
    auto result = before;
    auto* staged = result.ptrw();
    if (!staged) return {};
    const auto* changes = payload.ptr();
    for (std::int64_t i = 0; i < rectangles.size(); i += 6) {
        const auto x = meta[i], y = meta[i+1], w = meta[i+2], h = meta[i+3];
        const auto offset = meta[i+4], stride = meta[i+5];
        if (x < 0 || y < 0 || w < 1 || h < 1 || w > width - x || h > height - y
                || offset < 0 || stride < 4 * w
                || offset + static_cast<std::int64_t>(h-1) * stride + 4 * w > payload.size()) return {};
        for (std::int64_t row = 0; row < h; ++row) {
            std::memcpy(staged + ((row+y) * width + x) * 4, changes + offset + row * stride,
                        static_cast<std::size_t>(w) * 4);
        }
    }
    return result;
}

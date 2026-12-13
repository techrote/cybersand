#include <array>
#include <cstdint>
#include <cstdio>
#include CYBERSAND_ABSORPTION_HEADER
int main() {
 std::array<std::uint8_t, 65536> bytes{};
 for (std::uint32_t value=0; value<65536U; ++value) bytes[value]=cybersand::absorption_visual(static_cast<std::uint16_t>(value));
 return std::fwrite(bytes.data(),1,bytes.size(),stdout)==bytes.size() ? 0 : 1;
}

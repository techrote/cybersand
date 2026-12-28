class_name CyberMaterialAppearanceLut
extends RefCounted

# Presentation-only palette atlas. Rows are stable serialized material IDs;
# columns are deterministic appearance variants selected from world coordinates.
# Building this once at startup keeps visual noise out of authoritative Cell
# state and gives later appearance tooling a resource boundary to replace.
# By path, so tools that stage this script alone need one more file and no class list.
const MaterialFinish = preload("res://scripts/material_finish.gd")
const ATLAS_WIDTH: int = 64
const ATLAS_HEIGHT: int = 512
const PROGRAM_WIDTH: int = 4
const PROGRAM_HEIGHT: int = 512
const MATERIAL_COUNT: int = 329

# Texel 3 alpha stores one integer presentation-only flair class. The shader
# uses it to select a bounded, texture-free procedural finish; zero remains the
# neutral path. This consumes the program channel that was explicitly reserved
# in the m6 contract and does not enlarge the four-texel row.
const FLAIR_NONE: int = 0
const FLAIR_MASONRY: int = 1
const FLAIR_COBBLE: int = 2
const FLAIR_PLASTER: int = 3
const FLAIR_TIMBER: int = 4
const FLAIR_THATCH: int = 5
const FLAIR_ROOF_TILE: int = 6
const FLAIR_SLATE: int = 7
const FLAIR_HAMMERED_METAL: int = 8
const FLAIR_STAINED_GLASS: int = 9
const FLAIR_EARTH: int = 10
const FLAIR_CONCRETE: int = 11
const FLAIR_ASPHALT: int = 12
const FLAIR_OIL: int = 13
const FLAIR_METAL_PLATE: int = 14
const FLAIR_PAINTED_METAL: int = 15
const FLAIR_CORRUGATED: int = 16
const FLAIR_RUSTED_METAL: int = 17
const FLAIR_GRATING: int = 18
const FLAIR_CHAINLINK: int = 19
const FLAIR_PIPE: int = 20
const FLAIR_CERAMIC: int = 21
const FLAIR_GLASS: int = 22
const FLAIR_RUBBER: int = 23
const FLAIR_CABLES: int = 24
const FLAIR_INSULATION: int = 25
const FLAIR_HAZARD: int = 26
const FLAIR_NEON: int = 27
const FLAIR_LED: int = 28
const FLAIR_WATER: int = 29
const FLAIR_FLAME: int = 30
const FLAIR_MOLTEN: int = 31
const FLAIR_SPARK: int = 32
const FLAIR_POWDER: int = 33
const FLAIR_SMOKE: int = 34
const FLAIR_STEAM: int = 35
const FLAIR_FOAM: int = 36
const FLAIR_ORGANIC: int = 37
const FLAIR_ICE: int = 38
const FLAIR_REACTIVE_LIQUID: int = 39
const FLAIR_MERCURY: int = 40
const FLAIR_CHARGED_METAL: int = 41
const FLAIR_CLONER: int = 42
const FLAIR_PASTE: int = 43
const FLAIR_SLUSH: int = 44
const FLAIR_WET_SURFACE: int = 45
# Second fidelity pass (MAT-002): the building catalogue shares one class
# whose shader branch is selected by material ID; Plant, Fungus, Mite and
# Rocket gain dedicated living/firework finishes.
const FLAIR_BUILDING: int = 46
const FLAIR_PLANT: int = 47
const FLAIR_FUNGUS: int = 48
const FLAIR_MITE: int = 49
const FLAIR_ROCKET: int = 50
const FLAIR_CLASS_COUNT: int = 50

# Canonical RGBA8 colours mirror native/include/cybersand/material.hpp. Keeping
# every possible byte-sized material row allocated means unknown IDs remain
# visibly invalid instead of silently aliasing a valid material.
const BASE_RGBA8: Array[int] = [
	0x080B12FF, # 0 empty
	0x525B6AFF, # 1 wall
	0xDEAE4CFF, # 2 sand
	0x2F7FD2FF, # 3 water
	0x7A828FD2, # 4 smoke
	0xB975ABFF, # 5 cloner
	0xF6722AFF, # 6 fire
	0x744E30FF, # 7 wood
	0xF14E1FFF, # 8 lava
	0x96DAEFFF, # 9 ice
	0xFF00FFFF, # 10 invalid/reserved
	0x47A64FFF, # 11 plant
	0xC8E430FF, # 12 acid
	0x7E7E84FF, # 13 stone
	0xDAC6EEFF, # 14 dust
	0xCF4CDDFF, # 15 mite
	0x4B4348FF, # 16 oil
	0xF4DCD7FF, # 17 rocket
	0xC06AB1FF, # 18 fungus
	0xE790BFFF, # 19 seed
	0x9B8256FF, # 20 paste
	0x73BACFFF, # 21 slush
	0xE6EEF2D8, # 22 steam (whiter vapour, 2026-10-18 pass 2)
	0xECE8DAFF, # 23 salt
	0x5CA6C2FF, # 24 brine
	0xE2DFC0FF, # 25 sodium
	0x453D39FF, # 26 gunpowder
	0x2B292DFF, # 27 coal
	0x97A1ABFF, # 28 metal
	0xA64A2AFF, # 29 rust
	0x8F8F84FF, # 30 wet cement
	0x696C70FF, # 31 concrete
	0x2B6A22FF, # 32 toxic sludge (deeper green, 2026-10-18 pass 2)
	0xB8C0CBFF, # 33 mercury
	0xFFE85BFF, # 34 spark
	0x80CDDCD2, # 35 glass
	0xFF9240FF, # 36 molten glass
	0xE8F3E1DC, # 37 foam
	0xC5BFAFFF, # 38 limestone block
	0xC79C62FF, # 39 sandstone block
	0x777782FF, # 40 granite block
	0x77746CFF, # 41 cobblestone
	0x65705AFF, # 42 mossy cobblestone
	0xA3503BFF, # 43 red brick
	0xD2CDB9FF, # 44 lime plaster
	0xBA9B72FF, # 45 wattle and daub
	0x6F4528FF, # 46 oak timber
	0xB49349FF, # 47 thatch
	0xB95B3CFF, # 48 terracotta tile
	0x465363FF, # 49 slate
	0x323A40FF, # 50 wrought iron
	0x69737DFF, # 51 lead sheet
	0xA27138FF, # 52 bronze
	0xB86C40FF, # 53 copper
	0x4F8C79FF, # 54 verdigris copper
	0x477FA8D8, # 55 stained glass
	0x7C5B3BFF, # 56 packed earth
	0x743F36FF, # 57 industrial brick
	0x777B80FF, # 58 reinforced concrete
	0x292D32FF, # 59 asphalt
	0x151C24FF, # 60 wet asphalt
	0x414A4EFF, # 61 wet cobblestone
	0x7E8D99FF, # 62 steel plate
	0x316477FF, # 63 painted steel
	0x6D7D86FF, # 64 corrugated steel
	0x7C3F2BFF, # 65 rusted steel
	0x4A555DFF, # 66 steel grating
	0x65747BD0, # 67 chainlink
	0x667781FF, # 68 steel pipe
	0xA55C36FF, # 69 copper pipe
	0xC8D2CBFF, # 70 ceramic tile
	0x6BC4B5B8, # 71 chemical glass
	0x253C4CC0, # 72 dark glass
	0x242529FF, # 73 rubber
	0x3C3544FF, # 74 cable bundle
	0xD6C55CFF, # 75 insulation
	0xE3B62FFF, # 76 hazard stripe
	0x37F3E4FF, # 77 neon cyan
	0xFF3DB8FF, # 78 neon magenta
	0xFFB52EFF, # 79 neon amber
	0xECF8FFFF, # 80 LED white
	0xC4985CFF, # 81 pine planks
	0xD6CEBEFF, # 82 birch log
	0x5C402CFF, # 83 rough oak log
	0x4E3221FF, # 84 walnut panel
	0x7C3624FF, # 85 mahogany panel
	0xB6A656FF, # 86 bamboo
	0xBE9866FF, # 87 plywood
	0x968F83FF, # 88 driftwood
	0x985638FF, # 89 cedar shingles
	0x262121FF, # 90 charred timber
	0xA2724AFF, # 91 cork
	0xB48C54FF, # 92 wicker
	0xB28C5EFF, # 93 cardboard
	0xE4DAC0EC, # 94 paper screen
	0x1A181BFF, # 95 tar block
	0xC4E2ECB0, # 96 acrylic sheet
	0x466834FF, # 97 moss wall
	0xE2DFD8FF, # 98 marble
	0xEAE7DCFF, # 99 chalk block
	0x36383DFF, # 100 basalt columns
	0x181320FF, # 101 obsidian
	0xB27C54FF, # 102 adobe brick
	0x9E6A50FF, # 103 raw clay
	0xC89862FF, # 104 firebrick
	0xE8F0F8FF, # 105 packed snow
	0xDEC4BEFF, # 106 rock salt block
	0xDEDCD4FF, # 107 gypsum board
	0xECEADEFF, # 108 quicklime block
	0xAC724AFF, # 109 rammed earth
	0xAA9264FF, # 110 sandbag
	0xC8C4BAFF, # 111 terrazzo
	0x7A7870FF, # 112 gabion
	0x98A2A8FF, # 113 galvanised zinc sheet
	0xB8C0C8FF, # 114 aluminium panel
	0xC6C8CAFF, # 115 magnesium plate
	0x7C4A3EFF, # 116 thermite brick
	0x5A5E64FF, # 117 bare iron plate
	0xDEB23EFF, # 118 gold leaf
	0xC4A048FF, # 119 brass panel
	0x9CD2DCCC, # 120 glass block
	0xCEE2E8D6, # 121 frosted glass
	0xE2ECF4E0, # 122 quartz crystal
	0x98E85ED2, # 123 uranium glass
	0xECD49EC4, # 124 sugar glass
	0xEEE2B8FF, # 125 wax block
	0xE2CE3AFF, # 126 sulfur block
	0xB0DCACFF, # 127 phosphor panel
	0x3E7AB4FF, # 128 polymer panel
	0x1A2E5EFF, # 129 solar panel
	0x222429FF, # 130 carbon fibre
	0x1A1A1DFF, # 131 heat-shield tile
	0xF0CC75AF, # 132 fuel-gas
	0xBA7AB7BE, # 133 flammable-vapour
	0x8F9191FF, # 134 ash
	0xD38A34F2, # 135 resin
	0xAB6927EB, # 136 cured-resin
	0xB5E4E9CD, # 137 aerogel
	0xA6AFBAFF, # 138 conductive-granules
	0xE0C669FF, # 139 nano-feed
	0x4F5D64FF, # 140 nano-waste
	0xB0EBABFF, # 141 nano-seed
	0x44B397F0, # 142 morph-gel
	0x57C89CFF, # 143 branchite
	0x5ACDD7F0, # 144 repair-gel
	0x67B1BBFF, # 145 scar-tissue
	0x567CA8FF, # 146 synaptech
	0xEFB44EFF, # 147 pulse-cell
	0xB15678FF, # 148 inhibitor-cell
	0x857A9DF5, # 149 grey-goo
	0x45AD64FF, # 150 branch-vine
	0x2BB5A8FF, # 151 tide-kelp
	0x94BA52FF, # 152 shore-creeper
	0xCF5EA2FF, # 153 bloom-climber
	0x70E1DEFF, # 154 lumen-coral
	0xBA8FDAFF, # 155 mycelium
	0xEEB9E4FF, # 156 living-spore
	0xDDB844FF, # 157 nibblebyte
	0xFF9DD0FF, # 158 bloomboing
	0xF0B44EFF, # 159 lanternsnail
	0x9983F2FF, # 160 coilviper
	0x70CBE1EE, # 161 crystal-solution
	0xD1B16FFF, # 162 wick-fibre
	0xB2E4D3EB, # 163 reactive-foam
	0xF0AA5FFF, # 164 edge-weaver
	0x866FBDFF, # 165 memory-mesh
	0x459067FF, # 166 nutrient-vein
	0x519946FF, # 167 broad-oak
	0x70AD67FF, # 168 spire-tree
	0x3F8E9CFF, # 169 blue-conifer
	0xA08655FF, # 170 drywood-tree
	0x42955EFF, # 171 mangrove-tree
	0x66D9ABFF, # 172 lattice-tree
	0x84BB41FF, # 173 meadow-grass
	0xA9B95DFF, # 174 marsh-reed
	0x6F9847FF, # 175 bramble-shrub
	0x5EB059FF, # 176 climbing-vine
	0x63A247FF, # 177 carpet-moss
	0x32AFA0FF, # 178 giant-kelp
	0x64C078FF, # 179 floating-fern
	0xC4A2D9FF, # 180 myco-network
	0xD37CABFF, # 181 tower-fungus
	0xF08F78FF, # 182 fan-coral
	0x7ED3F3FF, # 183 prism-flora
	0x66F0C0FF, # 184 weave-flora
	0xF5C25DFF, # 185 lantern-bloom
	0x529468FF, # 186 giant-redwood
	0x6DA147FF, # 187 banyan-tree
	0x83BE6AFF, # 188 weeping-willow
	0x9BB04DFF, # 189 umbrella-acacia
	0x48A46DFF, # 190 fern-bracken
	0xA0BB59FF, # 191 bamboo-reed
	0x7DCA9CFF, # 192 water-lily
	0x51B987FF, # 193 hanging-epiphyte
	0xE1A165FF, # 194 shelf-fungus
	0xD5BEDEFF, # 195 puffball-colony
	0xEB84A4FF, # 196 spiral-coral
	0x72EBD1FF, # 197 living-lattice
	0xC4AA78FF, # 198 slow-match
	0xD65C46FF, # 199 quick-match
	0xCECAD6FF, # 200 swell-board
	0x3A3842FF, # 201 fire-char
	0x543A2CFF, # 202 peat-block
	0x78A0C4FF, # 203 smother-sand
	0x705458FF, # 204 hearthstone
	0x5C7894FF, # 205 chill-stone
	0xACB2A0FF, # 206 fusible-plate
	0xD6C4A0FF, # 207 fusible-beads
	0x968864FF, # 208 powder-sieve
	0x78968EFF, # 209 gas-vent
	0x408074FF, # 210 glazed-lining
	0xE8ECF0FF, # 211 soda-ash
	0x96CEBEFF, # 212 shatter-panel
	0xAADED0FF, # 213 cullet
	0x483228FF, # 214 rich-loam
	0xA08A70FF, # 215 spent-loam
	0x96A054FF, # 216 thirst-moss
	0x963C3EFF, # 217 ember-bloom
	0x7EBCB0FF, # 218 rust-lichen
	0xE8D696FF, # 219 silkling
	0xE2E6EEFF, # 220 silk
	0x60B080FF, # 221 desalt-reed
	0x7060A0FF, # 222 delay-cell
	0x606EB2FF, # 223 pair-cell
	0x467AA0FF, # 224 moist-cell
	0xA85C52FF, # 225 thermo-cell
	0x9E8E58FF, # 226 load-cell
	0xBA8254FF, # 227 glow-plug
	0x607480FF, # 228 shutter-cell
	0x92A2AAFF, # 229 shutter-slat
	0xBE9A52FF, # 230 auger-head
	0x5C6068FF, # 231 signal-lamp
	0x62567AFF, # 232 charge-bank
	0xB09680FF, # 233 swell-clay
	0x80685CFF, # 234 swollen-clay
	0xB4C2CEFF, # 235 alloy-filings
	0x86773EFF, # 236 trellis-bud
	0x524974FF, # 237 latch-relay
	0xD3C9AAFF, # 238 lime-mortar
	0xAC5941FF, # 239 kiln-brick
	0x80BFD2CE, # 240 tempered-pane
	0x4E908EFF, # 241 quench-tile
	0x945952FF, # 242 felt-board
	0xB36F30FF, # 243 pitch-pine
	0x9C4331FF, # 244 fire-door
	0xF2E4CDFF, # 245 salt-plaster
	0x739344FF, # 246 dock-moss
	0x53978BFF, # 247 salt-vine
	0x95AB56FF, # 248 ash-fern
	0xE99A45FF, # 249 lantern-cap
	0xC38C42FF, # 250 spark-fuse
	0x45789BFF, # 251 float-switch
	0x675484FF, # 252 smoke-eye
	0xB9A28DFF, # 253 trip-bolt
	0xD3BA8BFF, # 254 hydraulic-lime
	0xC79762FF, # 255 sand-cast
	0xA2AB9BFF, # 256 boiler-scale
	0xEAB99CFF, # 257 ceramic-fibre
	0x775457FF, # 258 bitumen-roll
	0xD8AB43FF, # 259 straw-bale
	0xAAD2DEFF, # 260 frost-block
	0xE6CD92FF, # 261 cast-wax
	0xB9B2A6FF, # 262 foam-concrete
	0xBE7355FF, # 263 tempering-clay
	0x956450FF, # 264 oilcloth
	0xA19F85FF, # 265 sea-cement
	0x698F83FF, # 266 slag-glass
	0xD48356FF, # 267 copper-laminate
	0x729097FF, # 268 bloom-steel
	0xBAA1A2FF, # 269 shock-grout
	0x9185B4FF, # 270 smoke-baffle
	0x80C8CFFF, # 271 steam-trap
	0xBAA6A0FF, # 272 salt-screen
	0x539D94FF, # 273 cullet-chute
	0x778BAEFF, # 274 filings-grate
	0xD2994AFF, # 275 oil-wick
	0xB56238FF, # 276 ember-screen
	0x787166FF, # 277 soot-bed
	0x9DAD49FF, # 278 reed-knot
	0x80BAB1FF, # 279 salt-fan
	0x5E9E58FF, # 280 brick-ivy
	0xD5AB4BFF, # 281 cinder-cup
	0xB56E49FF, # 282 rust-root
	0xB0D8B2FF, # 283 silk-pod
	0x94BB71FF, # 284 salt-bladder
	0x84893EFF, # 285 ash-mat
	0xEAB14DFF, # 286 oil-float
	0x72C6D1FF, # 287 brine-probe
	0x9BAADBFF, # 288 frost-stat
	0xDB9171FF, # 289 steam-bell
	0x93CF9FFF, # 290 glass-counter
	0xD7A662FF, # 291 ore-pickup
	0x9BBB4EFF, # 292 root-tap
	0xCD6152FF, # 293 flue-stat
	0x36AEA3FF, # 294 diode-plate
	0xB689DBFF, # 295 fork-relay
	0x45B9B2FF, # 296 coincidence-gate
	0xBA85CBFF, # 297 odd-gate
	0xD18263FF, # 298 seal-relay
	0x87A9D7FF, # 299 tick-relay
	0x828DD1FF, # 300 drop-glass
	0x65B193FF, # 301 flood-patch
	0xBB714CFF, # 302 fireclay
	0x9A5742FF, # 303 kiln-shelf
	0xA47F61FF, # 304 char-board
	0x6383A8FF, # 305 drench-pad
	0xCDC292FF, # 306 drain-cord
	0xC4B89AFF, # 307 slip-grout
	0x96A8ADFF, # 308 stitch-plate
	0x827D75FF, # 309 ash-cement
	0x75B6C3FF, # 310 blast-laminate
	0x85888AFF, # 311 mesh-concrete
	0xCC925EFF, # 312 ablative-tile
	0x537D79FF, # 313 brine-seal
	0xD09233FF, # 314 jacket-cable
	0xBCD4D0FF, # 315 retained-glass
	0xA65742FF, # 316 bare-mesh
	0xEC864BFF, # 317 cable-core
	0x68463EFF, # 318 lava-crust
	0x5C707CFF, # 319 cladding-panel
	0xC4A05CFF, # 320 cladding-core
	0x8E7464FF, # 321 ladle-lining
	0x588E88FF, # 322 enamel-steel
	0x96A8B0FF, # 323 condenser-fin
	0xAA9E84FF, # 324 lagged-pipe
	0x465462FF, # 325 powered-louvre
	0x96BEC4FF, # 326 shade-glass
	0x546862FF, # 327 sentry-plate
	0xDE4834FF, # 328 sentry-tripped
]

# Fractional value range around each canonical colour. These are appearance
# parameters only: changing them cannot affect simulation, replay or sleeping.
const VALUE_VARIATION: Array[float] = [
	0.00, 0.025, 0.055, 0.045, 0.060, 0.025, 0.140, 0.055,
	0.100, 0.045, 0.00, 0.070, 0.080, 0.045, 0.075, 0.090,
	0.050, 0.040, 0.080, 0.065, 0.060, 0.060, 0.075, 0.035,
	0.050, 0.045, 0.060, 0.080, 0.045, 0.060, 0.035, 0.025,
	0.040, 0.060, 0.160, 0.035, 0.120, 0.055,
	0.090, 0.110, 0.120, 0.140, 0.160, 0.110, 0.080, 0.120,
	0.140, 0.130, 0.120, 0.110, 0.140, 0.080, 0.130, 0.120,
	0.140, 0.100, 0.160, 0.130, 0.120, 0.100, 0.120, 0.150,
	0.090, 0.100, 0.120, 0.150, 0.180, 0.100, 0.110, 0.130,
	0.070, 0.080, 0.080, 0.090, 0.130, 0.150, 0.050, 0.035,
	0.035, 0.040, 0.025,
	# 81+ building materials
	0.110, 0.090, 0.140, 0.110, 0.110, 0.100, 0.090, 0.120,
	0.130, 0.120, 0.140, 0.120, 0.080, 0.050, 0.080, 0.040,
	0.150, 0.060, 0.050, 0.120, 0.080, 0.110, 0.080, 0.100,
	0.040, 0.080, 0.035, 0.050, 0.120, 0.100, 0.050, 0.150,
	0.080, 0.050, 0.060, 0.120, 0.090, 0.080, 0.070, 0.040,
	0.040, 0.060, 0.040, 0.050, 0.040, 0.090, 0.040, 0.050,
	0.040, 0.050, 0.060,
	# Renaissance: restrained per-cell variation.
	0.065, 0.065, 0.10, 0.065, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.065, 0.10, 0.065, 0.10, 0.10, 0.10, 0.10, 0.065, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10, 0.10,
	# Laboratory: readable wet fibres, cure fronts, memory and nutrient packets.
	0.045, 0.085, 0.055, 0.040, 0.035, 0.060,
	0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06,
	0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06,
	# Expansion: quiet bases so live and spent states carry the contrast.
	0.050, 0.050, 0.050, 0.050, 0.050, 0.090, 0.050, 0.050, 0.050, 0.090, 0.050, 0.050, 0.050, 0.090, 0.050, 0.090, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.050, 0.090, 0.050,
	0.110, 0.055, 0.050,
	0.064, 0.084, 0.025, 0.056, 0.078, 0.075, 0.043, 0.073,
	0.089, 0.077, 0.098, 0.047, 0.057, 0.051, 0.063, 0.058,
	0.055, 0.077, 0.048, 0.078, 0.075, 0.091, 0.052, 0.049,
	0.073, 0.063, 0.062, 0.065, 0.046, 0.032, 0.043, 0.061,
	0.052, 0.046, 0.061, 0.053, 0.048, 0.058, 0.072, 0.078,
	0.084, 0.073, 0.099, 0.063, 0.082, 0.089, 0.074, 0.088,
	0.043, 0.048, 0.044, 0.058, 0.051, 0.038, 0.062, 0.055,
	0.047, 0.052, 0.041, 0.055, 0.050, 0.042, 0.026, 0.064,
	0.085, 0.064, 0.12, 0.061, 0.073, 0.067, 0.049, 0.094,
	0.023, 0.084, 0.044, 0.072, 0.050, 0.069, 0.088, 0.045,
	0.090, 0.050, 0.110, 0.080, 0.040, 0.050, 0.070, 0.045, 0.020, 0.050, 0.040,
]


static func create_texture() -> ImageTexture:
	assert(BASE_RGBA8.size() == MATERIAL_COUNT)
	assert(VALUE_VARIATION.size() == MATERIAL_COUNT)
	var atlas: Image = Image.create(
		ATLAS_WIDTH,
		ATLAS_HEIGHT,
		false,
		Image.FORMAT_RGBA8
	)
	atlas.fill(Color(1.0, 0.0, 1.0, 1.0))

	for material_id: int in range(MATERIAL_COUNT):
		var base: Color = _unpack_rgba8(BASE_RGBA8[material_id])
		# m7 increases the prior range by a restrained 18%. The signed curve
		# gives more useful light/dark separation without clipping the base
		# colour or turning every material into high-frequency noise.
		var variation_strength: float = VALUE_VARIATION[material_id] * 1.18
		for variation_index: int in range(ATLAS_WIDTH):
			var variation: float = (
				(float(variation_index) + 0.5) / float(ATLAS_WIDTH)
			) * 2.0 - 1.0
			variation = signf(variation) * pow(absf(variation), 0.82)
			var value: float = clampf(
				base.v * (1.0 + variation * variation_strength),
				0.0,
				1.0
			)
			# A small inverse saturation adjustment avoids value variation
			# looking like a flat black overlay on strongly coloured media.
			var saturation: float = clampf(
				base.s * (1.0 - variation * variation_strength * 0.24),
				0.0,
				1.0
			)
			var hue: float = fposmod(
				base.h + variation * _hue_variation_for(material_id),
				1.0
			)
			atlas.set_pixel(
				variation_index,
				material_id,
				Color.from_hsv(hue, saturation, value, base.a)
			)

	return ImageTexture.create_from_image(atlas)


static func _hue_variation_for(material_id: int) -> float:
	# Hue variation is deliberately tiny and limited to visually organic or
	# weathered families. It is compiled once into the atlas, never evaluated
	# in the frame shader.
	if material_id in [2, 7, 11, 13, 18, 19, 23, 27, 29, 38, 39, 41, 42, 43, 44, 45, 46, 47, 48, 54, 56, 57, 61, 65, 69, 75]:
		return 0.012
	if material_id in [6, 8, 12, 32, 34, 36, 77, 78, 79]:
		return 0.006
	if material_id in [81, 83, 84, 85, 86, 87, 89, 91, 92, 97, 102, 104, 109]:
		return 0.012
	if material_id in [82, 88, 93, 101, 103, 106, 110, 112, 116, 118, 119, 126]:
		return 0.006
	return 0.0


static func create_program_texture() -> ImageTexture:
	return ImageTexture.create_from_image(create_program_image())


static func create_program_image() -> Image:
	# Retain the CPU instructions before upload. GLES texture readback passes
	# through RGBA8 and cannot preserve HDR values or integer flair tags > 1.
	# Four bounded RGBA16F instructions per material:
	# 0: condition tint RGB + maximum blend
	# 1: smoothstep min/max + value multiplier at 0/1
	# 2: alpha multiplier at 0/1 + emission intensity at 0/1
	# 3: HDR emission RGB + integer procedural-flair class in A
	var program: Image = Image.create(
		PROGRAM_WIDTH,
		PROGRAM_HEIGHT,
		false,
		Image.FORMAT_RGBAH
	)
	for material_id: int in range(PROGRAM_HEIGHT):
		_set_program_row(
			program,
			material_id,
			Color(0.0, 0.0, 0.0, 0.0),
			Vector2(0.0, 1.0),
			Vector2(1.0, 1.0),
			Vector2(1.0, 1.0),
			Vector2(0.0, 0.0),
			Color(0.0, 0.0, 0.0, 0.0)
		)

	# These profiles are the first compiled common operations. They are kept
	# presentation-only and can later be emitted by an appearance graph compiler.
	_set_program_row(program, 4, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.08, 0.94),
		Vector2(0.72, 1.04), Vector2(0.10, 1.0), Vector2(0.0, 0.0),
		Color(0.0, 0.0, 0.0, 0.0)) # smoke remaining lifetime
	_set_program_row(program, 5, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.06, 1.06), Vector2(1.0, 1.0), Vector2(0.18, 0.18),
		Color(0.48, 0.10, 0.72, 0.0)) # cloner low constant glow
	_set_program_row(program, 6, Color(1.0, 0.72, 0.18, 1.0), Vector2(0.02, 0.95),
		Vector2(0.72, 1.30), Vector2(1.0, 1.0), Vector2(0.10, 1.00),
		Color(1.8, 0.55, 0.06, 0.0)) # fire lifetime
	_set_program_row(program, 7, Color(1.0, 0.25, 0.025, 0.72), Vector2(0.02, 0.65),
		Vector2(1.0, 1.08), Vector2(1.0, 1.0), Vector2(0.0, 0.16),
		Color(1.2, 0.22, 0.015, 0.0)) # wood burn
	_set_program_row(program, 8, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.28, 1.28), Vector2(1.0, 1.0), Vector2(0.90, 0.90),
		Color(2.2, 0.42, 0.045, 0.0)) # lava constant emission
	_set_program_row(program, 16, Color(1.0, 0.20, 0.02, 0.55), Vector2(0.02, 0.65),
		Vector2(1.0, 1.04), Vector2(1.0, 1.0), Vector2(0.0, 0.10),
		Color(1.0, 0.15, 0.01, 0.0)) # oil burn
	_set_program_row(program, 22, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 0.75),
		Vector2(0.72, 1.06), Vector2(0.42, 1.0), Vector2(0.0, 0.0),
		Color(0.0, 0.0, 0.0, 0.0)) # steam lifetime
	_set_program_row(program, 27, Color(1.0, 0.25, 0.025, 0.68), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.20),
		Color(1.25, 0.20, 0.012, 0.0)) # coal burn
	_set_program_row(program, 28, Color(0.55, 0.86, 1.0, 0.90), Vector2(0.01, 0.35),
		Vector2(1.0, 1.15), Vector2(1.0, 1.0), Vector2(0.0, 0.42),
		Color(0.35, 0.85, 1.7, 0.0)) # metal charge
	_set_program_row(program, 30, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 0.75),
		Vector2(0.74, 1.04), Vector2(1.0, 1.0), Vector2(0.0, 0.0),
		Color(0.0, 0.0, 0.0, 0.0)) # cement cure remaining
	_set_program_row(program, 34, Color(1.0, 0.96, 0.72, 0.35), Vector2(0.0, 0.05),
		Vector2(1.0, 1.40), Vector2(1.0, 1.0), Vector2(0.20, 1.20),
		Color(2.6, 1.9, 0.25, 0.0)) # spark lifetime
	_set_program_row(program, 36, Color(1.0, 0.91, 0.48, 1.0), Vector2(0.05, 0.70),
		Vector2(0.72, 1.32), Vector2(1.0, 1.0), Vector2(0.08, 1.0),
		Color(2.1, 0.72, 0.08, 0.0)) # molten-glass heat
	_set_program_row(program, 37, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 0.50),
		Vector2(0.90, 1.05), Vector2(0.36, 1.0), Vector2(0.0, 0.0),
		Color(0.0, 0.0, 0.0, 0.0)) # foam lifetime
	_set_program_row(program, 46, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # oak timber burn
	_set_program_row(program, 47, Color(1.0, 0.38, 0.035, 0.82), Vector2(0.02, 0.62),
		Vector2(1.0, 1.14), Vector2(1.0, 1.0), Vector2(0.0, 0.26),
		Color(1.45, 0.30, 0.018, 0.0)) # thatch burn
	_set_program_row(program, 71, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.04, 1.04), Vector2(1.0, 1.0), Vector2(0.055, 0.055),
		Color(0.08, 0.42, 0.30, 0.0)) # chemical glass edge glow
	_set_program_row(program, 77, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.18, 1.18), Vector2(1.0, 1.0), Vector2(0.92, 0.92),
		Color(0.08, 2.10, 1.72, 0.0)) # neon cyan
	_set_program_row(program, 78, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.16, 1.16), Vector2(1.0, 1.0), Vector2(0.92, 0.92),
		Color(2.25, 0.06, 1.20, 0.0)) # neon magenta
	_set_program_row(program, 79, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.16, 1.16), Vector2(1.0, 1.0), Vector2(0.90, 0.90),
		Color(2.20, 0.82, 0.04, 0.0)) # neon amber
	_set_program_row(program, 80, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(1.12, 1.12), Vector2(1.0, 1.0), Vector2(0.36, 0.36),
		Color(1.45, 1.72, 2.05, 0.0)) # white LED panel (halved 2026-10-18 so the display reads)

	# MAT-002 burn profiles reuse the oak curve for every building combustible.
	_set_program_row(program, 81, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # pine planks burn
	_set_program_row(program, 82, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # birch log burn
	_set_program_row(program, 83, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # rough oak log burn
	_set_program_row(program, 84, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # walnut panel burn
	_set_program_row(program, 85, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # mahogany panel burn
	_set_program_row(program, 86, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # bamboo burn
	_set_program_row(program, 87, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # plywood burn
	_set_program_row(program, 88, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # driftwood burn
	_set_program_row(program, 89, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # cedar shingles burn
	_set_program_row(program, 90, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # charred timber burn
	_set_program_row(program, 91, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # cork burn
	_set_program_row(program, 92, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # wicker burn
	_set_program_row(program, 93, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # cardboard burn
	_set_program_row(program, 94, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # paper screen burn
	_set_program_row(program, 95, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # tar block burn
	_set_program_row(program, 96, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # acrylic sheet burn
	_set_program_row(program, 97, Color(1.0, 0.28, 0.025, 0.74), Vector2(0.02, 0.65),
		Vector2(1.0, 1.10), Vector2(1.0, 1.0), Vector2(0.0, 0.18),
		Color(1.25, 0.24, 0.016, 0.0)) # moss wall burn
	_set_program_row(program, 17, Color(1.0, 0.92, 0.62, 0.55), Vector2(0.0, 0.004),
		Vector2(1.0, 1.30), Vector2(1.0, 1.0), Vector2(0.0, 1.60),
		Color(4.6, 2.9, 1.0, 0.0)) # rocket: flight state > 0 is an activated firework
	_set_program_row(program, 123, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(0.92, 0.92), Vector2(1.0, 1.0), Vector2(0.16, 0.16),
		Color(0.16, 1.10, 0.10, 0.0)) # uranium glass fluorescence
	_set_program_row(program, 127, Color(0.0, 0.0, 0.0, 0.0), Vector2(0.0, 1.0),
		Vector2(0.78, 0.78), Vector2(1.0, 1.0), Vector2(0.20, 0.20),
		Color(0.18, 1.05, 0.70, 0.0)) # phosphor afterglow

	# Acid etches these before it takes them: darker, pitted, stained by what it ate.
	for family: Array in [[[31,40,41,42,43,48,49,57,58,61,70,104],Color(0.36,0.37,0.24,0.42),0.62],[[35,55,72,120,121],Color(0.72,0.80,0.70,0.55),0.86],[[50,62,63,64,68],Color(0.42,0.24,0.10,0.60),0.66]]:
		for etched: int in family[0]:
			_set_program_row(program, etched, family[1], Vector2(0.25,0.75), Vector2(1.0,family[2]), Vector2(1.0,1.0), Vector2(0.0,0.0), Color(0.0,0.0,0.0,0.0))

	# Flair assignment changes only texel 3 alpha, preserving the condition and
	# emission profiles above. Each branch is constant-bounded and performs no
	# additional texture lookup in the palette shader.
	_set_flair(program, [1, 38, 39, 40, 43, 57], FLAIR_MASONRY)
	_set_flair(program, [13, 41, 42], FLAIR_COBBLE)
	_set_flair(program, [44, 45], FLAIR_PLASTER)
	_set_flair(program, [7, 46], FLAIR_TIMBER)
	_set_flair(program, [47], FLAIR_THATCH)
	_set_flair(program, [48], FLAIR_ROOF_TILE)
	_set_flair(program, [49], FLAIR_SLATE)
	_set_flair(program, [50, 52, 53, 54], FLAIR_HAMMERED_METAL)
	_set_flair(program, [55], FLAIR_STAINED_GLASS)
	_set_flair(program, [56], FLAIR_EARTH)
	_set_flair(program, [31, 58], FLAIR_CONCRETE)
	_set_flair(program, [59], FLAIR_ASPHALT)
	# The former shared wet finish is split by material family: Oil keeps its
	# approved wave, Paste/Cement are heavy, Slush is icy, Brine joins the
	# Water family and wet construction keeps a still, solid substrate.
	_set_flair(program, [16], FLAIR_OIL)
	_set_flair(program, [20, 30], FLAIR_PASTE)
	_set_flair(program, [21], FLAIR_SLUSH)
	_set_flair(program, [60, 61], FLAIR_WET_SURFACE)
	_set_flair(program, [51, 62], FLAIR_METAL_PLATE)
	_set_flair(program, [63], FLAIR_PAINTED_METAL)
	_set_flair(program, [64], FLAIR_CORRUGATED)
	_set_flair(program, [29, 65], FLAIR_RUSTED_METAL)
	_set_flair(program, [66], FLAIR_GRATING)
	_set_flair(program, [67], FLAIR_CHAINLINK)
	_set_flair(program, [68, 69], FLAIR_PIPE)
	_set_flair(program, [70], FLAIR_CERAMIC)
	_set_flair(program, [35, 71, 72], FLAIR_GLASS)
	_set_flair(program, [73], FLAIR_RUBBER)
	_set_flair(program, [74], FLAIR_CABLES)
	_set_flair(program, [75], FLAIR_INSULATION)
	_set_flair(program, [76], FLAIR_HAZARD)
	_set_flair(program, [77, 78, 79], FLAIR_NEON)
	_set_flair(program, [80], FLAIR_LED)
	_set_flair(program, [3, 24], FLAIR_WATER)
	_set_flair(program, [6], FLAIR_FLAME)
	_set_flair(program, [8, 36], FLAIR_MOLTEN)
	_set_flair(program, [34], FLAIR_SPARK)
	_set_flair(program, [2, 14, 23, 25, 26], FLAIR_POWDER)
	_set_flair(program, [4], FLAIR_SMOKE)
	_set_flair(program, [22], FLAIR_STEAM)
	_set_flair(program, [37], FLAIR_FOAM)
	_set_flair(program, [19], FLAIR_ORGANIC)
	_set_flair(program, [11], FLAIR_PLANT)
	_set_flair(program, [18], FLAIR_FUNGUS)
	_set_flair(program, [15], FLAIR_MITE)
	_set_flair(program, [17], FLAIR_ROCKET)
	_set_flair(program, range(81, 132), FLAIR_BUILDING)
	_set_flair(program, [9], FLAIR_ICE)
	_set_flair(program, [12, 32], FLAIR_REACTIVE_LIQUID)
	_set_flair(program, [33], FLAIR_MERCURY)
	_set_flair(program, [28], FLAIR_CHARGED_METAL)
	_set_flair(program, [5], FLAIR_CLONER)

	# Renaissance: projection displays native condition without changing simulation.
	_set_program_row(program, 133, Color(0,0,0,0), Vector2(0,0.63), Vector2(0.72, 1.08), Vector2(0.22, 1), Vector2(0, 0), Color(0,0,0,0))
	_set_program_row(program, 135, Color(0,0,0,0), Vector2(0,0.25), Vector2(0.78, 1.12), Vector2(1, 1), Vector2(0, 0), Color(0,0,0,0))
	_set_program_row(program, 136, Color(1,0.28,0.025,0.65), Vector2(0.02,0.65), Vector2(1,1.10), Vector2(1,1), Vector2(0,0.18), Color(1.25,0.24,0.016,0))
	_set_program_row(program, 138, Color(0,0,0,0), Vector2(0,24.0/255.0), Vector2(0.9,1.18), Vector2(1,1), Vector2(0,0.42), Color(0.35,0.85,1.7,0))
	_set_program_row(program, 142, Color(0,0,0,0), Vector2(0,128.0/255.0), Vector2(0.66,1.05), Vector2(0.62,1), Vector2(0,0), Color(0,0,0,0))
	_set_program_row(program, 143, Color(0,0,0,0), Vector2(0,48.0/255.0), Vector2(0.68,1.12), Vector2(1,1), Vector2(0,0), Color(0,0,0,0))
	# Synaptech projects excitation only; ready and refractory both project 0.
	# PulseCell projects its countdown: 24/23 fire, 22..0 must remain unlit.
	# Keep the edge between byte values so RGBA16F rounding cannot light 22.
	_set_program_row(program, 146, Color(0,0,0,0), Vector2(0,1.0/255.0), Vector2(0.78,1.25), Vector2(1,1), Vector2(0,0.8), Color(0.12,1.5,1.8,0))
	_set_program_row(program, 147, Color(0,0,0,0), Vector2(22.25/255.0,22.75/255.0), Vector2(0.8,1.2), Vector2(1,1), Vector2(0,0.55), Color(1.8,0.65,0.18,0))
	_set_program_row(program, 149, Color(0,0,0,0), Vector2(0,96.0/255.0), Vector2(0.62,1.04), Vector2(0.66,1), Vector2(0,0), Color(0,0,0,0))
	_set_program_row(program, 154, Color(0,0,0,0), Vector2(0,1), Vector2(1, 1), Vector2(1, 1), Vector2(0.18, 0.18), Color(0.2,1.15,1,0))
	_set_program_row(program, 155, Color(0,0,0,0), Vector2(0,1), Vector2(1, 1), Vector2(1, 1), Vector2(0.07, 0.07), Color(0.62,0.25,0.92,0))
	# Flora project state_b morphology: orientation is not growth, heat or burn.
	# Their value/emission endpoints stay equal; the new-ID shader reads bit 6.
	_set_program_row(program, 156, Color(0,0,0,0), Vector2(0,48.0/255.0), Vector2(0.76,1.04), Vector2(1,1), Vector2(0,0), Color(0,0,0,0))
	for critter_id: int in [157,158,160]:
		_set_program_row(program, critter_id, Color(0,0,0,0), Vector2(0,240.0/255.0), Vector2(0.78,1.04), Vector2(1,1), Vector2(0,0), Color(0,0,0,0))
	_set_program_row(program, 159, Color(0,0,0,0), Vector2(0,0.95), Vector2(0.68, 1.05), Vector2(1, 1), Vector2(0.05, 0.24), Color(1.4,0.62,0.12,0))
	_set_flair(program, [132, 133], FLAIR_SMOKE)
	_set_flair(program, [134, 139, 140], FLAIR_POWDER)
	_set_flair(program, [135, 142, 144], FLAIR_PASTE)
	_set_flair(program, [136, 145, 148], FLAIR_RUBBER)
	_set_flair(program, [137], FLAIR_FOAM)
	_set_flair(program, [138, 146, 147], FLAIR_CHARGED_METAL)
	_set_flair(program, [141, 143, 150, 151, 152, 153], FLAIR_PLANT)
	_set_flair(program, [154, 155], FLAIR_FUNGUS)
	_set_flair(program, [156], FLAIR_ORGANIC)
	_set_flair(program, [157, 158, 159, 160], FLAIR_MITE)
	_set_flair(program, [149], FLAIR_REACTIVE_LIQUID)
	# Experimental IDs only. Every predecessor atlas/program row stays intact.
	_set_program_row(program, 162, Color(0.32,0.20,0.08,0.50), Vector2(0,1.0/255.0), Vector2(1.0,0.64), Vector2(1,1), Vector2(0,0), Color(0,0,0,0))
	_set_program_row(program, 163, Color(0,0,0,0), Vector2(0,95.0/255.0), Vector2(1.15,0.83), Vector2(1,1), Vector2(0.02,0), Color(0.2,0.8,0.65,0))
	_set_program_row(program, 164, Color(0,0,0,0), Vector2(0,96.0/255.0), Vector2(0.50,1.22), Vector2(1,1), Vector2(0,0.32), Color(1.5,0.62,0.14,0))
	_set_program_row(program, 165, Color(0,0,0,0), Vector2(0.8,1), Vector2(0.72,1.20), Vector2(1,1), Vector2(0,0.55), Color(0.25,1.3,1.5,0))
	_set_program_row(program, 166, Color(0,0,0,0), Vector2(0,96.0/255.0), Vector2(0.68,1.24), Vector2(1,1), Vector2(0,0.28), Color(0.72,1.10,0.2,0))
	_set_flair(program, [161], FLAIR_WATER)
	_set_flair(program, [162], FLAIR_TIMBER)
	_set_flair(program, [163], FLAIR_FOAM)
	_set_flair(program, [164], FLAIR_MITE)
	# Recorded memory is a still amber state; only actual excitation emits.
	_set_flair(program, [165], FLAIR_NONE)
	_set_flair(program, [166], FLAIR_PLANT)
	# Megaflora bit fields select tissue colours, with equal value endpoints.
	_set_flair(program, range(167, 198), FLAIR_PLANT)
	for luminous_id: int in [172, 183, 184, 185, 196, 197]:
		_set_program_row(program, luminous_id, Color(0,0,0,0), Vector2(0,1), Vector2(1,1), Vector2(1,1), Vector2(0.06,0.06), Color(0.35,0.65,0.55,FLAIR_PLANT))
	# Appended materials draw from the look table. Only their light reaches this program, for
	# the glow pass, over the same condition range that brings in the live colour.
	for state: Array in MaterialFinish.STATES:
		if float(state[12]) < 0.3: continue
		var light := Color.hex(int(state[9]))
		_set_program_row(program, int(state[0]), Color(0,0,0,0), Vector2(float(state[10])/255.0,float(state[11])/255.0),
			Vector2(1,1), Vector2(1,1), Vector2(0,float(state[12])), Color(light.r*1.5,light.g*1.5,light.b*1.5,0))
	return program


static func _set_flair(program: Image, material_ids: Array, flair: int) -> void:
	for material_id: int in material_ids:
		var emission_colour: Color = program.get_pixel(3, material_id)
		emission_colour.a = float(flair)
		program.set_pixel(3, material_id, emission_colour)


static func _set_program_row(
	program: Image,
	material_id: int,
	tint: Color,
	condition_range: Vector2,
	value_range: Vector2,
	alpha_range: Vector2,
	emission_range: Vector2,
	emission_colour: Color
) -> void:
	program.set_pixel(0, material_id, tint)
	program.set_pixel(
		1,
		material_id,
		Color(condition_range.x, condition_range.y, value_range.x, value_range.y)
	)
	program.set_pixel(
		2,
		material_id,
		Color(alpha_range.x, alpha_range.y, emission_range.x, emission_range.y)
	)
	program.set_pixel(3, material_id, emission_colour)


static func _unpack_rgba8(packed: int) -> Color:
	return Color8(
		(packed >> 24) & 0xFF,
		(packed >> 16) & 0xFF,
		(packed >> 8) & 0xFF,
		packed & 0xFF
	)

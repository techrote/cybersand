#pragma once
// Experimental Main-only observer. Material stays in the existing Registry/World.
#include "../../tools/objectshard_m5/native_debris/world_lane.hpp"
#include <godot_cpp/classes/physics_server2d.hpp>
#include <godot_cpp/classes/physics_direct_body_state2d.hpp>
#include "object_shard_support_wake_graph.hpp"
#include "cybersand/object_shard_microfragment.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/object_shard_native_contact.hpp"
#include <godot_cpp/classes/rigid_body2d.hpp>
#include <godot_cpp/classes/static_body2d.hpp>
#include <godot_cpp/classes/thread.hpp>
#include <godot_cpp/classes/world2d.hpp>

namespace godot {
struct ObjectShardM5State {
    enum class Phase { Idle, Prepared, Debited, Geometry, Placement, PartialCredit, Credited, Complete, Cancelled, Quarantined };
    static constexpr std::size_t debris_capacity = 4096;
    static_assert(debris_capacity == cybersand::object_shard::kProtectedMotionClaimCapacity);
    Phase phase{Phase::Idle};
    cybersand::object_shard::FragmentCandidate candidate;
    cybersand::object_shard::FragmentReservation reservation{};
    cybersand::object_shard::FragmentPlacementReservation placement{};
    std::uint64_t source_object{}, source_resource{}, native_generation{}, owner_generation{};
    RID space;
    bool dynamic{};
    bool micro_destination{};
    // A reservation owns no material. Its raw body remains separate until
    // Registry admission identifies the exact authoritative compact slot.
    RID micro_resource;
    std::uint64_t micro_pose_serial{};
    Dictionary micro_installation;
    Dictionary micro_resource_retirement;
    struct MicroResource {
        RID resource;
        std::uint64_t transaction{}, destination_generation{};
        Dictionary installation, retirement;
        Transform2D completed_transform;
        std::uint64_t completed_pose_serial{};
        // Previous completed readback: the exact target of an opt-in contact
        // arrest (M5-TOWER-CONTINUATION-006). Never a solver rollback source.
        Transform2D previous_transform;
        std::uint64_t previous_pose_serial{};
    };
    std::array<MicroResource, cybersand::object_shard::kMicrofragmentSlots> micro_resources{};
    // A managed cut changes material before selected-backend geometry is rebuilt.
    // This bounded value witness binds the only admitted acknowledgement to the
    // exact resource that was authenticated before that irreversible mutation.
    struct ContinuingGeometry {
        bool pending{};
        cybersand::object_shard::Acknowledgement acknowledgement{};
        cybersand::object_shard::PoseSample pose{};
        std::uint64_t source_object{}, source_resource{}, owner_generation{}, native_generation{};
        std::uint64_t world_incarnation{}, completed_tick{}, material_revision{}, topology_revision{};
        struct FullSupportWake {
            cybersand::object_shard::PoseSample before{};
            std::uint64_t object{},resource{};
        };
        std::array<FullSupportWake,cybersand::object_shard::OwnerReadback::kBodySlots> full_wakes{};
        // Preserve conservative-cohort identity checks independently of wake selection.
        std::array<FullSupportWake,cybersand::object_shard::OwnerReadback::kBodySlots> full_nonwake_witnesses{};
        std::uint32_t full_nonwake_count{};
        std::array<cybersand::object_shard::MicrofragmentObservation,
            cybersand::object_shard::kMicrofragmentSlots> compact_wakes{};
        std::uint32_t full_wake_count{},compact_wake_count{};
        bool conservative_wake_cohort{};
    } continuing_geometry;
    // Prepared observations own no material. A committed authored native edit
    // remains fenced until its actual selected terrain has been read back.
    struct NativeEdit {
        bool pending{}, quarantined{};
        cybersand::object_shard::NativeEditReservation reservation{};
        Dictionary capture;
        Array resources, physical_before, physical_after, compact_before, compact_after;
        Array native_before, native_after, installed_terrain;
    } native_edit;
    struct MicroRetirement {
        enum class Phase { Empty, Prepared, Frozen, PartialCredit, Credited, Terrain, Complete, Quarantined };
        Phase phase{Phase::Empty};
        cybersand::object_shard::MicrofragmentRetirementReservation reservation{};
        cybersand::object_shard::FragmentCapture capture;
        std::uint32_t credited{};
        Dictionary physical_before, physical_frozen, progress, receipt;
        Array native_credit, native_support_prepared, native_support, installed_terrain;
        [[nodiscard]] bool pending() const noexcept {
            return phase!=Phase::Empty && phase!=Phase::Complete;
        }
    } micro_retirement;
    struct MicroSplit {
        enum class Phase { Empty, Prepared, Reserved, Frozen, Installed, Credited, ResourceRetired, Complete, Cancelled, Quarantined, ResourcesDisposed, Disposed };
        Phase phase{Phase::Empty};
        std::uint64_t transaction{}, helper_object{};
        std::uint32_t source_slot{UINT32_MAX};
        cybersand::object_shard::MicrofragmentObservation source{};
        Transform2D source_transform;
        cybersand::object_shard::FragmentCapture source_capture;
        cybersand::object_shard::FragmentAtom removed{};
        std::array<cybersand::object_shard::MicrofragmentSplitChild,2> children;
        std::array<bool,2> reserved{};
        bool disposal_requested{};
        Dictionary source_before, source_frozen, source_retirement, disposal_acknowledgement, peer_wake;
        Array full_resources, full_before, compact_before, prepared_children, installed_children;
        std::vector<cybersand::object_shard::TerrainReceipt> terrain_receipts;
        Array terrain_before;
        [[nodiscard]] bool pending() const noexcept {
            return phase!=Phase::Empty && phase!=Phase::Complete && phase!=Phase::Cancelled && phase!=Phase::Disposed;
        }
    } micro_split;
    [[nodiscard]] bool micro_resources_retired() const noexcept {
        if (micro_resource.is_valid()) return false;
        for (const auto& resource : micro_resources)
            if (resource.resource.is_valid()) return false;
        return !micro_resource_retirement.is_empty();
    }
    std::uint32_t motion_admitted{};
    std::vector<m5_debris::Velocity> launch_velocities;
    Dictionary source_before, physical_before, physical_frozen, physical_after;
    Dictionary last_credit_progress, physical_credit_source;
    Array native_credit, installed_terrain;
    std::unique_ptr<m5_debris::world_v2::Lane> debris;
    std::array<m5_debris::world_v2::MotionClaim,debris_capacity> debris_claim_scratch{};
    std::array<cybersand::object_shard::ProtectedMotionClaim,debris_capacity> protected_claim_scratch{};
    // Main-owner contact bindings own no material. Per-interval response values
    // are staged before native placement and applied to actual selected RIDs at
    // that native tick's completed boundary, without moving any rigid pose.
    struct NativeBoundary {
        static constexpr std::size_t maximum_owners =
            cybersand::object_shard::OwnerReadback::kBodySlots + cybersand::object_shard::kMicrofragmentSlots;
        static constexpr std::size_t maximum_shapes = 512;
        struct Binding {
            cybersand::object_shard::Handle shard{};
            std::uint64_t body_generation{}, object{};
            RID resource;
        };
        struct Owner {
            std::uint16_t mask{};
            std::uint32_t compact_slot{UINT32_MAX};
            std::uint64_t object{};
            RID resource;
            Transform2D transform;
            cybersand::object_shard::PoseSample full_before{}, full_after{};
            cybersand::object_shard::MicrofragmentObservation compact_before{}, compact_after{};
            cybersand::object_shard::MassProperties mass{};
            cybersand::object_shard::contact::Vec world_com{};
            cybersand::object_shard::native_contact::Velocity velocity{};
            std::array<cybersand::object_shard::Rect,maximum_shapes> shapes{};
            std::size_t shape_count{};
            bool changed{}, backend_applied{};
        };
        struct Receipt {
            std::uint64_t id{}, native_serial{};
            std::uint16_t mask{}, broad_phase_mask{};
            std::size_t owner{};
            m5_debris::Pos source{}, destination{}, raster_destination{}, sweep_from_q{}, sweep_to_q{};
            cybersand::World::StoredMutationWitness before_witness{}, after_witness{};
            cybersand::object_shard::contact::Vec normal{}, native_before{}, native_after{}, impulse{};
            cybersand::object_shard::native_contact::Velocity body_before{}, body_after{};
            cybersand::object_shard::native_contact::EnergyCheck energy{};
            double fraction{}, fraction_lower{}, angular_impulse{}, quantization_error{}, lattice_angular_change{};
            std::uint32_t probes{};
            std::uint8_t velocity_corner{};
        };
        std::array<Binding,cybersand::object_shard::OwnerReadback::kBodySlots> bindings{};
        std::array<Owner,maximum_owners> owners{};
        std::size_t binding_count{}, owner_count{};
        RID space;
        std::uint64_t generation{}, native_generation{}, world_incarnation{}, session{}, lane_generation{}, bound_tick{}, tick{}, next_receipt{1};
        std::uint64_t acknowledged_receipt{}, applied_tick{}, lifetime_contacts{}, lifetime_holds{}, lifetime_mask_misses{}, lifetime_placement_clamps{}, lifetime_corner_contacts{};
        bool bound{}, prepared{}, applied{}, held{}, pending{};
        const char* hold_reason{};
        // OBJECTSHARD-LEVER-HOLDS-001: read-only witness of the last owner-
        // contact request this boundary refused (no effect on any decision).
        m5_debris::world_v2::OwnerContactRequest last_refused{};
        const char* last_refused_reason{};
        std::uint64_t last_refused_tick{}, lifetime_refusals{};
        bool has_last_refused{};
        Receipt pending_receipt{};
        m5_debris::world_v2::OwnerContactDecision pending_decision{};
        // At most one contact per existing native claim per native interval.
        // Reserve outside the lane's hot loop; no capacity growth in callbacks.
        std::vector<Receipt> receipts;
    } native_boundary;
    [[nodiscard]] bool pending() const noexcept {
        return (phase!=Phase::Idle && phase!=Phase::Complete && phase!=Phase::Cancelled) ||
            micro_retirement.pending() || micro_split.pending() || continuing_geometry.pending || native_edit.pending;
    }
};
} // namespace godot

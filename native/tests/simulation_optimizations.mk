# Standalone per-tick witnesses for derived Wave state and epoch clearing.
# Normal application builds never enable these independent verification scans.
SIMULATION_VERIFY_FLAGS := -DCYBERSAND_WAVE_VERIFY_NOWET -DCYBERSAND_WAVE_VERIFY_EMPTY_DERIVED -DCYBERSAND_EPOCH_CLEAR_VERIFY -DCYBERSAND_VERIFY_ACTIVITY_SUMMARIES -DCYBERSAND_VERIFY_RESIDENT_ORDER
# Sanitizers exercise the production shortcuts; the normal target remains
# the independent full-computation control.
SIMULATION_SANITIZER_VERIFY_FLAGS := $(filter-out -DCYBERSAND_WAVE_VERIFY_NOWET,$(SIMULATION_VERIFY_FLAGS))
SIMULATION_PROBE_NAMES := test_epoch_wrap test_wave_mask_extremes

$(addprefix $(BUILD_DIR)/,$(SIMULATION_PROBE_NAMES)): $(BUILD_DIR)/%: native/tests/%.cpp $(SIMULATION_SOURCES) $(CORE_HEADERS) native/tests/simulation_optimizations.mk | $(BUILD_DIR)
	$(CXX) $(COMMON_FLAGS) -O2 -g -pthread $(SIMULATION_VERIFY_FLAGS) $(SIMULATION_SOURCES) $< -o $@

$(addprefix $(BUILD_DIR)/,$(addsuffix _sanitized,$(SIMULATION_PROBE_NAMES))): $(BUILD_DIR)/%_sanitized: native/tests/%.cpp $(SIMULATION_SOURCES) $(CORE_HEADERS) native/tests/simulation_optimizations.mk | $(BUILD_DIR)
	$(CXX) $(COMMON_FLAGS) -O1 -g -pthread -fno-omit-frame-pointer -fsanitize=address,undefined $(SIMULATION_SANITIZER_VERIFY_FLAGS) $(SIMULATION_SOURCES) $< -o $@

$(addprefix $(BUILD_DIR)/,$(addsuffix _tsan,$(SIMULATION_PROBE_NAMES))): $(BUILD_DIR)/%_tsan: native/tests/%.cpp $(SIMULATION_SOURCES) $(CORE_HEADERS) native/tests/simulation_optimizations.mk | $(BUILD_DIR)
	$(CXX) $(COMMON_FLAGS) -O1 -g -pthread -fno-omit-frame-pointer -fsanitize=thread $(SIMULATION_SANITIZER_VERIFY_FLAGS) $(SIMULATION_SOURCES) $< -o $@

.PHONY: simulation-optimizations-test simulation-optimizations-sanitize simulation-optimizations-thread-sanitize
simulation-optimizations-test: $(addprefix $(BUILD_DIR)/,$(SIMULATION_PROBE_NAMES))
	@set -e; for workers in 1 4 12; do \
	  for mode in dense sparse small none; do \
	    ./$(BUILD_DIR)/test_epoch_wrap 800 $$workers $$mode >$(BUILD_DIR)/epoch-$$workers-$$mode.txt; \
	  done; \
	  ./$(BUILD_DIR)/test_wave_mask_extremes 120 $$workers >$(BUILD_DIR)/wave-mask-$$workers.txt; \
	done

simulation-optimizations-sanitize: $(addprefix $(BUILD_DIR)/,$(addsuffix _sanitized,$(SIMULATION_PROBE_NAMES)))
	@set -e; for workers in 1 4 12; do \
	  for mode in dense sparse small none; do \
	    UBSAN_OPTIONS=halt_on_error=1 ./$(BUILD_DIR)/test_epoch_wrap_sanitized 800 $$workers $$mode >$(BUILD_DIR)/epoch-sanitized-$$workers-$$mode.txt; \
	  done; \
	  UBSAN_OPTIONS=halt_on_error=1 ./$(BUILD_DIR)/test_wave_mask_extremes_sanitized 120 $$workers >$(BUILD_DIR)/wave-mask-sanitized-$$workers.txt; \
	done

simulation-optimizations-thread-sanitize: $(addprefix $(BUILD_DIR)/,$(addsuffix _tsan,$(SIMULATION_PROBE_NAMES)))
	@set -e; for workers in 1 4 12; do \
	  for mode in dense sparse small none; do \
	    TSAN_OPTIONS=halt_on_error=1 ./$(BUILD_DIR)/test_epoch_wrap_tsan 800 $$workers $$mode >$(BUILD_DIR)/epoch-tsan-$$workers-$$mode.txt; \
	  done; \
	  TSAN_OPTIONS=halt_on_error=1 ./$(BUILD_DIR)/test_wave_mask_extremes_tsan 120 $$workers >$(BUILD_DIR)/wave-mask-tsan-$$workers.txt; \
	done

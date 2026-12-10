# Synchronous FIFO (M1) built on the M0 reusable test harness

MODULE         ?= sync_fifo
SEED           ?= 1
TIMEOUT_CYCLES ?= 100000
TIMEOUT_SEC    ?= 60

SRCS           ?= rtl/*.v
TB             ?= tb/tb_$(MODULE).v

IVERILOG       ?= iverilog
VVP            ?= vvp
GTKWAVE        ?= gtkwave
VERILATOR      ?= verilator
IVERILOG_FLAGS ?= -g2012 -Wall
EXTRA_FLAGS    ?=

BUILD_DIR      := build
SIM_BIN        := $(BUILD_DIR)/sim.out
VCD_FILE       := $(BUILD_DIR)/dump.vcd
LOG_FILE       := $(BUILD_DIR)/run.log

BUGS           := BUG_1 BUG_2 BUG_3 BUG_4

.PHONY: help sim wave lint test mutate clean

help:
	@echo "sync_fifo Verification Targets (MODULE=$(MODULE))"
	@echo "  make help    - List available targets"
	@echo "  make sim     - Compile and simulate, writing $(VCD_FILE)"
	@echo "  make wave    - Open $(VCD_FILE) in GTKWave"
	@echo "  make lint    - Run Verilator lint (skips if verilator is missing)"
	@echo "  make test    - Run sim under $(TIMEOUT_SEC)s timeout; exit 0 only on TEST PASSED"
	@echo "  make mutate  - Run make test for each BUG_x macro and require TEST FAILED"
	@echo "  make clean   - Remove $(BUILD_DIR)/"
	@echo "Variables: MODULE=$(MODULE)  SEED=$(SEED)  TIMEOUT_CYCLES=$(TIMEOUT_CYCLES)"

sim:
	@mkdir -p $(BUILD_DIR)
	$(IVERILOG) $(IVERILOG_FLAGS) -DTIMEOUT_CYCLES=$(TIMEOUT_CYCLES) $(EXTRA_FLAGS) -o $(SIM_BIN) $(SRCS) $(TB)
	$(VVP) $(SIM_BIN) +seed=$(SEED) +vcd=$(VCD_FILE)

wave:
	@if [ ! -f $(VCD_FILE) ]; then echo "No VCD found at $(VCD_FILE). Run 'make sim' first."; exit 1; fi
	$(GTKWAVE) $(VCD_FILE) &

lint:
	@if command -v $(VERILATOR) >/dev/null 2>&1; then \
		$(VERILATOR) --lint-only -Wall $(SRCS); \
	else \
		echo "verilator not found; skipping lint."; \
	fi

test:
	@mkdir -p $(BUILD_DIR)
	@$(IVERILOG) $(IVERILOG_FLAGS) -DTIMEOUT_CYCLES=$(TIMEOUT_CYCLES) $(EXTRA_FLAGS) -o $(SIM_BIN) $(SRCS) $(TB)
	@if timeout --version >/dev/null 2>&1; then \
		timeout $(TIMEOUT_SEC) $(VVP) $(SIM_BIN) +seed=$(SEED) +vcd=$(VCD_FILE) > $(LOG_FILE) 2>&1; \
	elif [ -x /usr/bin/timeout ]; then \
		/usr/bin/timeout $(TIMEOUT_SEC) $(VVP) $(SIM_BIN) +seed=$(SEED) +vcd=$(VCD_FILE) > $(LOG_FILE) 2>&1; \
	else \
		$(VVP) $(SIM_BIN) +seed=$(SEED) +vcd=$(VCD_FILE) > $(LOG_FILE) 2>&1; \
	fi; \
	rc=$$?; \
	cat $(LOG_FILE); \
	if [ $$rc -eq 124 ]; then \
		echo "TEST FAILED: wall-clock timeout ($(TIMEOUT_SEC)s)"; \
		exit 1; \
	fi; \
	if [ $$rc -ne 0 ]; then \
		echo "TEST FAILED: simulator exited with status $$rc"; \
		exit $$rc; \
	fi; \
	tr -d '\r' < $(LOG_FILE) | grep -qx "TEST PASSED" && \
	! tr -d '\r' < $(LOG_FILE) | grep -q "TEST FAILED"

mutate:
	@mkdir -p $(BUILD_DIR)
	@for bug in $(BUGS); do \
		echo "=== Mutation: $$bug ==="; \
		if $(MAKE) --no-print-directory test EXTRA_FLAGS="-D$$bug" > $(BUILD_DIR)/mutate_$$bug.log 2>&1; then \
			cat $(BUILD_DIR)/mutate_$$bug.log; \
			echo "MUTATION ESCAPED: $$bug passed make test"; \
			exit 1; \
		else \
			if tr -d '\r' < $(BUILD_DIR)/mutate_$$bug.log | grep -q "TEST FAILED"; then \
				echo "CAUGHT $$bug: $$(tr -d '\r' < $(BUILD_DIR)/mutate_$$bug.log | grep 'TEST FAILED' | tail -n 1)"; \
			else \
				cat $(BUILD_DIR)/mutate_$$bug.log; \
				echo "MUTATION ERROR: $$bug exited non-zero without TEST FAILED"; \
				exit 1; \
			fi; \
		fi; \
	done
	@echo "All $(words $(BUGS)) mutations caught."

clean:
	rm -rf $(BUILD_DIR)

# M1 Synchronous FIFO (built on M0 Test Harness)

MODULE         ?= sync_fifo
SEED           ?= 1
TIMEOUT_CYCLES ?= 100000
TIMEOUT_SEC    ?= 60

SRCS           ?= rtl/*.v
TB             ?= tb/tb_$(MODULE).v

IVERILOG       ?= iverilog
VVP            ?= vvp
GTKWAVE        ?= gtkwave
IVERILOG_FLAGS ?= -g2012 -Wall
EXTRA_FLAGS    ?=

BUILD_DIR      := build
SIM_BIN        := $(BUILD_DIR)/sim.out
VCD_FILE       := $(BUILD_DIR)/dump.vcd
LOG_FILE       := $(BUILD_DIR)/run.log

.PHONY: help sim wave test clean

help:
	@echo "M1 Synchronous FIFO Test Harness (MODULE=$(MODULE))"
	@echo "Targets:"
	@echo "  make help   - List available targets and variables"
	@echo "  make sim    - Compile and run simulation, writing $(VCD_FILE)"
	@echo "  make wave   - Open $(VCD_FILE) in GTKWave"
	@echo "  make test   - Run simulation with $(TIMEOUT_SEC)s timeout; exit 0 only on TEST PASSED"
	@echo "  make clean  - Remove $(BUILD_DIR)/"
	@echo "Variables:"
	@echo "  MODULE=$(MODULE)  SEED=$(SEED)  TIMEOUT_CYCLES=$(TIMEOUT_CYCLES)"

sim:
	@mkdir -p $(BUILD_DIR)
	$(IVERILOG) $(IVERILOG_FLAGS) -DTIMEOUT_CYCLES=$(TIMEOUT_CYCLES) $(EXTRA_FLAGS) -o $(SIM_BIN) $(SRCS) $(TB)
	$(VVP) $(SIM_BIN) +seed=$(SEED) +vcd=$(VCD_FILE)

wave:
	@if [ ! -f $(VCD_FILE) ]; then echo "No VCD found at $(VCD_FILE). Run 'make sim' first."; exit 1; fi
	$(GTKWAVE) $(VCD_FILE) &

test:
	@mkdir -p $(BUILD_DIR)
	@$(IVERILOG) $(IVERILOG_FLAGS) -DTIMEOUT_CYCLES=$(TIMEOUT_CYCLES) $(EXTRA_FLAGS) -o $(SIM_BIN) $(SRCS) $(TB)
	@timeout $(TIMEOUT_SEC) $(VVP) $(SIM_BIN) +seed=$(SEED) +vcd=$(VCD_FILE) > $(LOG_FILE) 2>&1; \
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

clean:
	rm -rf $(BUILD_DIR)

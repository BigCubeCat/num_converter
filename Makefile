# SystemVerilog processor testbench (Cocotb + Verilator by default).
SIM ?= verilator
TOPLEVEL_LANG := verilog

VERILOG_SOURCES := $(abspath rtl/processor.sv)
COCOTB_TOPLEVEL := processor
COCOTB_TEST_MODULES := test_processor

# Verilator emits dump.fst when tracing is enabled with --trace-fst.
# --trace is kept as recommended by Cocotb's simulator documentation.
ifeq ($(SIM),verilator)
EXTRA_ARGS += --trace --trace-fst --trace-structs
else ifeq ($(SIM),icarus)
# Icarus supports FST through Cocotb's WAVES switch.
WAVES = 1
endif

export PYTHONPATH := $(abspath tests):$(PYTHONPATH)

include $(shell cocotb-config --makefiles)/Makefile.sim

.PHONY: wave
wave:
	@wave_file="$$(find . -type f -name 'dump.fst' -print -quit)"; \
	if [ -z "$$wave_file" ]; then \
		echo "dump.fst not found. Run 'make' first."; \
		exit 1; \
	fi; \
	gtkwave "$$wave_file"

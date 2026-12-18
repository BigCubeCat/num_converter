
# ---------------------------------------------------------------
# SystemVerilog tests (Cocotb + Verilator)
# ---------------------------------------------------------------

.DEFAULT_GOAL := test

SIM ?= verilator
TOPLEVEL_LANG := verilog

export PYTHONPATH := $(abspath tests):$(PYTHONPATH)


# ---------------------------------------------------------------
# Simulator configuration
# ---------------------------------------------------------------

ifeq ($(SIM),verilator)
EXTRA_ARGS += --trace --trace-fst --trace-structs
else ifeq ($(SIM),icarus)
WAVES = 1
endif


# ---------------------------------------------------------------
# Run both test suites
# ---------------------------------------------------------------

.PHONY: test test-processor test-state-machine wave

test: test-processor test-state-machine


# ---------------------------------------------------------------
# Processor tests
# ---------------------------------------------------------------

test-processor:
	$(MAKE) --no-print-directory sim \
		SIM=$(SIM) \
		TOPLEVEL_LANG=verilog \
		VERILOG_SOURCES="$(abspath rtl/processor.sv)" \
		COCOTB_TOPLEVEL=processor \
		COCOTB_TEST_MODULES=test_processor \
		SIM_BUILD=sim_build/processor \
		COCOTB_RESULTS_FILE=sim_build/processor/results.xml


# ---------------------------------------------------------------
# State machine tests
# ---------------------------------------------------------------

test-state-machine:
	$(MAKE) --no-print-directory sim \
		SIM=$(SIM) \
		TOPLEVEL_LANG=verilog \
		VERILOG_SOURCES="$(abspath rtl/processor.sv) $(abspath rtl/state_machine.sv)" \
		COCOTB_TOPLEVEL=state_machine \
		COCOTB_TEST_MODULES=test_state_machine \
		SIM_BUILD=sim_build/state_machine \
		COCOTB_RESULTS_FILE=sim_build/state_machine/results.xml


# ---------------------------------------------------------------
# GTKWave
# ---------------------------------------------------------------

wave:
	@wave_file="$$(find sim_build -type f -name 'dump.fst' -print -quit)"; \
	if [ -z "$$wave_file" ]; then \
		echo "dump.fst not found. Run 'make test' first."; \
		exit 1; \
	fi; \
	gtkwave "$$wave_file"


# ---------------------------------------------------------------
# Cocotb Makefile
# ---------------------------------------------------------------

include $(shell cocotb-config --makefiles)/Makefile.sim



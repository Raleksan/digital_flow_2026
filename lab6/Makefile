# Lab 6: one testbench, one routed processing_unit, IHP SG13G2 (130 nm).
# The original teaching example is available separately in Makefile.demo.
SHELL := /bin/bash
.DEFAULT_GOAL := lab6

ENV_DESIGN       := processing_unit
LAB4             := $(abspath $(CURDIR)/../lab4)
PDK_DIR          := $(abspath $(CURDIR)/../PDK)
RTL_DIR          := $(LAB4)/data/$(ENV_DESIGN)
POST_ROUTE       := $(LAB4)/results/innovus_impl/out
SIM_RTL_TOP      := $(ENV_DESIGN)_tb
SIM_NETLIST_TOP  := $(SIM_RTL_TOP)
SIM_TB           := $(CURDIR)/data/$(ENV_DESIGN)/$(SIM_RTL_TOP).sv
SIM_RTL_LIST     := $(RTL_DIR)/$(ENV_DESIGN).lst
SIM_NETLIST      := $(POST_ROUTE)/$(ENV_DESIGN).v
SIM_SDF_FILE     := $(POST_ROUTE)/$(ENV_DESIGN).sdf
SIM_STDCELL_MODEL := $(PDK_DIR)/IHP_Open_PDK/sg13g2_stdcell/verilog/sg13g2_stdcell.v
SIM_SDF_MTM      := MAXIMUM
SIM_SDF_DEFINES  := +define+SDF_FILE=\"$(SIM_SDF_FILE)\" +define+SDF_MTM=\"$(SIM_SDF_MTM)\"
ENV_XRUN         ?= xrun
PYTHON           ?= python3
SIM_OPTS         := -64bit -access +rwc -clean -timescale 1ns/1ps
RUN              := $(CURDIR)/run
RTL              := sim_rtl sim_rtl_no_gui
GATES            := sim_netlist_no_sdf sim_netlist_no_sdf_no_gui
TIMED            := sim_netlist sim_netlist_no_gui
GUI              := sim_rtl sim_netlist_no_sdf sim_netlist
BATCH            := $(addsuffix _no_gui,$(GUI))

.PHONY: all lab6 check compare $(RTL) $(GATES) $(TIMED)
all: lab6
lab6: check
	@status=0; for target in $(BATCH); do \
		$(MAKE) --no-print-directory "$$target" || status=1; \
	done; \
	$(MAKE) --no-print-directory compare || status=1; \
	exit $$status

check:
	@test -f "$(SIM_TB)" && test -f "$(SIM_RTL_LIST)" || { echo "Missing TB or lab4 file list"; exit 1; }
	$(PYTHON) scripts/check_inputs.py "$(SIM_NETLIST)" "$(SIM_SDF_FILE)" "$(SIM_STDCELL_MODEL)"

$(RTL): files = -F "$(SIM_RTL_LIST)" "$(SIM_TB)" -top $(SIM_RTL_TOP)
MODEL_LIB := $(RUN)/sg13g2_used.v
$(MODEL_LIB): $(SIM_NETLIST) $(SIM_STDCELL_MODEL) scripts/check_inputs.py
	@mkdir -p "$(RUN)"
	$(PYTHON) scripts/check_inputs.py --models "$(SIM_NETLIST)" "$(SIM_STDCELL_MODEL)" "$@"

$(GATES) $(TIMED): $(MODEL_LIB)
$(GATES) $(TIMED): files = "$(SIM_NETLIST)" "$(SIM_TB)" -v "$(MODEL_LIB)" -top $(SIM_NETLIST_TOP)
$(TIMED): mode_options = $(SIM_SDF_DEFINES)
$(RTL) $(GATES) $(TIMED):
	@mkdir -p "$(RUN)/$@/logs"
	@cd "$(RUN)/$@" && set -o pipefail && \
		rm -f samples.csv transition.csv waves.vcd sdf.log logs/xrun.log && \
		$(ENV_XRUN) $(SIM_OPTS) $(mode_options) $(if $(filter $(GUI),$@),-gui +define+GUI) \
			$(files) 2>&1 | tee logs/xrun.log
	@echo "Results: $(RUN)/$@"

# Re-read existing results without starting Xcelium. Use GUI_RUNS=1 after the three GUI runs.
compare:
	$(PYTHON) scripts/compare.py "$(RUN)" $(if $(filter 1,$(GUI_RUNS)),--gui)

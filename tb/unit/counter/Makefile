TOPLEVEL_DIR := $(abspath ../../..)

TOPLEVEL = counter
MODULE   = test_counter
VERILOG_SOURCES = $(TOPLEVEL_DIR)/rtl/generic/flopenr.sv \
                  $(TOPLEVEL_DIR)/rtl/generic/adder.sv \
                  $(TOPLEVEL_DIR)/rtl/generic/counter.sv

COMPILE_ARGS += -GWIDTH=4

include $(TOPLEVEL_DIR)/tb/common/Makefile.include

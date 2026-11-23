TOPLEVEL_DIR := $(abspath ../../..)

TOPLEVEL = timer
MODULE   = test_timer
VERILOG_SOURCES = $(TOPLEVEL_DIR)/config/periph.vlt \
                  $(TOPLEVEL_DIR)/rtl/generic/flopenr.sv \
                  $(TOPLEVEL_DIR)/rtl/generic/adder.sv \
                  $(TOPLEVEL_DIR)/rtl/generic/counter.sv \
                  $(TOPLEVEL_DIR)/rtl/periph/timer.sv

include $(TOPLEVEL_DIR)/tb/common/Makefile.include

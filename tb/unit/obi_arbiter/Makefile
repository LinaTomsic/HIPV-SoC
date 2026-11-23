TOPLEVEL_DIR := $(abspath ../../..)

TOPLEVEL = obi_arbiter
MODULE   = test_obi_arbiter
VERILOG_SOURCES = $(TOPLEVEL_DIR)/config/hipv_soc_pkg.sv \
                  $(TOPLEVEL_DIR)/rtl/interconnect/obi_arbiter.sv

COMPILE_ARGS += -GNUM_MASTERS=4

include $(TOPLEVEL_DIR)/tb/common/Makefile.include

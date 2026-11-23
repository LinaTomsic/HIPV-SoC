TOPLEVEL_DIR := $(abspath ../../..)

TOPLEVEL = obi_xbar
MODULE   = test_obi_xbar
VERILOG_SOURCES = $(TOPLEVEL_DIR)/config/hipv_soc_pkg.sv \
                  $(TOPLEVEL_DIR)/rtl/interconnect/obi_decoder.sv \
                  $(TOPLEVEL_DIR)/rtl/interconnect/obi_arbiter.sv \
                  $(TOPLEVEL_DIR)/rtl/interconnect/obi_xbar.sv

include $(TOPLEVEL_DIR)/tb/common/Makefile.include

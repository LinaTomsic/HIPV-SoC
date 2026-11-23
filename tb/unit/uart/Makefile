TOPLEVEL_DIR := $(abspath ../../..)

TOPLEVEL = uart
MODULE   = test_uart
VERILOG_SOURCES = $(TOPLEVEL_DIR)/config/periph.vlt \
                  $(TOPLEVEL_DIR)/rtl/generic/flopenr.sv \
                  $(TOPLEVEL_DIR)/rtl/generic/mux2.sv \
                  $(TOPLEVEL_DIR)/rtl/periph/uart_system.sv \
                  $(TOPLEVEL_DIR)/rtl/periph/uarttx.sv \
                  $(TOPLEVEL_DIR)/rtl/periph/uartrx.sv \
                  $(TOPLEVEL_DIR)/rtl/periph/uart.sv

include $(TOPLEVEL_DIR)/tb/common/Makefile.include

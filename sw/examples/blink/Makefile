PROG = blink
SRCS = main.c

# `make run` simulates a short, single-pass variant of the program. It is
# built in its own directory so it can never end up in the FPGA bitstream.
ifneq ($(filter run,$(MAKECMDGOALS)),)
  BUILD    := build/run
  SIM_DEFS := -DDELAY_CYCLES=200u -DLOOP_FOREVER=0
endif

include ../../rules.mk

CFLAGS += $(SIM_DEFS)

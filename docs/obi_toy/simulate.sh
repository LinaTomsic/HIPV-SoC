#!/bin/bash

# Define the testbench file
TB_DES="obi_master_toy_tb"

iverilog -g2012 -o $TB_DES.out $TB_DES.sv
./$TB_DES.out

#gtkwave 
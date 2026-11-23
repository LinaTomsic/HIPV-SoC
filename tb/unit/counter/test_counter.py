# cocotb testbench for the generic counter (built with WIDTH=4).

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge

WIDTH = 4


async def start(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    dut.en.value = 0
    dut.reset.value = 1
    for _ in range(2):
        await RisingEdge(dut.clk)
    dut.reset.value = 0
    await FallingEdge(dut.clk)


@cocotb.test()
async def test_reset_value(dut):
    """The count is zero after reset."""
    await start(dut)
    assert int(dut.Count.value) == 0


@cocotb.test()
async def test_counts_when_enabled(dut):
    """Count goes up by one each cycle while en is high."""
    await start(dut)
    dut.en.value = 1
    for expect in range(1, 6):
        await FallingEdge(dut.clk)
        assert int(dut.Count.value) == expect, f"count={int(dut.Count.value)}"


@cocotb.test()
async def test_holds_when_disabled(dut):
    """Count holds its value while en is low."""
    await start(dut)
    dut.en.value = 1
    for _ in range(3):
        await FallingEdge(dut.clk)
    dut.en.value = 0
    held = int(dut.Count.value)
    for _ in range(4):
        await FallingEdge(dut.clk)
        assert int(dut.Count.value) == held, "count moved while disabled"


@cocotb.test()
async def test_wraps(dut):
    """Count wraps from 2^WIDTH - 1 back to 0."""
    await start(dut)
    dut.en.value = 1
    for _ in range(2 ** WIDTH):
        await FallingEdge(dut.clk)
    assert int(dut.Count.value) == 0, f"count={int(dut.Count.value)}"


@cocotb.test()
async def test_sync_reset(dut):
    """Reset clears the count."""
    await start(dut)
    dut.en.value = 1
    for _ in range(3):
        await FallingEdge(dut.clk)
    dut.reset.value = 1
    await FallingEdge(dut.clk)           # cleared by the clock edge
    assert int(dut.Count.value) == 0
    dut.reset.value = 0

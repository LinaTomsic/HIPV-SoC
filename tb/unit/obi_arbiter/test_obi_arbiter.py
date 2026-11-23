# cocotb testbench for obi_arbiter.
#
# Built with NUM_MASTERS=4. The arbiter is a combinational fixed-priority
# encoder: the lowest requesting index wins.

import cocotb
from cocotb.triggers import Timer

N = 4


def granted(dut):
    """Index of the granted master, or None."""
    g = int(dut.Grant.value)
    assert bin(g).count("1") <= 1, f"Grant={g:04b} is not one-hot"
    return None if g == 0 else g.bit_length() - 1


async def request(dut, mask):
    dut.Req.value = mask
    await Timer(1, unit="ns")
    return granted(dut)


@cocotb.test()
async def test_idle(dut):
    """No requests, no grant."""
    assert await request(dut, 0b0000) is None


@cocotb.test()
async def test_single_requester(dut):
    """A lone requester is always granted."""
    for i in range(N):
        assert await request(dut, 1 << i) == i, f"master {i} not granted"


@cocotb.test()
async def test_onehot_always(dut):
    """Every request combination produces a one-hot (or zero) grant."""
    for mask in range(1 << N):
        who = await request(dut, mask)
        if mask == 0:
            assert who is None
        else:
            assert who is not None and (mask >> who) & 1, \
                f"mask={mask:04b} granted non-requesting master {who}"


@cocotb.test()
async def test_lowest_wins(dut):
    """Every non-zero request mask grants exactly its lowest set bit."""
    for mask in range(1, 1 << N):
        lowest = (mask & -mask).bit_length() - 1
        assert await request(dut, mask) == lowest, \
            f"mask={mask:04b} should grant master {lowest}"

# Simple OBI master driver for slave-unit testbenches.
#
# Drives one transaction on a DUT slave port with the project signal
# names (ObiReq/ObiGnt/ObiAddr/ObiWe/ObiBe/ObiWdata/ObiRvalid/ObiRdata).
# Complements obi.py, which models the *slave* side.

from cocotb.triggers import RisingEdge, FallingEdge, Timer


async def obi_write(dut, addr, data, be=0xF, timeout=20):
    dut.ObiAddr.value = addr
    dut.ObiWe.value = 1
    dut.ObiBe.value = be
    dut.ObiWdata.value = data
    dut.ObiReq.value = 1
    for _ in range(timeout):
        await FallingEdge(dut.clk)
        await Timer(1, unit="ns")
        if dut.ObiGnt.value:
            break
    else:
        raise AssertionError(f"no grant for write {hex(addr)}")
    await RisingEdge(dut.clk)
    dut.ObiReq.value = 0
    dut.ObiWe.value = 0
    for _ in range(timeout):
        await FallingEdge(dut.clk)
        await Timer(1, unit="ns")
        if dut.ObiRvalid.value:
            return
    raise AssertionError(f"no response for write {hex(addr)}")


async def obi_read(dut, addr, timeout=20):
    dut.ObiAddr.value = addr
    dut.ObiWe.value = 0
    dut.ObiBe.value = 0xF
    dut.ObiReq.value = 1
    for _ in range(timeout):
        await FallingEdge(dut.clk)
        await Timer(1, unit="ns")
        if dut.ObiGnt.value:
            break
    else:
        raise AssertionError(f"no grant for read {hex(addr)}")
    await RisingEdge(dut.clk)
    dut.ObiReq.value = 0
    for _ in range(timeout):
        await FallingEdge(dut.clk)
        await Timer(1, unit="ns")
        if dut.ObiRvalid.value:
            return int(dut.ObiRdata.value)
    raise AssertionError(f"no response for read {hex(addr)}")


async def obi_check_protocol(dut, addr, n=3):
    """OBI rules for an always-ready, one-cycle-response slave.

    - No request: no response, whatever Gnt does.
    - n back-to-back requests (Req held high, one per cycle): exactly
      one Rvalid per accepted request, each one cycle after its grant.
    Leaves the bus idle.
    """
    dut.ObiReq.value = 0
    dut.ObiWe.value = 0
    dut.ObiBe.value = 0xF
    dut.ObiAddr.value = addr
    for _ in range(3):
        await FallingEdge(dut.clk)
        assert not dut.ObiRvalid.value, "Rvalid without a request"

    accepted = 0
    responses = 0
    dut.ObiReq.value = 1
    for _ in range(n):
        await FallingEdge(dut.clk)
        await Timer(1, unit="ns")
        if dut.ObiGnt.value:
            accepted += 1
        if dut.ObiRvalid.value:
            responses += 1
    dut.ObiReq.value = 0
    for _ in range(3):
        await FallingEdge(dut.clk)
        await Timer(1, unit="ns")
        if dut.ObiRvalid.value:
            responses += 1
    assert accepted == n, f"{accepted} of {n} back-to-back requests granted"
    assert responses == accepted, \
        f"{responses} responses for {accepted} accepted requests"

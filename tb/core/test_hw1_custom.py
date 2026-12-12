# Lastni testi za 1. nalogo: robni primeri in posredovanje (forwarding) za Zba/Zbb + Zmmul.
#
#   make MODULE=test_hw1_custom

import random

import cocotb

from rv32i import (program, li, sw, addi, sh1add, sh2add, sh3add, andn, orn,
                   xnor, min_, minu, max_, maxu, clz, cpop, mul, mulh, mulhsu,
                   mulhu)
from hw1_model import BINARY, M32
from hw1_util import SPIN, run, vector_program, budget, check

RNG = random.Random(2026)

SEAM_AND_SIGN_EDGES = [
    0x00000000,
    0x00000001,
    0xFFFFFFFF,
    0x80000000,
    0x7FFFFFFF,
    0x0000FFFF,
    0x00010000,
    0xFFFF0000,
    0x0001FFFF,
    0x80000001,
    0x7FFFFFFE,
]


def _emit(instrs, item):
    """Doda en ukaz ali razširi seznam s seznamom ukazov (npr. ko `li` vrne več ukazov)."""
    if isinstance(item, (list, tuple)):
        instrs.extend(item)
    else:
        instrs.append(item)


def _clz32(val: int) -> int:
    """Referenčni izračun vodilnih ničel za 32-bitno vrednost."""
    val &= M32
    if val == 0:
        return 32
    count = 0
    for bit in range(31, -1, -1):
        if (val >> bit) & 1:
            break
        count += 1
    return count


def _cpop32(val: int) -> int:
    """Referenčni izračun števila prižganih bitov za 32-bitno vrednost."""
    return (val & M32).bit_count()


@cocotb.test()
async def test_custom_edge_matrix(dut):
    """Robni operandi čez ukaze razširitev Zba/Zbb in Zmmul."""
    pairs = [(a, b) for a in SEAM_AND_SIGN_EDGES for b in (0x00000001, 0xFFFFFFFF, 0x80000000, 0x00010000)]
    pairs += [(RNG.getrandbits(32), RNG.getrandbits(32)) for _ in range(10)]

    ops = [
        ("sh1add", sh1add),
        ("sh2add", sh2add),
        ("sh3add", sh3add),
        ("andn", andn),
        ("orn", orn),
        ("xnor", xnor),
        ("min", min_),
        ("minu", minu),
        ("max", max_),
        ("maxu", maxu),
        ("mul", mul),
        ("mulh", mulh),
        ("mulhsu", mulhsu),
        ("mulhu", mulhu),
    ]
    instrs, expected = vector_program(ops, pairs)
    dmem = {}
    await run(dut, program(instrs), dmem, budget(instrs))
    check(dmem, expected)


@cocotb.test()
async def test_custom_mixed_forwarding_chain(dut):
    """Veriga ukazov z mešanjem premika/seštevanja (Zba), množenja (Zmmul) in logike (Zbb)."""
    a = 0x80000003
    b = 0x00010002
    mask = 0x0F0F00FF

    # x1 = a, x2 = b, x3 = maska, x4 = bazni naslov v pomnilniku (0)
    instrs = []
    _emit(instrs, li(1, a))
    _emit(instrs, li(2, b))
    _emit(instrs, li(3, mask))
    _emit(instrs, addi(4, 0, 0))

    # 1. korak: x5 = sh2add(x1, x2)
    _emit(instrs, sh2add(5, 1, 2))
    r5 = BINARY["sh2add"](a, b) & M32

    # 2. korak: x6 = mulhsu(x5, x2) s posredovanim x5
    _emit(instrs, mulhsu(6, 5, 2))
    r6 = BINARY["mulhsu"](r5, b) & M32

    # 3. korak: x7 = andn(x6, x3) s posredovanim x6
    _emit(instrs, andn(7, 6, 3))
    r7 = BINARY["andn"](r6, mask) & M32

    # 4. korak: x8 = mul(x7, x1) s posredovanim x7
    _emit(instrs, mul(8, 7, 1))
    r8 = BINARY["mul"](r7, a) & M32

    # 5. korak: x9 = orn(x8, x2) in x10 = max(x9, x6)
    _emit(instrs, orn(9, 8, 2))
    r9 = BINARY["orn"](r8, b) & M32
    _emit(instrs, max_(10, 9, 6))
    r10 = BINARY["max"](r9, r6) & M32

    # Shrani rezultate v pomnilnik (dmem) na naslove 0..16
    for idx, reg in enumerate((5, 6, 7, 8, 10)):
        _emit(instrs, sw(reg, 4, idx * 4))

    _emit(instrs, SPIN)

    # `check()` v hw1_util.py pričakuje par (pričakovana_vrednost, opis_oznake)
    expected = {
        0: (r5, "chain_sh2add"),
        4: (r6, "chain_mulhsu"),
        8: (r7, "chain_andn"),
        12: (r8, "chain_mul"),
        16: (r10, "chain_max"),
    }
    dmem = {}
    await run(dut, program(instrs), dmem, 400)
    check(dmem, expected)


@cocotb.test()
async def test_custom_unary_edge_values(dut):
    """Preverjanje ukazov clz in cpop na robnih bitnih vzorcih."""
    vals = [
        0x00000000,
        0x00000001,
        0x80000000,
        0x7FFFFFFF,
        0xFFFFFFFF,
        0x0000FFFF,
        0xFFFF0000,
        0x55555555,
        0xAAAAAAAA,
    ]
    instrs = []
    _emit(instrs, addi(4, 0, 0))
    expected = {}
    addr = 0

    for val in vals:
        _emit(instrs, li(1, val))
        _emit(instrs, clz(2, 1))
        _emit(instrs, sw(2, 4, addr))
        expected[addr] = (_clz32(val) & M32, f"clz(0x{val:08X})")
        addr += 4

        _emit(instrs, cpop(3, 1))
        _emit(instrs, sw(3, 4, addr))
        expected[addr] = (_cpop32(val) & M32, f"cpop(0x{val:08X})")
        addr += 4

    _emit(instrs, SPIN)
    dmem = {}
    await run(dut, program(instrs), dmem, 500)
    check(dmem, expected)

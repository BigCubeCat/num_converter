"""Functional tests for the SystemVerilog base-conversion processor."""

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

BASES = {
    0: 2,   # binary
    1: 8,   # octal
    2: 10,  # decimal
    3: 16,  # hexadecimal
}


def encode(value: int, base: int) -> tuple[int, int, int, int, int]:
    """Split a non-negative integer into four little-endian base digits."""
    if value < 0:
        raise ValueError("value must be non-negative")

    digits = []
    remainder = value
    for _ in range(4):
        digits.append(remainder % base)
        remainder //= base

    overflow = int(remainder != 0)
    return digits[0], digits[1], digits[2], digits[3], overflow


def decode(dut, base: int) -> int:
    """Reconstruct the integer represented by the DUT's four output digits."""
    return (
        int(dut.out_ones.value)
        + int(dut.out_tens.value) * base
        + int(dut.out_hundreds.value) * base**2
        + int(dut.out_thousands.value) * base**3
    )


async def reset_dut(dut) -> None:
    """Apply the synchronous, active-high reset for two clock cycles."""
    dut.rst.value = 1
    dut.run.value = 0
    dut.input_base.value = 0
    dut.output_base.value = 0
    dut.in_ones.value = 0
    dut.in_tens.value = 0
    dut.in_hundreds.value = 0
    dut.in_thousands.value = 0
    dut.in_overflow.value = 0

    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.rst.value = 0

    # Let the first non-reset rising edge settle before reading outputs.
    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.done.value) == 0, "done must be low after reset"
    assert int(dut.out_ones.value) == 0
    assert int(dut.out_tens.value) == 0
    assert int(dut.out_hundreds.value) == 0
    assert int(dut.out_thousands.value) == 0
    assert int(dut.out_overflow.value) == 0


async def do_convert(
    dut,
    value: int,
    input_base_code: int,
    output_base_code: int,
    input_overflow: int = 0,
) -> tuple[int, int]:
    """Drive one request and return (converted_value, output_overflow).

    Inputs and RUN are changed on the falling edge. The DUT captures the
    request on the next rising edge, avoiding read/write phase races.
    """
    input_base = BASES[input_base_code]
    output_base = BASES[output_base_code]
    ones, tens, hundreds, thousands, encoded_overflow = encode(value, input_base)

    if encoded_overflow:
        raise ValueError(
            f"{value} does not fit in four base-{input_base} digits; "
            "pass the low four digits and set input_overflow explicitly"
        )

    await FallingEdge(dut.clk)
    dut.run.value = 0
    dut.input_base.value = input_base_code
    dut.output_base.value = output_base_code
    dut.in_ones.value = ones
    dut.in_tens.value = tens
    dut.in_hundreds.value = hundreds
    dut.in_thousands.value = thousands
    dut.in_overflow.value = input_overflow

    # RUN is a rising-edge request. Keep all data stable until the next edge.
    dut.run.value = 1
    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.done.value) == 1, "done was not asserted after RUN rising edge"

    result = decode(dut, output_base)
    result_overflow = int(dut.out_overflow.value)

    # Lower RUN and allow the edge detector to re-arm for the next request.
    await FallingEdge(dut.clk)
    dut.run.value = 0
    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.done.value) == 0, "done must be a one-cycle pulse"
    return result, result_overflow


@cocotb.test()
async def test_processor(dut) -> None:
    """Exercise every input/output base pair and output overflow handling."""
    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start(start_high=False))
    await reset_dut(dut)

    # Include representative values and the largest value that fits in the
    # source representation. Every pair of bases is checked.
    common_values = (0, 1, 2, 7, 10, 15, 16, 255, 999, 4095)

    for input_code, input_base in BASES.items():
        max_input = input_base**4 - 1
        values = sorted({value for value in common_values if value <= max_input} | {max_input})

        for output_code, output_base in BASES.items():
            for value in values:
                result, overflow = await do_convert(
                    dut, value, input_code, output_code
                )
                expected_result = value % (output_base**4)
                expected_overflow = int(value >= output_base**4)

                assert (result, overflow) == (expected_result, expected_overflow), (
                    f"base {input_base} -> base {output_base}, value={value}: "
                    f"got value={result}, overflow={overflow}; "
                    f"expected value={expected_result}, overflow={expected_overflow}"
                )

    # The input overflow flag must propagate even when the lower four digits
    # themselves fit in the destination base.
    for input_code in BASES:
        for output_code in BASES:
            result, overflow = await do_convert(
                dut, 1, input_code, output_code, input_overflow=1
            )
            assert result == 1
            assert overflow == 1, (
                f"in_overflow was not propagated for {input_code} -> {output_code}"
            )

    # Explicit boundary cases from the original test suite.
    result, overflow = await do_convert(dut, 0xFFFF, 3, 2)
    assert (result, overflow) == (5535, 1), "hex 0xFFFF -> decimal must overflow"

    result, overflow = await do_convert(dut, 16, 2, 0)
    assert (result, overflow) == (0, 1), "decimal 16 -> four binary digits must overflow"

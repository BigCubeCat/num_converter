
"""Functional tests for the 16-digit base-conversion processor."""

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge


BASES = {
    0: 2,   # binary
    1: 8,   # octal
    2: 10,  # decimal
}

DIGIT_COUNT = 16


def encode(value: int, base: int) -> tuple[int, int]:
    """
    Encode an integer into 16 base digits.

    Each digit occupies 4 bits.
    The least significant digit is stored in bits [3:0].

    Returns:
        (packed_digits, overflow)
    """
    if value < 0:
        raise ValueError("value must be non-negative")

    packed = 0
    remainder = value

    for i in range(DIGIT_COUNT):
        digit = remainder % base
        remainder //= base

        packed |= digit << (4 * i)

    overflow = int(remainder != 0)

    return packed, overflow


def decode(dut) -> int:
    """Read the 64-bit hexadecimal result."""
    return int(dut.out_hex.value)


async def reset_dut(dut) -> None:
    """Apply synchronous, active-high reset for two clock cycles."""

    dut.rst.value = 1
    dut.run.value = 0
    dut.input_base.value = 0
    dut.in_digits.value = 0
    dut.in_overflow.value = 0

    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)

    await FallingEdge(dut.clk)
    dut.rst.value = 0

    # Wait for the first non-reset rising edge.
    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.done.value) == 0, "done must be low after reset"
    assert int(dut.out_hex.value) == 0
    assert int(dut.out_overflow.value) == 0


async def do_convert(
    dut,
    value: int,
    input_base_code: int,
    input_overflow: int = 0,
) -> tuple[int, int]:
    """
    Execute one conversion request.

    Returns:
        (converted_value, output_overflow)

    Inputs and RUN are changed on the falling edge.
    The DUT captures the request on the next rising edge.
    """

    input_base = BASES[input_base_code]

    packed_digits, encoded_overflow = encode(value, input_base)

    if encoded_overflow:
        raise ValueError(
            f"{value} does not fit in 16 base-{input_base} digits"
        )

    await FallingEdge(dut.clk)

    dut.run.value = 0
    dut.input_base.value = input_base_code
    dut.in_digits.value = packed_digits
    dut.in_overflow.value = input_overflow

    # Start conversion.
    dut.run.value = 1

    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.done.value) == 1, (
        "done was not asserted after RUN rising edge"
    )

    result = decode(dut)
    result_overflow = int(dut.out_overflow.value)

    # Lower RUN and re-arm the edge detector.
    await FallingEdge(dut.clk)
    dut.run.value = 0

    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.done.value) == 0, (
        "done must be a one-cycle pulse"
    )

    return result, result_overflow


@cocotb.test()
async def test_processor(dut) -> None:
    """Test conversion from binary, octal and decimal to hexadecimal."""

    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start(start_high=False))

    await reset_dut(dut)

    # ---------------------------------------------------------------
    # Common test values
    # ---------------------------------------------------------------
    common_values = (
        0,
        1,
        2,
        7,
        10,
        15,
        16,
        255,
        999,
        4095,
        65535,
    )

    # ---------------------------------------------------------------
    # Test all supported input bases
    # ---------------------------------------------------------------
    for input_code, input_base in BASES.items():

        # Maximum number representable by 16 input digits.
        max_input = input_base**DIGIT_COUNT - 1

        values = sorted(
            {
                value
                for value in common_values
                if value <= max_input
            }
            | {
                max_input,
                max_input - 1,
            }
        )

        for value in values:

            result, overflow = await do_convert(
                dut,
                value,
                input_code,
            )

            expected_result = value
            expected_overflow = 0

            assert (result, overflow) == (
                expected_result,
                expected_overflow,
            ), (
                f"Input base: {input_base}, "
                f"value: {value}, "
                f"got: 0x{result:016X}, "
                f"overflow: {overflow}; "
                f"expected: 0x{expected_result:016X}, "
                f"overflow: {expected_overflow}"
            )

    # ---------------------------------------------------------------
    # Test input overflow propagation
    # ---------------------------------------------------------------
    for input_code, input_base in BASES.items():

        result, overflow = await do_convert(
            dut,
            value=1,
            input_base_code=input_code,
            input_overflow=1,
        )

        assert result == 1, (
            f"Unexpected result for base {input_base}: "
            f"0x{result:016X}"
        )

        assert overflow == 1, (
            f"in_overflow was not propagated for base {input_base}"
        )

    # ---------------------------------------------------------------
    # Explicit boundary cases
    # ---------------------------------------------------------------

    # 16 binary digits: 1111111111111111
    result, overflow = await do_convert(
        dut,
        value=2**16 - 1,
        input_base_code=0,
    )

    assert result == 0xFFFF
    assert overflow == 0

    # 16 octal digits: 7777777777777777
    result, overflow = await do_convert(
        dut,
        value=8**16 - 1,
        input_base_code=1,
    )

    assert result == 0x0000FFFFFFFFFFFF
    assert overflow == 0

    # 16 decimal digits: 9999999999999999
    result, overflow = await do_convert(
        dut,
        value=10**16 - 1,
        input_base_code=2,
    )

    assert result == 0x002386F26FC0FFFF
    assert overflow == 0

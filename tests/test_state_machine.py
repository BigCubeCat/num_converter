
"""Functional tests for the SystemVerilog state_machine."""

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge


# ---------------------------------------------------------------
# Keyboard codes
# ---------------------------------------------------------------

KEY_A = 0xA
KEY_B = 0xB
KEY_C = 0xC
KEY_D = 0xD
KEY_HASH = 0xF

# Base selection
BASES = {
    KEY_A: 2,
    KEY_B: 8,
    KEY_C: 10,
}

DIGIT_COUNT = 16


# ---------------------------------------------------------------
# Keyboard interaction
# ---------------------------------------------------------------

async def press_key(dut, key: int) -> None:
    """
    Simulate one key press.

    key_valid is asserted for one clock cycle.
    Inputs are changed on the falling edge to avoid races.
    """

    await FallingEdge(dut.clk)

    dut.key_code.value = key
    dut.key_valid.value = 1

    await RisingEdge(dut.clk)
    await ReadOnly()

    # Release the key.
    await FallingEdge(dut.clk)

    dut.key_valid.value = 0

    await RisingEdge(dut.clk)
    await ReadOnly()


async def enter_digits(dut, digits: list[int]) -> None:
    """Enter a sequence of numeric keys."""

    for digit in digits:
        if not 0 <= digit <= 9:
            raise ValueError(f"Invalid keyboard digit: {digit}")

        await press_key(dut, digit)


async def select_base(dut, base_code: int) -> None:
    """Select the input number base using A, B or C."""

    if base_code not in BASES:
        raise ValueError(f"Invalid base selection: {base_code}")

    await press_key(dut, base_code)


async def wait_for_result(dut, timeout: int = 5) -> int:
    """
    Wait until display_valid becomes high.

    Returns the 64-bit hexadecimal result.
    """

    for _ in range(timeout):

        if int(dut.display_valid.value):
            return int(dut.display_hex.value)

        await RisingEdge(dut.clk)
        await ReadOnly()

    raise AssertionError(
        "Timeout: state_machine did not produce a result"
    )


# ---------------------------------------------------------------
# Reset and output checks
# ---------------------------------------------------------------

async def reset_dut(dut) -> None:
    """Apply synchronous, active-high reset."""

    dut.rst.value = 1
    dut.key_valid.value = 0
    dut.key_code.value = 0

    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)

    await FallingEdge(dut.clk)
    dut.rst.value = 0

    await RisingEdge(dut.clk)
    await ReadOnly()

    assert int(dut.display_hex.value) == 0
    assert int(dut.display_valid.value) == 0
    assert int(dut.digits_entered.value) == 0


def check_result(dut, expected: int) -> None:
    """Check the displayed hexadecimal result."""

    actual = int(dut.display_hex.value)

    assert int(dut.display_valid.value) == 1, (
        "display_valid must be high"
    )

    assert actual == expected, (
        f"Incorrect result: "
        f"got 0x{actual:016X}, "
        f"expected 0x{expected:016X}"
    )


def check_digit_count(dut, expected: int) -> None:
    """Check the number of entered digits."""

    actual = int(dut.digits_entered.value)

    assert actual == expected, (
        f"Incorrect digit count: "
        f"got {actual}, expected {expected}"
    )


async def return_to_start(dut) -> None:
    """
    Press any key while displaying a result.

    According to the current FSM implementation,
    this returns the machine to WAIT_BASE.
    """

    await press_key(dut, 0x0)

    assert int(dut.display_valid.value) == 0
    assert int(dut.display_hex.value) == 0
    check_digit_count(dut, 0)


# ---------------------------------------------------------------
# Main test
# ---------------------------------------------------------------

@cocotb.test()
async def test_state_machine(dut) -> None:
    """Test keyboard input, state transitions and base conversion."""

    clock = Clock(dut.clk, 10, unit="ns")
    cocotb.start_soon(clock.start(start_high=False))

    await reset_dut(dut)


    # -----------------------------------------------------------
    # 1. Check that numeric keys are ignored before base selection
    # -----------------------------------------------------------

    await press_key(dut, 1)
    await press_key(dut, 5)
    await press_key(dut, KEY_D)

    check_digit_count(dut, 0)

    assert int(dut.display_valid.value) == 0


    # -----------------------------------------------------------
    # 2. Binary input: A -> 1011 -> D
    #
    # 1011 (binary) = 11 (decimal) = B (hexadecimal)
    # -----------------------------------------------------------

    await select_base(dut, KEY_A)

    # D must not finish an empty input.
    await press_key(dut, KEY_D)

    check_digit_count(dut, 0)
    assert int(dut.display_valid.value) == 0

    # Invalid binary digits must be ignored.
    await press_key(dut, 2)
    await press_key(dut, 7)

    # Letters A, B and C are also ignored during digit input.
    await press_key(dut, KEY_A)
    await press_key(dut, KEY_B)
    await press_key(dut, KEY_C)

    check_digit_count(dut, 0)

    # Enter 1011.
    await enter_digits(dut, [1, 0, 1, 1])

    check_digit_count(dut, 4)

    # Finish input.
    await press_key(dut, KEY_D)

    result = await wait_for_result(dut)

    check_result(dut, 0xB)


    # -----------------------------------------------------------
    # 3. Octal input: B -> 7777 -> D
    #
    # 7777 (octal) = 4095 (decimal) = FFF (hexadecimal)
    # -----------------------------------------------------------

    await return_to_start(dut)

    await select_base(dut, KEY_B)

    # Invalid octal digits must be ignored.
    await press_key(dut, 8)
    await press_key(dut, 9)

    check_digit_count(dut, 0)

    await enter_digits(dut, [7, 7, 7, 7])

    check_digit_count(dut, 4)

    await press_key(dut, KEY_D)

    result = await wait_for_result(dut)

    check_result(dut, 0xFFF)


    # -----------------------------------------------------------
    # 4. Decimal input: C -> 12345 -> D
    #
    # 12345 (decimal) = 3039 (hexadecimal)
    # -----------------------------------------------------------

    await return_to_start(dut)

    await select_base(dut, KEY_C)

    await enter_digits(dut, [1, 2, 3, 4, 5])

    check_digit_count(dut, 5)

    await press_key(dut, KEY_D)

    result = await wait_for_result(dut)

    check_result(dut, 0x3039)


    # -----------------------------------------------------------
    # 5. Reset during input
    # -----------------------------------------------------------

    await return_to_start(dut)

    await select_base(dut, KEY_C)

    await enter_digits(dut, [1, 2, 3, 4])

    check_digit_count(dut, 4)

    # Press # to reset.
    await press_key(dut, KEY_HASH)

    check_digit_count(dut, 0)

    assert int(dut.display_valid.value) == 0
    assert int(dut.display_hex.value) == 0


    # -----------------------------------------------------------
    # 6. Automatic completion after 16 binary digits
    #
    # 1111111111111111 (binary) = FFFF (hexadecimal)
    # -----------------------------------------------------------

    await select_base(dut, KEY_A)

    await enter_digits(dut, [1] * 16)

    check_digit_count(dut, 16)

    # No D key is pressed.
    # The processor must start automatically.

    result = await wait_for_result(dut)

    check_result(dut, 0xFFFF)


    # -----------------------------------------------------------
    # 7. Automatic completion after 16 octal digits
    #
    # 7777777777777777 (octal) = FFFFFFFFFFFF (hexadecimal)
    # -----------------------------------------------------------

    await return_to_start(dut)

    await select_base(dut, KEY_B)

    await enter_digits(dut, [7] * 16)

    check_digit_count(dut, 16)

    result = await wait_for_result(dut)

    check_result(dut, 0x0000FFFFFFFFFFFF)


    # -----------------------------------------------------------
    # 8. Automatic completion after 16 decimal digits
    #
    # 9999999999999999 (decimal)
    # = 002386F26FC0FFFF (hexadecimal)
    # -----------------------------------------------------------

    await return_to_start(dut)

    await select_base(dut, KEY_C)

    await enter_digits(dut, [9] * 16)

    check_digit_count(dut, 16)

    result = await wait_for_result(dut)

    check_result(dut, 0x002386F26FC0FFFF)


    # -----------------------------------------------------------
    # 9. Reset while displaying the result
    # -----------------------------------------------------------

    await press_key(dut, KEY_HASH)

    check_digit_count(dut, 0)

    assert int(dut.display_valid.value) == 0
    assert int(dut.display_hex.value) == 0


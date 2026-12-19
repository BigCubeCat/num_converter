# SystemVerilog FPGA Base-Conversion calculator

A small calculator for the XC7A15T Artix-7 training board
(part xc7a15tftg256-1, 12 MHz system clock).

It accepts a number typed on the 4x4 matrix keypad in base 2,
8 or 10, converts it to a 64-bit value, and displays the result
in hexadecimal on the four 7-segment indicators.

Notes and limitations:

  - Leading zeros are not shown: display_controller determines the
    number length from the highest non-zero nibble, so 0012 is
    displayed as 12.
  - The keypad decoder assumes the board's actual rows/columns wiring
    (transposed relative to the manual's matrix drawing); if the
    keypad is re-wired, adjust the argument order in keyboard.sv.
  - in_overflow of the processor is tied to 0 because overflow is
    impossible for 16 digits in base 2, 8 or 10.

# Repo structure

The files containing the logical part are repeated in rtl and num_converter. In rtl, there are tests for the logical part, and in num_converter, there are files for Vivado.

# Device

Full Description see in metodichka by Minaev


# Architecture

Files:

  board_top.sv           Top level: reset synchronizer, instantiates
                         all blocks, connects external pins.
  keyboard.sv            Matrix keypad scanner with debounce.
  state_machine.sv       Main FSM controlling input and display.
  processor.sv           Converts entered digits to a 64-bit value.
  display_controller.sv  Drives the four 7-segment indicators.
  board_top.xdc          Pin and clock constraints.

Blocks in detail:

  board_top
    Connects the external pins to the internal modules. Contains a
    two-flip-flop reset synchronizer: the active-low reset_n button
    (pin M16) is synchronized to the 12 MHz clock (pin F5) and used
    as an active-high internal rst for every block.

  keyboard
    Scans the 4x4 matrix. Drives one row high at a time (the other
    rows are high-impedance), synchronizes the column inputs with
    two flip-flops, decodes the pressed key and suppresses contact
    bounce (DEBOUNCE_FRAMES = 3 full scan frames). On a confirmed
    press it emits a single-clock key_valid pulse and a 4-bit
    key_code.

    Keypad layout (rows top to bottom):

      row0:  1  2  3  A
      row1:  4  5  6  B
      row2:  7  8  9  C
      row3:  *  0  #  D

    Note: the decoder is configured for the actual keypad wiring on
    this board. Rows and columns are transposed relative to the
    matrix drawing in the board manual, so decode_key is called with
    transposed arguments. The layout above is what the user sees on
    the keys.

  state_machine
    The controller. Four states:

    WAIT_BASE
      Waits for a base selection: A = binary, B = octal, C = decimal.
      Any other key is ignored. Display is blank.

    ENTER_DIGITS
      Accepts digits 0..9 that are valid for the selected base
      (0-1 for binary, 0-7 for octal, 0-9 for decimal). Each accepted
      digit is shifted into a 64-bit shift register (16 digits max).
      Invalid digits are ignored. While in this state the already
      entered digits are shown on the display (blank while nothing
      valid has been entered). D finishes input early; the 16th
      digit finishes input automatically. # resets the whole device
      from any state.

    WAIT_PROCESSOR
      Waits for processor.done, then latches the result and raises
      display_valid.

    SHOW_RESULT
      Shows the result; any key returns to WAIT_BASE.

  processor
    On the rising edge of run, converts the 16-digit input register
    to a 64-bit binary value: value = value * base + digit for all
    digits, MSB first. The result is already a binary number, so its
    16 hex digits are exactly the 64 bits. Outputs out_hex,
    out_overflow and a one-cycle done pulse. Overflow input is tied
    to 0: 16 digits in base 2, 8 or 10 cannot exceed 2^64, so
    overflow never happens in this design.

  display_controller
    Drives the four indicators, 8 bits each (abcdefgh, active high,
    h = decimal point, always off). The number of significant hex
    digits is computed as the position of the highest non-zero
    nibble. If the number has 4 digits or fewer it is right-aligned
    and static; if it has more, it scrolls one digit every 350 ms
    through a 4-digit window, and after the last digit the window
    passes through blank positions before restarting.


# Tests

The Cocotb testbench targets the `processor` module in `rtl/processor.sv`.
The `main.sv` file currently contains an unrelated example counter and is not
part of this simulation.

## Requirements

- Verilator 5.036 or newer
- Cocotb 2.x
- GTKWave (to inspect waveforms)
- GNU Make and a C++ compiler

On Arch Linux, install the simulator and waveform viewer with:

```sh
sudo pacman -S verilator gtkwave make gcc
```

Create a Python environment and install Cocotb:

```sh
python -m venv .venv
source .venv/bin/activate
python -m pip install 'cocotb>=2.0,<3.0'
```

## Run the tests

Run from this directory (the directory containing this Makefile):

```sh
make
```

The Makefile selects `processor` as the simulation top-level, loads
`tests/test_processor.py`, and enables Verilator FST tracing. A waveform file
named `dump.fst` is produced by the simulator.

Open the waveform with:

```sh
make wave
```

or locate it and open it directly:

```sh
find . -name dump.fst -type f
# Then: gtkwave <path-to-dump.fst>
```

After changing the simulator or its compile options, rebuild from a clean
state:

```sh
make clean
make
```

## Number format

Each value consists of four base digits (`ones`, `tens`, `hundreds`,
`thousands`), least-significant digit first. Base selector values are:

| Selector | Base |
|---|---:|
| `2'b00` | 2 |
| `2'b01` | 8 |
| `2'b10` | 10 |
| `2'b11` | 16 |

The `in_overflow` flag is propagated to `out_overflow`. The processor also
sets `out_overflow` when the converted value does not fit in four output digits.
The RTL assumes that each input digit is valid for the selected input base.


# BUILDING AND LOADING ON THE BOARD

## Requirements:
  - Vivado (the project was built with 2026.1).
  - USB cable to the board (connector J2).
  - Board powered from USB.

## Building
Create the Vivado project:

  1. Create New Project -> RTL Project. The project path must contain
     only Latin letters, digits and underscores - no spaces or
     Cyrillic.
  2. On the Add Sources step add all .sv files: board_top.sv,
     state_machine.sv, processor.sv, keyboard.sv,
     display_controller.sv. Set the top module to board_top.
  3. Add the constraints file (.xdc with the pin assignments above)
     via Add or create constraints.
  4. On Default Part select xc7a15tftg256-1 (the FTG256 package -
     check the marking on the chip; it is not the CSG324 variant).
  5. Open Window -> Device Properties and set the configuration bank
     properties required by the board manual:

       CONFIG_VOLTAGE = 3.3
       CFGBVS         = VCCO

     Without these the bitstream may not configure the device
     correctly.

Generate the bitstream:

  Run Flow Navigator -> Generate Bitstream. Vivado performs
  Synthesis, Implementation and write_bitstream automatically. A
  clean run ends with:

    DRC finished with 0 Errors
    ...
    Writing bitstream ./board_top.bit...
    INFO: [Vivado 12-1842] Bitgen Completed Successfully.

  The resulting board_top.bit is about 2.1 MB and is located in
  <project>.runs/impl_1/.

  Important practical note: in Vivado 2026.1 the GUI sometimes hangs
  after write_bitstream has already finished (the log shows "Bitgen
  Completed Successfully", but the window stays busy). Do NOT press
  Cancel in that state - Cancel removes the generated .bit file even
  though it was already complete. Instead:

    - wait until the log reports completion and the file
      board_top.bit exists in impl_1 with a non-zero size;
    - if the GUI is still stuck, close it via Task Manager - the
      .bit file is already on disk and is self-contained;
    - to avoid the hang entirely, generate the bitstream from the
      Tcl console or in batch mode using the routed checkpoint:

        open_checkpoint <project>/<name>.runs/impl_1/board_top_routed.dcp
        write_bitstream -force <path>/board_top.bit

  Always copy the finished .bit to a separate folder before further
  work.

## Loading on the board
Program the board (SRAM - temporary):

  1. Connect the board over USB.
  2. In Vivado open Open Hardware Manager -> Open Target ->
     Auto Connect. The device should appear as xc7a15t_0.
  3. Right-click the device -> Program Device, point Bitstream file
     at board_top.bit, press Program.
  4. The DONE LED on the board lights up. The configuration now lives
     in FPGA SRAM and will be lost when power is removed.

  If the board is not detected, install the Vivado cable drivers (run
  the installer from the Vivado installation directory as
  administrator) and check the USB cable/port.

Program the configuration flash (optional, permanent):

  To make the design start automatically on power-up, write the
  bitstream into the on-board SPI flash:

  1. Tools -> Generate Memory Configuration File, format MCS, choose
     the flash device type matching the board.
  2. In Hardware Manager right-click the FPGA -> Add Configuration
     Memory Device, select the same flash type.
  3. Right-click the flash -> Program Configuration Memory Device,
     select the generated .mcs, program.

  After this the FPGA loads the design from flash every time the
  board is powered.

Quick test after programming:

  1. Press C (decimal base). Display stays blank until the first
     valid digit.
  2. Enter a few digits, e.g. 1 2 3 - the indicators show the entered
     digits as you type.
  3. Press D - the result appears in hex (0x7B). Numbers longer than
     4 hex digits scroll automatically.
  4. Press any key to return to base selection; # resets the device
     from any state.
  5. A + 1 0 1 1 + D gives 0xB; B + 7 7 7 + D gives 0x1FF.


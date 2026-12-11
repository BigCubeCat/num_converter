# SystemVerilog base converter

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

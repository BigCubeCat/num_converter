# Clock 12 MHz

set_property PACKAGE_PIN F5 [get_ports clk_12mhz]
set_property IOSTANDARD LVCMOS33 [get_ports clk_12mhz]

create_clock -period 83.333 -name sys_clk [get_ports clk_12mhz]


# Reset: P9, active low

set_property PACKAGE_PIN M16 [get_ports reset_n]
set_property IOSTANDARD LVCMOS33 [get_ports reset_n]


# Matrix

set_property PACKAGE_PIN P10 [get_ports {keypad_rows[0]}]
set_property PACKAGE_PIN R11 [get_ports {keypad_rows[1]}]
set_property PACKAGE_PIN T12 [get_ports {keypad_rows[2]}]
set_property PACKAGE_PIN R12 [get_ports {keypad_rows[3]}]

set_property PACKAGE_PIN T13 [get_ports {keypad_cols[0]}]
set_property PACKAGE_PIN R13 [get_ports {keypad_cols[1]}]
set_property PACKAGE_PIN T14 [get_ports {keypad_cols[2]}]
set_property PACKAGE_PIN P14 [get_ports {keypad_cols[3]}]

set_property IOSTANDARD LVCMOS33 [get_ports {keypad_rows[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports {keypad_cols[*]}]


# 7 segment display UL1
# seg[7:0] = abcdefgh

set_property PACKAGE_PIN C1 [get_ports {seg[0]}]
set_property PACKAGE_PIN C2 [get_ports {seg[1]}]
set_property PACKAGE_PIN C3 [get_ports {seg[2]}]
set_property PACKAGE_PIN F2 [get_ports {seg[3]}]
set_property PACKAGE_PIN E1 [get_ports {seg[4]}]
set_property PACKAGE_PIN D3 [get_ports {seg[5]}]
set_property PACKAGE_PIN E2 [get_ports {seg[6]}]
set_property PACKAGE_PIN B1 [get_ports {seg[7]}]


# 7 segment display UL2
# seg[7:0] = abcdefgh
# seg[15:8] = abcdefgh

set_property PACKAGE_PIN B6 [get_ports {seg[8]}]
set_property PACKAGE_PIN C7 [get_ports {seg[9]}]
set_property PACKAGE_PIN A8 [get_ports {seg[10]}]
set_property PACKAGE_PIN A3 [get_ports {seg[11]}]
set_property PACKAGE_PIN A4 [get_ports {seg[12]}]
set_property PACKAGE_PIN A5 [get_ports {seg[13]}]
set_property PACKAGE_PIN B5 [get_ports {seg[14]}]
set_property PACKAGE_PIN B7 [get_ports {seg[15]}]


# 7 segment display UL3
# seg[23:16] = abcdefgh

set_property PACKAGE_PIN B11 [get_ports {seg[16]}]
set_property PACKAGE_PIN A12 [get_ports {seg[17]}]
set_property PACKAGE_PIN A13 [get_ports {seg[18]}]
set_property PACKAGE_PIN C8 [get_ports {seg[19]}]
set_property PACKAGE_PIN A9 [get_ports {seg[20]}]
set_property PACKAGE_PIN B10 [get_ports {seg[21]}]
set_property PACKAGE_PIN A10 [get_ports {seg[22]}]
set_property PACKAGE_PIN B12 [get_ports {seg[23]}]


# 7 segment display UL4
# seg[31:24] = abcdefgh

set_property PACKAGE_PIN C16 [get_ports {seg[24]}]
set_property PACKAGE_PIN D15 [get_ports {seg[25]}]
set_property PACKAGE_PIN E15 [get_ports {seg[26]}]
set_property PACKAGE_PIN A14 [get_ports {seg[27]}]
set_property PACKAGE_PIN B15 [get_ports {seg[28]}]
set_property PACKAGE_PIN B16 [get_ports {seg[29]}]
set_property PACKAGE_PIN A15 [get_ports {seg[30]}]
set_property PACKAGE_PIN D16 [get_ports {seg[31]}]


# I/O standard for displays

set_property IOSTANDARD LVCMOS33 [get_ports {seg[*]}]

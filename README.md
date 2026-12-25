# UART Transmitter and Receiver in VHDL

An FPGA learning project implementing Universal Asynchronous Receiver/Transmitter (UART) serial communication using VHDL and finite-state machines.

## Features
- 8N1 serial communication: 8 data bits, no parity, 1 stop bit
- 100 MHz system clock
- Configurable baud rate (115200 default)
- LSB-first transmission
- Receiver input synchronization
- False-start rejection and framing-error detection
- Self-checking testbench

## Working Principle
The transmitter converts parallel data into a serial frame containing a start bit, eight data bits and a stop bit. The receiver samples the incoming signal and reconstructs the original byte.

## Project Files
- [UART Transmitter](uart_tx.vhd)
- [UART Receiver](uart_rx.vhd)
- [VHDL Testbench](tb_uart.vhd)
- [Simulation Test Results](uart-test-results.txt)

## Simulation Waveform
![UART behavioral simulation](uart-simulation-dark.png)

The waveform shows transmission and reception of byte 0x96 using the accelerated testbench.

## Verification Results
- All 256 byte values passed at the accelerated test rate.
- Default 115200 baud operation verified.
- Start/stop bits, framing errors and reset recovery tested.
- Both RTL modules passed generic logic synthesis.

This is an AI-assisted VHDL learning project verified using GHDL simulation. Physical FPGA implementation remains future work.

## Technologies
VHDL | FPGA | UART | FSM | RTL Design | Digital Communication | GHDL

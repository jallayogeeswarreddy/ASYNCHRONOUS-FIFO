# Asynchronous FIFO Design Using Verilog

## Overview

This project implements an **8-bit wide, 8-depth Asynchronous FIFO (First-In First-Out)** using Verilog HDL.

An asynchronous FIFO is used to transfer data between two independent clock domains. Unlike a synchronous FIFO, the read and write operations are controlled by separate clocks.

This implementation uses:

- Independent read and write clock domains.
- Binary and Gray-code pointer architecture.
- Two-stage synchronizers for clock-domain crossing (CDC).
- Separate reset synchronizers for both clock domains.
- Gray-code-based full and empty flag generation.
- A self-checking testbench with a reference model.

## Design Specifications

| Parameter               | Specification                                                         |
| ----------------------- | --------------------------------------------------------------------- |
| FIFO Type               | Asynchronous FIFO                                                     |
| Data Width              | 8 bits                                                                |
| FIFO Depth              | 8 locations                                                           |
| Total Storage           | 64 bits                                                               |
| Write Clock             | Independent (`w_clk`)                                                 |
| Read Clock              | Independent (`r_clk`)                                                 |
| Write Pointer           | 4-bit binary                                                          |
| Read Pointer            | 4-bit binary                                                          |
| Pointer Encoding        | Binary and Gray code                                                  |
| Pointer Synchronization | Two-stage synchronizer                                                |
| Reset                   | Active-high asynchronous external reset with synchronized deassertion |
| HDL                     | Verilog / SystemVerilog                                               |

## Architecture

The design consists of six modules.

### 1. ASYNC_FIFO_8_8_TOP

The top-level module integrates the FIFO memory, read and write controllers, pointer synchronizers, and reset synchronizers.

### 2. w_control

Controls FIFO write operations in the write clock domain.

Responsibilities:

- Generates the next binary write pointer.
- Converts the binary write pointer into Gray code.
- Determines whether a write operation is accepted.
- Generates the FIFO full flag.

### 3. r_control

Controls FIFO read operations in the read clock domain.

Responsibilities:

- Generates the next binary read pointer.
- Converts the binary read pointer into Gray code.
- Determines whether a read operation is accepted.
- Generates the FIFO empty flag.

### 4. two_stage_synchronizer

Transfers Gray-coded pointers between the independent clock domains using two flip-flop stages.

Two synchronizer instances are used:

- Write-to-read domain: Synchronizes the write Gray pointer into the read clock domain.
- Read-to-write domain: Synchronizes the read Gray pointer into the write clock domain.

### 5. rst_sync

Provides independent reset synchronization for the write and read clock domains.

The external reset is asserted asynchronously, while its deassertion is synchronized to the respective destination clock.

### 6. FIFO_8_8

Implements the 8-bit × 8-location storage memory.

- Writes are performed using `w_clk`.
- Reads are performed using `r_clk`.
- The lower three pointer bits select the memory location.

## Working Principle

### 1. Binary Pointer Architecture

Both read and write pointers are 4 bits wide.

- The lower three bits select one of the eight FIFO memory locations.
- The most significant bit distinguishes pointer wraparound.

The pointers increment only when their respective operations are accepted.

**Write acceptance:**

```verilog
assign w_accept = w_enb && !full;
```

**Read acceptance:**

```verilog
assign r_accept = r_enb && !empty;
```

### 2. Binary-to-Gray Conversion

Binary pointers are converted into Gray code before crossing clock domains.

The conversion equation is:

[
G = B \oplus (B >> 1)
]

Verilog implementation:

```verilog
assign w_gray_ptr = w_ptr ^ (w_ptr >> 1);
assign r_gray_ptr = r_ptr ^ (r_ptr >> 1);
```

Gray code is used because only one bit changes between consecutive pointer values, reducing the risk of incoherent multi-bit pointer sampling during clock-domain crossing.

### 3. Clock-Domain Crossing

The write Gray pointer is synchronized into the read clock domain.

Similarly, the read Gray pointer is synchronized into the write clock domain.

Each crossing uses a two-stage synchronizer:

```verilog
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sync_ff1 <= 4'b0000;
        sync_ptr <= 4'b0000;
    end
    else begin
        sync_ff1 <= async_ptr;
        sync_ptr <= sync_ff1;
    end
end
```

This reduces the probability of metastability propagating into the destination logic.

### 4. FIFO Full Detection

The full condition is generated in the write clock domain.

The next Gray-coded write pointer is compared against the synchronized read Gray pointer, with its two most significant bits inverted.

```verilog
assign full_next =
    (w_next_gray_ptr ==
     {~r_gray_sync_ptr[3:2],
       r_gray_sync_ptr[1:0]});
```

The full flag is registered on the write clock.

### 5. FIFO Empty Detection

The empty condition is generated in the read clock domain.

The next Gray-coded read pointer is compared against the synchronized write Gray pointer.

```verilog
assign empty_next =
    (w_gray_sync_ptr == r_next_gray_ptr);
```

The empty flag is registered on the read clock.

## Verification

The design is verified using a self-checking testbench.

The testbench includes:

- Independent write and read clock generation.
- Reference memory scoreboard.
- Expected read and write pointer tracking.
- Data integrity checking.
- Reset verification.
- Synchronization latency handling using wait tasks.

### Test Scenarios

| Test Scenario               | Purpose                                                               |
| --------------------------- | --------------------------------------------------------------------- |
| Initial reset               | Initializes FIFO operation                                            |
| Normal write and read       | Verifies basic FIFO functionality                                     |
| Multiple writes and reads   | Verifies sequential data integrity                                    |
| FIFO full condition         | Checks full flag generation                                           |
| Overflow attempt            | Verifies writes are rejected when full                                |
| FIFO empty condition        | Checks empty flag generation                                          |
| Underflow attempt           | Verifies reads are rejected when empty                                |
| Reset during operation      | Checks reset behavior while FIFO contains data                        |
| Pointer wraparound          | Verifies pointer rollover after two complete fill-and-drain sequences |
| Simultaneous read and write | Verifies concurrent operations across independent clock domains       |

### Reference Model

The testbench maintains an expected memory:

```verilog
reg [7:0] exp_mem [7:0];
```

It also maintains expected read and write pointers and expected output data.

The scoreboard compares:

- Expected output data against DUT output data.
- Expected write pointer against the DUT write pointer.
- Expected read pointer against the DUT read pointer.

Additional checks verify FIFO flags during reset, overflow, and underflow scenarios.

## Simulation Results

**Simulator:** Icarus Verilog

**Waveform Viewer:** EPWave

**Compilation Options:** `-Wall -g2012`

Simulation command used in EDA Playground:

```bash
iverilog -Wall -g2012 design.sv testbench.sv
vvp a.out
```

### Final Simulation Result

| Verification Metric | Result     |
| ------------------- | ---------- |
| Scoreboard checks   | 81         |
| Reported errors     | 0          |
| Simulation status   | PASS       |
| VCD generation      | Successful |
| Waveform inspection | Successful |

**Simulation Transcript:**

```text
VCD info: dumpfile ASYNC_FIFO_8_8_TOP.vcd opened for output.

ALL TESTS PASSED
Total checks = 81

$finish called at 2370
```

The simulation completed with 81 scoreboard checks and no reported failures.

## Simulation Waveform

The following waveform was captured using EPWave.

It demonstrates the independent read and write clocks, input and output data, FIFO status flags, read and write enables, and pointer activity.



## Repository Structure

```text
asynchronous-fifo-verilog/
|
|-- src/
|   |-- async_fifo_8_8.sv
|
|-- tb/
|   |-- async_fifo_tb.sv
|
|-- waveforms/
|   |-- README.md
|   |-- async_fifo_waveform.png
|
|-- README.md
|-- LICENSE
|-- .gitignore
```

## Tools Used

- Verilog HDL
- Icarus Verilog
- EDA Playground
- EPWave
- GitHub

## Engineering Notes

- Gray-coded pointer synchronization is used to reduce CDC metastability risks.
- The two-stage synchronizers provide additional settling time in the destination clock domains.
- Full and empty flags are generated independently in their respective clock domains.
- RTL simulation verifies functional behavior but does not prove physical metastability safety or timing closure.
- In an FPGA or ASIC implementation, appropriate CDC and Gray-bus skew constraints are still required.

## Author

Jalla Yogeeswar Reddy

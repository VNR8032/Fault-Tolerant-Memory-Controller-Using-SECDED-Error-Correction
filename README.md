# Fault-Tolerant Memory Controller Using SECDED Error Correction
This project is a SystemVerilog memory controller that uses SECDED(13,8) error correction to protect stored data from bit flips. Normal 8 bit data is encoded into a 13 bit codeword before being stored in memory. On reads, the codeword is decoded so the controller can correct single bit errors and detect double bit errors.

The project started with a SECDED encoder and decoder, then expanded into an ECC protected memory, fault injection, and a background scrubber. The scrubber scans memory, repairs correctable stored faults, and reports uncorrectable faults.

## Project Overview

Radiation and other hardware faults can corrupt stored memory bits. This project models a basic way reliable systems handle that problem by adding error correction around the memory.

The controller can:

* Encode 8 bit data into 13 bit SECDED codewords
* Correct single bit faults
* Detect double bit faults
* Store ECC protected codewords in memory
* Inject persistent faults for verification
* Scrub memory in the background
* Repair correctable stored faults through writeback
* Report uncorrectable faults and their address
* Stall user access when the scrubber needs the memory path

## Architecture

The final design uses a shared encoder and decoder datapath.

```text
User Interface
    |
    v
Shared SECDED Encoder
    |
    v
ECC Protected Memory Array
    |
    v
Shared SECDED Decoder
    |
    v
Read Data / Error Status
```

The scrubber and fault injector are added around this memory path so stored faults can be tested and repaired.

## Main Modules

### `ecc_encoder_8bit.sv`

Encodes 8 bit data into a 13 bit SECDED codeword.

### `ecc_decoder_8bit.sv`

Decodes a 13 bit codeword, corrects single bit errors, detects double bit errors, and outputs status flags.

### `fault_injector.sv`

Flips selected codeword bits for testing.

### `ecc_memory.sv`

Basic ECC protected memory with encoded writes and decoded reads.

### `ecc_fault_memory.sv`

Adds fault injection to test how the memory handles corrupted codewords.

### `memory_scrubber.sv`

Controls the background scrub process by walking through memory addresses and checking for stored faults.

### `ecc_scrub_memory.sv`

Final top level module that combines the memory, ECC logic, fault injection, scrubber, user stall logic, and uncorrectable error reporting.

## Scrubber Behavior

The scrubber is used because waiting for a user read is not always enough. If a single bit fault stays in memory too long, another bit could flip later and turn it into a double bit fault. SECDED can detect that, but it cannot safely repair it.

To prevent this, the scrubber periodically checks memory in the background. If it finds a correctable fault, it re-encodes the corrected data and writes it back. If it finds an uncorrectable fault, it raises a flag and saves the address.

## Verification

The design was verified with self checking SystemVerilog testbenches and GTKWave waveforms. The tests covered clean reads and writes, single bit correction, double bit detection, persistent fault injection, and scrubber repair behavior.

## Current Limitations

This is a small educational RTL project, not a full industrial memory controller. The current design uses 8 bit data, a small simulated memory depth, simple arbitration, and SECDED protection that can only correct one bit and detect two bits.

## Future Improvements

Possible next steps include scaling to 32 bit or 64 bit data, adding error counters, adding interrupt outputs, improving scrubber arbitration, testing on FPGA hardware, and adding more randomized verification. Stronger ECC codes could also be used.

## AI Assistance

I used AI tools during this project as a learning and debugging resource. I used them to understand ECC concepts, review parts of SystemVerilog, debug testbench timing problems, and clean up the README/report. The final RTL, simulations, waveform analysis, and project understanding were still checked and completed by me.

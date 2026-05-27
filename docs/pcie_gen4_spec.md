# PCIe Gen 4 x4 Integrated Controller Specification

## Overview
This document describes the PCIe Gen 4 x4 Integrated Controller implementation in Verilog.

**PCIe Generation:** Gen 4  
**Speed per Lane:** 16 GT/s (Giga Transfers per second)  
**Number of Lanes:** 4 (x4)  
**Total Bandwidth:** 8 GB/s full duplex  
**Encoding:** 8b/10b encoding with simplified lookup table

## Architecture

### Layered Model
The controller implements the PCIe protocol stack in three main layers:

```
┌─────────────────────────────────────┐
│   Transaction Layer (TL)            │
│   - TLP packets                     │
│   - Flow control                    │
├─────────────────────────────────────┤
│   Data Link Layer (DLL)             │
│   - DLLP handling (ACK/NAK/FC)     │
│   - CRC-32 error detection         │
│   - Sequence numbers               │
├─────────────────────────────────────┤
│   Physical Layer (PHY)              │
│   - TX/RX serializers              │
│   - 8b/10b codec                   │
│   - Lane alignment (K28.5)         │
│   - Equalization (CTLE/DFE/AGC)   │
└─────────────────────────────────────┘
```

## Physical Layer (PHY)

### TX Path
- **Function:** Serialization and encoding of outgoing data
- **8b/10b Encoding:** Converts 8-bit data to 10-bit encoded stream
- **De-emphasis:** Reduced signal amplitude for compliance
- **Output:** Parallel data on 4 lanes @ 2.5 GHz clock (serialized to 16 GT/s)

### RX Path
- **Lane Alignment:** Uses K28.5 comma patterns (0xBC) for synchronization
- **Deserializer:** Converts 10-bit serial to 8-bit parallel
- **Equalization:** 
  - CTLE (Continuous-Time Linear Equalizer)
  - DFE (Decision Feedback Equalizer)
  - AGC (Automatic Gain Control)

### K28.5 Comma Character
The K28.5 character (0xBC encoded as 10'b0011111001) is used as a comma pattern for lane boundary detection.

Requirements for lane alignment:
- Minimum 16 consecutive K28.5 patterns detect
- Must occur on lane 0 for x4 configuration
- Guarantees unique bit pattern for detection

## Data Link Layer (DLL)

### DLLP Types
1. **ACK (0x00):** Positive acknowledgment of received TLP
2. **NAK (0x10):** Negative acknowledgment, requires retransmission
3. **FC (0x50):** Flow Control - updates credit counters
4. **PM (0x08):** Power Management

### Flow Control Credits
Three types of credits control transmission:
- **Posted Request Credits:** For Posted TLPs (8 bytes max per packet)
- **Non-Posted Request Credits:** For Non-Posted TLPs
- **Completion Credits:** For Completion TLPs

Default initial values:
- Posted: 64 credits
- Non-Posted: 64 credits  
- Completion: 64 credits

### CRC-32
- **Polynomial:** 0x04C11DB7
- **Initial Value:** 0xFFFFFFFF
- **Applied to:** All TLP packets
- **Detection:** Single-bit error detection

## Transaction Layer (TL)

### TLP Packet Format
```
Byte 0-3:   Header (DW 0)
            - Format [7:5]
            - Type [4:0]
Byte 4-7:   Header (DW 1)
            - TC [6:4] (Traffic Class)
            - Length [9:0]
Byte 8-127: Payload (up to 120 bytes)
```

### Supported TLP Types
- **Memory Read:** Access memory
- **Memory Write:** Write to memory
- **IO Read/Write:** I/O operations
- **Configuration Read/Write:** Device configuration
- **Completion:** Response to Non-Posted requests

## LTSSM State Machine

Link Training and Status State Machine (LTSSM) manages link initialization:

```
┌─────────┐
│ DETECT  │ ← Detect link presence
└────┬────┘
     │
┌────▼────────┐
│ POLLING     │ ← Lane alignment, K28.5 detection
└────┬────────┘
     │
┌────▼────────┐
│ CONFIG      │ ← Complete speed negotiation (Gen 4)
└────┬────────┘
     │
┌────▼────────┐
│ L0 (Active) │ ← Normal operation, transmit TLPs
└────┬────────┘
     │
┌────▼────────┐
│ ERROR       │ ← Link error detected
└─────────────┘
```

## Interface Signals

### Clock & Reset
```verilog
input clk              // 250 MHz reference clock
input rst_n            // Active-low async reset
```

### PHY TX Interface (x4 lanes)
```verilog
output [7:0] tx_data_lane0    // Lane 0 data (8-bit parallel)
output [7:0] tx_data_lane1    // Lane 1 data
output [7:0] tx_data_lane2    // Lane 2 data
output [7:0] tx_data_lane3    // Lane 3 data
output [3:0] tx_valid         // Valid signal per lane
output [3:0] tx_k             // K-character flag per lane
```

### PHY RX Interface (x4 lanes)
```verilog
input [7:0] rx_data_lane0    // Lane 0 received data
input [7:0] rx_data_lane1    // Lane 1 received data
input [7:0] rx_data_lane2    // Lane 2 received data
input [7:0] rx_data_lane3    // Lane 3 received data
input [3:0] rx_valid         // Valid signal per lane
input [3:0] rx_k             // K-character per lane
```

### User TX Interface (TLP)
```verilog
input tx_tlp_valid          // TLP packet valid
output tx_tlp_ready         // Ready to accept TLP
input [127:0] tx_tlp_data   // 128-bit TLP data
input [3:0] tx_tlp_first    // First byte indicators
input [3:0] tx_tlp_last     // Last byte indicators
```

### User RX Interface (TLP)
```verilog
output rx_tlp_valid         // Received TLP valid
input rx_tlp_ready          // Ready to accept RX TLP
output [127:0] rx_tlp_data  // 128-bit TLP data
output [3:0] rx_tlp_first   // First byte indicators
output [3:0] rx_tlp_last    // Last byte indicators
```

### Status Signals
```verilog
output link_up              // Link is active (L0 state)
output [1:0] link_speed    // Gen speed (2'b11 = Gen 4)
output [3:0] lanes_active  // Active lanes bitmap
output [2:0] ltssm_state   // Current LTSSM state
```

## Module Descriptions

### pcie_gen4_controller.v
Top-level module integrating all layers. Implements LTSSM state machine and coordinates PHY, DLL, and TL interactions.

**Key Functions:**
- LTSSM state management
- Lane active tracking
- TLP routing

### phy_tx.v
Physical layer transmit path with 8b/10b encoding for all 4 lanes.

**Inputs:**
- 64-bit data from application layer
- Valid signal

**Outputs:**
- 8-bit encoded data per lane
- Valid/K signals per lane

### phy_rx.v
Physical layer receive path with lane alignment detection.

**Key Features:**
- K28.5 pattern detection
- Alignment counter (16 K28.5 patterns required)

### phy_equalizer.v
Adaptive equalization supporting CTLE, DFE, and AGC.

**Parameters:**
- CTLE gain range: 0-15
- CTLE boost range: 0-15
- DFE taps: 2 taps
- AGC target: 128 (mid-scale)

### pcie_8b10b_codec.v
8b/10b encoder/decoder with lookup table for standard PCIe characters.

**Supports:**
- 8 K-characters (K28.0-K28.7)
- Standard data characters

### dllp_handler.v
Handles Data Link Layer Packets (DLLP).

**DLLP Types:**
- ACK: 0x00
- NAK: 0x10
- FC: 0x50
- PM: 0x08

### crc_engine.v
CRC-32 calculation for error detection.

**Polynomial:** 0x04C11DB7  
**Initial:** 0xFFFFFFFF

### flow_control.v
Manages Posted, Non-Posted, and Completion credits.

**Initial Credits (per PCIe spec):**
- Posted: 64
- Non-Posted: 64
- Completion: 64

## Simulation

### Running Testbench
```bash
# Compile with ModelSim
vlog pcie_gen4_controller.v phy_*.v dllp_*.v crc_*.v flow_*.v
vlog testbench.v

# Run simulation
vsim testbench
run -all

# View waveforms
view wave
```

### Test Scenarios
1. **Reset & Initialization:** Verify LTSSM starts in DETECT state
2. **Lane Alignment:** Inject K28.5 patterns, verify alignment
3. **TLP Transmission:** Send packets, verify serialization
4. **Flow Control:** Test credit updates
5. **Error Detection:** Verify CRC calculations

## Performance Metrics

**Speed:** 16 GT/s per lane  
**Lanes:** 4  
**Total Bandwidth:** 8 GB/s (64 Gb/s ÷ 8)  
**Latency:** ~50 ns per TLP (2000 clocks @ 250 MHz)

## Future Enhancements

1. **DMA Engine:** Direct memory access support
2. **Config Space:** PCIe configuration registers
3. **Hot Plug:** Support for hot-pluggable devices
4. **Power States:** D0-D3 power state transitions
5. **AER:** Advanced Error Reporting
6. **SRIOV:** Single Root I/O Virtualization

## References

- PCI Express Specification Gen 4
- 8b/10b Encoding Standard
- PCIe PHY Reference Design

## Author
Duchuy1702

## License
MIT License

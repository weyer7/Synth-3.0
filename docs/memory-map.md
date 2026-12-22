# NEBULA Memory Map and Register Reference

## 1. Memory Map Overview

NEBULA uses a 32-bit Wishbone address space to access team macros and shared peripherals. The top-level `user_project_wrapper` performs address decoding using the upper 16 bits of the incoming address (`wbs_adr_i_m_in[31:16]`), with a separate full-address comparison for the global timeout control register.

Each peripheral occupies a 64 KiB address window. Individual registers are generally 32-bit aligned and accessed at 4-byte increments.

### 1.1 Major Address Ranges

| Address Range | Base Address | Size | Peripheral | Description |
| :--- | :--- | :--- | :--- | :--- |
| `0x3000_0000` – `0x30FF_FFFF` | `0x3000_0000` | Up to 256 × 64 KiB slots | Team Macros | Memory-mapped registers for individual team designs |
| `0x3100_0000` – `0x3100_FFFF` | `0x3100_0000` | 64 KiB | Logic Analyzer Control | Selects which team's logic analyzer output is routed to the management SoC |
| `0x3200_0000` – `0x3200_FFFF` | `0x3200_0000` | 64 KiB | GPIO Control | Configures GPIO ownership and output routing |
| `0x3300_0000` – `0x3300_FFFF` | `0x3300_0000` | 64 KiB | SRAM | Shared SRAM peripheral |
| `0x3400_0000` | `0x3400_0000` | Single address | Global Wishbone Timeout | Configures the top-level Wishbone transaction timeout |

**Address decoding notes:**

- Team macros occupy the `0x30XX_0000` address space, where `XX` identifies the team index.
- `0x3000_0000` corresponds to `team_00`, `0x3001_0000` corresponds to `team_01`, and so on.
- Each team macro is assigned a 64 KiB address window, although only the implemented register offsets are used.
- The maximum number of team slots addressable through the 8-bit team index is 256, subject to the configured `NUM_TEAMS` value.
- The global timeout address is intercepted independently of the normal peripheral decoder and is not mapped to a team macro.

### 1.2 Peripheral Register Reference

| Peripheral | Base Address | Register Range | Detailed Documentation |
| :--- | :--- | :--- | :--- |
| `team_00` | `0x3000_0000` | `0x00` – `0x08` | [Section 2: Sample Team Project](#2-team_00--sample-team-project) |
| `team_01` | `0x3001_0000` | `0x00` – `0x68` | [Section 3: DFT Macro](#3-team_01--dft-macro) |
| Logic Analyzer Control | `0x3100_0000` | `0x00` | [Section 4: Logic Analyzer Control](#4-logic-analyzer-control) |
| GPIO Control | `0x3200_0000` | `0x00` – `0x24` | [Section 5: GPIO Control](#5-gpio-control) |
| SRAM | `0x3300_0000` | Implementation-dependent | [Section 6: SRAM](#6-sram) |
| Global Wishbone Timeout | `0x3400_0000` | Single register | [Section 7: Global Wishbone Timeout](#7-global-wishbone-timeout) |

---

## 2. team_00 — Sample Team Project

**Base address:** `0x3000_0000`  
**Address window:** `0x3000_0000` – `0x3000_FFFF`  
**Clock frequency:** 40 MHz  
**Wishbone interface:** Slave  
**Logic analyzer:** Enabled  
**GPIO interface:** 38 bits

The sample team project provides basic control registers for enabling the design, configuring its input prescaler, and performing inter-team Wishbone communication tests.

### 2.1 Register Map

| Offset | Address | Register | Width | Access | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `0x00` | `0x3000_0000` | `EN_VAL` | 1 | W | Enables or disables the team design |
| `0x04` | `0x3000_0004` | `DFT_REG` | 32 | RW | Scratchpad register for inter-team Wishbone testing |
| `0x08` | `0x3000_0008` | `PRESCALER_VAL` | 14 | W | Configures the input prescaler period per pin |

### 2.2 Register Details

**EN_VAL (0x3000_0000)**

- Bit `[0]`: Enable control.
- Writing `1` enables the team design.
- Writing `0` disables the team design.

**DFT_REG (0x3000_0004)**

- Bits `[31:0]`: General-purpose scratchpad data.
- Read/write access.
- Write data is supplied through `dft_wdata`.
- Read data is returned through `dft_rdata`.
- Intended for inter-team Wishbone communication and connectivity testing.

**PRESCALER_VAL (0x3000_0008)**

- Bits `[13:0]`: Prescaler configuration.
- Controls the period per pin in the sample GPIO sequence.

### 2.3 Status Signals

The design also provides a `done` output signal, which indicates that all GPIO pins have gone high at least once.

This signal is exposed through the `DONE_ASSERT` flag. It is a status output rather than a memory-mapped register.

---

## 3. team_01 — DFT Macro

**Base address:** `0x3001_0000`  
**Address window:** `0x3001_0000` – `0x3001_FFFF`  
**Clock frequency:** 40 MHz  
**Wishbone interface:** Slave and Master  
**Logic analyzer:** Enabled  
**GPIO interface:** 34 bits

The DFT macro provides register, peripheral, and SRAM testing capabilities for the NEBULA design. Its register map exposes test status, peripheral coverage, failure information, and test progress.

The DFT macro also implements a Wishbone master interface for performing transactions against other peripherals in the system.

### 3.1 Control, Scratchpad, and Status Registers

| Offset | Address | Register | Width | Access | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `0x00` | `0x3001_0000` | `EN_VAL` | 1 | W | Enables or disables the DFT design |
| `0x04` | `0x3001_0004` | `DFT_REG` | 32 | RW | Scratchpad register for Wishbone testing |
| `0x08` | `0x3001_0008` | `DFT_STATUS` | 13 | R | Overall DFT test status |
| `0x0C` | `0x3001_000C` | `DFT_RAM_STATUS` | 12 | R | Individual SRAM March-X test status |

### 3.2 Peripheral Test Bitmaps

The DFT macro maintains two 256-bit bitmaps tracking peripheral test coverage and failures.

Each register contains 32 bits, with eight registers allocated to each bitmap.

#### Peripheral Tested Bitmap

| Register | Offset | Address | Bitmap Bits |
| :--- | :--- | :--- | :--- |
| `DFT_PERIPH_TESTED_0` | `0x10` | `0x3001_0010` | `[31:0]` |
| `DFT_PERIPH_TESTED_1` | `0x14` | `0x3001_0014` | `[63:32]` |
| `DFT_PERIPH_TESTED_2` | `0x18` | `0x3001_0018` | `[95:64]` |
| `DFT_PERIPH_TESTED_3` | `0x1C` | `0x3001_001C` | `[127:96]` |
| `DFT_PERIPH_TESTED_4` | `0x20` | `0x3001_0020` | `[159:128]` |
| `DFT_PERIPH_TESTED_5` | `0x24` | `0x3001_0024` | `[191:160]` |
| `DFT_PERIPH_TESTED_6` | `0x28` | `0x3001_0028` | `[223:192]` |
| `DFT_PERIPH_TESTED_7` | `0x2C` | `0x3001_002C` | `[255:224]` |

A set bit indicates that the corresponding peripheral has been tested.

#### Peripheral Failure Bitmap

| Register | Offset | Address | Bitmap Bits |
| :--- | :--- | :--- | :--- |
| `DFT_PERIPH_FAIL_0` | `0x30` | `0x3001_0030` | `[31:0]` |
| `DFT_PERIPH_FAIL_1` | `0x34` | `0x3001_0034` | `[63:32]` |
| `DFT_PERIPH_FAIL_2` | `0x38` | `0x3001_0038` | `[95:64]` |
| `DFT_PERIPH_FAIL_3` | `0x3C` | `0x3001_003C` | `[127:96]` |
| `DFT_PERIPH_FAIL_4` | `0x40` | `0x3001_0040` | `[159:128]` |
| `DFT_PERIPH_FAIL_5` | `0x44` | `0x3001_0044` | `[191:160]` |
| `DFT_PERIPH_FAIL_6` | `0x48` | `0x3001_0048` | `[223:192]` |
| `DFT_PERIPH_FAIL_7` | `0x4C` | `0x3001_004C` | `[255:224]` |

A set bit indicates that the corresponding peripheral failed its DFT test.

The tested and failure bitmaps use the same peripheral indexing convention. Software can therefore compare corresponding bits to determine which tested peripherals failed.

### 3.3 Failure Capture and Test Progress

| Offset | Address | Register | Width | Access | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `0x50` | `0x3001_0050` | `DFT_FIRST_ERROR_ADDR` | 32 | R | Wishbone address associated with the first DFT failure |
| `0x54` | `0x3001_0054` | `DFT_FIRST_ERROR_EXPECTED` | 32 | R | Expected data at the first DFT failure |
| `0x58` | `0x3001_0058` | `DFT_FIRST_ERROR_ACTUAL` | 32 | R | Actual data at the first DFT failure |
| `0x5C` | `0x3001_005C` | `DFT_CURRENT_TEST` | 3 | R | Current DFT tester state |
| `0x60` | `0x3001_0060` | `DFT_CURRENT_PERIPH` | 8 | R | Index of the peripheral currently being tested |
| `0x64` | `0x3001_0064` | `DFT_CURRENT_RAM_WORD` | 32 | R | Index of the SRAM word currently being tested |
| `0x68` | `0x3001_0068` | `DFT_TIMEOUT_CYCLES` | 32 | W | Configures the DFT tester's Wishbone transaction timeout |

The first-error registers provide information about the first recorded DFT failure. The address identifies the failing Wishbone transaction, while the expected and actual data registers allow software to identify the data mismatch.

`DFT_CURRENT_TEST` and `DFT_CURRENT_PERIPH` provide information about the current test operation. `DFT_CURRENT_RAM_WORD` identifies the SRAM word currently under test.

### 3.4 DFT_STATUS Bitfields

**Address:** `0x3001_0008`  
**Access:** Read-only

| Bit | Field | Description |
| :--- | :--- | :--- |
| `[0]` | `TEST_DONE` | Overall DFT test complete |
| `[1]` | `TEST_PASS` | Overall DFT test passed |
| `[2]` | `TEST_FAIL` | Overall DFT test failed |
| `[3]` | `REG_DONE` | Register test complete |
| `[4]` | `REG_PASS` | Register test passed |
| `[5]` | `REG_FAIL` | Register test failed |
| `[6]` | `PERIPH_DONE` | Peripheral test complete |
| `[7]` | `PERIPH_PASS` | Peripheral test passed |
| `[8]` | `PERIPH_FAIL` | Peripheral test failed |
| `[9]` | `RAM_DONE` | SRAM test complete |
| `[10]` | `RAM_PASS` | SRAM test passed |
| `[11]` | `RAM_FAIL` | SRAM test failed |
| `[12]` | `FIRST_ERROR` | First DFT error information is valid |

### 3.5 DFT_RAM_STATUS Bitfields

**Address:** `0x3001_000C`  
**Access:** Read-only

Each March-X pass has three associated status bits: DONE, PASS, and FAIL.

| Bits | Field | Description |
| :--- | :--- | :--- |
| `[2:0]` | `P1_DONE`, `P1_PASS`, `P1_FAIL` | March-X pass 1 status |
| `[5:3]` | `P2_DONE`, `P2_PASS`, `P2_FAIL` | March-X pass 2 status |
| `[8:6]` | `P3_DONE`, `P3_PASS`, `P3_FAIL` | March-X pass 3 status |
| `[11:9]` | `P4_DONE`, `P4_PASS`, `P4_FAIL` | March-X pass 4 status |

Within each group, the bit ordering is DONE, PASS, FAIL, from least significant to most significant.

---

## 4. Logic Analyzer Control

**Base address:** `0x3100_0000`  
**Address window:** `0x3100_0000` – `0x3100_FFFF`  
**Clock frequency:** 40 MHz  
**Wishbone interface:** Slave

The logic analyzer control peripheral selects which team's 32-bit logic analyzer output is routed to the management SoC.

Each team design provides:

- `la_data_out[31:0]`: Logic analyzer output data.
- `la_data_in[31:0]`: Logic analyzer input data.
- `la_oenb[31:0]`: Logic analyzer output-enable control.

The control peripheral multiplexes the selected team's `la_data_out` onto `muxxed_la_dat`.

### 4.1 Register Map

| Offset | Address | Register | Width | Access | Description |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `0x00` | `0x3100_0000` | `LA_SEL_VAL` | 8 | W | Selects the team whose logic analyzer output is routed to the management SoC |

### 4.2 LA_SEL_VAL

**Address:** `0x3100_0000`  
**Access:** Write-only  
**Width:** 8 bits

The register drives the `la_sel` input of the logic analyzer control module.

The selection determines which team's 32-bit logic analyzer output is connected to `muxxed_la_dat`.

The team output signals are provided through `designs_la_data_out_flat`, containing 32 bits per team.

The RTL first separates the flattened input into individual 32-bit team outputs:

`la_dat[i] = designs_la_data_out_flat[i*32 +: 32]`

The selected output is then routed directly to the mux output:

`muxxed_la_dat = la_dat[la_sel]`

The valid selection range is determined by `NUM_TEAMS`:

| `LA_SEL_VAL` | Selected output |
| :--- | :--- |
| `0` | Team 00 |
| `1` | Team 01 |
| `2` | Team 02 |
| ... | ... |
| `NUM_TEAMS` | Team NUM_TEAMS |

**Implementation notes:**

- The selection field is 8 bits wide, allowing team indices from 0 through 255.
- Only indices from 0 through `NUM_TEAMS` correspond to instantiated team outputs.
- The RTL directly indexes the team-output array using `la_sel`; it does not implement an explicit bounds check for invalid indices.
- The YAML register offset is truncated to zero by the local 16-bit address width. Its effective local register offset is therefore `0x0000`, corresponding to the absolute address `0x3100_0000`.

---

## 5. GPIO Control

**Base address:** `0x3200_0000`  
**Address window:** `0x3200_0000` – `0x3200_FFFF`  
**Clock frequency:** 40 MHz  
**Wishbone interface:** Slave  
**GPIO width:** 38 bits

The GPIO control peripheral determines which team design controls each physical GPIO pin.

Each team provides 38-bit GPIO output and output-enable signals. The GPIO control module multiplexes these signals to the shared physical GPIO interface.

Unlike a single global team selection, each physical GPIO pin can independently select its source team. This allows GPIO pins to be assigned to different team designs simultaneously.

### 5.1 GPIO Interface

The peripheral receives the following signals from the team designs:

| Signal | Width | Direction | Description |
| :--- | :--- | :--- | :--- |
| `designs_gpio_out_flat` | `(NUM_TEAMS + 1) × 38` | Input | Flattened GPIO output signals from all team designs |
| `designs_gpio_oeb_flat` | `(NUM_TEAMS + 1) × 38` | Input | Flattened GPIO output-enable signals from all team designs |

The peripheral produces:

| Signal | Width | Direction | Description |
| :--- | :--- | :--- | :--- |
| `muxxed_io_out` | 38 | Output | Multiplexed GPIO output data |
| `muxxed_io_oeb` | 38 | Output | Multiplexed GPIO output-enable control |

The GPIO interface uses 38 physical pins, numbered 0 through 37.

The RTL unflattens the team input buses into individual team arrays:

- `io_out[team][pin]` contains the GPIO output value for a given team and pin.
- `io_oeb[team][pin]` contains the corresponding output-enable value.

Each physical GPIO pin selects its output and output-enable signals from the same selected team.

### 5.2 Register Map

Each register configures the ownership of four consecutive GPIO pins, except the final register, which covers pins 36 and 37.

| Offset | Address | Register | Width | Access | GPIO Pins |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `0x00` | `0x3200_0000` | `PIN_0TO3_SEL_VAL` | 32 | W | 0–3 |
| `0x04` | `0x3200_0004` | `PIN_4TO7_SEL_VAL` | 32 | W | 4–7 |
| `0x08` | `0x3200_0008` | `PIN_8TO11_SEL_VAL` | 32 | W | 8–11 |
| `0x0C` | `0x3200_000C` | `PIN_12TO15_SEL_VAL` | 32 | W | 12–15 |
| `0x10` | `0x3200_0010` | `PIN_16TO19_SEL_VAL` | 32 | W | 16–19 |
| `0x14` | `0x3200_0014` | `PIN_20TO23_SEL_VAL` | 32 | W | 20–23 |
| `0x18` | `0x3200_0018` | `PIN_24TO27_SEL_VAL` | 32 | W | 24–27 |
| `0x1C` | `0x3200_001C` | `PIN_28TO31_SEL_VAL` | 32 | W | 28–31 |
| `0x20` | `0x3200_0020` | `PIN_32TO35_SEL_VAL` | 32 | W | 32–35 |
| `0x24` | `0x3200_0024` | `PIN_36TO37_SEL_VAL` | 32 | W | 36–37 |

### 5.3 Register Organization and Selection Encoding

Each 32-bit register contains four independent 8-bit team-selection fields. Each field controls one GPIO pin.

The selection fields are arranged from least significant to most significant byte:

| Register Bits | Selected GPIO Pin |
| :--- | :--- |
| `[7:0]` | First pin in the group |
| `[15:8]` | Second pin in the group |
| `[23:16]` | Third pin in the group |
| `[31:24]` | Fourth pin in the group |

For example, `PIN_0TO3_SEL_VAL` is interpreted as:

| Bits | GPIO Pin | Selected Team |
| :--- | :--- | :--- |
| `[7:0]` | GPIO 0 | Team index stored in `[7:0]` |
| `[15:8]` | GPIO 1 | Team index stored in `[15:8]` |
| `[23:16]` | GPIO 2 | Team index stored in `[23:16]` |
| `[31:24]` | GPIO 3 | Team index stored in `[31:24]` |

The same organization applies to the other four-pin registers.

For example, the `PIN_16TO19_SEL_VAL` register maps:

| Bits | GPIO Pin |
| :--- | :--- |
| `[7:0]` | GPIO 16 |
| `[15:8]` | GPIO 17 |
| `[23:16]` | GPIO 18 |
| `[31:24]` | GPIO 19 |

Each 8-bit field selects a team using its numerical team index:

- `0` selects Team 00.
- `1` selects Team 01.
- `2` selects Team 02.
- And so on, up to `NUM_TEAMS`.

For example, writing `0x02010000` to `PIN_0TO3_SEL_VAL` produces the following configuration:

| GPIO Pin | Selected Team |
| :--- | :--- |
| GPIO 0 | Team 00 |
| GPIO 1 | Team 00 |
| GPIO 2 | Team 01 |
| GPIO 3 | Team 02 |

This configuration is interpreted independently for each pin. Selecting Team 01 for GPIO 2 does not affect the source selected for GPIO 0, GPIO 1, or GPIO 3.

### 5.4 Final GPIO Selection Register

The final register, `PIN_36TO37_SEL_VAL`, only controls two physical GPIO pins.

| Register Bits | Selected GPIO Pin | Description |
| :--- | :--- | :--- |
| `[7:0]` | GPIO 36 | Team selection for GPIO 36 |
| `[15:8]` | GPIO 37 | Team selection for GPIO 37 |
| `[31:16]` | Unused | Not connected to a GPIO selection field |

Only the lower 16 bits are used by the RTL.

### 5.5 GPIO Selection Behavior

The GPIO control module independently selects the output and output-enable values for every physical pin.

For a given GPIO pin `n`, the selected team index determines:

- `muxxed_io_out[n]`, sourced from `io_out[selected_team][n]`.
- `muxxed_io_oeb[n]`, sourced from `io_oeb[selected_team][n]`.

The output and output-enable signals therefore always come from the same team for a given pin.

The RTL uses the 8-bit selection fields directly as array indices. The valid team-selection range is `0` through `NUM_TEAMS`, inclusive.

**Important:** The RTL does not include an explicit bounds check for invalid team selections. Software should only program valid team indices. Values greater than `NUM_TEAMS` do not correspond to instantiated team arrays and may produce undefined or unknown behavior.

### 5.6 GPIO Width and DFT Macro Integration

The full-chip GPIO interface is 38 bits wide, corresponding to physical GPIO pins 0 through 37.

The DFT macro (`team_01`) declares a 34-bit GPIO interface because it does not use physical GPIO pins 1 through 4.

Those unused pins are tied off in the DFT wrapper to avoid potential conflicts with the Caravel flash interface.

This is an intentional difference between the DFT macro's interface width and the full-chip GPIO interface:

- The GPIO control peripheral still operates on all 38 physical pins.
- Team designs with 38-bit interfaces provide all 38 GPIO signals.
- The DFT macro's 34-bit interface is accommodated by its wrapper, which handles the unused pins through tie-offs.

---

## 6. SRAM

**Base address:** `0x3300_0000`  
**Address window:** `0x3300_0000` – `0x3300_FFFF`

The SRAM is peripheral index 0 in the top-level Wishbone decoder.

Its address, data, and select signals may be continuously driven by the Wishbone decoder, but its CYC, STB, and WE signals are qualified by the selected peripheral.

The SRAM register and memory organization is implementation-dependent and should be documented alongside its SRAM wrapper and memory configuration.

The top-level decoder assigns the SRAM a 64 KiB address window. The actual accessible memory capacity and internal address organization depend on the implemented SRAM wrapper.

---

## 7. Global Wishbone Timeout

**Address:** `0x3400_0000`  
**Access:** Read/write

The global Wishbone decoder includes a dedicated timeout control register that is separate from the DFT macro's `DFT_TIMEOUT_CYCLES` register.

The global timeout register is intercepted directly by the top-level decoder and does not forward transactions to a peripheral.

### 7.1 Register Definition

| Address | Register | Width | Access | Description |
| :--- | :--- | :--- | :--- | :--- |
| `0x3400_0000` | `TIMEOUT_ADDR` | 32 | RW | Configures the maximum wait time for Wishbone peripheral transactions |

### 7.2 Read and Write Behavior

**Write:**

- Writing a 32-bit value configures the maximum transaction wait time in clock cycles.
- Writing zero disables timeout checking.

**Read:**

- Returns `0x5449_4D45`, the ASCII signature `TIME`.

If a peripheral does not acknowledge a transaction before the configured limit, the decoder generates an ACK and returns:

- `0x5449_4D45` for a read.
- `0x0000_0000` for a write.

A genuine peripheral ACK takes priority over timeout expiration.

### 7.3 Relationship to the DFT Timeout

The global timeout and DFT timeout registers serve different purposes:

| Register | Address | Purpose |
| :--- | :--- | :--- |
| `DFT_TIMEOUT_CYCLES` | `0x3001_0068` | Configures the DFT tester's own Wishbone transaction timeout |
| `TIMEOUT_ADDR` | `0x3400_0000` | Configures the top-level Wishbone decoder's peripheral transaction timeout |

The DFT timeout controls how long the DFT tester waits for its transactions. The global timeout controls how long the top-level decoder waits for a selected peripheral to acknowledge a transaction.

These registers should not be confused or treated as aliases.

---

## 8. Peripheral Indexing and Address Decoding

The top-level decoder defines:

`NUM_PERIPH = NUM_TEAMS + 4`

The peripheral indices are assigned as follows:

| Peripheral Index | Target | Base Address |
| :--- | :--- | :--- |
| 0 | SRAM | `0x3300_0000` |
| 1 | GPIO Control | `0x3200_0000` |
| 2 | Logic Analyzer Control | `0x3100_0000` |
| 3 | `team_00` | `0x3000_0000` |
| 4 | `team_01` | `0x3001_0000` |
| 5 | `team_02` | `0x3002_0000` |
| ... | ... | ... |
| `NUM_PERIPH - 1` | Final team macro | `0x30XX_0000` |

The team macro decoder uses the following relationship:

`decoded_sel_in[p] = (wbs_adr_i_m_in[23:16] == (p - 3))`

for peripheral indices `p >= 3`, provided the upper address byte is `0x30`.

Consequently, the number of team macro slots is `NUM_TEAMS + 1`, including `team_00`.

### 8.1 Team Address Calculation

For a given team index `n`, the base address is:

`TEAM_BASE_ADDR(n) = 0x3000_0000 + (n * 0x0001_0000)`

The address decoder uses the team index in address bits `[23:16]`.

For example:

| Team Index | Address Bits `[23:16]` | Base Address |
| :--- | :--- | :--- |
| 0 | `0x00` | `0x3000_0000` |
| 1 | `0x01` | `0x3001_0000` |
| 2 | `0x02` | `0x3002_0000` |
| 3 | `0x03` | `0x3003_0000` |
| ... | ... | ... |
| `NUM_TEAMS` | `NUM_TEAMS` | `0x300N_0000` |

### 8.2 Peripheral Selection

The top-level decoder generates a peripheral selection vector, with individual bits corresponding to the peripheral indices described above.

The peripheral selection is based on the decoded address and is used to qualify the corresponding Wishbone transaction signals.

The team macro region uses the `0x30` upper address byte and the team index in bits `[23:16]`. The shared peripherals use their own upper address values:

- `0x31`: Logic Analyzer Control.
- `0x32`: GPIO Control.
- `0x33`: SRAM.

The global timeout register at `0x3400_0000` is handled separately through an exact full-address comparison.

---

## 9. Integration Notes and Discrepancies

The following items document implementation details and areas that should be considered when integrating team macros and shared peripherals.

### 9.1 GPIO Width Difference Between Team Macros

The GPIO interface widths differ between the supplied team macro definitions:

- `team_00` declares 38-bit GPIO interfaces.
- `team_01` declares 34-bit GPIO interfaces.
- The GPIO control peripheral and physical muxed GPIO interface both use 38 bits.

This difference is intentional for the DFT macro. It does not use GPIO pins 1 through 4, which are tied off in its wrapper to avoid potential conflicts with the Caravel flash interface.

The wrapper must maintain the full 38-bit connection expected by the GPIO control peripheral while handling the DFT macro's 34-bit interface and unused pins appropriately.

### 9.2 Wishbone Address Width

`team_01` declares `bus_aw: 16`, whereas the top-level decoder uses a 32-bit Wishbone address.

This is not an error: the 16-bit width describes the local address bus inside the generated wrapper, with the top-level address window handled separately.

### 9.3 Logic Analyzer Register Offset

The `la_control` YAML declares an address corresponding to `0x3100_0000`.

The local address width is 16 bits, so the upper address bits are truncated when the register offset is represented within the local peripheral address space.

The effective local register offset is therefore:

`0x0000`

This correctly corresponds to the absolute address:

`0x3100_0000`

This is an intentional consequence of the local address width and does not require changing the register's intended address.

### 9.4 DFT Register and Port Definitions

The `team_01` YAML contains definitions for the status, RAM, peripheral bitmap, failure capture, and progress ports.

The DFT register definitions include:

- Overall DFT status.
- Individual SRAM test status.
- Peripheral tested and failure bitmaps.
- First-error address and data.
- Current test and peripheral identifiers.
- Current SRAM word.
- DFT transaction timeout configuration.

The complete port definitions should be maintained alongside the register definitions to ensure the generated wrapper exposes the required DFT signals.

### 9.5 GPIO Selection Encoding

The GPIO selection registers are 32 bits wide, with four independent 8-bit selection fields per register.

The GPIO RTL confirms that:

- Each 8-bit field selects a team index.
- Each field controls one GPIO pin.
- The selected team's output and output-enable signals are routed together.
- The final selection register uses only its lower 16 bits for GPIO pins 36 and 37.

Valid selection values range from `0` through `NUM_TEAMS`, inclusive.

The RTL does not explicitly validate out-of-range values. Software should therefore only write valid team indices.

### 9.6 Logic Analyzer Selection Encoding

The logic analyzer selection register is 8 bits wide.

The `la_control` RTL directly indexes the array of team LA outputs using `la_sel`. The valid selection range is `0` through `NUM_TEAMS`, inclusive.

The RTL does not explicitly check whether the selected index corresponds to an instantiated team. Software should therefore avoid out-of-range values.

### 9.7 DFT Timeout Versus Global Timeout

There are two distinct timeout mechanisms:

1. `DFT_TIMEOUT_CYCLES` at `0x3001_0068` configures the DFT macro's own Wishbone testing timeout.
2. `TIMEOUT_ADDR` at `0x3400_0000` configures the top-level Wishbone decoder's peripheral transaction timeout.

These registers control separate parts of the system and should not be confused.

### 9.8 Team Count Consistency

The GPIO and LA control modules both use:

`parameter NUM_TEAMS = 12`

Their internal arrays are declared with indices from `0` through `NUM_TEAMS`, inclusive.

The top-level decoder uses the same team-count convention, with `NUM_TEAMS + 1` team macro slots.

It is important that the parameter values remain consistent across the top-level decoder, GPIO control, LA control, and team wrapper configuration. This is handled with the generation of `nebula.v`, which overrides these default parameter settings.

A mismatch could result in incorrect address decoding, invalid team selections, or mismatched flattened signal widths.

### 9.9 Clock Frequency Metadata

The peripheral YAML metadata identifies a 40 MHz clock frequency for the GPIO and LA control blocks, as well as the team macros.

This, however, has no relation to the performance of the design and is purely informational.

The actual clock connections should be checked against the top-level RTL before treating the YAML clock-frequency field as the definitive operating frequency.

---

## 10. Summary

The NEBULA address map is organized into five primary peripheral categories:

| Peripheral | Base Address | Purpose |
| :--- | :--- | :--- |
| Team Macros | `0x3000_0000` | Team-specific memory-mapped control and status registers |
| Logic Analyzer | `0x3100_0000` | Selects the team's logic analyzer output |
| GPIO Control | `0x3200_0000` | Controls ownership of physical GPIO pins |
| SRAM | `0x3300_0000` | Shared memory |
| Global Timeout | `0x3400_0000` | Prevents indefinitely stalled Wishbone transactions |

All peripheral windows use 64 KiB address regions, with the exception of the dedicated global timeout register, which is decoded using an exact address comparison.

The team macro region supports up to 256 addressable team indices, with the actual number of instantiated teams determined by `NUM_TEAMS`. Both GPIO and logic analyzer selection use the same team-index convention.

The GPIO control peripheral independently selects the source team for each physical GPIO pin, while the logic analyzer control peripheral selects a single team for the shared 32-bit LA output.

The DFT macro provides additional register and peripheral testing functionality, including test status, peripheral coverage, failure capture, SRAM test status, and its own transaction timeout configuration.

Together, these peripherals provide the primary memory-mapped control, observability, and testing interfaces for the NEBULA system.

## Written by ChatGPT and verified by Alex Weyer
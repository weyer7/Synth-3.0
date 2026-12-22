# NEBULA V - Project Documentation

## Team 01 - DFT
* **Alex Weyer**

## Project Overview

The DFT macro performs built-in self-test of NEBULA Wishbone interconnects, peripheral DFT registers, and on-chip RAM.

## GDSII Render
<p align="left">
  <img src="../../renders/team_01.png" alt="User Project Wrapper Macro Floorplan" width="600"/>
</p>

## Pin Layout
Note that on the final chip, there are 38 GPIO pins of which you have access to 34.
The first number represents the GPIO on the physical chip, while the second number (in brackets) represents the number in your Verilog code. For each pin, mention if it is an input, output, or both and describe the pin function.

* **Pin 00 [00]** - N/A
* **Pin 01 [--]** - NOT ALLOWED
* **Pin 02 [--]** - NOT ALLOWED
* **Pin 03 [--]** - NOT ALLOWED
* **Pin 04 [--]** - NOT ALLOWED
* **Pin 05 [01]** - MGMT Input - UART RX
* **Pin 06 [02]** - MGMT Output - UART TX
* **Pin 07 [03]** - Output - Self-test complete
* **Pin 08 [04]** - Output - Self-test PASS
* **Pin 09 [05]** - Output - Self-test FAIL
* **Pin 10 [06]** - N/A
* **Pin 11 [07]** - N/A
* **Pin 12 [08]** - N/A
* **Pin 13 [09]** - N/A
* **Pin 14 [10]** - N/A
* **Pin 15 [11]** - N/A
* **Pin 16 [12]** - N/A
* **Pin 17 [13]** - N/A
* **Pin 18 [14]** - N/A
* **Pin 19 [15]** - N/A
* **Pin 20 [16]** - N/A
* **Pin 21 [17]** - N/A
* **Pin 22 [18]** - N/A
* **Pin 23 [19]** - N/A
* **Pin 24 [20]** - N/A
* **Pin 25 [21]** - N/A
* **Pin 26 [22]** - N/A
* **Pin 27 [23]** - N/A
* **Pin 28 [24]** - N/A
* **Pin 29 [25]** - N/A
* **Pin 30 [26]** - N/A
* **Pin 31 [27]** - N/A
* **Pin 32 [28]** - N/A
* **Pin 33 [29]** - N/A
* **Pin 34 [30]** - N/A
* **Pin 35 [31]** - N/A
* **Pin 36 [32]** - N/A
* **Pin 37 [33]** - N/A

## External Hardware

One breadboard and three LEDs:

* Self-test complete
* Self-test PASS
* Self-test FAIL

## Functionality Description and Testing

### Overview

The DFT macro is an autonomous Wishbone master that verifies:

1. A target team's DFT register.
2. All configured peripheral DFT registers.
3. The on-chip SRAM using a March X algorithm.

The management core can initiate the test through the logic analyzer interface. The test can also be initiated externally through GPIO[0].

### Parameters

These must be appropriately set according to the number of teams and RAM size. The DFT macro must be re-hardened with `make team_01` if any parameters are changed.
* `WORD_NUM`: The number of 32-bit RAM words. This should match the FFRAM or SRAM word count.
* `NUM_PERIPHERALS`: The number of team projects including team_00 and team_01.

### Test Control

The test starts when:

```text
start_test_i = (gpio_in[0] | la_data_in[0]) & en
```

The test executes sequentially:

```text
IDLE
  ↓
Target DFT Register Test
  ↓
Peripheral DFT Register Tests
  ↓
RAM March X Test
  ↓
DONE
```

A new test is accepted after the tester returns to `IDLE`.

### 1. Target DFT Register Test

The tester writes `PATTERN_A` to:

```text
TARGET_BASE_ADDR + DFT_REG_OFFSET
```

and reads it back.

The default pattern is:

```text
PATTERN_A = 0x5A5AA5A5
```

The readback must exactly match the expected value. Four-state case inequality (`!==`) is used so simulated `X` or `Z` values are treated as failures.

### 2. Peripheral DFT Register Tests

Each configured peripheral is tested at:

```text
0x30NN_0004
```

where `NN` is the peripheral number.

Peripheral `N` has base address:

```text
0x30NN_0000
```

and its DFT register is at offset:

```text
0x0000_0004
```

The tester supports up to 256 peripheral IDs (`0x00`–`0xFF`) and only tests the configured number of peripherals.

Each peripheral is tested by:

1. Writing `PATTERN_A` to its DFT register.
2. Reading the register.
3. Comparing the readback against `PATTERN_A`.
4. Recording the result.
5. Continuing to the next peripheral.

The tester provides:

* A 256-bit tested bitmap.
* A 256-bit failure bitmap.
* The number of peripherals tested.
* The first peripheral that failed.

A peripheral that does not implement the expected DFT register will therefore be reported as a failure.

### 3. RAM March X Test

The RAM test operates on `WORD_NUM` 32-bit words beginning at:

```text
RAM_BASE_ADDR
```

The default configuration contains 64 words.

The test uses two data patterns:

```text
PATTERN_A = 0x5A5AA5A5
PATTERN_B = 0xA5A55A5A
```

The four March X passes are:

| Pass | Address Direction | Operation       |
| ---- | ----------------- | --------------- |
| P1   | Up                | Write A         |
| P2   | Up                | Read A, Write B |
| P3   | Down              | Read B, Write A |
| P4   | Down              | Read A          |

Each RAM word is additionally XORed with its word index:

```text
Expected A = PATTERN_A ^ word_index
Expected B = PATTERN_B ^ word_index
```

This provides address-dependent data and increases fault coverage.

Each pass has independent:

* Done status
* Pass status
* Fail status

The RAM test also reports aggregate RAM pass/fail status.

### Error Reporting

The tester records the first detected data error.

The following information is available:

* `first_error_valid`
* `first_fail_addr`
* `first_fail_expected`
* `first_fail_actual`

Unknown (`X`) and high-impedance (`Z`) values returned during simulation are treated as mismatches through case-inequality comparisons.

### Progress Reporting

The tester exposes its current test and test position:

```text
current_test
current_peripheral
current_ram_word
```

`current_test` uses:

| Value | Test                     |
| ----: | ------------------------ |
|   `0` | Idle                     |
|   `1` | Target DFT register      |
|   `2` | Peripheral DFT registers |
|   `3` | RAM BIST                 |
|   `4` | Done                     |

`current_peripheral` identifies the peripheral currently under test.

`current_ram_word` identifies the RAM word currently under test.

## Wishbone Interface

The DFT tester operates as a Wishbone master and uses the following signals:

* `ADR_O` - Address
* `DAT_O` - Write data
* `DAT_I` - Read data
* `SEL_O` - Byte select
* `WE_O` - Write enable
* `STB_O` - Strobe
* `CYC_O` - Cycle
* `ACK_I` - Acknowledge

The tester communicates with the NEBULA Wishbone interconnect through the Wishbone manager.

## DFT Status Interface

DFT status signals are exposed to the management core through read-only Wishbone registers generated by `BusWrap.py`.

Status includes:

* Overall test status
* Target register test status
* Peripheral test status
* Peripheral tested/failure bitmaps
* Peripheral count
* First peripheral failure
* RAM aggregate status
* Individual RAM pass status
* First error address and data
* Current test
* Current peripheral
* Current RAM word

This allows the management core to inspect test progress and failure details without relying on GPIOs.

## DFT Register Map

The DFT registers are mapped at the Team 01 base address:

```text
DFT_BASE_ADDR = 0x3010_0000
```

All registers are 32-bit and word-aligned.

|          Offset |       Address | Register                   | Access | Description                        |
| --------------: | ------------: | -------------------------- | :----: | ---------------------------------- |
|        `0x0000` | `0x3001_0000` | `EN_VAL`                   |   R/W  | Team design enable                 |
|        `0x0004` | `0x3001_0004` | `DFT_REG`                  |   R/W  | DFT scratchpad / loopback register |
|        `0x0008` | `0x3001_0008` | `DFT_STATUS`               |    R   | Overall and per-test status        |
|        `0x000C` | `0x3001_000C` | `DFT_RAM_STATUS`           |    R   | Individual RAM March-X pass status |
| `0x0010–0x002C` |             — | `DFT_PERIPH_TESTED[0:7]`   |    R   | Peripheral tested bitmap           |
| `0x0030–0x004C` |             — | `DFT_PERIPH_FAIL[0:7]`     |    R   | Peripheral failure bitmap          |
|        `0x0050` | `0x3001_0050` | `DFT_FIRST_ERROR_ADDR`     |    R   | Address of first detected error    |
|        `0x0054` | `0x3001_0054` | `DFT_FIRST_ERROR_EXPECTED` |    R   | Expected value at first error      |
|        `0x0058` | `0x3001_0058` | `DFT_FIRST_ERROR_ACTUAL`   |    R   | Actual value at first error        |
|        `0x005C` | `0x3001_005C` | `DFT_CURRENT_TEST`         |    R   | Current test stage                 |
|        `0x0060` | `0x3001_0060` | `DFT_CURRENT_PERIPH`       |    R   | Current peripheral number          |
|        `0x0064` | `0x3001_0064` | `DFT_CURRENT_RAM_WORD`     |    R   | Current RAM word                   |

The firmware definitions use the same offsets.

### DFT_STATUS — `0x0008`

|   Bit | Field         | Description                      |
| ----: | ------------- | -------------------------------- |
|     0 | `TEST_DONE`   | Complete DFT sequence finished   |
|     1 | `TEST_PASS`   | Complete DFT sequence passed     |
|     2 | `TEST_FAIL`   | Complete DFT sequence failed     |
|     3 | `REG_DONE`    | Target register test complete    |
|     4 | `REG_PASS`    | Target register test passed      |
|     5 | `REG_FAIL`    | Target register test failed      |
|     6 | `PERIPH_DONE` | Peripheral test complete         |
|     7 | `PERIPH_PASS` | Peripheral test passed           |
|     8 | `PERIPH_FAIL` | Peripheral test failed           |
|     9 | `RAM_DONE`    | RAM BIST complete                |
|    10 | `RAM_PASS`    | RAM BIST passed                  |
|    11 | `RAM_FAIL`    | RAM BIST failed                  |
|    12 | `FIRST_ERROR` | First-error information is valid |
| 31:13 | —             | Reserved                         |

The firmware extracts these fields directly from `DFT_STATUS`.

### DFT_RAM_STATUS — `0x000C`

|  Bits | Field     |
| ----: | --------- |
|     0 | `P1_DONE` |
|     1 | `P1_PASS` |
|     2 | `P1_FAIL` |
|     3 | `P2_DONE` |
|     4 | `P2_PASS` |
|     5 | `P2_FAIL` |
|     6 | `P3_DONE` |
|     7 | `P3_PASS` |
|     8 | `P3_FAIL` |
|     9 | `P4_DONE` |
|    10 | `P4_PASS` |
|    11 | `P4_FAIL` |
| 31:12 | Reserved  |

The firmware reports each March-X pass independently.

### DFT_PERIPH_TESTED — `0x0010–0x002C`

Eight 32-bit registers provide a 256-bit bitmap.

```text
DFT_PERIPH_TESTED[0] : peripherals  0–31
DFT_PERIPH_TESTED[1] : peripherals 32–63
DFT_PERIPH_TESTED[2] : peripherals 64–95
DFT_PERIPH_TESTED[3] : peripherals 96–127
DFT_PERIPH_TESTED[4] : peripherals 128–159
DFT_PERIPH_TESTED[5] : peripherals 160–191
DFT_PERIPH_TESTED[6] : peripherals 192–223
DFT_PERIPH_TESTED[7] : peripherals 224–255
```

For peripheral `N`:

```text
register = DFT_PERIPH_TESTED[N / 32]
bit      = N % 32
```

A set bit indicates that the peripheral was tested.

### DFT_PERIPH_FAIL — `0x0030–0x004C`

Eight 32-bit registers provide a 256-bit failure bitmap.

```text
DFT_PERIPH_FAIL[0] : peripherals  0–31
DFT_PERIPH_FAIL[1] : peripherals 32–63
DFT_PERIPH_FAIL[2] : peripherals 64–95
DFT_PERIPH_FAIL[3] : peripherals 96–127
DFT_PERIPH_FAIL[4] : peripherals 128–159
DFT_PERIPH_FAIL[5] : peripherals 160–191
DFT_PERIPH_FAIL[6] : peripherals 192–223
DFT_PERIPH_FAIL[7] : peripherals 224–255
```

A set bit indicates that the corresponding peripheral failed its DFT register loopback.

### DFT_CURRENT_TEST — `0x005C`

| Value | Test                     |
| ----: | ------------------------ |
|   `0` | Idle                     |
|   `1` | Target DFT register      |
|   `2` | Peripheral DFT registers |
|   `3` | RAM BIST                 |
|   `4` | Done                     |

### DFT_CURRENT_PERIPH — `0x0060`

8-bit peripheral index currently under test.

### DFT_CURRENT_RAM_WORD — `0x0064`

Current RAM word index being tested.

## Firmware

The management-core firmware configures the NEBULA interconnect, selects Team 01 for logic-analyzer and GPIO routing, starts the DFT, waits for completion, and prints the result over UART. The DFT is started by asserting the LA control bit, after which the Team 01 design is enabled.

The firmware reads the complete DFT result set through the memory-mapped registers and reports:

* Overall test status
* Target register status
* Peripheral tested bitmap
* Peripheral failure bitmap
* RAM March-X pass status
* First error address
* First error expected value
* First error actual value
* Current test stage
* Current peripheral
* Current RAM word

The existing `print_dft_results()` routine provides a reference implementation for accessing and decoding the DFT register map.

### Typical Firmware Flow

```text
Configure GPIO/LA routing
        ↓
Enable Team 01
        ↓
Start DFT
        ↓
Wait for TEST_DONE
        ↓
Read DFT_STATUS
        ↓
If failure:
    Read peripheral failure bitmap
    Read RAM pass/fail status
    Read first-error registers
        ↓
Report results over UART
```

### Firmware Register Definitions

```c
#define DFT_BASE_ADDR                       0x30010000

#define reg_dft_reg                         (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0004))
#define reg_dft_status                      (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0008))
#define reg_dft_ram_status                  (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x000C))

#define reg_dft_periph_tested(i)            (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0010 + ((i) * 4)))
#define reg_dft_periph_fail(i)              (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0030 + ((i) * 4)))

#define reg_dft_first_error_addr            (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0050))
#define reg_dft_first_error_expected        (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0054))
#define reg_dft_first_error_actual          (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0058))

#define reg_dft_current_test                (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x005C))
#define reg_dft_current_periph              (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0060))
#define reg_dft_current_ram_word            (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0064))
```

These definitions correspond directly to the current firmware implementation.


## RTL Diagrams

TODO

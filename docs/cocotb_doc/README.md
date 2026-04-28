# cocotb Documentation Knowledge Base

This is an organized collection of cocotb documentation for use as a knowledge base when developing Verilog CPU testbenches.

cocotb is a coroutine-based cosimulation library for writing HDL tests in Python.

## Structure

```
cocotb_doc/
├── README.md                          # This file
├── writing_testbenches/
│   └── index.md                       # Writing testbenches, logging, accessing DUT, signals
├── coroutines_tasks/
│   └── index.md                       # Coroutines, Tasks, concurrent execution, First/Combine
├── triggers/
│   └── index.md                       # Triggers overview (RisingEdge, Timer, Clock, etc.)
├── building_and_running/
│   └── index.md                       # Building HDL, running tests with pytest, waveforms
├── simulator_support/
│   └── index.md                       # Extending build flows for various simulators
└── logging/
    └── index.md                       # Logging configuration, rotating log files
```

## Quick Reference

### Basic Test Structure

```python
import cocotb
from cocotb.triggers import Timer, RisingEdge

@cocotb.test()
async def basic_test(dut):
    # Access signals via dut.<name>
    clk = dut.clk
    data_in = dut.data_in

    # Wait for events
    await RisingEdge(clk)
    await Timer(10, unit='ns')

    # Drive signals
    data_in.value = 42

    # Read signals
    value = dut.data_out.value
```

### Key Concepts

- **Triggers**: Objects that indicate when the scheduler should resume coroutine execution
- **Coroutines**: `async def` functions that can pause and wait for triggers
- **Tasks**: Wrappers around coroutines for concurrent execution via `start_soon()`
- **First**: Wait for one of multiple triggers/tasks to fire
- **Combine**: Wait for all triggers/tasks to fire

### Running Tests

```bash
# With pytest
SIM=icarus pytest test_file.py -s

# Generate waveforms
WAVES=1 SIM=icarus pytest test_file.py -s

# With GUI
GUI=1 pytest test_file.py -s
```

## Topics

### [Writing Testbenches](writing_testbenches/index.md)
- Logging and print statements
- Accessing the design (dut)
- Finding elements in the design
- Assigning and reading signal values
- Signed/unsigned values
- Identifying tests with `@cocotb.test`
- Concurrent and sequential execution
- Forcing and freezing signals
- Passing and failing tests
- Cleaning up resources

### [Coroutines and Tasks](coroutines_tasks/index.md)
- Basic coroutines
- Concurrent execution with `start_soon()`
- `First` - waiting for one of multiple events
- `Combine` - waiting for all events
- Async generators

### [Triggers](triggers/index.md)
- `RisingEdge` / `FallingEdge`
- `Timer`
- `Clock`
- `First` / `Combine`
- `with_timeout`

### [Building and Running](building_and_running/index.md)
- Python Test Runner with pytest
- Direct usage
- Generating waveforms
- GUI mode

### [Simulator Support](simulator_support/index.md)
- Icarus Verilog
- Verilator
- Synopsys VCS
- Aldec Riviera-PRO / Active-HDL
- Mentor/Siemens EDA Questa and Modelsim
- Cadence Incisive and Xcelium
- GHDL
- NVC
- Siemens DSim

### [Logging](logging/index.md)
- Custom loggers
- Rotating log files

# Writing Testbenches

> cocotb documentation - Writing Testbenches section

## Logging

cocotb uses Python's logging library, with the configuration described in Logging to provide some sensible defaults. `cocotb.log.info` is a good stand-in for `print()`, but user are encouraged to create their own loggers and logger hierarchy by calling `logging.getLogger()` and/or `Logger.getChild()`.

Logging functions only log messages, they do not cause the test to fail. See Passing and failing tests for more information on how to fail a test.

```python
import logging
import cocotb

@cocotb.test()
async def test(dut):
    # Create a logger for this testbench
    logger = logging.getLogger("my_testbench")

    logger.debug("This is a debug message")
    logger.info("This is an info message")
    logger.warning("This is a warning message")
    logger.error("This is an error message")
    logger.critical("This is a critical message")
```

> Note: Writing messages to the log/console using the built-in function `print()` is not recommended in cocotb testbenches. `print()` defaults to writing to stdout, which is often buffered; not only by the Python runtime, but sometimes by the simulator as well. This can make messages appear out-of-order compared to messages coming from the simulator or the DUT.

> Warning: The "cocotb" and "gpi" logger namespaces and all Loggers on cocotb-created objects are reserved for internal use only.

## Accessing the design

When cocotb initializes it finds the toplevel instantiation in the simulator and creates a handle called `dut`. Toplevel signals can be accessed using the "dot" notation used for accessing object attributes in Python. The same mechanism can be used to access signals inside the design.

```python
# Get a reference to the "clk" signal on the toplevel
clk = dut.clk

# Get a reference to a register "count"
# in a sub-block "inst_sub_block"
count = dut.inst_sub_block.count
```

## Finding elements in the design

To find elements of the DUT (for example, instances, signals, constants or Verilog packages) at a certain hierarchy level, you can use the `dir()` function on a handle.

```python
# Print the instances and signals (which includes the ports) of the design's toplevel
cocotb.log.info(dir(dut))

# Print the instances and signals of "inst_sub_block" under the toplevel
cocotb.log.info(dir(dut.inst_sub_block))

# Print the packages
cocotb.log.info(dir(cocotb.packages))
```

## Assigning values to signals

Values can be assigned to signals using either the `value` property of a handle object or `set()` method of a handle object.

```python
# Get a reference to the "clk" signal and assign a value
clk = dut.clk
clk.value = 1

# Direct assignment through the hierarchy
dut.input_signal.value = 12

# Assign a value to a memory deeper in the hierarchy
dut.inst_sub_block.inst_memory.mem_array[4].value = 2
```

The assignment syntax `sig.value = new_value` has the same semantics as HDL: writes are not applied immediately, but delayed until the next write cycle. Use `Immediate` to set a new value immediately.

## Signed and unsigned values

Both signed and unsigned values can be assigned to signals using a Python int. cocotb makes no assumptions regarding the signedness of the signal. It only considers the width of the signal.

```verilog
module my_module (
    input   logic       clk,
    input   logic       rst,
    input   logic [2:0] data_in,
    output  logic [2:0] data_out
);
```

```python
# assignment of negative value
dut.data_in.value = -4

# assignment of positive value
dut.data_in.value = 7

# assignment of out-of-range values
dut.data_in.value = 8   # raises ValueError
dut.data_in.value = -5  # raises ValueError
```

## Reading values from signals

Values in the DUT can be accessed with the `value` property of a handle object.

The Python type of a value depends on the handle's HDL type:
- Arrays of logic and subtypes: `LogicArray`
- Integer nets and constants: `int`
- Floating point nets and constants: `float`
- Boolean nets and constants: `bool`
- String nets and constants: `bytes`

## Identifying tests

cocotb tests are identified using the `@cocotb.test` decorator.

```python
# A valid cocotb test
@cocotb.test
async def test(dut):
    ...

# Also a valid cocotb test
@cocotb.test()  # added ()

# With skip condition
@cocotb.test(
    skip=cocotb.top.feature.value != 1  # skip if feature disabled
)
async def test(dut):
    ...
```

## Concurrent and sequential execution

An `await` will run an async coroutine and wait for it to complete. Wrapping the call in `start_soon()` runs the coroutine concurrently.

```python
# A coroutine
async def reset_dut(reset_n, duration_ns):
    reset_n.value = 0
    await Timer(duration_ns, unit="ns")
    reset_n.value = 1
    cocotb.log.debug("Reset complete")

@cocotb.test()
async def parallel_example(dut):
    reset_n = dut.reset

    # Execution will block until reset_dut has completed
    await reset_dut(reset_n, 500)
    cocotb.log.debug("After reset")

    # Run reset_dut concurrently
    reset_thread = cocotb.start_soon(reset_dut(reset_n, duration_ns=500))

    # This timer will complete before the timer in the concurrently executing "reset_thread"
    await Timer(250, unit="ns")
    cocotb.log.debug("During reset (reset_n = %s)" % reset_n.value)

    # Wait for the other thread to complete
    await reset_thread
    cocotb.log.debug("After reset")
```

## Forcing and freezing signals

In addition to regular value assignments (deposits), signals can be forced to a predetermined value or frozen at their current value.

```python
# Deposit action
dut.my_signal.value = 12
dut.my_signal.value = Deposit(12)  # equivalent syntax

# Force action
dut.my_signal.value = Force(12)    # my_signal stays 12 until released

# Release action
dut.my_signal.value = Release()    # Reverts any force/freeze assignments

# Freeze action
dut.my_signal.value = Freeze()     # my_signal stays at current value until released
```

> Warning: Not all simulators support these features.

## Accessing identifiers starting with an underscore or invalid Python names

```python
dut["_some_signal"]  # begins with underscore
dut["\\!WOOOOW!\\"]  # escaped identifier (Verilog), extended identifier (VHDL)
```

## Accessing Verilog packages

Verilog packages are accessible via `cocotb.packages`.

```verilog
package my_package;
    parameter int foo = 7
endpackage
```

```python
# prints "7"
cocotb.log.info(cocotb.packages.my_package.foo.value)
```

## Passing and failing tests

A cocotb test is considered to have **passed** if:
- The test coroutine completes without raising an Exception
- The test coroutine or any running Task calls `cocotb.pass_test()`
- The test raises a `CancelledError`

A cocotb test is considered to have **failed** if:
- The test fails an assert statement
- The test or Task raises `AssertionError`
- The test or Task fails `pytest.raises()` or `pytest.warns()` check
- The test or Task raises any other Exception

```python
# Passing tests
@cocotb.test()
async def test(dut):
    assert 2 > 1  # assertion is correct, then the coroutine ends

@cocotb.test()
async def test(dut):
    cocotb.pass_test("Reason")  # ends test with success early

# Failed tests
@cocotb.test()
async def test(dut):
    assert 1 > 2, "Testing the obvious"

@cocotb.test()
async def test(dut):
    await coro_that_does_not_exist()  # NameError
```

## Cleaning up resources

When you call `Task.cancel()` on a Task, a `CancelledError` will be raised which can be caught to run cleanup or end-of-test code.

```python
@cocotb.test()
async def test(dut):

    async def drive_data_valid(intf, sequence):
        try:
            intf.valid.value = 1
            for data in sequence:
                intf.data.value = data
        finally:
            # Ensure that valid is brought back to 0 when the test ends
            intf.valid.value = 0

    sequence = ...
    cocotb.start_soon(drive_data_valid(dut.data_in, sequence))
```

> Note: If a `CancelledError` is handled in a Task and not re-raised, the test will be considered to have errored. For that reason, it is recommended to use `finally` rather than specifically catching `CancelledError`.

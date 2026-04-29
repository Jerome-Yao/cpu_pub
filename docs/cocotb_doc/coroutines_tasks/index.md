# Coroutines and Tasks

> cocotb documentation - Coroutines and Tasks section

## Overview

Testbenches built using cocotb use Python coroutines. Tasks are cocotb objects that wrap coroutines and are used to schedule concurrent execution of the testbench coroutines.

While active tasks are executing, the simulation is paused. The coroutine uses the `await` keyword to block on another coroutine's execution or pass control of execution back to the simulator, allowing simulation time to advance.

Typically coroutines await a Trigger object which pauses the task, and indicates to the simulator some event which will cause the task to resume execution.

```python
async def wait_10ns():
    cocotb.log.info("About to wait for 10 ns")
    await Timer(10, unit='ns')
    cocotb.log.info("Simulation time has advanced by 10 ns")
```

Coroutines may also await on other coroutines:

```python
async def wait_100ns():
    for i in range(10):
        await wait_10ns()
```

Coroutines can return a value, so that they can be used by other coroutines.

```python
async def get_signal(clk, signal):
    await RisingEdge(clk)
    return signal.value

async def check_signal_changes(dut):
    first = await get_signal(dut.clk, dut.signal)
    second = await get_signal(dut.clk, dut.signal)
    assert first != second, "Signal did not change"
```

## Concurrent Execution

Coroutines can be scheduled for concurrent execution with `start_soon()`. These concurrently running coroutines are called Tasks.

`start_soon()` schedules the coroutine for future execution, some time after the current Task yields control.

```python
@cocotb.test()
async def test_act_during_reset(dut):
    """While reset is active, toggle signals"""
    tb = uart_tb(dut)
    Clock(dut.clk, 1, unit='ns').start()
    await tb.reset_dut(dut.rstn, 20)

    await Timer(10, unit='ns')
    print("Reset is still active: %d" % dut.rstn)
    await Timer(15, unit='ns')
    print("Reset has gone inactive: %d" % dut.rstn)
```

Other tasks can be used in an await statement to suspend the current task until the other task finishes.

```python
@cocotb.test()
async def test_count_edge_cycles(dut, period_ns=1, clocks=6):
    Clock(dut.clk, period_ns, unit='ns').start()
    await RisingEdge(dut.clk)

    timer = Timer(period_ns + 10, 'ns')
    task = cocotb.start_soon(count_edges_cycles(dut.clk, clocks))
    count = 0
    expect = clocks - 1

    while True:
        result = await First(timer, task)
        assert count <= expect, "Task didn't complete in expected time"
        if result is timer:
            cocotb.log.info("Count %d: Task still running", count)
            count += 1
        else:
            break
```

Tasks can be killed before they complete, forcing their completion before they would naturally end.

```python
@cocotb.test()
async def test_different_clocks(dut):
    clk_1mhz   = Clock(dut.clk, 1.0, unit='us')
    clk_250mhz = Clock(dut.clk, 4.0, unit='ns')

    clk_1mhz.start()
    start_time_ns = get_sim_time(unit='ns')
    await Timer(1, unit='ns')
    await RisingEdge(dut.clk)
    edge_time_ns = get_sim_time(unit='ns')
    assert isclose(edge_time_ns, start_time_ns + 1000.0), "Expected a period of 1 us"

    clk_1mhz.stop()

    clk_250mhz.start()
    start_time_ns = get_sim_time(unit='ns')
    await Timer(1, unit='ns')
    await RisingEdge(dut.clk)
    edge_time_ns = get_sim_time(unit='ns')
    assert isclose(edge_time_ns, start_time_ns + 4.0), "Expected a period of 4 ns"
```

> Changed in version 1.4: The `cocotb.coroutine` decorator is no longer necessary for `async def` coroutines.
> Changed in version 1.6: Added `cocotb.start()` and `cocotb.start_soon()` scheduling functions.
> Changed in version 1.7: Deprecated `cocotb.fork`.
> Changed in version 2.0: Removed `cocotb.fork` and `cocotb.coroutine`.

## Waiting For Multiple Events Simultaneously

Occasionally you'll need to wait for either one of many Tasks or Triggers to fire, or a collection of Tasks or Triggers to fire. This is what `First` and `Combine` provide, respectively.

### Waiting For One Of Multiple Events

`First` is like awaiting multiple Triggers or Tasks at the same time, and resumes after one of the Triggers or Tasks fires. It returns the result of awaiting the Task or Trigger that fired first.

```python
@cocotb.test
async def test_quiesce_or_timeout(dut):
    for trans in generate_transactions():
        await drive(dut.intf, trans)

    timeout = Timer(10, "us")
    quiesce_task = cocotb.start_soon(quiesce())
    result = await First(timeout, quiesce_task)
    assert result is not timeout, "Design has hung!"
```

Timeouts are a common operation and cocotb provides `with_timeout()`: `await with_timeout(quiesce(), 10, "us")`.

> Note: `First` does not cancel Tasks that did not complete after it returns. You may need to cancel those Tasks with `Task.cancel()`.

### Determining Which Task Finishes First

```python
@cocotb.test
async def test_which_finished_first(dut):
    task_A = cocotb.start_soon(drive_A())
    task_B = cocotb.start_soon(drive_B())

    result = await First(task_A.complete, task_B.complete)

    if result is task_A.complete:
        cocotb.log.info("Input A finished first")
    else:
        cocotb.log.info("Input B finished first")
```

### Waiting For Multiple Events

`Combine` is like awaiting multiple Triggers or Tasks at the same time, but it resumes after all the listed Triggers or Tasks fire.

```python
@cocotb.test
async def test_wait_for_both(dut):
    async def drive_transactions():
        for trans in generate_transactions():
            await drive(dut.intf, trans)

    await Combine(
        cocotb.start_soon(drive_transactions()),
        cocotb.start_soon(quiesce())
    )
```

Composing both:

```python
@cocotb.test
async def test_wait_for_both_with_timeout(dut):
    await Combine(
        cocotb.start_soon(with_timeout(drive_transactions(), 1, "us")),
        cocotb.start_soon(with_timeout(quiesce(), 10, "us")),
    )
```

> Note: `Combine` does not cancel Tasks that did not complete if it fails with an exception.

## Async generators

Starting with Python 3.6, a `yield` statement within an async function has a new meaning. It can be used to create a special type of generator function that can be iterated with `async for`:

```python
async def ten_samples_of(clk, signal):
    for i in range(10):
        await RisingEdge(clk)
        yield signal.value

@cocotb.test()
async def test_samples_are_even(dut):
    async for sample in ten_samples_of(dut.clk, dut.signal):
        assert sample % 2 == 0
```

More details on this type of generator can be found in PEP 525.

## Generator-based coroutines

> Changed in version 2.0: This style, which used the `cocotb.coroutine` decorator and the `yield` syntax, was removed.

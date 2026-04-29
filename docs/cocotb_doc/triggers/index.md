# Triggers

> cocotb documentation - Triggers section

## Overview

Triggers are used to indicate when the cocotb scheduler should resume coroutine execution. To use a trigger, a coroutine should await it. This will cause execution of the current coroutine to pause. When the trigger fires, execution of the paused coroutine will resume:

```python
async def coro():
    print("Some time before a clock edge")
    await RisingEdge(clk)
    print("Immediately after the rising clock edge")
```

## Common Triggers

### RisingEdge and FallingEdge

Wait for a signal to transition high or low.

```python
await RisingEdge(clk)   # Wait for rising edge
await FallingEdge(clk)  # Wait for falling edge
```

### Timer

Wait for a specified amount of simulation time.

```python
await Timer(10, unit='ns')      # Wait 10 nanoseconds
await Timer(1, unit='us')         # Wait 1 microsecond
await Timer(100, unit='ns')      # Wait 100 nanoseconds
```

### Clock

Generate a continuous clock signal.

```python
clock = Clock(clk, 10, unit='ns')
clock.start()
# or to stop
clock.stop()
```

### Combine

Wait for multiple triggers to all fire.

```python
await Combine(
    RisingEdge(clk1),
    RisingEdge(clk2)
)
```

### First

Wait for the first of multiple triggers to fire.

```python
result = await First(Timer(100, 'ns'), RisingEdge(signal))
```

### with_timeout

Apply a timeout to a coroutine.

```python
await with_timeout(coro(), 10, 'us')
```

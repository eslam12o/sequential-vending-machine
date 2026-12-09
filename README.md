# Sequential Vending Machine Controller

A synchronous Verilog controller for a coin-operated vending machine with
four items. It accumulates coin credit in a counter, latches the customer's
item selection in a register, compares credit against the item's price, and
runs the vend sequence through a three-state finite state machine — keeping
any leftover credit for the next purchase instead of swallowing it.

## How it works

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> READY: balance ≥ price
    READY --> IDLE: pricier item selected / cancel
    READY --> DISPENSE: buy
    DISPENSE --> IDLE: 1 cycle, price deducted
    IDLE --> IDLE: insert coin / cancel
```

- **IDLE** — waiting for credit. Coins (+1 / +2) accumulate in the 3-bit
  credit counter; the item selection is latched every cycle.
- **READY** — the comparator reports `balance ≥ price`. The customer can
  still add coins, change selection (dropping back to IDLE if the new item
  costs more than the balance), cancel for a refund, or press buy.
- **DISPENSE** — exactly one clock cycle with `disp` and `lock` asserted.
  Coin and cancel inputs are locked out, the selection register is frozen,
  and the price is deducted from the balance on the exiting edge.

## Interface

| Signal | Dir | Width | Description |
| --- | --- | --- | --- |
| `clk` | in | 1 | Clock; all state updates on the rising edge |
| `rst` | in | 1 | Synchronous reset, active high |
| `coin1` / `coin2` | in | 1 | Coin pulses worth +1 / +2 credit (both together = +3) |
| `sel` | in | 2 | Item selection, 0–3 |
| `buy` | in | 1 | Vend request, honoured only in READY |
| `clr` | in | 1 | Cancel: clears (refunds) the balance, ignored while dispensing |
| `disp` | out | 1 | Item release pulse, one cycle |
| `lock` | out | 1 | Busy indicator while dispensing |
| `balance` | out | 3 | Current credit, 0–7 (drives a display) |
| `state` | out | 2 | FSM state (`00` IDLE, `01` READY, `10` DISPENSE) |

Item prices default to 1, 2, 3, and 4 credit units and are parameters of
`price_lookup`, so a different product mix needs no logic changes.

## Modules

| File | Role |
| --- | --- |
| `vending_machine.v` | Top level: FSM, selection register, comparator, control logic |
| `credit_counter.v` | 3-bit synchronous counter: add coin / deduct price / clear, saturating at 7 |
| `price_lookup.v` | Maps the 2-bit selection to a price |
| `tb_vending_machine.v` | Self-checking testbench |

The counter/register split is the core of the design: the counter holds
*quantitative* state (how much credit), the registers hold *discrete* state
(which mode, which item), and combinational logic bridges them by comparing
the two every cycle.

## Simulate

With [Icarus Verilog](https://steveicarus.github.io/iverilog/):

```bash
iverilog -o vending_tb vending_machine.v credit_counter.v price_lookup.v tb_vending_machine.v
vvp vending_tb
```

The testbench checks, cycle by cycle: credit accumulation, buy being ignored
before the price is covered, the one-cycle dispense with input lockout,
leftover credit being kept, cancel/refund, balance saturation at 7, and
selection changes moving the machine between IDLE and READY. It prints
`PASS` when every check succeeds.

## Design decisions

- **Explicit buy button.** Dispensing requires `buy` in READY rather than
  firing the instant credit covers the price, so the customer can add coins
  or change their mind, and leftover credit never triggers a surprise
  second vend.
- **Change is kept, not cleared.** Only the price is deducted; remaining
  credit stays on the balance.
- **Saturating counter.** The balance caps at 7 instead of wrapping to 0,
  so overpaying can never erase credit.
- **Same-edge READY.** The comparator looks at the balance *including* the
  coin landing this cycle, so READY asserts on the edge the covering coin
  arrives rather than one cycle later.

# Pipelined Predicated RISC Processor

A 5-stage pipelined 32-bit RISC processor written in Verilog, featuring predicated execution, data forwarding, and hazard detection. Built for the Computer Architecture course (ENCS4370) at Birzeit University, Fall 2025/2026, as a team project.

## Features
- 32-bit instructions and data, 32 general-purpose registers (R0 hardwired to zero, R30 as PC, R31 as return address).
- Separate instruction and data memories, word addressable.
- Five stages: Fetch, Decode, Execute, Memory, Write-back.
- **Predicated execution:** each instruction names a predicate register (Rp) and only takes effect when Rp is non-zero. Use R0 to execute unconditionally.
- **Forwarding unit** to resolve data dependencies from the Memory and Write-back stages.
- **Hazard detection unit** that stalls the pipeline on load-use hazards and predicate hazards.

## Instruction set
| Type | Instructions |
|------|--------------|
| R-Type | ADD, SUB, OR, NOR, AND, JR |
| I-Type | ADDI, ORI, NORI, ANDI, LW, SW |
| J-Type | J, CALL |

Formats:
- R-Type: `Opcode(5) | Rp(5) | Rd(5) | Rs(5) | Rt(5) | Unused(7)`
- I-Type: `Opcode(5) | Rp(5) | Rd(5) | Rs(5) | Immediate(12)`
- J-Type: `Opcode(5) | Rp(5) | Offset(22)`

Immediates are zero-extended for logical instructions and sign-extended for the rest.

## Files
- `design.sv`: the processor (top level, datapath, forwarding unit, hazard detection, control unit, register file, ALU, memories, immediate extender).
- `testbench.sv`: testbench `tb_Pipelined_Processor`, which prints a per-cycle trace of the pipeline stages, stalls, forwarding events, and the final register state.

## Running the simulation
Load `design.sv` and `testbench.sv` in a Verilog/SystemVerilog simulator and run the top-level module `tb_Pipelined_Processor`. Test programs are written in binary directly in the `InstructionMemory` module in `design.sv`.

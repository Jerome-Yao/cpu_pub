# Decode Unit Quickstart

## Run Tests

```bash
cd /path/to/cpu-project-deepsleep

make SIM=icarus COCOTB_TEST_MODULES=test_decode_unit TOPLEVEL=decode_unit \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v"
```

## Test Coverage

| Instruction Type | Test Cases |
|-----------------|------------|
| R-type | add, and, sll, sra (extract rd_idx, rs1_idx, rs2_idx, funct3, funct7) |
| I-type | addi, jalr (extract rd_idx, rs1_idx, funct3, imm_sel=I-type) |
| S-type | sw, sb (extract rs1_idx, rs2_idx, funct3, imm_sel=S-type) |
| B-type | beq, bne (extract rs1_idx, rs2_idx, funct3, imm_sel=B-type) |
| U-type | lui, auipc (extract rd_idx, imm_sel=U-type) |
| J-type | jal (extract rd_idx, imm_sel=J-type) |
| Invalid | instr_valid=0, unknown opcode (dec_valid=0) |

## File Locations

- RTL: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v`
- Tests: `tests/test_decode_unit.py`
- Packet: `docs/ai-workflow/modules/decode_unit.work-packet.md`

## Expected Output

```
DECODE_UNIT tests
R-type add:     opcode=0110011 rd=5 rs1=6 rs2=7 funct3=000 funct7=0000000 ... OK
R-type and:     opcode=0110011 rd=5 rs1=6 rs2=7 funct3=111 funct7=0000000 ... OK
I-type addi:    opcode=0010011 rd=5 rs1=6 funct3=000 imm_sel=000 ... OK
...
Invalid instr:  dec_valid=0 ... OK
```

## Troubleshooting

If tests fail:
1. Check Icarus Verilog is installed: `iverilog -v`
2. Check Cocotb is installed: `pip show cocotb`
3. Verify VERILOG_SOURCES path is correct
4. Check imm_sel encoding matches architecture decode table

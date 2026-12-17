#!/usr/bin/env python3
# Montador pro subconjunto de MIPS implementado no projeto. Le' asm/sort.asm
# (com rotulos), resolve os enderecos de branch/jump e gera
# tb/sort_program.bin (uma instrucao de 32 bits em BINARIO PURO por linha,
# so' caracteres '0'/'1' -- formato lido por $readmemb no Verilog).
#
# E' a mesma logica de tb/assemble_sort.py do projeto original
# (mips_pipeline), so' que a etapa final escreve cada palavra em binario
# (format(word, '032b')) em vez de hexadecimal (%08x). Todo o resto -
# tabela de opcode/funct, resolucao de rotulos em duas passadas, calculo
# de offset relativo pra beq/bne, endereco absoluto pra j - e' identico.
#
# Uso:
#   python3 assemble_sort_bin.py [caminho/para/sort.asm] [caminho/saida/sort_program.bin]
#
# Se nenhum argumento for passado, usa "asm/sort.asm" como entrada (rodar
# a partir da raiz do projeto mips_pipeline) e escreve em
# "tb/sort_program.bin".

import re
import sys

REGS = {
    "$0": 0, "$zero": 0,
    "$a0": 4, "$a1": 5, "$a2": 6, "$a3": 7,
    "$t0": 8, "$t1": 9, "$t2": 10, "$t3": 11, "$t4": 12, "$t5": 13, "$t6": 14, "$t7": 15,
    "$s0": 16, "$s1": 17, "$s2": 18, "$s3": 19,
}

R_FUNCT = {"add": 0x20, "sub": 0x22, "and": 0x24, "or": 0x25, "slt": 0x2A}
I_OPC   = {"addi": 0x08, "lw": 0x23, "sw": 0x2B, "beq": 0x04, "bne": 0x05}
J_OPC   = {"j": 0x02}


def reg(tok):
    tok = tok.strip().rstrip(',')
    return REGS[tok]


def parse_line(line):
    line = line.split('#', 1)[0].strip()
    if not line:
        return None, None
    label = None
    m = re.match(r'^(\w+):\s*(.*)$', line)
    if m:
        label = m.group(1)
        line = m.group(2).strip()
    if not line:
        return label, None
    parts = line.split(None, 1)
    mnemonic = parts[0]
    operands = parts[1] if len(parts) > 1 else ""
    return label, (mnemonic, operands)


def montar(asm_path):
    with open(asm_path) as f:
        raw_lines = f.readlines()

    # Primeira passada: monta a lista de instrucoes e a tabela de rotulos
    instrs = []
    labels = {}
    for raw in raw_lines:
        label, instr = parse_line(raw)
        if label is not None:
            labels[label] = len(instrs)  # endereco = indice da PROXIMA instrucao
        if instr is not None:
            instrs.append(instr)

    # Segunda passada: codifica cada instrucao
    machine_code = []
    for idx, (mnemonic, operands) in enumerate(instrs):
        ops = [o.strip() for o in operands.split(',')] if operands else []

        if mnemonic in R_FUNCT:
            rd, rs, rt = reg(ops[0]), reg(ops[1]), reg(ops[2])
            word = (0 << 26) | (rs << 21) | (rt << 16) | (rd << 11) | (0 << 6) | R_FUNCT[mnemonic]

        elif mnemonic == "sll":
            rd, rt, shamt = reg(ops[0]), reg(ops[1]), int(ops[2])
            word = (0 << 26) | (0 << 21) | (rt << 16) | (rd << 11) | (shamt << 6) | 0x00

        elif mnemonic == "addi":
            rt, rs, imm = reg(ops[0]), reg(ops[1]), int(ops[2])
            word = (I_OPC[mnemonic] << 26) | (rs << 21) | (rt << 16) | (imm & 0xFFFF)

        elif mnemonic in ("lw", "sw"):
            rt = reg(ops[0])
            m = re.match(r'^(-?\d+)\((\$\w+)\)$', ops[1])
            imm, rs = int(m.group(1)), reg(m.group(2))
            word = (I_OPC[mnemonic] << 26) | (rs << 21) | (rt << 16) | (imm & 0xFFFF)

        elif mnemonic in ("beq", "bne"):
            rs, rt, target_label = reg(ops[0]), reg(ops[1]), ops[2]
            target = labels[target_label]
            offset = target - (idx + 1)
            word = (I_OPC[mnemonic] << 26) | (rs << 21) | (rt << 16) | (offset & 0xFFFF)

        elif mnemonic in J_OPC:
            target_label = ops[0]
            target = labels[target_label]
            word = (J_OPC[mnemonic] << 26) | (target & 0x3FFFFFF)

        else:
            raise ValueError("Instrucao nao suportada pelo montador: %s" % mnemonic)

        machine_code.append(word & 0xFFFFFFFF)

    return machine_code, labels


def main():
    asm_path = sys.argv[1] if len(sys.argv) > 1 else "asm/sort.asm"
    out_path = sys.argv[2] if len(sys.argv) > 2 else "tb/sort_program.bin"

    machine_code, labels = montar(asm_path)

    with open(out_path, "w") as f:
        for word in machine_code:
            f.write(format(word, "032b") + "\n")  # 32 caracteres '0'/'1', uma instrucao por linha

    print("Montado %s com %d instrucoes (%d rotulos)" % (out_path, len(machine_code), len(labels)))
    for lbl, addr in labels.items():
        print("  %-10s -> palavra %2d (byte %3d)" % (lbl, addr, addr * 4))


if __name__ == "__main__":
    main()

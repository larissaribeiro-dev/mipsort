#!/usr/bin/env python3
#=============================================================================
# MIPSort - Processador MIPS (disciplina de Arquitetura de Sistemas Digitais e
# Laboratorio) - UFAM - Depto. de Engenharia da Computacao
#
# Autores:
#   Larissa Rafaela Ribeiro de Souza
#   Samy Mallmann
#   Paulo Filho
# Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
#
# Arquivo: tb/assemble_sort.py
#=============================================================================

# Montador simples pro subconjunto de MIPS implementado no projeto. Le
# asm/sort.asm (com rotulos), resolve os enderecos de branch/jump e gera
# tb/sort_program.bin (uma instrucao de 32 bits em BINARIO puro (so' '0' e '1') por linha, formato
# que o $readmemb entende).
#
# Suporta so' o que control_unit.v/alu_control.v decodificam: addi, add,
# sub, and, or, slt, sll, lw, sw, beq, bne, j.
import os, re, sys

# Caminhos relativos a' raiz do projeto, para funcionar de qualquer pasta.
ROOT     = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASM_FILE = os.path.join(ROOT, "asm", "sort.asm")
BIN_FILE = os.path.join(ROOT, "tb", "sort_program.bin")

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

def main():
    with open(ASM_FILE) as f:
        raw_lines = f.readlines()

    # Primeira passada: monta a lista de instrucoes e a tabela de rotulos
    instrs = []  # lista de (mnemonic, operands)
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

    with open(BIN_FILE, "w", newline="\n") as f:
        for word in machine_code:
            f.write(format(word, "032b") + "\n")

    print("Montado %s com %d instrucoes (%d rotulos)" % (BIN_FILE, len(machine_code), len(labels)))
    for lbl, addr in labels.items():
        print("  %-10s -> palavra %2d (byte %3d)" % (lbl, addr, addr * 4))

if __name__ == "__main__":
    main()

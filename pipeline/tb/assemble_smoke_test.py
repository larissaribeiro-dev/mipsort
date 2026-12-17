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
# Arquivo: tb/assemble_smoke_test.py
#=============================================================================

#!/usr/bin/env python3
# Gera tb/smoke_test.bin - um programa pequeno so' pra validar o
# processador antes de rodar o programa de ordenacao de verdade. Nao e'
# o programa do trabalho, e' so' pra exercitar addi, add, sub, sw, lw,
# load-use, beq (tomado e nao-tomado com hazard), sll e jump.
# As instrucoes que DEVEM SER PULADAS escrevem em registradores exclusivos
# ($t8, $t9), conferidos como 0 no final - assim um desvio que nao pula (ou
# um flush que falha) e' detectado.
import os
ROOT     = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN_FILE = os.path.join(ROOT, "tb", "smoke_test.bin")

def r_type(rs, rt, rd, shamt, funct):
    return (0 << 26) | (rs << 21) | (rt << 16) | (rd << 11) | (shamt << 6) | funct

def i_type(opcode, rs, rt, imm):
    return (opcode << 26) | (rs << 21) | (rt << 16) | (imm & 0xFFFF)

def j_type(opcode, addr26):
    return (opcode << 26) | (addr26 & 0x3FFFFFF)

ADD, SUB, AND, OR, SLT, SLL = 0x20, 0x22, 0x24, 0x25, 0x2A, 0x00
OPC_ADDI, OPC_LW, OPC_SW, OPC_BEQ, OPC_BNE, OPC_J = 0x08, 0x23, 0x2B, 0x04, 0x05, 0x02

ZERO=0; T0,T1,T2,T3,T4,T5,T6,T7 = 8,9,10,11,12,13,14,15; S0=16; T8,T9 = 24,25

prog = []
prog.append(i_type(OPC_ADDI, ZERO, T0, 5))          # 0: addi $t0, $0, 5
prog.append(i_type(OPC_ADDI, ZERO, T1, 10))         # 1: addi $t1, $0, 10
prog.append(r_type(T0, T1, T2, 0, ADD))             # 2: add  $t2, $t0, $t1   (EX hazard: t1)
prog.append(r_type(T2, T0, T3, 0, SUB))             # 3: sub  $t3, $t2, $t0   (EX hazard: t2)
prog.append(i_type(OPC_SW, ZERO, T3, 0))            # 4: sw   $t3, 0($0)      (forward write_data: t3)
prog.append(i_type(OPC_LW, ZERO, T4, 0))            # 5: lw   $t4, 0($0)
prog.append(r_type(T4, T4, T5, 0, ADD))             # 6: add  $t5, $t4, $t4   (load-use hazard)
prog.append(i_type(OPC_BEQ, T5, T3, 2))             # 7: beq  $t5, $t3, 2     (branch EX hazard: t5; nao tomado, 20!=10)
prog.append(i_type(OPC_BEQ, T0, T0, 1))             # 8: beq  $t0, $t0, 1     (tomado: pula a instr 9)
prog.append(i_type(OPC_ADDI, ZERO, T8, 111))        # 9: addi $t8, $0, 111    (DEVE SER PULADA)
prog.append(i_type(OPC_ADDI, ZERO, T6, 222))        # 10: addi $t6, $0, 222   (alvo do branch)
prog.append(r_type(ZERO, T0, T7, 2, SLL))           # 11: sll  $t7, $t0, 2
prog.append(j_type(OPC_J, 14))                      # 12: j 14                (pula a instr 13)
prog.append(i_type(OPC_ADDI, ZERO, T9, 999))        # 13: addi $t9, $0, 999   (DEVE SER PULADA)
prog.append(i_type(OPC_ADDI, ZERO, S0, 777))        # 14: addi $s0, $0, 777   (alvo do jump)
for _ in range(6):
    prog.append(0)                                  # NOPs para esvaziar o pipeline

with open(BIN_FILE, "w", newline="\n") as f:
    for instr in prog:
        f.write(format(instr & 0xFFFFFFFF, "032b") + "\n")

print("Gerado %s com %d instrucoes" % (BIN_FILE, len(prog)))

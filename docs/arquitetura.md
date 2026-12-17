# Arquitetura

## Conjunto de instruções

12 instruções: `add`, `sub`, `and`, `or`, `slt`, `sll` (tipo R), `addi`, `lw`, `sw`,
`beq`, `bne` (tipo I) e `j` (tipo J). É o subconjunto que o programa de ordenação usa.

## Programa

`asm/sort.asm` (em cada pasta de projeto) é a tradução manual do `sort`/`swap` do
enunciado, com `swap` expandida inline (o processador não tem `jal`/`jr`/pilha).
Registradores: `v`→`$a0`, `n`→`$a1`, `i`→`$s0`, `j`→`$s1`. Resultado: 33
instruções em `tb/sort_program.bin`, que termina em `done: j done`.
O vetor de entrada é `{8, 3, 7, 1, 9, 4}`; outros 8 vetores estão em `programas/`.

## Monociclo × pipeline

| | Monociclo | Pipeline |
|---|---|---|
| Execução | 1 instrução por ciclo, caminho único | 5 estágios (IF, ID, EX, MEM, WB) com registradores entre eles |
| Dados | sem hazards | encaminhamento (EX/MEM e MEM/WB → EX) |
| `lw` seguido de uso | não se aplica | stall de 1 ciclo (load-use) |
| Desvios | resolvidos no mesmo ciclo | `beq`/`bne` decididos no EX; descarte (flush) de 2 instruções quando tomado |
| `j` | mesmo ciclo | decidido no ID |
| Banco de registradores | leitura sem bypass da escrita | escreve na primeira metade do ciclo (write-first) |
| Clock na placa | 5 Hz | 25 Hz |

Sete módulos são idênticos nas duas versões: `alu`, `alu_control`, `control_unit`,
`data_memory`, `instruction_memory`, `seven_seg_decoder`, `sign_extend`. O
`register_file` difere de propósito (ver tabela). O pipeline acrescenta registradores
de estágio, `forwarding_unit` e `hazard_detection_unit`.

## Na placa

O top-level (`de10lite_top*`) divide o clock de 50 MHz por `CPU_CLK_HZ` para o
processador ser observável a olho, mostra o vetor nos 6 displays de 7 segmentos e usa
`KEY[0]` como reset. O programa é carregado da memória de instruções via
`INSTR_INIT_FILE`.

Para o detalhe de cada estágio, hazards e verificação, veja o README de cada pasta
e o relatório final em `relatorios/`.

# Vetor {6, 0, 9, 3, 5, 2}

O `sort_program.bin` desta pasta confere bit a bit com a montagem do `sort.asm` pelo
montador do projeto (`tb/assemble_sort.py`) e testado
pelo fluxo da pasta `ao_vivo/` (colar o `.bin`, compilar, gravar).

| | v[0] | v[1] | v[2] | v[3] | v[4] | v[5] |
|---|---|---|---|---|---|---|
| Entrada | 6 | 0 | 9 | 3 | 5 | 2 |
| Saída esperada | 0 | 2 | 3 | 5 | 6 | 9 |

Na placa: `HEX5 HEX4 HEX3 HEX2 HEX1 HEX0` = `0 2 3 5 6 9`.

Validado no Icarus Verilog e **conferido na DE10-Lite** (displays mostraram
`0 2 3 5 6 9`).

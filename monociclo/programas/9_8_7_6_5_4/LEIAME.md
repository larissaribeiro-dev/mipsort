# Vetor {9, 8, 7, 6, 5, 4}

O `sort_program.bin` desta pasta confere bit a bit com a montagem do `sort.asm` pelo
montador do projeto (`tb/assemble_sort.py`).
Caso de teste: **pior caso: ordem decrescente, o máximo de trocas**.

| | v[0] | v[1] | v[2] | v[3] | v[4] | v[5] |
|---|---|---|---|---|---|---|
| Entrada | 9 | 8 | 7 | 6 | 5 | 4 |
| Saída esperada | 4 | 5 | 6 | 7 | 8 | 9 |

Na placa: `HEX5 HEX4 HEX3 HEX2 HEX1 HEX0` = `4 5 6 7 8 9`.

Validado no Icarus Verilog (testbenches `tb_sort_program_monociclo` e
`tb_de10lite_top_monociclo` apontados para este `.bin`): vetor ordenado
corretamente e PC preso no laço `done` (PC = 128).

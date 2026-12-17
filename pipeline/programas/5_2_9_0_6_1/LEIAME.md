# Vetor {5, 2, 9, 0, 6, 1}

O `sort_program.bin` desta pasta confere bit a bit com a montagem do `sort.asm` pelo
montador do projeto (`tb/assemble_sort.py`).

| | v[0] | v[1] | v[2] | v[3] | v[4] | v[5] |
|---|---|---|---|---|---|---|
| Entrada | 5 | 2 | 9 | 0 | 6 | 1 |
| Saída esperada | 0 | 1 | 2 | 5 | 6 | 9 |

Na placa: `HEX5 HEX4 HEX3 HEX2 HEX1 HEX0` = `0 1 2 5 6 9`.

Validado no Icarus Verilog, no processador com pipeline completo
(`mips_pipeline_top`) carregando este `.bin`: vetor ordenado
corretamente e PC preso no laço `done` (PC = 128).

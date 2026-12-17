# Programas (um vetor por pasta)

Cada pasta tem o nome do vetor de entrada e guarda:

- `sort_program.bin` — binário carregado na memória de instruções;
- `sort.asm` — assembly correspondente;
- `LEIAME.md` — vetor de entrada e saída esperada nos displays.

| Pasta | Entrada | Saída esperada |
|---|---|---|
| `8_3_7_1_9_4/` | 8 3 7 1 9 4 | 1 3 4 7 8 9 |
| `5_2_9_0_6_1/` | 5 2 9 0 6 1 | 0 1 2 5 6 9 |
| `7_3_7_0_3_1/` | 7 3 7 0 3 1 | 0 1 3 3 7 7 (valores repetidos) |
| `9_8_7_6_5_4/` | 9 8 7 6 5 4 | 4 5 6 7 8 9 (pior caso: decrescente) |
| `1_2_3_4_5_6/` | 1 2 3 4 5 6 | 1 2 3 4 5 6 (melhor caso: já ordenado) |
| `5_5_5_5_5_5/` | 5 5 5 5 5 5 | 5 5 5 5 5 5 (todos iguais) |
| `2_6_4_8_0_3/` | 2 6 4 8 0 3 | 0 2 3 4 6 8 |
| `6_0_9_3_5_2/` | 6 0 9 3 5 2 | 0 2 3 5 6 9 |
| `ao_vivo/` | vetor do momento (inicial: 2 6 4 8 0 3) | inicial: 0 2 3 4 6 8 |

## Trocar o vetor da placa

A placa carrega o `.bin` da pasta [`ao_vivo/`](ao_vivo/LEIAME.md): a linha do
`INSTR_INIT_FILE` em `rtl/de10lite_top_pipeline.v` aponta fixo para ela.

- **Vetor novo:** cole o `.bin` em `ao_vivo/sort_program.bin` (substituindo),
  compile e grave o `output_files/mips_pipeline.sof`.
- **Vetor guardado:** copie o `sort_program.bin` da pasta dele para
  `ao_vivo/`, ou aponte o `INSTR_INIT_FILE` direto para a pasta:

```verilog
parameter INSTR_INIT_FILE = "programas/ao_vivo/sort_program.bin",
```

Os testbenches continuam usando `tb/sort_program.bin` (vetor do enunciado),
então trocar o vetor da placa não quebra os testes.

## Gravar sem recompilar (um `.sof` por vetor)

O script [`compilar_vetores.ps1`](../compilar_vetores.ps1) compila cada pasta
de vetor e salva `output_files/vetor_<pasta>.sof`. Depois, no Programmer:
**Change File…** → `vetor_<pasta>.sof` → **Start** (segundos, sem compilar).
Os `.sof` não vão para o Git (`output_files/` está no `.gitignore`).

## Ciclos até o vetor ficar ordenado (monociclo × pipeline)

Ciclo da última escrita no vetor, medido no Icarus Verilog com os dois
processadores carregando o mesmo `.bin`. Na placa os dois usam o mesmo clock
de base de 25 Hz (tempo de um estágio): o pipeline roda a **25 Hz** e o
monociclo a **5 Hz**, porque precisa de 5 estágios por instrução (ver o README
principal).

| Vetor | Monociclo | Pipeline | Monociclo a 5 Hz | Pipeline a 25 Hz |
|---|---|---|---|---|
| 8 3 7 1 9 4 | 160 | 195 | 32.0 s | 7.8 s |
| 5 2 9 0 6 1 | 172 | 209 | 34.4 s | 8.4 s |
| 7 3 7 0 3 1 | 184 | 223 | 36.8 s | 8.9 s |
| 9 8 7 6 5 4 | 232 | 279 | 46.4 s | 11.2 s |
| 1 2 3 4 5 6 | 15 \* | 18 \* | 3.0 s \* | 0.7 s \* |
| 5 5 5 5 5 5 | 15 \* | 18 \* | 3.0 s \* | 0.7 s \* |
| 2 6 4 8 0 3 | 166 | 202 | 33.2 s | 8.1 s |
| 6 0 9 3 5 2 | 178 | 216 | 35.6 s | 8.6 s |

\* Vetores que já começam ordenados não têm troca: a última escrita é a da
gravação inicial do vetor. O sort continua rodando as comparações depois disso,
mas os displays não mudam mais.

Em ciclos, o pipeline ainda gasta mais: 4 ciclos para encher os estágios,
1 bolha a cada load-use (`lw` seguido de uso), 2 bolhas a cada `beq`/`bne`
tomado (decidido no EX) e 1 a cada `j`. A vantagem do pipeline aparece no **período** do clock:
cada estágio tem só um pedaço do caminho do `lw`, então ele pode rodar com um
clock bem mais rápido que o monociclo (ver o README principal).

Todos os vetores foram validados no Icarus Verilog. O `2 6 4 8 0 3` foi
conferido na DE10-Lite com a configuração anterior (monociclo a 10 Hz e
pipeline a 17 Hz): ~16 s e ~11 s.

## Novo vetor

1. Edite os seis valores iniciais em `asm/sort.asm` e rode `python tb/assemble_sort.py`
   (grava `tb/sort_program.bin`; restaure o vetor do enunciado depois do teste).
2. Crie `programas/<valores_separados_por_underline>/` e coloque o `.bin` lá
   como `sort_program.bin`.
3. Copie também para `ao_vivo/sort_program.bin` e recompile.

Os displays mostram só o dígito menos significativo (4 bits) de cada
elemento; use valores de 0 a 9 para ler direto em decimal. Até 6 elementos
(um por display).

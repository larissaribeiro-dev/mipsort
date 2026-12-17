# Pasta `ao_vivo` (vetor do momento)

A placa carrega **sempre** o `sort_program.bin` desta pasta: a linha do
`INSTR_INIT_FILE` em `rtl/de10lite_top_monociclo.v` aponta fixo para cá, então
não é preciso editar o Verilog para testar um vetor novo.

## Testar um vetor novo

1. Edite os valores em `asm/sort.asm` e gere o `.bin` com `python tb/assemble_sort.py`
   (o resultado sai em `tb/sort_program.bin`).
2. Cole aqui como `sort_program.bin`, **substituindo** o anterior.
3. Quartus: **Ctrl+L** (compilar).
4. Programmer: `output_files/mips_monociclo.sof` → **Start**.

O conteúdo desta pasta é substituído a cada teste. Para guardar um vetor,
copie o `.bin` para uma pasta própria em `programas/` (ex.: `2_6_4_8_0_3/`).

## Conteúdo inicial

Vetor `2 6 4 8 0 3` → a placa mostra `0 2 3 4 6 8` (validado no Icarus).

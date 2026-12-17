# mipsort

![Verilog](https://img.shields.io/badge/Verilog-HDL-blue)
![Quartus](https://img.shields.io/badge/Quartus_Prime-Lite-0071C5)
![Icarus Verilog](https://img.shields.io/badge/Icarus_Verilog-simulation-green)
![FPGA](https://img.shields.io/badge/FPGA-DE10--Lite-orange)
![License](https://img.shields.io/badge/license-MIT-green)

Processador MIPS de 32 bits em Verilog, gravado numa FPGA DE10-Lite (Intel MAX 10), que executa em hardware um programa de ordenação por inserção (sort/swap) e mostra o vetor nos displays de 7 segmentos. O repositório traz duas microarquiteturas para o mesmo conjunto de instruções: **monociclo** e **pipeline de 5 estágios**.

Com o clock reduzido (5 Hz no monociclo, 25 Hz no pipeline) dá para acompanhar o vetor sendo ordenado nos displays.

```
vetor inicial {8, 3, 7, 1, 9, 4}   ->   ordenação por inserção   ->   {1, 3, 4, 7, 8, 9}
```

![Vetor ordenado 1 3 4 7 8 9 nos displays da DE10-Lite](imagens/placa_vetor_ordenado.png)

Vetor ordenado `1 3 4 7 8 9` nos 6 displays de 7 segmentos da DE10-Lite (foto do processador monociclo).

![Testbench do sort no GTKWave: vetor ordenado](imagens/05_sort_vetor_ordenado.png)

Simulação do testbench `tb_sort_program_monociclo` no GTKWave: ao final do programa, `v0..v5` valem 1, 3, 4, 7, 8, 9.

![Simulação do top-level: valores nos 6 displays de 7 segmentos](imagens/06_display_6_juntos.png)

Simulação do top-level da placa (`tb_de10lite_top_monociclo`): valores mostrados em `HEX5` a `HEX0`.

## Recursos

- 12 instruções MIPS: `add`, `sub`, `and`, `or`, `slt`, `sll`, `addi`, `lw`, `sw`, `beq`, `bne`, `j`
- Monociclo: um ciclo por instrução, com suporte a desvios e `j`
- Pipeline de 5 estágios (IF, ID, EX, MEM, WB) com unidade de encaminhamento, stall de load-use e descarte de desvio
- Datapath parametrizado por `WIDTH` (testado com 16, 32 e 64 bits; na placa, 32)
- 14 testbenches no monociclo e 21 no pipeline, com verificação automática
- Teste de mutação do pipeline (98 defeitos injetados, 96 detectados, segundo o relatório)
- Programa carregado por arquivo `.bin` na memória de instruções; 8 vetores de entrada prontos em `programas/`
- Divisor de clock configurável por parâmetro (`CPU_CLK_HZ`) e reset em `KEY[0]`

## Como funciona

O programa (`asm/sort.asm`) é a tradução manual do `sort`/`swap` do enunciado, com `swap` expandida inline (o processador não tem `jal`/`jr`/pilha). São 33 instruções que terminam em `done: j done`. Registradores: `v`→`$a0`, `n`→`$a1`, `i`→`$s0`, `j`→`$s1`.

```
monociclo:   PC -> memória de instruções -> controle / banco de regs. -> ULA -> memória de dados -> write-back

pipeline:        IF    |    ID    |    EX    |   MEM   |   WB
              (instr.) | controle | ULA +    | memória | write-
                       | regs, j  | forward. | dados   | back
                       IF/ID      ID/EX      EX/MEM    MEM/WB
                              hazard_detection_unit
```

### Monociclo × pipeline

| | Monociclo | Pipeline |
|---|---|---|
| Execução | 1 instrução por ciclo | 5 estágios com registradores entre eles |
| Hazards de dados | não se aplica | encaminhamento (EX/MEM e MEM/WB → EX) |
| `lw` seguido de uso | não se aplica | stall de 1 ciclo |
| Desvios | resolvidos no mesmo ciclo | `beq`/`bne` no EX, com descarte de 2 instruções; `j` no ID |
| Clock na placa | 5 Hz | 25 Hz |

Sete módulos (`alu`, `alu_control`, `control_unit`, `data_memory`, `instruction_memory`, `seven_seg_decoder`, `sign_extend`) são idênticos nas duas pastas, para cada projeto Quartus ser autocontido. Detalhes em [`docs/arquitetura.md`](docs/arquitetura.md) e nos READMEs de cada pasta.

## Como rodar

### Em simulação

Requer [Icarus Verilog](https://steveicarus.github.io/iverilog/). A partir da raiz do repositório (exemplo: pipeline):

```bash
cd pipeline
iverilog -g2012 -o sim/tb_sort_program.vvp tb/tb_sort_program.v rtl/*.v
vvp sim/tb_sort_program.vvp
```

Para outro testbench, troque `tb_sort_program` pelo nome desejado em `tb/`. O monociclo funciona do mesmo jeito dentro de `monociclo/`.

### Na placa

Requer Quartus Prime Lite e uma placa DE10-Lite.

1. Abra `monociclo/mips_monociclo.qpf` ou `pipeline/mips_pipeline.qpf` no Quartus.
2. O dispositivo `10M50DAF484C7G` já vem configurado.
3. Compile em `Processing > Start Compilation`.
4. Programe a placa com o `.sof` gerado, em `Tools > Programmer`.
5. Use `KEY[0]` para reiniciar o processador.

Os `.sof` originais (compilados com Quartus 18.0 Lite em 18/11/2026) estão nos anexos da página de **Releases**.

## Testes

| Projeto | Testbenches | Resultado |
|---|---|---|
| `monociclo/` | 14 (ULA, controle, banco de registradores, memórias, desvios, programa completo, top da placa…) | Sucesso |
| `pipeline/` | 21 (registradores de estágio, encaminhamento, hazards, desvios, programa completo, top da placa…) | Sucesso |

Os logs de execução ficam em `sim/*.log` de cada pasta. O teste de mutação do pipeline é `pipeline/tb/mutation_test.py`.

## Resultados

Valores do relatório técnico final ([`relatorio/`](relatorio/)), com a conferência feita em simulação quando aplicável.

| Item | Relatório | Simulação (Icarus Verilog) |
|---|---|---|
| Ordenação de 8 vetores | correta nas duas CPUs | correta nas duas CPUs |
| Ciclos para `8 3 7 1 9 4` | 160 (mono) / 195 (pipeline) | 159 / 194 (contados desde o fim do reset; o relatório conta 1 a mais) |
| Clock máximo | 33,25 MHz (mono) / 57,25 MHz (pipeline) | medido no Quartus, não em simulação |
| Tempo de ordenação | 4,81 µs vs 3,41 µs, pipeline cerca de 1,4× mais rápido | derivado dos valores acima |

## Estrutura do projeto

```
mipsort/
├── monociclo/              # projeto Quartus + RTL + testbenches (monociclo)
│   ├── rtl/  tb/  sim/  asm/  programas/  prints/
│   └── mips_monociclo.qpf / .qsf / .sdc
├── pipeline/               # projeto Quartus + RTL + testbenches (pipeline)
│   ├── rtl/  tb/  sim/  asm/  programas/
│   └── mips_pipeline.qpf / .qsf / .sdc
├── docs/                   # arquitetura, evolução das entregas, notas
│   ├── arquitetura.md
│   ├── evolucao.md
│   ├── sort_nops.md
│   └── entrega-1/          # arquivos originais da 1ª entrega
├── imagens/                # foto da placa e capturas de simulação (GTKWave)
├── relatorio/              # relatórios em PDF e fonte LaTeX do final
├── .gitignore
├── .gitattributes
├── LICENSE
└── README.md
```

## Decisões de projeto

**Por que duas pastas em vez de uma?** Cada microarquitetura é um projeto Quartus completo; mantê-las separadas evita misturar `.qsf` e `.sdc`, ao custo de sete módulos duplicados.

**Por que o desvio é decidido no EX?** Na primeira versão do pipeline a comparação `rs == rt` ficava no ID e limitava o clock a cerca de 50 MHz. No EX, com os operandos encaminhados, o clock máximo reportado sobe para 57 MHz e o `slt` seguido de desvio deixa de gastar stalls extras.

**Por que clock tão lento na placa?** Para o vetor mudar de forma visível nos displays durante a demonstração; as frequências máximas são medidas à parte.

## Observações conhecidas

- O Fmax citado no relatório final (33,25 / 50,01 / 57,25 MHz) vem de compilações no Quartus cujos relatórios não estão neste repositório. O `.sdc` declara `clk_cpu` com `create_generated_clock -divide_by 10000000` (mono) / `2000000` (pipeline); com essa declaração o Quartus pode emitir o aviso 332007 (clock ignorado), então vale recompilar para conferir esses valores.
- Comentários do `.sdc` de uma etapa anterior e um `set_false_path` só para HEX0/HEX1 ficaram desatualizados; não foram alterados para preservar a síntese original.
- Há termos de desvio no ID sempre zerados na unidade de hazard (código inativo).
- O relatório cita `sort_nops.asm` e `gerar_binario.py`, que não foram preservados; veja [`docs/sort_nops.md`](docs/sort_nops.md).
- `compilar_vetores.ps1` é PowerShell (Windows).

## Referências

1. PATTERSON, David A.; HENNESSY, John L. *Computer Organization and Design, The Hardware/Software Interface*. Morgan Kaufmann.
2. TERASIC INC. *DE10-Lite User Manual*. Terasic Technologies.

Relatório técnico final: [`relatorio/relatorio_MIPSort_entrega_4.pdf`](relatorio/relatorio_MIPSort_entrega_4.pdf).

## Apresentações em vídeo

O projeto foi entregue em quatro partes, cada uma com um vídeo de apresentação (veja [`docs/evolucao.md`](docs/evolucao.md)).

| Parte | Vídeo |
|---|---|
| 1ª: plano e programa | [youtube.com/watch?v=zOfsZKP2RnM](https://www.youtube.com/watch?v=zOfsZKP2RnM) |
| 2ª: monociclo | [youtube.com/watch?v=kyQxKPGruIw](https://www.youtube.com/watch?v=kyQxKPGruIw) |
| 3ª: pipeline | [youtube.com/watch?v=McEvDlEYcjs](https://www.youtube.com/watch?v=McEvDlEYcjs) |
| 4ª: integração e demonstração final | [youtube.com/watch?v=dUP8jyX-l_M](https://www.youtube.com/watch?v=dUP8jyX-l_M) |

## Informações acadêmicas

Projeto da disciplina Arquitetura de Sistemas Digitais e Laboratório (2026).

| | |
|---|---|
| **Instituição** | Universidade Federal do Amazonas (UFAM) |
| **Faculdade** | Faculdade de Engenharia Elétrica e de Computação (FEEC) |
| **Curso** | Engenharia da Computação |
| **Professor** | Prof. Dr. Thiago Brito |

**Autores**

- Larissa Rafaela Ribeiro de Souza
- Samy Mallmann
- Paulo Filho

O projeto contou com a assistência do Claude (Anthropic) em desenvolvimento, revisão e correções.

## Licença

Distribuído sob a licença MIT. Veja o arquivo [LICENSE](LICENSE).

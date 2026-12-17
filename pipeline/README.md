# MIPSort — Processador MIPS com Pipeline de 5 Estágios (3ª entrega)

Processador MIPS de 32 bits com **pipeline de 5 estágios** (IF, ID, EX, MEM,
WB), descrito em Verilog e embarcado na placa **DE10-Lite** (Intel MAX 10,
`10M50DAF484C7G`). Trata os três tipos de perigo pedidos no enunciado (dados,
controle e estrutural), executa o programa de ordenação do enunciado
(sort/swap, ordenação por inserção) e mostra o vetor nos 6 displays de
7 segmentos.

Projeto da disciplina de Arquitetura de Sistemas Digitais e Laboratório (UFAM).

**Equipe:** Larissa Rafaela Ribeiro de Souza, Samy Mallmann, Paulo Filho.

▶ **Vídeo da apresentação final (4ª entrega):** https://youtu.be/dUP8jyX-l_M  
📄 **Relatório técnico final:** [`../relatorio/relatorio_MIPSort_entrega_4.pdf`](../relatorio/relatorio_MIPSort_entrega_4.pdf)

Versão relacionada: [`../monociclo`](../monociclo/) (2ª entrega, mesma ISA, sem pipeline).
O montador do programa é `tb/assemble_sort.py`.

## Sumário

1. [Visão geral](#1-visão-geral)
2. [Conjunto de instruções](#2-conjunto-de-instruções)
3. [Os 5 estágios](#3-os-5-estágios)
4. [Perigos (hazards)](#4-perigos-hazards)
5. [Clock lento e comparação com o monociclo](#5-clock-lento-e-comparação-com-o-monociclo)
6. [Na placa: o top-level da DE10-Lite](#6-na-placa-o-top-level-da-de10-lite)
7. [Verificação](#7-verificação)
8. [Como rodar](#8-como-rodar)
9. [Estrutura da pasta](#9-estrutura-da-pasta)

## 1. Visão geral

```
        IF            ID             EX             MEM            WB
    ┌────────┐ │ ┌──────────┐ │ ┌──────────┐ │ ┌──────────┐ │ ┌────────┐
PC ─┤ instr. ├─┤ │ controle │ │ │   ULA    │ │ │ memória  │ │ │ mux    │
    │ memory │ │ │ banco de │ │ │ forward- │ │ │ de dados │ │ │ write- │
    └────────┘ │ │ regs.    │ │ │ ing      │ │ └──────────┘ │ │ back   │
               │ │ branch/j │ │ └──────────┘ │              │ └────────┘
             IF/ID          ID/EX          EX/MEM         MEM/WB
                    hazard_detection_unit (stall / flush)
```

Cada instrução atravessa os 5 estágios, um por ciclo; até 5 instruções ficam em
execução ao mesmo tempo, uma em cada estágio. Os registradores de pipeline
(`if_id_register`, `id_ex_register`, `ex_mem_register`, `mem_wb_register`)
guardam, na borda de subida, tudo o que o estágio seguinte precisa: dados e
sinais de controle.

O datapath é **parametrizado** (`WIDTH`: registradores, ULA, PC e memória de
dados); a instrução tem sempre 32 bits. Testado com `WIDTH` = 16, 32 e 64; na
placa, 32.

## 2. Conjunto de instruções

As mesmas 12 instruções do monociclo, exatamente as que o sort usa:

| Tipo | Instruções |
|---|---|
| R | `add`, `sub`, `and`, `or`, `slt`, `sll` |
| I | `addi`, `lw`, `sw`, `beq`, `bne` |
| J | `j` |

O programa ([`asm/sort.asm`](asm/sort.asm)) é o mesmo do monociclo: `v`→`$a0`,
`n`→`$a1`, `i`→`$s0`, `j`→`$s1`, `swap` inline (não há `jal`/`jr` nem pilha) e
fim em `done: j done`. O `.bin` também é idêntico: os perigos são resolvidos
em hardware, sem `nop` inserido no código.

## 3. Os 5 estágios

| Estágio | O que faz | Arquivos |
|---|---|---|
| **IF** | busca a instrução em `PC`, calcula `PC+4`, escolhe o próximo PC (jump > branch tomado > PC+4; congela em stall) | `instruction_memory.v`, `mips_pipeline_top.v` |
| **ID** | decodifica, lê o banco, estende o imediato, **decide `beq`/`bne` e `j`** | `control_unit.v`, `register_file.v`, `sign_extend.v` |
| **EX** | ULA com operandos vindos do forwarding; `sll` usa `rt` e `shamt` | `alu.v`, `alu_control.v`, `forwarding_unit.v` |
| **MEM** | `lw`/`sw` na memória de dados | `data_memory.v` |
| **WB** | escolhe ULA ou memória e escreve no banco | `mips_pipeline_top.v` |

**Branch decidido no EX, jump no ID.** Na primeira versão o `beq`/`bne` era
decidido no ID. Isso deixava o ID com o caminho mais longo do pipeline (ler o
banco + comparar 32 bits + trocar o PC + descartar o IF/ID, ~20 ns no relatório
de timing), e ele segurava o clock do pipeline inteiro em 50 MHz, quase igual
ao monociclo (33 MHz). Agora a comparação `rs == rt` é feita no EX, usando os
operandos que já passaram pela `forwarding_unit`. O endereço de destino é
calculado no ID e viaja no ID/EX, para o somador não ficar no caminho EX → PC.
Resultado: o clock máximo subiu para 57 MHz e o branch logo depois de um `slt`
não precisa mais de stall. O desvio tomado custa **2 bolhas** (IF/ID e ID/EX
descartados). O `j` continua no ID (só depende do opcode): **1 bolha**.

**Banco de registradores "write-first".** Se WB escreve no mesmo registrador
que ID está lendo, a leitura já devolve o valor novo. No pipeline isso é
seguro porque quem escreve (instrução em WB) e quem lê (instrução em ID) são
instruções diferentes, separadas por registradores de pipeline. No monociclo o
bypass foi retirado de propósito: lá ele formaria um laço combinacional.

### Blocos do pipeline, um a um

| Bloco (`rtl/`) | Função | Testbench |
|---|---|---|
| `if_id_register` | registrador IF/ID: guarda PC+4 e a instrução; aceita *stall* (mantém) e *flush* (vira `nop`); o flush tem prioridade | `tb_if_id_register` |
| `id_ex_register` | registrador ID/EX: dados lidos, imediato, `rs`/`rt`/`rd`, alvo do desvio e sinais de controle; o *flush* zera o controle (bolha) | `tb_id_ex_register` |
| `ex_mem_register` | registrador EX/MEM: resultado da ULA, dado do `sw`, registrador destino e controle | `tb_ex_mem_register` |
| `mem_wb_register` | registrador MEM/WB: dado lido, resultado da ULA, destino e controle | `tb_mem_wb_register` |
| `forwarding_unit` | escolhe a origem de cada operando da ULA (banco, EX/MEM ou MEM/WB); EX/MEM tem prioridade e `$0` nunca é encaminhado | `tb_forwarding_unit` |
| `hazard_detection_unit` | detecta *load-use* (congela PC e IF/ID, bolha no ID/EX) e gera os flushes de desvio | `tb_hazard_detection_unit` |
| `register_file` | 32 registradores, 2 leituras e 1 escrita, `$0` fixo, leitura *write-first* | `tb_register_file` |
| `control_unit`, `alu_control`, `alu`, `sign_extend`, `instruction_memory`, `data_memory`, `seven_seg_decoder` | mesmos blocos do monociclo, com os sinais de controle propagados pelos registradores de pipeline | um testbench por bloco |
| `mips_pipeline_top` | integra os 5 estágios, escolhe o próximo PC (desvio no EX > *stall* > salto > PC+4) e liga forwarding e detecção de perigos | `tb_mips_pipeline_top` e testes de sistema da seção 7 |

## 4. Perigos (hazards)

| Perigo | Situação | Tratamento | Custo |
|---|---|---|---|
| Dados (ULA → ULA) | instrução usa resultado de uma das 2 anteriores | **forwarding** de EX/MEM ou MEM/WB para as entradas da ULA (`forwarding_unit.v`); EX/MEM tem prioridade | 0 ciclos |
| Dados (load-use) | `lw` seguido de instrução que usa o registrador carregado | **stall** de 1 ciclo: congela PC e IF/ID, bolha em ID/EX (`hazard_detection_unit.v`) | 1 ciclo |
| Dados (branch) | `beq`/`bne` usa resultado de uma das 2 anteriores | o branch é decidido no EX, então o mesmo **forwarding** da ULA resolve (se for `lw` logo antes, vale o stall de load-use) | 0 ciclos |
| Controle (branch) | `beq`/`bne` tomado | **flush** de IF/ID e ID/EX (as 2 instruções buscadas errado viram bolha) | 2 ciclos |
| Controle (jump) | `j` | **flush** de IF/ID | 1 ciclo |
| Estrutural | — | não existe: memórias de instrução e de dados separadas e banco com leitura/escrita no mesmo ciclo | 0 |

Detalhes importantes (em `mips_pipeline_top.v`):
- o `j` parado por stall não pode descartar o IF/ID ainda, então o flush do
  jump só sai quando `pc_write = 1` (`jump_taken_qualified`);
- um branch tomado no EX tem prioridade sobre um `j` que esteja no ID ao mesmo
  tempo (o branch é a instrução mais antiga; o `j` está no caminho errado);
- a `hazard_detection_unit` não mudou: no top ela recebe `id_is_branch = 0`,
  porque os stalls de "branch no ID" deixaram de existir.

Esses casos são cobertos por `tb_branch_ex_pipeline` (duas instruções
descartadas, forwarding de EX/MEM e MEM/WB no branch, branch × jump, branch
logo depois de `lw`).

## 5. Clock lento e comparação com o monociclo

Na placa os dois processadores usam o **mesmo clock de base: 25 Hz**, que é
o tempo de um estágio.

- O pipeline avança a cada batida: **25 Hz** (parâmetro `CPU_CLK_HZ` de
  [`rtl/de10lite_top_pipeline.v`](rtl/de10lite_top_pipeline.v)).
- O monociclo precisa de **5 batidas por instrução**, porque num único ciclo a
  instrução atravessa os 5 estágios (busca, decodificação, execução, memória e
  escrita): 25 / 5 = **5 Hz**.

Esse é o modelo ideal do livro (Patterson & Hennessy, cap. 4), com os 5
estágios do mesmo tamanho: o pipeline termina uma instrução por estágio, e o
monociclo leva os 5 estágios para cada instrução.

Clock máximo (Timing Analyzer, pior caso: Slow 1200 mV 85 °C), com cada CPU
compilada a 25 MHz só para a medição. A tabela usa o vetor `2 6 4 8 0 3`; o
relatório usa o vetor do enunciado `8 3 7 1 9 4` (160 ciclos no monociclo, 195
no pipeline, 4,81 µs contra 3,41 µs), por isso os ciclos e tempos diferem, mas
os clocks máximos são os mesmos:

| | Ciclos (2 6 4 8 0 3) | Clock máximo | Tempo real | Na placa (base 25 Hz) |
|---|---|---|---|---|
| Monociclo | 166 | 33,25 MHz | 4,99 µs | 5 Hz → 33,2 s |
| Pipeline (branch no ID, versão anterior) | 257 | 50,01 MHz | 5,14 µs | — |
| **Pipeline (branch no EX, esta versão)** | **202** | **57,25 MHz** | **3,53 µs** | **25 Hz → 8,1 s** |

Na placa (modelo ideal) o pipeline fica ~4× mais rápido. Medido no Quartus, o
ganho real é 1,4× (3,53 µs contra 4,99 µs): o clock máximo subiu 1,7× em vez
de 5×, porque os estágios não têm o mesmo tamanho (o mais lento define o
clock) e os registradores entre estágios acrescentam atraso.

Com o **mesmo clock**, o pipeline ainda termina depois do monociclo (202
contra 166 ciclos): ele perde 4 ciclos enchendo os estágios, 1 bolha a cada
load-use e 2 a cada desvio tomado, e no máximo termina 1 instrução por ciclo,
igual ao monociclo. O ganho do pipeline está no **período do clock**: cada
estágio tem só um pedaço do caminho do `lw`, então o clock pode ser mais
rápido. Tempo = ciclos ÷ frequência.

O caminho mais longo agora é EX/MEM → `forwarding_unit` → comparação do
branch → flush do ID/EX (~17 ns).

A tabela completa para os 8 vetores está em
[`programas/README.md`](programas/README.md).

Para mudar a velocidade, troque `CPU_CLK_HZ` e ajuste o `-divide_by` em
[`mips_pipeline.sdc`](mips_pipeline.sdc) para `2 × (25_000_000 / CPU_CLK_HZ)`
(divisão inteira). Com 25 Hz: 25_000_000 / 25 = 1_000_000 → `-divide_by
2000000`. Se `CPU_CLK_HZ` dividir 25 MHz exatamente, isso é o mesmo que
`50_000_000 / CPU_CLK_HZ`.

## 6. Na placa: o top-level da DE10-Lite

```
de10lite_top_pipeline             ← top-level (portas = pinos da placa)
├── divisor de clock 50 MHz → CPU_CLK_HZ (25 Hz)
├── varredor de v[0..5]           (lê a memória pela porta extra debug_addr/debug_data)
├── 6 × seven_seg_decoder         → HEX5 … HEX0
└── mips_pipeline_top             ← o processador
```

| Recurso da placa | Uso |
|---|---|
| `MAX10_CLK1_50` | clock de 50 MHz. O varredor usa direto; a CPU recebe `CPU_CLK_HZ`. |
| `KEY[0]` | reset (ativo em baixo). Reinicia o programa; segure por pelo menos 0,1 s (o clock da CPU é de 25 Hz). |
| `HEX5 … HEX0` | `v[0] … v[5]`, da esquerda para a direita |

O top é o mesmo do monociclo, trocando só o processador instanciado: mesmo
divisor, mesmo varredor e mesma pinagem, para a comparação ser justa.

**Divisor sem reset.** O PC tem reset síncrono, que só acontece numa borda de
`clk_cpu`. Se o divisor também fosse zerado pelo reset, `clk_cpu` pararia
enquanto o botão estivesse apertado e o PC nunca seria zerado. Por isso o
divisor roda livre.

## 7. Verificação

**21 testbenches, 256 verificações, 0 falhas** (Icarus Verilog 12). Os logs
ficam em [`sim/`](sim/).

| Testbench | Verificações | O que cobre |
|---|---|---|
| `tb_alu` | 11 | operações e flag zero |
| `tb_alu_control` | 22 | `alu_op` × `funct` |
| `tb_control_unit` | 22 | sinais de cada opcode |
| `tb_register_file` | 9 | $0, escrita, leitura write-first |
| `tb_sign_extend` | 8 | positivos e negativos |
| `tb_instruction_memory` | 7 | carga via `$readmemb` |
| `tb_data_memory` | 6 | escrita síncrona, leitura combinacional, porta extra |
| `tb_if_id_register` | 8 | stall, flush, prioridade do flush |
| `tb_id_ex_register` | 6 | propagação e flush (bolha) |
| `tb_ex_mem_register` | 3 | propagação |
| `tb_mem_wb_register` | 4 | propagação |
| `tb_forwarding_unit` | 14 | EX/MEM, MEM/WB, prioridade, $0 |
| `tb_hazard_detection_unit` | 15 | load-use, branch em EX/MEM, flush (bloco isolado; no top o stall de branch fica desligado) |
| `tb_seven_seg_decoder` | 16 | 0–F |
| `tb_mips_pipeline_top` | 12 | programa de fumaça |
| `tb_pipeline_hazards` | 27 | perigos de dados no processador inteiro |
| `tb_branch_jump_pipeline` | 21 | `beq`/`bne`/`j`, flush |
| `tb_branch_operands_pipeline` | 10 | branch dependendo de resultado em EX/MEM |
| `tb_branch_ex_pipeline` | 17 | branch decidido no EX: 2 instruções descartadas, forwarding no branch, branch × jump, `j` parado por load-use |
| `tb_sort_program` | 14 | sort do enunciado: 8 3 7 1 9 4 → 1 3 4 7 8 9 |
| `tb_de10lite_top_pipeline` | 4 | top da placa: divisor, varredor, displays, reset |

Também:

- **Teste de mutação** ([`tb/mutation_test.py`](tb/mutation_test.py)): injeta
  bugs no RTL (forwarding desligado, hazard ignorando `rt`, comparador de
  branch truncado…) e confere se algum testbench pega cada um. Resultado:
  **96 de 98 mutantes detectados** ([`sim/mutation_test.log`](sim/mutation_test.log)).
  Os 2 sobreviventes são equivalentes: J1 (jump sem os 4 bits altos do PC+4;
  todos os endereços ficam abaixo de 256 MB, então esses bits são sempre 0) e
  B1 (mexe no stall de "branch no ID" da `hazard_detection_unit`, que no top
  fica desligado desde que o branch passou para o EX).
- **Os 8 vetores de [`programas/`](programas/README.md)** foram rodados no
  processador completo e todos terminam ordenados.

## 8. Como rodar

**Simulação** (da raiz desta pasta, `pipeline/`):

```bash
iverilog -g2012 -o sim/tb_sort_program.vvp tb/tb_sort_program.v rtl/*.v
vvp sim/tb_sort_program.vvp
```

Troque `tb_sort_program` por qualquer outro testbench de `tb/`. As ondas (`.vcd`)
abrem no GTKWave.

**Na placa:**

1. Abra `mips_pipeline.qpf` no Quartus Prime Lite.
2. Compile (Ctrl+L).
3. No Programmer, grave `output_files/mips_pipeline.sof` (use só o `.sof`; o
   `.pof` grava a flash) e clique **Start**.
4. Aperte `KEY[0]` para reiniciar e acompanhe a ordenação nos displays.

Vetor novo: edite `asm/sort.asm`, rode `python tb/assemble_sort.py` (sobrescreve
`tb/sort_program.bin`; restaure o vetor do enunciado depois), cole o resultado em
`programas/ao_vivo/sort_program.bin` e recompile. Para gravar vetores prontos
sem recompilar, use `compilar_vetores.ps1` (ver
[`programas/README.md`](programas/README.md)).

## 9. Estrutura da pasta

```
rtl/                 RTL do processador + top da DE10-Lite
  mips_pipeline_top.v      processador (5 estágios)
  if_id/id_ex/ex_mem/mem_wb_register.v
  forwarding_unit.v, hazard_detection_unit.v
  control_unit.v, alu.v, alu_control.v, register_file.v, sign_extend.v
  instruction_memory.v, data_memory.v
  seven_seg_decoder.v, de10lite_top_pipeline.v
tb/                  testbenches, binários de teste, montadores e teste de mutação
asm/sort.asm         programa de ordenação
programas/           um vetor por pasta (+ ao_vivo/, que a placa carrega)
sim/                 logs das simulações
mips_pipeline.qpf/.qsf/.sdc   projeto Quartus
compilar_vetores.ps1 gera um .sof por vetor
```

---

Assistência de desenvolvimento, revisão e correções: Claude (Anthropic).

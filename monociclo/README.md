# MIPSort — Processador MIPS Monociclo (2ª entrega)

Processador MIPS de 32 bits **monociclo** (uma instrução por ciclo de clock),
com suporte a `j`, descrito em Verilog e embarcado na placa **DE10-Lite**
(Intel MAX 10, `10M50DAF484C7G`). Ele executa o programa de ordenação do
enunciado (sort/swap, ordenação por inserção) e mostra o vetor ordenado nos 6
displays de 7 segmentos da placa.

Projeto da disciplina de Arquitetura de Sistemas Digitais e Laboratório (UFAM).
A versão com pipeline de 5 estágios está na pasta [`../pipeline`](../pipeline/). O montador
que gera o binário do programa é `tb/assemble_sort.py`.

**Equipe:** Larissa Rafaela Ribeiro de Souza, Samy Mallmann, Paulo Filho.

▶ **Vídeo da apresentação final (4ª entrega):** https://youtu.be/dUP8jyX-l_M  
▶ Vídeo da 2ª entrega: https://youtu.be/kyQxKPGruIw

📄 O relatório técnico final (monociclo + pipeline) está em [`../relatorio/`](../relatorio/relatorio_MIPSort_entrega_4.pdf).

> **Versão com clock lento (3ª apresentação).** Esta cópia é igual à 2ª entrega,
> exceto pelo clock do processador: em vez de 25 MHz, a CPU roda a **5 Hz**
> (parâmetro `CPU_CLK_HZ` em `rtl/de10lite_top_monociclo.v`, e `-divide_by`
> correspondente em `mips_monociclo.sdc`). Com isso dá para ver as trocas do
> sort acontecendo nos displays: o vetor do enunciado leva **160 ciclos = 32 s**.
>
> Comparação com a versão com pipeline: as duas usam o **mesmo clock de base**,
> 25 Hz, que é o tempo de um estágio. O pipeline avança a cada batida (25 Hz).
> O monociclo precisa de 5 batidas por instrução, porque num único ciclo a
> instrução atravessa os 5 estágios (busca, decodificação, execução, memória e
> escrita): 25 / 5 = **5 Hz**. Assim o vetor do enunciado leva 32 s no
> monociclo e ~7,8 s no pipeline (195 ciclos a 25 Hz).

## Sumário

1. [Visão geral da arquitetura](#1-visão-geral-da-arquitetura)
2. [Conjunto de instruções](#2-conjunto-de-instruções)
3. [Caminho de dados (datapath)](#3-caminho-de-dados-datapath)
4. [Os módulos, um a um](#4-os-módulos-um-a-um)
5. [Unidade de controle](#5-unidade-de-controle)
6. [ULA e controle da ULA](#6-ula-e-controle-da-ula)
7. [Cálculo do próximo PC: desvios e jump](#7-cálculo-do-próximo-pc-desvios-e-jump)
8. [Um ciclo, passo a passo](#8-um-ciclo-passo-a-passo)
9. [Decisões de projeto](#9-decisões-de-projeto)
10. [Na placa: o top-level da DE10-Lite](#10-na-placa-o-top-level-da-de10-lite)
11. [O programa de ordenação](#11-o-programa-de-ordenação)
12. [Verificação](#12-verificação)
13. [Monociclo × pipeline](#13-monociclo--pipeline)
14. [Estrutura da pasta](#14-estrutura-da-pasta)
15. [Como usar](#15-como-usar)

---

## 1. Visão geral da arquitetura

Num processador **monociclo**, cada instrução começa e termina dentro de **um
único ciclo de clock**. Entre uma borda de subida e a seguinte, a instrução é:

1. **buscada** na memória de instruções (endereço = PC);
2. **decodificada**: o opcode vai para a unidade de controle e os campos `rs`,
   `rt`, `rd` e o imediato vão para o banco de registradores e o extensor de sinal;
3. **executada** na ULA;
4. levada à **memória de dados**, se for `lw` ou `sw`;
5. **gravada** no registrador de destino.

Tudo isso é lógica combinacional. Só três elementos guardam estado e são
atualizados **juntos, na borda de subida do clock**:

| Elemento | Quando muda |
|---|---|
| PC | toda borda (recebe o próximo PC) |
| Banco de registradores | quando `reg_write = 1` |
| Memória de dados | quando `mem_write = 1` (instrução `sw`) |

O preço da simplicidade: o período do clock precisa caber o **caminho mais
longo**, que é o do `lw` (memória de instruções → banco → ULA → memória de
dados → banco). Todas as instruções pagam esse tempo, inclusive as rápidas como
o `j`. Na placa, o processador roda a **5 Hz** (`CPU_CLK_HZ`, o clock de
50 MHz dividido por 10 000 000), lento de propósito para dar para acompanhar a
execução nos displays. Com `CPU_CLK_HZ = 25_000_000` volta aos 25 MHz da
2ª entrega, ainda com folga para esse caminho.

O datapath é **parametrizado** pela largura (`WIDTH`): registradores, ULA, PC e
memória de dados acompanham o parâmetro, e a instrução continua sempre com 32
bits (formato da ISA). Foi testado com `WIDTH` = 16, 32 e 64; na placa, 32.

## 2. Conjunto de instruções

São 12 instruções, exatamente as que o programa de ordenação usa:

| Tipo | Instruções | O que fazem |
|---|---|---|
| R | `add`, `sub`, `and`, `or`, `slt`, `sll` | operação entre registradores; `sll` desloca por uma constante (`shamt`) |
| I | `addi` | soma com imediato |
| I | `lw`, `sw` | leitura e escrita na memória de dados (endereço = `rs + imediato`) |
| I | `beq`, `bne` | desvio condicional (igual / diferente) |
| J | `j` | salto incondicional (novo nesta entrega) |

### Formatos

Toda instrução tem 32 bits, e os 6 primeiros são sempre o **opcode**. Os
exemplos abaixo são palavras reais de `tb/sort_program.bin`:

```
Tipo R    opcode  rs     rt     rd     shamt  funct
          6 bits  5      5      5      5      6
slt $t0, $s0, $a1
          000000  10000  00101  01000  00000  101010
                  $s0    $a1    $t0           slt

Tipo I    opcode  rs     rt     imediato
          6 bits  5      5      16
lw $t3, 0($t2)
          100011  01010  01011  0000000000000000
          lw      $t2    $t3    0

Tipo J    opcode  endereço
          6 bits  26
j for2tst
          000010  00000000000000000000010010
          j       palavra 18  →  PC = 18 × 4 = 0x48
```

| Instrução | opcode | funct |
|---|---|---|
| tipo R | `000000` | add `100000` · sub `100010` · and `100100` · or `100101` · slt `101010` · sll `000000` |
| addi | `001000` | — |
| lw | `100011` | — |
| sw | `101011` | — |
| beq | `000100` | — |
| bne | `000101` | — |
| j | `000010` | — |

## 3. Caminho de dados (datapath)

```mermaid
flowchart LR
    PC[PC] --> IMEM[Memória de<br/>instruções]
    PC --> ADD4[PC + 4]
    IMEM -->|opcode| CU[Unidade de<br/>controle]
    IMEM -->|rs, rt, rd| RF[Banco de<br/>registradores]
    IMEM -->|imm16| SE[Extensor<br/>de sinal]
    IMEM -->|funct| AC[Controle<br/>da ULA]
    CU -->|alu_op| AC
    RF -->|read_data1| ALU[ULA]
    RF -->|read_data2| MUXB{{mux B}}
    SE --> MUXB
    MUXB --> ALU
    AC -->|alu_ctrl| ALU
    ALU -->|endereço| DMEM[Memória de<br/>dados]
    RF -->|read_data2| DMEM
    ALU --> WB{{mux write-back}}
    DMEM --> WB
    WB -->|write_data| RF
    ADD4 --> BADD[Somador<br/>de desvio]
    SE -->|imm x 4| BADD
    ALU -->|zero| NPC{{mux próximo PC}}
    ADD4 --> NPC
    BADD --> NPC
    IMEM -->|addr26| NPC
    NPC --> PC
```

Os multiplexadores do datapath, e quem os controla:

| Mux | Escolhe entre | Sinal |
|---|---|---|
| Operando B da ULA | `read_data2` · imediato estendido · `shamt` | `alu_src` (e o caso especial do `sll`) |
| Write-back | resultado da ULA · dado lido da memória | `mem_to_reg` |
| Registrador destino | `rt` · `rd` | `reg_dst` |
| Próximo PC | PC+4 · alvo do desvio · alvo do jump | `branch_eq`/`branch_ne` + `zero`, `jump` |

Tudo isso está ligado em [`rtl/mips_monociclo_top.v`](rtl/mips_monociclo_top.v),
dividido em seções: busca, decodificação, execução, memória e write-back.

## 4. Os módulos, um a um

Cada caixa do datapath é um arquivo em `rtl/`.

### PC — [`pc_register.v`](rtl/pc_register.v)
Registrador com o endereço da instrução atual. Copia `next_pc` a cada borda de
subida. O reset é **síncrono**: só zera o PC se `reset = 1` no momento da borda.

### Somadores — [`adder.v`](rtl/adder.v)
Somador combinacional genérico, usado duas vezes:
- **PC + 4**: cada instrução ocupa 4 bytes, então a próxima está 4 endereços à frente;
- **alvo do desvio**: `PC + 4 + (imediato << 2)`.

O estouro "dá a volta" (aritmética modular), como no hardware real.

### Memória de instruções — [`instruction_memory.v`](rtl/instruction_memory.v)
Memória só de leitura, combinacional, com o programa. Na placa, 64 palavras de
32 bits.
- O conteúdo é carregado com `$readmemb` a partir do arquivo indicado por
  `INSTR_INIT_FILE` (binário puro, uma instrução por linha). É assim que o
  programa entra no FPGA: o Quartus embute esse conteúdo no `.sof`.
- O endereço vem em **bytes**, como no MIPS. Como toda instrução é alinhada em
  4 bytes, os 2 bits menos significativos são ignorados (`address[..:2]`).

### Unidade de controle — [`control_unit.v`](rtl/control_unit.v)
Olha só o opcode e gera todos os sinais que configuram o datapath para aquela
instrução. Detalhes na [seção 5](#5-unidade-de-controle).

### Banco de registradores — [`register_file_monociclo.v`](rtl/register_file_monociclo.v)
Os 32 registradores do MIPS (`$t0`, `$s0`, `$a0`…).
- **Duas leituras** combinacionais ao mesmo tempo (`rs` e `rt`).
- **Uma escrita** por ciclo, na borda de subida, quando `reg_write = 1`.
- **`$0` sempre vale zero**: a leitura retorna 0 e a escrita é ignorada.
- **Sem bypass**: a leitura devolve sempre o valor do início do ciclo. Ver
  [decisões de projeto](#9-decisões-de-projeto).

### Extensor de sinal — [`sign_extend.v`](rtl/sign_extend.v)
Leva o imediato de 16 bits para a largura do datapath **repetindo o bit de
sinal** (bit 15). Assim, `-1` (`0xFFFF`) vira `0xFFFFFFFF`, que continua sendo −1.
Usado em `addi $s1, $s1, -1`, nos offsets de `lw`/`sw` e no deslocamento dos
desvios, que pode ser negativo (desvio para trás).

### Controle da ULA — [`alu_control.v`](rtl/alu_control.v)
Segundo nível de controle: combina o `alu_op` (da unidade de controle) com o
`funct` (da instrução) e gera o código de 4 bits da operação.
Detalhes na [seção 6](#6-ula-e-controle-da-ula).

### ULA — [`alu.v`](rtl/alu.v)
Faz AND, OR, ADD, SUB, SLT (com sinal), NOR e SLL. Também gera a flag
**`zero`** (resultado igual a 0), que decide os desvios.

### Memória de dados — [`data_memory.v`](rtl/data_memory.v)
Onde o vetor mora. 64 palavras de 32 bits, começa zerada.
- **Escrita síncrona** (`sw`, com `mem_write = 1`): endereço vem da ULA, dado vem de `read_data2`.
- **Leitura combinacional** (`lw`).
- **Porta extra de leitura** (`debug_addr` / `debug_data`), independente do
  processador, usada só para mostrar o vetor nos displays.

### Decodificador de 7 segmentos — [`seven_seg_decoder.v`](rtl/seven_seg_decoder.v)
Converte 4 bits (0–F) nos 7 segmentos do display. A saída é **ativa em nível
baixo** (0 acende o segmento), como os displays da DE10-Lite exigem.

## 5. Unidade de controle

| Instrução | `reg_dst` | `alu_src` | `mem_to_reg` | `reg_write` | `mem_write` | `branch_eq` | `branch_ne` | `jump` | `alu_op` |
|---|---|---|---|---|---|---|---|---|---|
| tipo R | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | `10` |
| addi | 0 | 1 | 0 | 1 | 0 | 0 | 0 | 0 | `00` |
| lw | 0 | 1 | 1 | 1 | 0 | 0 | 0 | 0 | `00` |
| sw | 0 | 1 | 0 | 0 | 1 | 0 | 0 | 0 | `00` |
| beq | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | `01` |
| bne | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | `01` |
| j | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | `00` |

O que cada sinal faz:

- **`reg_dst`**: o destino é `rd` (tipo R) ou `rt` (addi, lw).
- **`alu_src`**: o segundo operando da ULA é um registrador (0) ou o imediato (1).
- **`mem_to_reg`**: o valor gravado no registrador vem da ULA (0) ou da memória (1, só `lw`).
- **`reg_write`** / **`mem_write`**: habilitam a escrita no banco / na memória.
- **`branch_eq`** / **`branch_ne`** / **`jump`**: indicam ao mux do próximo PC que tipo de desvio é.
- **`alu_op`**: o que a ULA deve fazer (ver seção 6).

Um **opcode desconhecido** deixa todos os sinais em 0: não escreve em
registrador nem em memória, então nenhum estado é alterado.

O sinal `mem_read` também existe (vale 1 no `lw`), mas fica sem uso: no
monociclo a leitura da memória de dados é sempre combinacional. Ele foi mantido
para a unidade de controle ser idêntica à da versão com pipeline, onde o sinal
viaja pelos registradores de estágio. O Quartus avisa disso, e é esperado.

## 6. ULA e controle da ULA

O controle da ULA tem **dois níveis**, como no Patterson & Hennessy:

**Nível 1 — `alu_op`** (unidade de controle, 2 bits):

| `alu_op` | Significa | Usado por |
|---|---|---|
| `00` | forçar soma | `lw`, `sw` (calcular endereço), `addi` |
| `01` | forçar subtração | `beq`, `bne` (comparar) |
| `10` | olhar o `funct` | tipo R |

**Nível 2 — `alu_ctrl`** (controle da ULA, 4 bits):

| `alu_ctrl` | Operação | Origem |
|---|---|---|
| `0000` | AND | `and` |
| `0001` | OR | `or` |
| `0010` | ADD | `add`, `addi`, `lw`, `sw` |
| `0110` | SUB | `sub`, `beq`, `bne` |
| `0111` | SLT (com sinal) | `slt` |
| `0100` | SLL | `sll` |
| `1100` | NOR | (implementada na ULA, sem instrução que a use) |

**O caso do `sll`.** Em `sll $t1, $s1, 2`, o valor a deslocar está em `rt` e a
quantidade está no campo `shamt`, não em `rs`/`rt` como nas outras instruções
tipo R. Quando o controle indica SLL, o operando A da ULA passa a ser
`read_data2` e o operando B passa a ser o `shamt` estendido com zeros.

## 7. Cálculo do próximo PC: desvios e jump

O próximo PC tem três origens possíveis:

| Situação | Próximo PC |
|---|---|
| Sequencial | `PC + 4` |
| `beq`/`bne` tomado | `PC + 4 + (imediato << 2)` |
| `j` | `{PC+4[31:28], addr26, 00}` |

- **Desvios.** A ULA calcula `rs − rt`. Se der zero, os registradores são
  iguais e a flag `zero` vale 1:
  ```verilog
  branch_taken = (branch_eq & zero) | (branch_ne & ~zero);
  ```
  O imediato conta **instruções**, não bytes; por isso é deslocado 2 bits
  (multiplicado por 4). Como é estendido com sinal, o desvio pode ser para trás,
  e é assim que os laços voltam ao início.
- **Jump.** O endereço é montado concatenando os 4 bits mais altos de PC+4, os
  26 bits da instrução e dois zeros (alinhamento de 4 bytes).
- **Prioridade do mux:** `jump` › desvio tomado › `PC + 4`.

## 8. Um ciclo, passo a passo

Exemplo com `lw $t3, 0($t2)`, a instrução que usa o hardware inteiro:

| Etapa | O que acontece |
|---|---|
| Busca | O PC endereça a memória de instruções, que devolve a palavra `100011 01010 01011 0…0`. Em paralelo, o somador calcula PC+4. |
| Decodificação | O opcode `100011` vai para o controle, que gera `alu_src=1`, `mem_to_reg=1`, `reg_write=1`, `reg_dst=0`, `alu_op=00`. O banco lê `$t2`; o extensor estende o imediato `0`. |
| Execução | A ULA soma `$t2 + 0` e produz o endereço do elemento do vetor. |
| Memória | A memória de dados lê esse endereço e devolve o valor guardado. |
| Write-back | O mux escolhe o dado da memória (`mem_to_reg=1`); o destino é `rt = $t3` (`reg_dst=0`). |
| Borda do clock | `$t3` recebe o valor e o PC vira PC+4, ao mesmo tempo. |

Num `add`, a etapa de memória não é usada (o mux pega o resultado da ULA). Num
`sw`, nada é gravado no banco: a memória recebe `read_data2` na borda. Num
`beq`, nada é gravado: só o PC muda, para PC+4 ou para o alvo.

## 9. Decisões de projeto

**Banco de registradores sem bypass.** Em `addi $s1, $s1, -1` (presente no laço
do sort), a mesma instrução lê e escreve `$s1`. Se a leitura já devolvesse o
valor sendo escrito (bypass "write-first"), a saída da ULA voltaria para a
entrada da ULA no mesmo ciclo: um **laço combinacional**, sem registrador no
meio. Por isso a leitura sempre devolve o valor do início do ciclo e a escrita
só acontece na borda, que é a semântica clássica do monociclo. O bypass só faz
sentido no pipeline, onde quem escreve e quem lê são instruções diferentes.

**Divisor de clock sem reset.** O PC usa reset síncrono, que precisa de uma
borda de clock para zerar. Se o divisor de clock (50 MHz → 5 Hz) também fosse
zerado pelo reset, o clock da CPU ficaria parado enquanto o botão estivesse
apertado, sem nenhuma borda, e o PC nunca seria zerado. Por isso o divisor
roda livre.

**Swap inline.** O enunciado tem uma função `swap`, mas o processador não tem
`jal`/`jr` nem pilha. O swap virou dois `sw` dentro do laço do sort.

**Porta extra de leitura na memória de dados.** Mostrar o vetor pela porta do
processador atrapalharia a execução. A segunda porta, só de leitura, deixa os
displays observarem a memória sem interferir no programa. Se não for ligada, o
módulo se comporta como uma memória comum.

**`mem_read` mantido.** Ver [seção 5](#5-unidade-de-controle): a unidade de
controle é a mesma do pipeline.

## 10. Na placa: o top-level da DE10-Lite

O top-level do projeto Quartus é o
[`de10lite_top_monociclo.v`](rtl/de10lite_top_monociclo.v). Ele não faz parte
do processador: adapta o `mips_monociclo_top` à placa.

```
de10lite_top_monociclo            ← top-level (portas = pinos da placa)
├── divisor de clock 50 MHz → CPU_CLK_HZ (5 Hz)
├── varredor de v[0..5]
├── 6 × seven_seg_decoder         → HEX5 … HEX0
└── mips_monociclo_top            ← o processador
```

| Recurso da placa | Uso |
|---|---|
| `MAX10_CLK1_50` | clock de 50 MHz. O varredor usa direto; a CPU recebe 5 Hz (`CPU_CLK_HZ`). |
| `KEY[0]` | reset (o botão é ativo em baixo: `reset = ~KEY[0]`). Reinicia o programa; segure por pelo menos 0,2 s (1 período a 5 Hz). |
| `HEX5 … HEX0` | `v[0] … v[5]`, da esquerda para a direita, todos ao mesmo tempo |

**Como os 6 displays mostram o vetor ao mesmo tempo.** Um contador (`scan`)
percorre os endereços de `v[0]` a `v[5]` na porta extra da memória de dados, um
por ciclo de 50 MHz, e guarda os 4 bits baixos de cada elemento num registrador
próprio (`digito[k]`). Cada registrador alimenta um decodificador de 7
segmentos. Como o programa termina num laço infinito (`done: j done`), a
memória fica parada com o vetor ordenado, e os displays também.

Cada display mostra um dígito hexadecimal (4 bits). Para valores de 0 a 9, é
igual ao decimal; por isso os vetores de teste usam 0–9.

## 11. O programa de ordenação

[`asm/sort.asm`](asm/sort.asm) é a tradução manual do `sort`/`swap` do
enunciado, com os registradores pedidos: `v → $a0`, `n → $a1`, `i → $s0`,
`j → $s1`.

```c
void sort(int v[], int n) {
    int i, j;
    for (i = 0; i < n; i += 1)
        for (j = i - 1; j >= 0 && v[j] > v[j+1]; j -= 1)
            swap(v, j);
}
```

```asm
        # 6 pares addi/sw gravam o vetor de entrada na memória de dados
sort:    addi $s0, $0, 0          # i = 0
for1tst: slt  $t0, $s0, $a1       # i < n ?
         beq  $t0, $0, exit1
         addi $s1, $s0, -1        # j = i - 1
for2tst: slt  $t0, $s1, $0        # j < 0 ?
         bne  $t0, $0, exit2
         sll  $t1, $s1, 2         # j * 4
         add  $t2, $a0, $t1       # &v[j]
         lw   $t3, 0($t2)         # v[j]
         lw   $t4, 4($t2)         # v[j+1]
         slt  $t0, $t4, $t3       # v[j+1] < v[j] ?
         beq  $t0, $0, exit2
         sw   $t4, 0($t2)         # swap inline
         sw   $t3, 4($t2)
         addi $s1, $s1, -1        # j -= 1
         j    for2tst
exit2:   addi $s0, $s0, 1         # i += 1
         j    for1tst
exit1:
done:    j    done                # laço infinito: vetor fica parado na memória
```

- **Os valores do vetor estão no imediato dos `addi`**, dentro do binário. Os
  `sw` iniciais os gravam na memória de dados, e o sort os traz de volta com `lw`.
- O MIPS só tem desvio por igual ou diferente. Para "menor que", o programa
  usa `slt` e depois `beq`/`bne` comparando com `$0`.
- Os dois `j` fecham os laços, por isso o jump era essencial nesta entrega.
- O programa tem 33 instruções e termina em `done`, no PC = 128.

**Execução com o vetor do enunciado** (memória ao fim de cada volta do laço externo):

| `i` | Vetor | Trocas |
|---|---|---|
| início | 8 3 7 1 9 4 | — |
| 1 | 3 8 7 1 9 4 | 1 |
| 2 | 3 7 8 1 9 4 | 1 |
| 3 | 1 3 7 8 9 4 | 3 |
| 4 | 1 3 7 8 9 4 | 0 |
| 5 | 1 3 4 7 8 9 | 3 |

São 8 trocas no total, cada uma com dois `sw`.

## 12. Verificação

Cada bloco tem o próprio testbench em `tb/`, e o processador inteiro tem quatro
testes de sistema. **14 testbenches, 114 verificações, 0 falhas**, no Icarus
Verilog. A saída de cada teste está em `sim/*.log`.

| Testbench | O que confere | OK |
|---|---|---|
| `tb_adder` | somador | 6 |
| `tb_alu` | todas as operações e a flag zero | 11 |
| `tb_alu_control` | `alu_op` + `funct` → `alu_ctrl` | 8 |
| `tb_control_unit` | sinais de cada opcode | 8 |
| `tb_data_memory` | escrita síncrona, leitura e porta extra | 6 |
| `tb_instruction_memory` | carga do `.bin` e endereçamento em bytes | 7 |
| `tb_pc_register` | atualização e reset síncrono | 7 |
| `tb_register_file_monociclo` | leituras, escrita, `$0` e ausência de bypass | 7 |
| `tb_seven_seg_decoder` | os 16 dígitos | 16 |
| `tb_sign_extend` | positivos e negativos | 8 |
| `tb_mips_monociclo_top` | programa de fumaça: aritmética, memória, desvio, `sll` e `j` | 10 |
| `tb_branch_jump_monociclo` | `beq`/`bne` tomado e não tomado, laço para trás, `j` | 9 |
| `tb_sort_program_monociclo` | vetor ordenado e PC preso em `done` | 7 |
| `tb_de10lite_top_monociclo` | o que chega aos displays, reset e `N_ITEMS` | 4 |

O teste de desvios foi escrito para não deixar passar um desvio errado: cada
instrução que deve ser pulada escreve num registrador exclusivo, que precisa
continuar em 0.

Formas de onda (GTKWave):

| | |
|---|---|
| ![PC avançando](prints/01_pc_avancando.png) | ![Branch tomado](prints/02_branch_tomado.png) |
| PC avançando de 4 em 4 | Branch tomado |
| ![Escrita na memória durante o sort](prints/03_sort_dmem_escrita.png) | ![Jump tomado](prints/04_jump_tomado.png) |
| Escritas na memória durante o sort | Jump tomado |
| ![Vetor ordenado](prints/05_sort_vetor_ordenado.png) | |
| Vetor final ordenado | |

Na placa, além do vetor do enunciado, foram conferidos vetores com zero, com
valores repetidos e outros; a lista está em [`programas/`](programas/README.md).

## 13. Monociclo × pipeline

| | Monociclo (esta pasta) | Pipeline ([`../pipeline`](../pipeline/)) |
|---|---|---|
| Instruções em execução ao mesmo tempo | 1 | até 5, uma por estágio |
| Ciclos por instrução | 1 | 1 no caso ideal, mais nos stalls |
| Período do clock | o da instrução mais lenta (`lw`) | o do estágio mais lento |
| Registradores entre estágios | não | IF/ID, ID/EX, EX/MEM, MEM/WB |
| Hazards | não existem | de dados, de controle e estruturais, tratados no pipeline |
| Bypass no banco de registradores | não (criaria laço combinacional) | faz sentido: quem escreve e quem lê são instruções diferentes |

## 14. Estrutura da pasta

- `rtl/` — blocos do processador (`alu`, `alu_control`, `control_unit`,
  `register_file_monociclo`, `instruction_memory`, `data_memory`, `pc_register`,
  `adder`, `sign_extend`, `mips_monociclo_top`) e o wrapper da placa
  `de10lite_top_monociclo` (+ `seven_seg_decoder`). Todos parametrizados.
- `tb/` — um testbench por bloco, mais os testes de sistema
  (`tb_mips_monociclo_top`, `tb_branch_jump_monociclo`, `tb_sort_program_monociclo`,
  `tb_de10lite_top_monociclo`), e os programas em **binário puro** (`*.bin`,
  uma palavra de 32 bits por linha, lida com `$readmemb`).
- `asm/sort.asm` — programa de ordenação (sort/swap do enunciado).
- `programas/` — um vetor por pasta (`.bin`, `.asm` e saída esperada); a placa
  carrega `programas/ao_vivo/`.
- `compilar_vetores.ps1` — gera um `.sof` por vetor (`output_files/vetor_*.sof`).
- `sim/*.log` — saída de cada testbench (evidência dos testes).
- `prints/` — capturas de tela das simulações.
- `mips_monociclo.qpf/.qsf/.sdc` — projeto Quartus (top-level `de10lite_top_monociclo`).

## 15. Como usar

### Na placa

O programa da placa é o de `programas/ao_vivo/sort_program.bin` (pasta fixa
do "vetor do momento", ver [`programas/ao_vivo`](programas/ao_vivo/LEIAME.md)),
definido em `INSTR_INIT_FILE` no `rtl/de10lite_top_monociclo.v` (caminho
relativo à pasta do `.qpf`).

1. Abra `mips_monociclo.qpf` no Quartus Prime Lite com suporte ao MAX 10 (os `.sof` e relatórios do Quartus desta entrega foram gerados na versão 18.0; os `.sof` estão nas Releases do repositório).
2. Compile (**Processing → Start Compilation**).
3. Grave com **Tools → Programmer**, usando `output_files/mips_monociclo.sof`.
4. Os displays mostram o vetor ordenado; `KEY[0]` reinicia o programa.

### Trocar o vetor

Cada vetor testado fica numa pasta própria em [`programas/`](programas/README.md)
(binário, assembly e saída esperada). Para trocar o vetor da placa, cole o `.bin`
em `programas/ao_vivo/sort_program.bin` e recompile. Os testbenches continuam usando
`tb/sort_program.bin` (vetor do enunciado `8 3 7 1 9 4`). Para gerar um `.bin`
com outro vetor, edite `asm/sort.asm` e rode `python tb/assemble_sort.py`
(o montador sobrescreve `tb/sort_program.bin`; restaure o vetor do enunciado depois).

### Simulação (Icarus Verilog), a partir da raiz do projeto

```bash
iverilog -o sim/tb_sort_program_monociclo.vvp rtl/*.v tb/tb_sort_program_monociclo.v
vvp sim/tb_sort_program_monociclo.vvp
```

Troque `tb_sort_program_monociclo` pelo nome de qualquer outro testbench de `tb/`.

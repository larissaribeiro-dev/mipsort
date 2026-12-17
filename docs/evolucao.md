# As quatro entregas

O projeto foi entregue em quatro partes ao longo do semestre. Os relatórios de cada
uma estão em [`relatorio/`](../relatorio/). Este repositório contém o estado da **4ª entrega**;
as anteriores são versões menores do mesmo trabalho, não projetos distintos.

| Parte | Conteúdo | Relatório | Vídeo (referência) |
|---|---|---|---|
| 1ª | Plano, ISA, programa `sort.asm` traduzido à mão, montador e `.bin` (originais em [`entrega-1/`](entrega-1/)) | `relatorio_mips_sort_entrega_1.pdf` | https://www.youtube.com/watch?v=zOfsZKP2RnM |
| 2ª | Processador monociclo em Verilog, projeto Quartus, 14 testbenches, parametrização, jumps | `relatorio_mips_sort_entrega_2.pdf` | https://www.youtube.com/watch?v=kyQxKPGruIw |
| 3ª | Pipeline de 5 estágios com tratamento de hazards, 21 testbenches, teste de mutação | `relatorio_MIPSort_entrega_3.pdf` | https://www.youtube.com/watch?v=McEvDlEYcjs |
| 4ª | Integração, demonstração na placa, desvio no EX, relatório técnico final (IEEE) | `relatorio_MIPSort_entrega_4.pdf` (+ `fonte_latex_entrega_4/`) | https://www.youtube.com/watch?v=dUP8jyX-l_M |

Os vídeos são citados só como apoio para entender cada parte; o conteúdo deles não
foi comparado com o repositório na preparação (o acesso ao YouTube não foi possível).

## Relação entre as cópias

- O `sort_program.bin` é o mesmo arquivo (mesmo MD5) nas quatro entregas.
- Monociclo (2ª → 4ª): muda o divisor de clock no top-level (`CPU_CLK_HZ`, padrão 5 Hz) e o caminho do
  arquivo de instruções (`programas/ao_vivo/`).
- Pipeline (3ª → 4ª): RTL idêntico; só comentários diferem.
- Na 1ª entrega o clock planejado era 50 MHz; na 2ª, 25 MHz; na versão final, 5 Hz / 25 Hz para
  demonstração visível.

## Autoria e IA

Trabalho da equipe (Larissa Rafaela Ribeiro de Souza, Samy Mallmann, Paulo Filho),
com assistência do Claude (Anthropic) em desenvolvimento, revisão e correções.

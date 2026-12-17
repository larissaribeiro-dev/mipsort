//=============================================================================
// MIPSort - Processador MIPS (disciplina de Arquitetura de Sistemas Digitais e
// Laboratorio) - UFAM - Depto. de Engenharia da Computacao
//
// Autores:
//   Larissa Rafaela Ribeiro de Souza
//   Samy Mallmann
//   Paulo Filho
// Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
//
// Arquivo: rtl/de10lite_top_monociclo.v
//=============================================================================
// Wrapper especifico da placa DE10-Lite para a versao MONOCICLO do
// processador (2a entrega). Liga clock/reset nos pinos fisicos e mostra o
// vetor ja' ordenado nos 6 displays de 7 segmentos AO MESMO TEMPO, um
// elemento por display, da esquerda pra direita:
//   HEX5 HEX4 HEX3 HEX2 HEX1 HEX0  =  v[0] v[1] v[2] v[3] v[4] v[5]
//   KEY[0] = reset (reinicia o programa)      KEY[1] = nao usado
// Com N_ITEMS < 6, os displays que sobram ficam apagados (os da direita).
//
// Como o processador so' tem uma porta de leitura de observacao
// (debug_addr/debug_data), um pequeno "varredor" percorre os enderecos
// v[0..N-1] ciclo a ciclo (a 50 MHz) e guarda o digito de cada elemento num
// registrador proprio - assim os 6 displays ficam sempre atualizados, sem
// botao. Como o programa termina num laco infinito (done: j done), a memoria
// de dados fica estavel com o vetor ja' ordenado.
//
// Cada display mostra o digito menos significativo (4 bits) do elemento:
// para valores de 0 a 9 e' identico ao decimal.
//
// Parametros:
//   INSTR_INIT_FILE  programa (binario) carregado na memoria de instrucoes.
//                    Um vetor por pasta em programas/ (ver programas/README.md).
//                    Caminho relativo a' raiz do projeto (pasta do .qpf, e
//                    tambem a pasta de onde as simulacoes sao executadas).
//   N_ITEMS          quantidade de elementos do vetor exibidos (v[0..N-1],
//                    maximo 6 = numero de displays da placa).
//   CPU_CLK_HZ       frequencia do clock do processador, gerada a partir dos
//                    50 MHz da placa. Padrao: 5 Hz (clock LENTO, para dar
//                    tempo de ver as trocas nos displays: o sort do enunciado
//                    leva 160 ciclos = 32 s). Precisa dividir 25 MHz de forma
//                    exata (ex.: 1, 2, 5, 10, 25_000_000). Com 25_000_000 volta
//                    ao comportamento original (25 MHz).
//                    Comparacao com o pipeline: os dois usam o MESMO clock de
//                    base (25 Hz = tempo de 1 estagio). O pipeline avanca a
//                    cada batida (25 Hz); o monociclo precisa de 5 batidas por
//                    instrucao, porque o caminho dele atravessa os 5 estagios
//                    num ciclo so' -> 25 / 5 = 5 Hz.
// =============================================================================

module de10lite_top_monociclo #(
    parameter INSTR_INIT_FILE = "programas/ao_vivo/sort_program.bin",
    parameter N_ITEMS         = 6,
    parameter CPU_CLK_HZ      = 5
) (
    input  wire       MAX10_CLK1_50,  // clock de 50 MHz da placa
    input  wire [1:0] KEY,            // botoes fisicos - KEY[0] = reset (nivel baixo); KEY[1] nao usado
    output wire [6:0] HEX0,           // v[5]
    output wire [6:0] HEX1,           // v[4]
    output wire [6:0] HEX2,           // v[3]
    output wire [6:0] HEX3,           // v[2]
    output wire [6:0] HEX4,           // v[1]
    output wire [6:0] HEX5            // v[0]
);

    localparam IDX_WIDTH = $clog2(N_ITEMS);

    wire reset  = ~KEY[0];
    wire clk    = MAX10_CLK1_50;  // clock "cru" de 50 MHz - usado no varredor

    // ------------------------------------------------------------------
    // Divisor de clock: 50 MHz -> CPU_CLK_HZ, so' para o processador.
    // Um contador conta HALF_PERIOD bordas de 50 MHz e entao inverte clk_cpu,
    // entao o periodo de clk_cpu e' 2*HALF_PERIOD ciclos de 50 MHz.
    //   CPU_CLK_HZ = 5          -> HALF_PERIOD = 5_000_000 -> 5 Hz (padrao)
    //   CPU_CLK_HZ = 10         -> HALF_PERIOD = 2_500_000 -> 10 Hz
    //   CPU_CLK_HZ = 25_000_000 -> HALF_PERIOD = 1         -> 25 MHz (antigo)
    // IMPORTANTE: o divisor NAO e' zerado pelo reset (roda livre, sempre
    // alternando) - se ele parasse durante o reset, clk_cpu ficaria travado
    // sem nenhuma borda de subida enquanto reset=1, e o pc_register (que usa
    // reset SINCRONO, so' zera na borda do proprio clk_cpu) nunca chegaria a
    // amostrar o reset e ficaria com PC indefinido (x) para sempre. Deixando
    // o divisor livre, garantimos que sempre existe pelo menos uma borda de
    // clk_cpu enquanto o board segura o reset (segure KEY[0] por pelo menos
    // 1 periodo do clock lento: 0,2 s a 5 Hz).
    // ------------------------------------------------------------------
    localparam integer HALF_PERIOD = 25_000_000 / CPU_CLK_HZ;
    localparam integer DIV_WIDTH   = (HALF_PERIOD > 1) ? $clog2(HALF_PERIOD) : 1;

    reg                 clk_cpu = 1'b0;
    reg [DIV_WIDTH-1:0] div_cnt = {DIV_WIDTH{1'b0}};
    always @(posedge clk) begin
        if (div_cnt == HALF_PERIOD - 1) begin
            div_cnt <= {DIV_WIDTH{1'b0}};
            clk_cpu <= ~clk_cpu;
        end else begin
            div_cnt <= div_cnt + 1'b1;
        end
    end

    // ------------------------------------------------------------------
    // Varredor: percorre v[0..N_ITEMS-1] e guarda o digito de cada um
    // ------------------------------------------------------------------
    reg [IDX_WIDTH-1:0] scan = 0;
    always @(posedge clk)
        scan <= (scan == N_ITEMS - 1) ? {IDX_WIDTH{1'b0}} : scan + 1'b1;

    wire [31:0] debug_addr = {{(30-IDX_WIDTH){1'b0}}, scan, 2'b00};
    wire [31:0] debug_data;

    // digito[k] guarda o valor (4 bits) de v[k]. O endereco (scan) ja' estava
    // estavel durante todo o ciclo anterior, entao debug_data e' valido
    // quando a borda de subida o captura.
    reg [3:0] digito [0:5];
    integer k;
    initial for (k = 0; k < 6; k = k + 1) digito[k] = 4'h0;

    always @(posedge clk)
        digito[scan] <= debug_data[3:0];

    // ------------------------------------------------------------------
    // Processador (alimentado pelo clock dividido, clk_cpu = CPU_CLK_HZ)
    // ------------------------------------------------------------------
    mips_monociclo_top #(
        .WIDTH(32),
        .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(64),
        .DATA_MEM_WORDS(64),
        .INSTR_INIT_FILE(INSTR_INIT_FILE),
        .DATA_INIT_FILE("")
    ) CPU (
        .clk(clk_cpu),
        .reset(reset),
        .debug_addr(debug_addr),
        .debug_data(debug_data)
    );

    // ------------------------------------------------------------------
    // Displays: HEX5 = v[0] (esquerda) ... HEX0 = v[5] (direita)
    // ------------------------------------------------------------------
    wire [6:0] seg [0:5];

    genvar g;
    generate
        for (g = 0; g < 6; g = g + 1) begin : DISP
            wire [6:0] seg_dig;
            seven_seg_decoder DEC (.value(digito[g]), .seg(seg_dig));
            // item g existe? senao, display apagado (todos os segmentos em 1)
            assign seg[g] = (g < N_ITEMS) ? seg_dig : 7'h7F;
        end
    endgenerate

    assign HEX5 = seg[0];
    assign HEX4 = seg[1];
    assign HEX3 = seg[2];
    assign HEX2 = seg[3];
    assign HEX1 = seg[4];
    assign HEX0 = seg[5];

endmodule

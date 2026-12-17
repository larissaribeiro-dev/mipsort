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
// Arquivo: rtl/data_memory.v
//=============================================================================

// Memoria de dados (LW/SW). Escrita sincrona, leitura combinacional -
// mesma ideia da instruction_memory, so' que com porta de escrita.

module data_memory #(
    parameter WIDTH      = 32,
    parameter ADDR_WIDTH = 32,
    parameter MEM_WORDS  = 256,
    parameter INIT_FILE  = ""
) (
    input  wire                  clk,
    input  wire                  mem_write,
    input  wire [ADDR_WIDTH-1:0] address,
    input  wire [WIDTH-1:0]      write_data,
    output wire [WIDTH-1:0]      read_data,

    // Segunda porta de leitura, so' combinacional, independente da porta
    // usada pelo processador (lw/sw). Existe so' pra permitir observar o
    // conteudo da memoria de fora do datapath principal (por exemplo, pra mostrar
    // um valor num display) sem interferir na execucao normal. Se nao for
    // usada (deixada desconectada), nao muda nada no comportamento do
    // modulo - por isso ele continua generico/parametrizado.
    input  wire [ADDR_WIDTH-1:0] debug_addr,
    output wire [WIDTH-1:0]      debug_data
);

    localparam WORD_ADDR_BITS = $clog2(MEM_WORDS);

    reg [WIDTH-1:0] mem [0:MEM_WORDS-1];

    // Comeca zerada (igual ao estado da FPGA apos a configuracao), e so'
    // depois sobrepoe com o conteudo de INIT_FILE, se houver.
    integer k;
    initial begin
        for (k = 0; k < MEM_WORDS; k = k + 1)
            mem[k] = {WIDTH{1'b0}};
        if (INIT_FILE != "")
            $readmemb(INIT_FILE, mem);
    end

    wire [WORD_ADDR_BITS-1:0] word_addr = address[WORD_ADDR_BITS+1:2];

    always @(posedge clk)
        if (mem_write)
            mem[word_addr] <= write_data;

    assign read_data = mem[word_addr];

    wire [WORD_ADDR_BITS-1:0] debug_word_addr = debug_addr[WORD_ADDR_BITS+1:2];
    assign debug_data = mem[debug_word_addr];

endmodule

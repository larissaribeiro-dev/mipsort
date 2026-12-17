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
// Arquivo: rtl/instruction_memory.v
//=============================================================================

// Memoria de instrucoes - so' leitura, combinacional. Endereco em bytes
// (como no MIPS de verdade); como instrucao e' sempre alinhada em 4 bytes,
// os 2 bits baixos do endereco sao ignorados. INIT_FILE carrega um .bin
// com $readmemb (usado pra colocar o programa compilado na memoria).

module instruction_memory #(
    parameter WIDTH      = 32,
    parameter ADDR_WIDTH = 32,
    parameter MEM_WORDS  = 256,
    parameter INIT_FILE  = ""
) (
    input  wire [ADDR_WIDTH-1:0] address,
    output wire [WIDTH-1:0]      instruction
);

    localparam WORD_ADDR_BITS = $clog2(MEM_WORDS);

    reg [WIDTH-1:0] mem [0:MEM_WORDS-1];

    // Comeca zerada (NOP), e so' depois sobrepoe com o conteudo de INIT_FILE.
    // Assim, posicoes alem do fim do programa valem 0 (NOP), nunca X.
    integer k;
    initial begin
        for (k = 0; k < MEM_WORDS; k = k + 1)
            mem[k] = {WIDTH{1'b0}};
        if (INIT_FILE != "")
            $readmemb(INIT_FILE, mem);
    end

    wire [WORD_ADDR_BITS-1:0] word_addr = address[WORD_ADDR_BITS+1:2];

    assign instruction = mem[word_addr];

endmodule

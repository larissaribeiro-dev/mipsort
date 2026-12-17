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
// Arquivo: rtl/if_id_register.v
//=============================================================================

// Registrador entre IF e ID. Guarda PC+4 (largura WIDTH) e a instrucao buscada
// (largura INSTR_WIDTH, sempre 32 bits - formato da ISA).
// stall = segura o valor (load-use hazard). flush = vira NOP (branch/jump
// tomado). Se os dois acontecerem juntos, flush ganha - senao uma
// instrucao invalida ficaria presa no pipeline.

module if_id_register #(
    parameter WIDTH       = 32,  // largura do datapath (PC)
    parameter INSTR_WIDTH = 32   // largura da instrucao (fixa pela ISA)
) (
    input  wire             clk,
    input  wire             reset,
    input  wire             stall,
    input  wire             flush,

    input  wire [WIDTH-1:0]       pc_plus4_in,
    input  wire [INSTR_WIDTH-1:0] instruction_in,

    output reg  [WIDTH-1:0]       pc_plus4_out,
    output reg  [INSTR_WIDTH-1:0] instruction_out
);

    // NOP real do MIPS: sll $0, $0, 0  (opcode=0, funct=0, todos os campos 0)
    localparam [INSTR_WIDTH-1:0] NOP = {INSTR_WIDTH{1'b0}};

    always @(posedge clk) begin
        if (reset) begin
            pc_plus4_out    <= {WIDTH{1'b0}};
            instruction_out <= NOP;
        end else if (flush) begin
            pc_plus4_out    <= pc_plus4_in; // mantem o PC (nao importa muito, instrucao vira NOP)
            instruction_out <= NOP;
        end else if (stall) begin
            pc_plus4_out    <= pc_plus4_out;
            instruction_out <= instruction_out;
        end else begin
            pc_plus4_out    <= pc_plus4_in;
            instruction_out <= instruction_in;
        end
    end

endmodule

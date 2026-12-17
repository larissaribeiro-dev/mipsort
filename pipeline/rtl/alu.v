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
// Arquivo: rtl/alu.v
//=============================================================================

// ULA do MIPS. Largura parametrizavel (padrao 32 bits).
//
// Codigos de alu_ctrl (baseado na tabela do Patterson & Hennessy, com SLL
// adicionado pra indexacao de vetor):
//   0000 AND   0001 OR    0010 ADD   0110 SUB
//   0111 SLT   1100 NOR   0100 SLL (a << b[4:0], b = shamt estendido)

module alu #(
    parameter WIDTH = 32
) (
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    input  wire [3:0]       alu_ctrl,
    output reg  [WIDTH-1:0] result,
    output wire             zero
);

    wire signed [WIDTH-1:0] a_signed = a;
    wire signed [WIDTH-1:0] b_signed = b;

    always @(*) begin
        case (alu_ctrl)
            4'b0000: result = a & b;
            4'b0001: result = a | b;
            4'b0010: result = a + b;
            4'b0110: result = a - b;
            4'b0111: result = (a_signed < b_signed) ? {{(WIDTH-1){1'b0}}, 1'b1} : {WIDTH{1'b0}}; // slt
            4'b1100: result = ~(a | b);
            4'b0100: result = a << b[4:0]; // sll
            default: result = {WIDTH{1'bx}};
        endcase
    end

    // Flag zero. NAO e' usada pelo pipeline (beq/bne sao decididos no EX por
    // um comparador proprio, rs == rt com os operandos ja' encaminhados, em
    // mips_pipeline_top.v); fica na interface por generalidade da ULA.
    assign zero = (result == {WIDTH{1'b0}});

endmodule

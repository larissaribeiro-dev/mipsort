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
// Arquivo: rtl/alu_control.v
//=============================================================================

// Segundo nivel de controle (estagio EX): traduz alu_op + funct no codigo
// de 4 bits que a alu.v entende. Os codigos de saida tem que bater com
// os definidos em alu.v.
//
// Parametros: os funct codes das instrucoes R-type (padrao = codificacao
// MIPS32); precisam ser DISTINTOS entre si. O campo funct tem sempre 6 bits
// (formato de instrucao MIPS). Os codigos de saida de 4 bits (contrato com a
// alu.v) e os de alu_op (contrato com a control_unit) NAO sao parametros: se
// mudarem, tem que mudar nos dois lados.

module alu_control #(
    parameter [5:0] FUNCT_ADD = 6'b100000,
    parameter [5:0] FUNCT_SUB = 6'b100010,
    parameter [5:0] FUNCT_AND = 6'b100100,
    parameter [5:0] FUNCT_OR  = 6'b100101,
    parameter [5:0] FUNCT_SLT = 6'b101010,
    parameter [5:0] FUNCT_SLL = 6'b000000
) (
    input  wire [1:0] alu_op,
    input  wire [5:0] funct,
    output reg  [3:0] alu_ctrl
);

    always @(*) begin
        case (alu_op)
            2'b00: alu_ctrl = 4'b0010; // lw/sw/addi -> ADD
            2'b01: alu_ctrl = 4'b0110; // beq/bne -> SUB (resultado nao usado: o branch tem comparador proprio no EX)
            2'b10: begin               // R-type -> decodifica o funct
                case (funct)
                    FUNCT_ADD: alu_ctrl = 4'b0010;
                    FUNCT_SUB: alu_ctrl = 4'b0110;
                    FUNCT_AND: alu_ctrl = 4'b0000;
                    FUNCT_OR:  alu_ctrl = 4'b0001;
                    FUNCT_SLT: alu_ctrl = 4'b0111;
                    FUNCT_SLL: alu_ctrl = 4'b0100;
                    default:   alu_ctrl = 4'bxxxx;
                endcase
            end
            default: alu_ctrl = 4'bxxxx;
        endcase
    end

endmodule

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
// Arquivo: rtl/pc_register.v
//=============================================================================

// Registrador do Program Counter. Reset SINCRONO: so' zera na borda de
// subida do clock com reset=1.

module pc_register #(
    parameter WIDTH = 32
) (
    input  wire             clk,
    input  wire             reset,
    input  wire [WIDTH-1:0] next_pc,
    output reg  [WIDTH-1:0] pc
);

    always @(posedge clk) begin
        if (reset)
            pc <= {WIDTH{1'b0}};
        else
            pc <= next_pc;
    end

endmodule

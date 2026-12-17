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
// Arquivo: rtl/ex_mem_register.v
//=============================================================================

// Registrador entre EX e MEM. Guarda o resultado da ULA, o dado pra SW e
// o registrador destino, mais os sinais de controle usados em MEM/WB.
// Passa-direto simples, sem stall/flush - os hazards ja foram tratados
// antes disso (forwarding, ou os registradores anteriores do pipeline).

module ex_mem_register #(
    parameter WIDTH          = 32,
    parameter REG_ADDR_WIDTH = 5
) (
    input  wire                      clk,
    input  wire                      reset,

    input  wire [WIDTH-1:0]          alu_result_in,
    input  wire [WIDTH-1:0]          write_data_in,
    input  wire [REG_ADDR_WIDTH-1:0] write_reg_in,

    input  wire                      reg_write_in,
    input  wire                      mem_to_reg_in,
    input  wire                      mem_read_in,
    input  wire                      mem_write_in,

    output reg  [WIDTH-1:0]          alu_result_out,
    output reg  [WIDTH-1:0]          write_data_out,
    output reg  [REG_ADDR_WIDTH-1:0] write_reg_out,

    output reg                       reg_write_out,
    output reg                       mem_to_reg_out,
    output reg                       mem_read_out,
    output reg                       mem_write_out
);

    always @(posedge clk) begin
        if (reset) begin
            alu_result_out <= {WIDTH{1'b0}};
            write_data_out <= {WIDTH{1'b0}};
            write_reg_out  <= {REG_ADDR_WIDTH{1'b0}};
            reg_write_out  <= 1'b0;
            mem_to_reg_out <= 1'b0;
            mem_read_out   <= 1'b0;
            mem_write_out  <= 1'b0;
        end else begin
            alu_result_out <= alu_result_in;
            write_data_out <= write_data_in;
            write_reg_out  <= write_reg_in;
            reg_write_out  <= reg_write_in;
            mem_to_reg_out <= mem_to_reg_in;
            mem_read_out   <= mem_read_in;
            mem_write_out  <= mem_write_in;
        end
    end

endmodule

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
// Arquivo: rtl/mem_wb_register.v
//=============================================================================

// Registrador entre MEM e WB. Guarda o dado lido da memoria, o resultado
// da ULA (pra instrucoes que nao mexem com memoria) e o registrador
// destino. Passa-direto, igual ao ex_mem_register.

module mem_wb_register #(
    parameter WIDTH          = 32,
    parameter REG_ADDR_WIDTH = 5
) (
    input  wire                      clk,
    input  wire                      reset,

    input  wire [WIDTH-1:0]          read_data_in,
    input  wire [WIDTH-1:0]          alu_result_in,
    input  wire [REG_ADDR_WIDTH-1:0] write_reg_in,

    input  wire                      reg_write_in,
    input  wire                      mem_to_reg_in,

    output reg  [WIDTH-1:0]          read_data_out,
    output reg  [WIDTH-1:0]          alu_result_out,
    output reg  [REG_ADDR_WIDTH-1:0] write_reg_out,

    output reg                       reg_write_out,
    output reg                       mem_to_reg_out
);

    always @(posedge clk) begin
        if (reset) begin
            read_data_out  <= {WIDTH{1'b0}};
            alu_result_out <= {WIDTH{1'b0}};
            write_reg_out  <= {REG_ADDR_WIDTH{1'b0}};
            reg_write_out  <= 1'b0;
            mem_to_reg_out <= 1'b0;
        end else begin
            read_data_out  <= read_data_in;
            alu_result_out <= alu_result_in;
            write_reg_out  <= write_reg_in;
            reg_write_out  <= reg_write_in;
            mem_to_reg_out <= mem_to_reg_in;
        end
    end

endmodule

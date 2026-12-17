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
// Arquivo: rtl/id_ex_register.v
//=============================================================================

// Registrador entre ID e EX. Guarda os valores lidos dos registradores, o
// imediato, os campos da instrucao e os sinais de controle que ainda vao
// ser usados em EX/MEM/WB.
//
// flush insere uma bolha (usado no stall de load-use, junto com o PC e o
// IF/ID parados): zera TODOS os sinais de controle de uma vez, senao a
// bolha pode acabar escrevendo em algum lugar que nao devia.

module id_ex_register #(
    parameter WIDTH          = 32,
    parameter REG_ADDR_WIDTH = 5
) (
    input  wire                      clk,
    input  wire                      reset,
    input  wire                      flush,

    // Dados vindos do estagio ID
    input  wire [WIDTH-1:0]          pc_plus4_in,
    input  wire [WIDTH-1:0]          read_data1_in,
    input  wire [WIDTH-1:0]          read_data2_in,
    input  wire [WIDTH-1:0]          sign_ext_imm_in,
    input  wire [4:0]                shamt_in,
    input  wire [5:0]                funct_in,
    input  wire [REG_ADDR_WIDTH-1:0] rs_in,
    input  wire [REG_ADDR_WIDTH-1:0] rt_in,
    input  wire [REG_ADDR_WIDTH-1:0] rd_in,

    // Sinais de controle vindos da control_unit
    input  wire                      reg_dst_in,
    input  wire                      alu_src_in,
    input  wire                      mem_to_reg_in,
    input  wire                      reg_write_in,
    input  wire                      mem_read_in,
    input  wire                      mem_write_in,
    input  wire [1:0]                alu_op_in,

    // Desvio (beq/bne): agora decidido no EX, entao o tipo do desvio e o
    // endereco de destino (ja' calculado no ID) viajam junto pro EX.
    input  wire                      branch_eq_in,
    input  wire                      branch_ne_in,
    input  wire [WIDTH-1:0]          branch_target_in,

    // Saidas registradas para o estagio EX
    output reg  [WIDTH-1:0]          pc_plus4_out,
    output reg  [WIDTH-1:0]          read_data1_out,
    output reg  [WIDTH-1:0]          read_data2_out,
    output reg  [WIDTH-1:0]          sign_ext_imm_out,
    output reg  [4:0]                shamt_out,
    output reg  [5:0]                funct_out,
    output reg  [REG_ADDR_WIDTH-1:0] rs_out,
    output reg  [REG_ADDR_WIDTH-1:0] rt_out,
    output reg  [REG_ADDR_WIDTH-1:0] rd_out,

    output reg                       reg_dst_out,
    output reg                       alu_src_out,
    output reg                       mem_to_reg_out,
    output reg                       reg_write_out,
    output reg                       mem_read_out,
    output reg                       mem_write_out,
    output reg  [1:0]                alu_op_out,

    output reg                       branch_eq_out,
    output reg                       branch_ne_out,
    output reg  [WIDTH-1:0]          branch_target_out
);

    always @(posedge clk) begin
        if (reset || flush) begin
            pc_plus4_out     <= {WIDTH{1'b0}};
            read_data1_out   <= {WIDTH{1'b0}};
            read_data2_out   <= {WIDTH{1'b0}};
            sign_ext_imm_out <= {WIDTH{1'b0}};
            shamt_out        <= 5'b0;
            funct_out        <= 6'b0;
            rs_out           <= {REG_ADDR_WIDTH{1'b0}};
            rt_out           <= {REG_ADDR_WIDTH{1'b0}};
            rd_out           <= {REG_ADDR_WIDTH{1'b0}};

            // Bolha: todos os sinais de controle desligados
            reg_dst_out      <= 1'b0;
            alu_src_out      <= 1'b0;
            mem_to_reg_out   <= 1'b0;
            reg_write_out    <= 1'b0;
            mem_read_out     <= 1'b0;
            mem_write_out    <= 1'b0;
            alu_op_out       <= 2'b00;
            branch_eq_out    <= 1'b0;   // bolha nunca desvia
            branch_ne_out    <= 1'b0;
            branch_target_out <= {WIDTH{1'b0}};
        end else begin
            pc_plus4_out     <= pc_plus4_in;
            read_data1_out   <= read_data1_in;
            read_data2_out   <= read_data2_in;
            sign_ext_imm_out <= sign_ext_imm_in;
            shamt_out        <= shamt_in;
            funct_out        <= funct_in;
            rs_out           <= rs_in;
            rt_out           <= rt_in;
            rd_out           <= rd_in;

            reg_dst_out      <= reg_dst_in;
            alu_src_out      <= alu_src_in;
            mem_to_reg_out   <= mem_to_reg_in;
            reg_write_out    <= reg_write_in;
            mem_read_out     <= mem_read_in;
            mem_write_out    <= mem_write_in;
            alu_op_out       <= alu_op_in;
            branch_eq_out    <= branch_eq_in;
            branch_ne_out    <= branch_ne_in;
            branch_target_out <= branch_target_in;
        end
    end

endmodule

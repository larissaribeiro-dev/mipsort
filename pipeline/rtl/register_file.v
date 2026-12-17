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
// Arquivo: rtl/register_file.v
//=============================================================================

// Banco de registradores. 2 leituras combinacionais, 1 escrita sincrona.
// $0 e' fixo em zero. Se escrever e ler o mesmo registrador no mesmo
// ciclo, a leitura ja' devolve o valor novo (write-first) - equivale a
// escrever na primeira metade do ciclo e ler na segunda, que e' como o
// datapath classico do MIPS resolve WB->ID sem precisar de forwarding.

module register_file #(
    parameter WIDTH          = 32,
    parameter REG_ADDR_WIDTH = 5  // 5 bits = 32 registradores
) (
    input  wire                        clk,
    input  wire                        reset,

    input  wire [REG_ADDR_WIDTH-1:0]   read_reg1,
    input  wire [REG_ADDR_WIDTH-1:0]   read_reg2,
    output wire [WIDTH-1:0]            read_data1,
    output wire [WIDTH-1:0]            read_data2,

    input  wire                        reg_write,
    input  wire [REG_ADDR_WIDTH-1:0]   write_reg,
    input  wire [WIDTH-1:0]            write_data
);

    localparam NUM_REGS = (1 << REG_ADDR_WIDTH);

    reg [WIDTH-1:0] regs [0:NUM_REGS-1];
    integer i;

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < NUM_REGS; i = i + 1)
                regs[i] <= {WIDTH{1'b0}};
        end else if (reg_write && write_reg != {REG_ADDR_WIDTH{1'b0}}) begin
            regs[write_reg] <= write_data;
        end
    end

    assign read_data1 = (read_reg1 == {REG_ADDR_WIDTH{1'b0}}) ? {WIDTH{1'b0}} :
                         (reg_write && write_reg == read_reg1) ? write_data :
                         regs[read_reg1];

    assign read_data2 = (read_reg2 == {REG_ADDR_WIDTH{1'b0}}) ? {WIDTH{1'b0}} :
                         (reg_write && write_reg == read_reg2) ? write_data :
                         regs[read_reg2];

endmodule

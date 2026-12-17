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
// Arquivo: rtl/register_file_monociclo.v
//=============================================================================

// Banco de registradores para o datapath MONOCICLO: 2 leituras combinacionais,
// 1 escrita sincrona, $0 sempre zero. A leitura NAO tem bypass "write-first":
// ela sempre devolve o valor ANTIGO do registrador (o valor escrito so' e'
// visto no ciclo seguinte).
//
// Por que sem bypass: no monociclo uma unica instrucao esta' ativa por ciclo
// e ela mesma pode ler e escrever o MESMO registrador (ex.: "addi $s1, $s1, -1",
// presente no laco do programa de ordenacao). Com bypass, o valor escrito
// (saida da ULA) dependeria combinacionalmente do valor lido (entrada da ULA),
// fechando um LACO COMBINACIONAL no mesmo ciclo. Assim, a ULA sempre opera
// sobre os valores do INICIO do ciclo (semantica classica do datapath
// monociclo, Patterson & Hennessy cap. 4).
//
// (Numa versao com pipeline, onde duas instrucoes diferentes se sobrepoem em
// WB e ID, o bypass passa a fazer sentido - mas isso e' assunto das proximas
// entregas.)
// =============================================================================

module register_file_monociclo #(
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

    // Leitura puramente combinacional do valor ATUAL (antigo) do registrador
    // - $0 sempre le' zero, sem excecao.
    assign read_data1 = (read_reg1 == {REG_ADDR_WIDTH{1'b0}}) ? {WIDTH{1'b0}} : regs[read_reg1];
    assign read_data2 = (read_reg2 == {REG_ADDR_WIDTH{1'b0}}) ? {WIDTH{1'b0}} : regs[read_reg2];

endmodule

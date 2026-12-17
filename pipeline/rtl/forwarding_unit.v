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
// Arquivo: rtl/forwarding_unit.v
//=============================================================================

// Resolve perigo de dados encaminhando resultado que ainda nao foi
// escrito no banco de registradores direto pra entrada da ULA (evita
// parar o pipeline na maioria dos casos).
//
// EX hazard  -> instrucao anterior (agora em EX/MEM) vai escrever no reg
//               que a instrucao atual precisa agora.
// MEM hazard -> mesma coisa, so' que duas posicoes atras (em MEM/WB).
//
// forward_a/b: 00 = sem forwarding, 10 = vem de EX/MEM, 01 = vem de MEM/WB.
// EX/MEM tem prioridade quando os dois batem no mesmo registrador (e' o
// dado mais recente).
//
// Nao cobre load-use (LW imediatamente antes) - isso e' stall, fica na
// hazard_detection_unit.

module forwarding_unit #(
    parameter REG_ADDR_WIDTH = 5
) (
    input  wire [REG_ADDR_WIDTH-1:0] id_ex_rs,
    input  wire [REG_ADDR_WIDTH-1:0] id_ex_rt,

    input  wire [REG_ADDR_WIDTH-1:0] ex_mem_rd,
    input  wire                      ex_mem_reg_write,

    input  wire [REG_ADDR_WIDTH-1:0] mem_wb_rd,
    input  wire                      mem_wb_reg_write,

    output reg  [1:0]                forward_a,
    output reg  [1:0]                forward_b
);

    always @(*) begin
        // ---- forward_a (operando 'rs') ----
        if (ex_mem_reg_write && (ex_mem_rd != {REG_ADDR_WIDTH{1'b0}}) && (ex_mem_rd == id_ex_rs))
            forward_a = 2'b10; // EX hazard tem prioridade (dado mais recente)
        else if (mem_wb_reg_write && (mem_wb_rd != {REG_ADDR_WIDTH{1'b0}}) && (mem_wb_rd == id_ex_rs))
            forward_a = 2'b01; // MEM hazard
        else
            forward_a = 2'b00;

        // ---- forward_b (operando 'rt') ----
        if (ex_mem_reg_write && (ex_mem_rd != {REG_ADDR_WIDTH{1'b0}}) && (ex_mem_rd == id_ex_rt))
            forward_b = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != {REG_ADDR_WIDTH{1'b0}}) && (mem_wb_rd == id_ex_rt))
            forward_b = 2'b01;
        else
            forward_b = 2'b00;
    end

endmodule

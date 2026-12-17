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
// Arquivo: rtl/hazard_detection_unit.v
//=============================================================================

// Cobre os casos que a forwarding_unit sozinha nao resolve: decide quando
// parar (stall) o pipeline e quando descartar (flush) uma instrucao
// buscada errada.
//
// - load-use: o LW que esta em ID/EX so' teria o dado pronto depois do
//   MEM, entao se a proxima instrucao (em IF/ID) precisa desse registrador
//   agora, precisa segurar 1 ciclo.
// - branch dependente de EX/MEM (USADO SO' NA VERSAO COM DESVIO NO ID; na
//   versao final o desvio e' decidido no EX com forwarding e o
//   mips_pipeline_top liga id_is_branch = 0, desativando este caso):
//   quando beq/bne eram decididos no ID
//   (pra penalidade de desvio ficar em so' 1 ciclo), a comparacao usa o
//   banco de registradores direto, sem passar pela forwarding_unit (que so'
//   atua no EX). Entao se o branch depende de algo que ainda esta em EX ou
//   MEM, precisa segurar ate' a instrucao chegar em MEM/WB - dai' o proprio
//   banco de registradores (write-first) resolve.
// - branch/jump tomado: descarta a instrucao que foi buscada errado.
//
// perigo estrutural: nao existe nesse pipeline (memorias separadas +
// banco de registradores com leitura/escrita simultanea), entao nao tem
// nada pra tratar aqui - e' resolvido por construcao.

module hazard_detection_unit #(
    parameter REG_ADDR_WIDTH = 5
) (
    // Instrucao atualmente em ID/EX
    input  wire                      id_ex_mem_read,
    input  wire                      id_ex_reg_write,
    input  wire [REG_ADDR_WIDTH-1:0] id_ex_write_reg,  // reg_dst ? rd : rt

    // Instrucao atualmente em EX/MEM
    input  wire                      ex_mem_reg_write,
    input  wire [REG_ADDR_WIDTH-1:0] ex_mem_write_reg,

    // Instrucao atualmente em IF/ID (a que esta sendo decodificada agora)
    input  wire [REG_ADDR_WIDTH-1:0] if_id_rs,
    input  wire [REG_ADDR_WIDTH-1:0] if_id_rt,
    input  wire                      id_is_branch,     // branch_eq | branch_ne

    // Vem da logica de decisao de branch/jump no estagio ID
    input  wire                      branch_or_jump_taken,

    output wire                      pc_write,     // 0 = congela o PC
    output wire                      if_id_stall,  // 1 = segura o IF/ID
    output wire                      id_ex_flush,  // 1 = insere bolha em ID/EX
    output wire                      if_id_flush   // 1 = descarta IF/ID (branch/jump)
);

    wire depends_on_id_ex, depends_on_ex_mem;
    wire load_use_hazard, branch_ex_hazard, branch_mem_hazard, stall;

    assign depends_on_id_ex = (id_ex_write_reg != {REG_ADDR_WIDTH{1'b0}}) &&
                               ((id_ex_write_reg == if_id_rs) || (id_ex_write_reg == if_id_rt));

    assign depends_on_ex_mem = (ex_mem_write_reg != {REG_ADDR_WIDTH{1'b0}}) &&
                                ((ex_mem_write_reg == if_id_rs) || (ex_mem_write_reg == if_id_rt));

    // Caso classico: qualquer instrucao logo apos um LW que precise do valor
    assign load_use_hazard  = id_ex_mem_read && depends_on_id_ex;

    // Casos extras: um BRANCH no ID que depende de resultado ainda em EX ou MEM
    assign branch_ex_hazard  = id_is_branch && id_ex_reg_write  && depends_on_id_ex;
    assign branch_mem_hazard = id_is_branch && ex_mem_reg_write && depends_on_ex_mem;

    assign stall = load_use_hazard || branch_ex_hazard || branch_mem_hazard;

    assign pc_write    = ~stall;
    assign if_id_stall = stall;
    assign id_ex_flush = stall;

    // Branch/jump tomado: descarta a instrucao errada buscada em IF/ID
    // (tem prioridade sobre o stall - ver comentario no if_id_register)
    assign if_id_flush = branch_or_jump_taken;

endmodule

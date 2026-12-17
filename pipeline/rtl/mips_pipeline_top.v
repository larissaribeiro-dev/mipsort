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
// Arquivo: rtl/mips_pipeline_top.v
//=============================================================================

// Processador MIPS com pipeline de 5 estagios (IF, ID, EX, MEM, WB),
// juntando todos os blocos do projeto.
//
// Decisoes de projeto (pro relatorio):
//  - beq/bne sao decididos no EX (versao "pipeline rapida"). Antes eles
//    eram decididos no ID: ler os registradores + comparar 32 bits + trocar
//    o PC + descartar o IF/ID, tudo num ciclo so', fazia do ID o estagio
//    mais lento (~20 ns) e segurava o clock do pipeline inteiro. No EX a
//    comparacao usa os operandos que ja' passaram pela forwarding_unit,
//    entao o branch logo depois de um slt nao precisa mais de stall.
//    Penalidade do desvio tomado: 2 bolhas (IF/ID e ID/EX descartados).
//  - O endereco de destino do branch e' calculado no ID e guardado no
//    ID/EX, pra o somador nao ficar no caminho EX -> PC.
//  - j continua decidido no ID (so' depende do opcode): 1 bolha.
//  - Sem perigo estrutural: memoria de instrucao e de dados sao modulos
//    separados, e o banco de registradores le e escreve no mesmo ciclo.
//  - SLL e' tratado como caso especial no EX: usa RT (nao RS) como valor
//    a deslocar, e o shamt da instrucao em vez de um segundo registrador.
//
// Parametros:
//   WIDTH           largura do datapath: registradores, ULA, PC e memoria de
//                   dados. A INSTRUCAO tem sempre 32 bits (formato da ISA MIPS),
//                   independente de WIDTH. Testado com WIDTH = 16, 32 e 64.
//   REG_ADDR_WIDTH  bits de endereco do banco de registradores. Os campos
//                   rs/rt/rd da instrucao tem 5 bits, entao o valor coerente
//                   com a ISA e' 5 (32 registradores).
//   INSTR_MEM_WORDS / DATA_MEM_WORDS  tamanho das memorias, em palavras.
//   INSTR_INIT_FILE / DATA_INIT_FILE  arquivos .bin (binario puro, uma palavra
//                   por linha) carregados com $readmemb; "" = sem carga.
//
// Se o programa usar enderecos de salto acima de 2^32, o jump (formato J do
// MIPS, 26 bits + 4 bits altos do PC+4) nao alcanca - limitacao da propria ISA.

module mips_pipeline_top #(
    parameter WIDTH             = 32,
    parameter REG_ADDR_WIDTH    = 5,
    parameter INSTR_MEM_WORDS   = 256,
    parameter DATA_MEM_WORDS    = 256,
    parameter INSTR_INIT_FILE   = "",
    parameter DATA_INIT_FILE    = ""
) (
    input wire clk,
    input wire reset,

    // Porta de leitura extra da memoria de dados, so' pra observacao
    // externa (ex.: mostrar um valor num display) - nao interfere no
    // funcionamento do processador. Pode ficar desconectada sem problema
    // (e' o caso dos testbenches que nao usam essas duas linhas).
    input  wire [WIDTH-1:0] debug_addr,
    output wire [WIDTH-1:0] debug_data
);

    localparam INSTR_WIDTH = 32;                    // fixo pela ISA
    localparam [WIDTH-1:0] FOUR = 4;                // incremento do PC

    wire pc_write, if_id_stall, hdu_id_ex_flush, hdu_if_id_flush;
    wire if_id_flush, id_ex_flush;   // = saida da HDU OU branch tomado no EX
    wire id_jump;
    wire ex_branch_taken;                     // beq/bne tomado, decidido no EX
    wire [WIDTH-1:0] idex_branch_target;

    // ---------------- IF ----------------
    reg  [WIDTH-1:0] pc;
    wire [WIDTH-1:0] pc_plus4 = pc + FOUR;
    wire [INSTR_WIDTH-1:0] instruction_if;
    wire [WIDTH-1:0] id_branch_target, jump_target;

    instruction_memory #(
        .WIDTH(INSTR_WIDTH), .ADDR_WIDTH(WIDTH), .MEM_WORDS(INSTR_MEM_WORDS), .INIT_FILE(INSTR_INIT_FILE)
    ) IMEM (
        .address(pc),
        .instruction(instruction_if)
    );

    always @(posedge clk) begin
        if (reset)
            pc <= {WIDTH{1'b0}};
        else if (ex_branch_taken)
            pc <= idex_branch_target; // branch no EX e' o mais antigo: ganha de tudo
        else if (!pc_write)
            pc <= pc; // stall
        else if (id_jump)
            pc <= jump_target;
        else
            pc <= pc_plus4;
    end

    // ---------------- IF/ID ----------------
    wire [WIDTH-1:0]       if_id_pc_plus4;
    wire [INSTR_WIDTH-1:0] if_id_instruction;

    if_id_register #(.WIDTH(WIDTH), .INSTR_WIDTH(INSTR_WIDTH)) IF_ID (
        .clk(clk), .reset(reset), .stall(if_id_stall), .flush(if_id_flush),
        .pc_plus4_in(pc_plus4), .instruction_in(instruction_if),
        .pc_plus4_out(if_id_pc_plus4), .instruction_out(if_id_instruction)
    );

    // ---------------- ID ----------------
    wire [5:0]  id_opcode = if_id_instruction[31:26];
    wire [4:0]  id_rs     = if_id_instruction[25:21];
    wire [4:0]  id_rt     = if_id_instruction[20:16];
    wire [4:0]  id_rd     = if_id_instruction[15:11];
    wire [4:0]  id_shamt  = if_id_instruction[10:6];
    wire [5:0]  id_funct  = if_id_instruction[5:0];
    wire [15:0] id_imm16  = if_id_instruction[15:0];
    wire [25:0] id_addr26 = if_id_instruction[25:0];
    wire [WIDTH-1:0] id_sign_ext_imm;

    sign_extend #(.IN_WIDTH(16), .OUT_WIDTH(WIDTH)) SIGN_EXT (
        .in(id_imm16),
        .out(id_sign_ext_imm)
    );

    wire id_reg_dst, id_alu_src, id_mem_to_reg, id_reg_write;
    wire id_mem_read, id_mem_write, id_branch_eq, id_branch_ne;
    wire [1:0] id_alu_op;

    control_unit CU (
        .opcode(id_opcode),
        .reg_dst(id_reg_dst), .alu_src(id_alu_src), .mem_to_reg(id_mem_to_reg),
        .reg_write(id_reg_write), .mem_read(id_mem_read), .mem_write(id_mem_write),
        .branch_eq(id_branch_eq), .branch_ne(id_branch_ne), .jump(id_jump),
        .alu_op(id_alu_op)
    );

    wire                      wb_reg_write;
    wire [REG_ADDR_WIDTH-1:0] wb_write_reg;
    wire [WIDTH-1:0]          wb_write_data;

    wire [WIDTH-1:0] id_read_data1, id_read_data2;

    register_file #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) RF (
        .clk(clk), .reset(reset),
        .read_reg1(id_rs), .read_reg2(id_rt),
        .read_data1(id_read_data1), .read_data2(id_read_data2),
        .reg_write(wb_reg_write), .write_reg(wb_write_reg), .write_data(wb_write_data)
    );

    // destino do branch ja' calculado aqui; a DECISAO fica pro EX
    assign id_branch_target = if_id_pc_plus4 + (id_sign_ext_imm << 2);
    // Jump: {PC+4[31:28], addr26, 00}. Calculado em 32 bits (largura do formato
    // J) e depois ajustado para WIDTH (zero-extende ou trunca).
    wire [31:0] if_id_pc_plus4_32 = if_id_pc_plus4;
    wire [31:0] jump_target_32    = {if_id_pc_plus4_32[31:28], id_addr26, 2'b00};
    assign jump_target = jump_target_32;

    // ---------------- hazard detection ----------------
    wire idex_mem_read_w, idex_reg_write_w, exmem_reg_write_w;
    wire [REG_ADDR_WIDTH-1:0] idex_write_reg_w, exmem_write_reg_w;

    // jump parado por stall nao pode descartar o IF/ID ainda
    wire jump_taken_qualified = id_jump & pc_write;

    // id_is_branch = 0: os stalls de "branch no ID" nao existem mais, porque
    // o branch agora compara no EX com forwarding. So' sobra o load-use
    // (que vale pra qualquer instrucao, inclusive branch logo depois de lw).
    hazard_detection_unit #(.REG_ADDR_WIDTH(REG_ADDR_WIDTH)) HDU (
        .id_ex_mem_read(idex_mem_read_w), .id_ex_reg_write(idex_reg_write_w), .id_ex_write_reg(idex_write_reg_w),
        .ex_mem_reg_write(exmem_reg_write_w), .ex_mem_write_reg(exmem_write_reg_w),
        .if_id_rs(id_rs), .if_id_rt(id_rt), .id_is_branch(1'b0),
        .branch_or_jump_taken(jump_taken_qualified),
        .pc_write(pc_write), .if_id_stall(if_id_stall), .id_ex_flush(hdu_id_ex_flush), .if_id_flush(hdu_if_id_flush)
    );

    // branch tomado no EX descarta as 2 instrucoes buscadas errado (IF/ID e ID/EX)
    assign if_id_flush = hdu_if_id_flush | ex_branch_taken;
    assign id_ex_flush = hdu_id_ex_flush | ex_branch_taken;

    // ---------------- ID/EX ----------------
    wire [WIDTH-1:0] idex_pc_plus4, idex_read_data1, idex_read_data2, idex_sign_ext_imm;
    wire [4:0] idex_shamt;
    wire [5:0] idex_funct;
    wire [REG_ADDR_WIDTH-1:0] idex_rs, idex_rt, idex_rd;
    wire idex_reg_dst, idex_alu_src, idex_mem_to_reg, idex_reg_write, idex_mem_read, idex_mem_write;
    wire [1:0] idex_alu_op;
    wire idex_branch_eq, idex_branch_ne;

    id_ex_register #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) ID_EX (
        .clk(clk), .reset(reset), .flush(id_ex_flush),
        .pc_plus4_in(if_id_pc_plus4), .read_data1_in(id_read_data1), .read_data2_in(id_read_data2),
        .sign_ext_imm_in(id_sign_ext_imm), .shamt_in(id_shamt), .funct_in(id_funct),
        .rs_in(id_rs), .rt_in(id_rt), .rd_in(id_rd),
        .reg_dst_in(id_reg_dst), .alu_src_in(id_alu_src), .mem_to_reg_in(id_mem_to_reg),
        .reg_write_in(id_reg_write), .mem_read_in(id_mem_read), .mem_write_in(id_mem_write),
        .alu_op_in(id_alu_op),
        .branch_eq_in(id_branch_eq), .branch_ne_in(id_branch_ne), .branch_target_in(id_branch_target),
        .pc_plus4_out(idex_pc_plus4), .read_data1_out(idex_read_data1), .read_data2_out(idex_read_data2),
        .sign_ext_imm_out(idex_sign_ext_imm), .shamt_out(idex_shamt), .funct_out(idex_funct),
        .rs_out(idex_rs), .rt_out(idex_rt), .rd_out(idex_rd),
        .reg_dst_out(idex_reg_dst), .alu_src_out(idex_alu_src), .mem_to_reg_out(idex_mem_to_reg),
        .reg_write_out(idex_reg_write), .mem_read_out(idex_mem_read), .mem_write_out(idex_mem_write),
        .alu_op_out(idex_alu_op),
        .branch_eq_out(idex_branch_eq), .branch_ne_out(idex_branch_ne), .branch_target_out(idex_branch_target)
    );

    assign idex_mem_read_w   = idex_mem_read;
    assign idex_reg_write_w  = idex_reg_write;
    assign idex_write_reg_w  = idex_reg_dst ? idex_rd : idex_rt;

    // ---------------- EX ----------------
    wire [3:0] ex_alu_ctrl;
    alu_control ALUCTRL (
        .alu_op(idex_alu_op), .funct(idex_funct), .alu_ctrl(ex_alu_ctrl)
    );
    wire ex_is_sll = (ex_alu_ctrl == 4'b0100);

    // Saidas do MEM/WB usadas pela forwarding_unit - declaradas aqui, ANTES
    // do primeiro uso. (Se ficassem so' la' embaixo, no bloco MEM/WB, o
    // Verilog criaria um wire implicito de 1 bit no uso abaixo e o Quartus
    // recusa a redeclaracao posterior.)
    wire [REG_ADDR_WIDTH-1:0] memwb_write_reg;
    wire memwb_reg_write, memwb_mem_to_reg;

    wire [1:0] forward_a, forward_b;
    forwarding_unit #(.REG_ADDR_WIDTH(REG_ADDR_WIDTH)) FWD (
        .id_ex_rs(idex_rs), .id_ex_rt(idex_rt),
        .ex_mem_rd(exmem_write_reg_w), .ex_mem_reg_write(exmem_reg_write_w),
        .mem_wb_rd(memwb_write_reg), .mem_wb_reg_write(memwb_reg_write),
        .forward_a(forward_a), .forward_b(forward_b)
    );

    // exmem_alu_result tem que ser a saida REGISTRADA do ex_mem_register
    // (resultado da instrucao anterior), nunca a saida combinacional da
    // ULA deste ciclo (confusao facil de fazer)
    wire [WIDTH-1:0] exmem_alu_result, memwb_write_back_data;

    wire [WIDTH-1:0] alu_in_a_fwd = (forward_a == 2'b10) ? exmem_alu_result :
                                     (forward_a == 2'b01) ? memwb_write_back_data :
                                     idex_read_data1;

    wire [WIDTH-1:0] alu_in_b_fwd = (forward_b == 2'b10) ? exmem_alu_result :
                                     (forward_b == 2'b01) ? memwb_write_back_data :
                                     idex_read_data2;

    // decisao do branch: compara os operandos JA' encaminhados (forwarding)
    wire ex_equal = (alu_in_a_fwd == alu_in_b_fwd);
    assign ex_branch_taken = (idex_branch_eq & ex_equal) | (idex_branch_ne & ~ex_equal);

    // sll usa rt (nao rs) e o shamt como segundo operando
    wire [WIDTH-1:0] alu_operand_a = ex_is_sll ? alu_in_b_fwd : alu_in_a_fwd;
    wire [WIDTH-1:0] alu_operand_b = ex_is_sll ? {{(WIDTH-5){1'b0}}, idex_shamt} :
                                      idex_alu_src ? idex_sign_ext_imm :
                                      alu_in_b_fwd;

    wire [WIDTH-1:0] ex_alu_result;
    wire ex_alu_zero_unused;

    alu #(.WIDTH(WIDTH)) ALU (
        .a(alu_operand_a), .b(alu_operand_b), .alu_ctrl(ex_alu_ctrl),
        .result(ex_alu_result), .zero(ex_alu_zero_unused)
    );

    // ---------------- EX/MEM ----------------
    wire [WIDTH-1:0] exmem_write_data_out;
    wire exmem_mem_to_reg, exmem_mem_read, exmem_mem_write;

    ex_mem_register #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) EX_MEM (
        .clk(clk), .reset(reset),
        .alu_result_in(ex_alu_result), .write_data_in(alu_in_b_fwd), .write_reg_in(idex_write_reg_w),
        .reg_write_in(idex_reg_write), .mem_to_reg_in(idex_mem_to_reg),
        .mem_read_in(idex_mem_read), .mem_write_in(idex_mem_write),
        .alu_result_out(exmem_alu_result), .write_data_out(exmem_write_data_out), .write_reg_out(exmem_write_reg_w),
        .reg_write_out(exmem_reg_write_w), .mem_to_reg_out(exmem_mem_to_reg),
        .mem_read_out(exmem_mem_read), .mem_write_out(exmem_mem_write)
    );

    // ---------------- MEM ----------------
    wire [WIDTH-1:0] mem_read_data;

    data_memory #(
        .WIDTH(WIDTH), .ADDR_WIDTH(WIDTH), .MEM_WORDS(DATA_MEM_WORDS), .INIT_FILE(DATA_INIT_FILE)
    ) DMEM (
        .clk(clk), .mem_write(exmem_mem_write),
        .address(exmem_alu_result), .write_data(exmem_write_data_out),
        .read_data(mem_read_data),
        .debug_addr(debug_addr), .debug_data(debug_data)
    );

    // ---------------- MEM/WB ----------------
    wire [WIDTH-1:0] memwb_read_data, memwb_alu_result;

    mem_wb_register #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) MEM_WB (
        .clk(clk), .reset(reset),
        .read_data_in(mem_read_data), .alu_result_in(exmem_alu_result), .write_reg_in(exmem_write_reg_w),
        .reg_write_in(exmem_reg_write_w), .mem_to_reg_in(exmem_mem_to_reg),
        .read_data_out(memwb_read_data), .alu_result_out(memwb_alu_result), .write_reg_out(memwb_write_reg),
        .reg_write_out(memwb_reg_write), .mem_to_reg_out(memwb_mem_to_reg)
    );

    // ---------------- WB ----------------
    assign memwb_write_back_data = memwb_mem_to_reg ? memwb_read_data : memwb_alu_result;

    assign wb_reg_write  = memwb_reg_write;
    assign wb_write_reg  = memwb_write_reg;
    assign wb_write_data = memwb_write_back_data;

endmodule

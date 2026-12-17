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
// Arquivo: rtl/mips_monociclo_top.v
//=============================================================================

// Processador MIPS MONOCICLO (um ciclo de clock por instrucao), com suporte
// a JUMPS (segunda entrega do projeto).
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

module mips_monociclo_top #(
    parameter WIDTH           = 32,
    parameter REG_ADDR_WIDTH  = 5,
    parameter INSTR_MEM_WORDS = 256,
    parameter DATA_MEM_WORDS  = 256,
    parameter INSTR_INIT_FILE = "",
    parameter DATA_INIT_FILE  = ""
) (
    input  wire             clk,
    input  wire             reset,

    // Porta de leitura extra da memoria de dados (ex: display de 7 segmentos)
    input  wire [WIDTH-1:0] debug_addr,
    output wire [WIDTH-1:0] debug_data
);

    localparam INSTR_WIDTH = 32;                    // fixo pela ISA
    localparam [WIDTH-1:0] FOUR = 4;                // incremento do PC

    // ------------------------------------------------------------------
    // Busca de Instrucao
    // ------------------------------------------------------------------
    wire [WIDTH-1:0]       pc;
    wire [WIDTH-1:0]       pc_plus4;
    wire [WIDTH-1:0]       next_pc;
    wire [INSTR_WIDTH-1:0] instruction;

    pc_register #(.WIDTH(WIDTH)) PC_REG (
        .clk(clk),
        .reset(reset),
        .next_pc(next_pc),
        .pc(pc)
    );

    adder #(.WIDTH(WIDTH)) PC_ADDER_4 (
        .a(pc),
        .b(FOUR),
        .result(pc_plus4)
    );

    instruction_memory #(
        .WIDTH(INSTR_WIDTH), .ADDR_WIDTH(WIDTH),
        .MEM_WORDS(INSTR_MEM_WORDS), .INIT_FILE(INSTR_INIT_FILE)
    ) IMEM (
        .address(pc),
        .instruction(instruction)
    );

    // ------------------------------------------------------------------
    // Decodificacao
    // ------------------------------------------------------------------
    wire [5:0]  opcode = instruction[31:26];
    wire [4:0]  rs     = instruction[25:21];
    wire [4:0]  rt     = instruction[20:16];
    wire [4:0]  rd     = instruction[15:11];
    wire [4:0]  shamt  = instruction[10:6];
    wire [5:0]  funct  = instruction[5:0];
    wire [15:0] imm16  = instruction[15:0];
    wire [25:0] addr26 = instruction[25:0];

    wire [WIDTH-1:0] sign_ext_imm;
    sign_extend #(.IN_WIDTH(16), .OUT_WIDTH(WIDTH)) SIGN_EXT (
        .in(imm16),
        .out(sign_ext_imm)
    );

    // mem_read e' gerado pela control_unit por simetria com o pipeline
    // (onde o sinal viaja pelos registradores de estagio), mas aqui a
    // leitura da memoria de dados e' sempre combinacional - por isso o
    // sinal fica sem carga (o Quartus pode acusar warning disso, e' esperado).
    wire reg_dst, alu_src, mem_to_reg, reg_write, mem_read, mem_write;
    wire branch_eq, branch_ne, jump;
    wire [1:0] alu_op;

    control_unit CU (
        .opcode(opcode),
        .reg_dst(reg_dst), .alu_src(alu_src), .mem_to_reg(mem_to_reg),
        .reg_write(reg_write), .mem_read(mem_read), .mem_write(mem_write),
        .branch_eq(branch_eq), .branch_ne(branch_ne), .jump(jump),
        .alu_op(alu_op)
    );

    wire [WIDTH-1:0]          read_data1, read_data2;
    wire [REG_ADDR_WIDTH-1:0] write_reg = reg_dst ? rd : rt;
    wire [WIDTH-1:0]          write_back_data;

    register_file_monociclo #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) RF (
        .clk(clk), .reset(reset),
        .read_reg1(rs), .read_reg2(rt),
        .read_data1(read_data1), .read_data2(read_data2),
        .reg_write(reg_write), .write_reg(write_reg), .write_data(write_back_data)
    );

    // ------------------------------------------------------------------
    // Execucao - ULA e calculo de saltos
    // ------------------------------------------------------------------
    wire [3:0] alu_ctrl;
    alu_control ALUCTRL (
        .alu_op(alu_op), .funct(funct), .alu_ctrl(alu_ctrl)
    );

    // No SLL o operando a e' rt e o b e' o shamt (zero-extendido)
    wire is_sll = (alu_ctrl == 4'b0100);
    wire [WIDTH-1:0] shamt_ext = shamt;

    wire [WIDTH-1:0] alu_operand_a = is_sll ? read_data2 : read_data1;
    wire [WIDTH-1:0] alu_operand_b = is_sll   ? shamt_ext :
                                     alu_src  ? sign_ext_imm : read_data2;

    wire [WIDTH-1:0] alu_result;
    wire             alu_zero;

    alu #(.WIDTH(WIDTH)) ALU (
        .a(alu_operand_a), .b(alu_operand_b), .alu_ctrl(alu_ctrl),
        .result(alu_result), .zero(alu_zero)
    );

    // Calculo do Branch: PC+4 + (offset << 2)
    wire [WIDTH-1:0] branch_offset = sign_ext_imm << 2;
    wire [WIDTH-1:0] branch_target;
    adder #(.WIDTH(WIDTH)) BRANCH_ADDER (
        .a(pc_plus4),
        .b(branch_offset),
        .result(branch_target)
    );

    wire branch_taken = (branch_eq & alu_zero) | (branch_ne & ~alu_zero);

    // Calculo do Jump: {PC+4[31:28], addr26, 00}. Feito em 32 bits (largura
    // do formato J) e depois ajustado para WIDTH (zero-extende ou trunca).
    wire [31:0]      pc_plus4_32    = pc_plus4;
    wire [31:0]      jump_target_32 = {pc_plus4_32[31:28], addr26, 2'b00};
    wire [WIDTH-1:0] jump_target    = jump_target_32;

    // Mux do PC: jump > branch > sequencial
    assign next_pc = jump         ? jump_target :
                     branch_taken ? branch_target : pc_plus4;

    // ------------------------------------------------------------------
    // Acesso a Memoria de Dados
    // ------------------------------------------------------------------
    wire [WIDTH-1:0] mem_read_data;

    data_memory #(
        .WIDTH(WIDTH), .ADDR_WIDTH(WIDTH),
        .MEM_WORDS(DATA_MEM_WORDS), .INIT_FILE(DATA_INIT_FILE)
    ) DMEM (
        .clk(clk), .mem_write(mem_write),
        .address(alu_result), .write_data(read_data2),
        .read_data(mem_read_data),
        .debug_addr(debug_addr), .debug_data(debug_data)
    );

    // ------------------------------------------------------------------
    // Escrita no Banco de Registradores
    // ------------------------------------------------------------------
    assign write_back_data = mem_to_reg ? mem_read_data : alu_result;

endmodule

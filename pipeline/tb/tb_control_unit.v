// =============================================================================
// MIPSort - Processador MIPS (disciplina de Arquitetura de Sistemas Digitais e
// Laboratorio) - UFAM - Depto. de Engenharia da Computacao
//
// Autores:
//   Larissa Rafaela Ribeiro de Souza
//   Samy Mallmann
//   Paulo Filho
// Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
//
// Arquivo: tb/tb_control_unit.v
// =============================================================================

// Verifica os sinais de controle gerados para cada opcode suportado e que os
// PARAMETROS de opcode realmente mandam: uma segunda instancia (dut_p) com
// TODOS os opcodes trocados tem que reconhecer cada codigo novo como a
// instrucao certa e deixar de reconhecer os codigos antigos.
`timescale 1ns/1ps

module tb_control_unit;

    reg  [5:0] opcode;
    wire       reg_dst, alu_src, mem_to_reg, reg_write;
    wire       mem_read, mem_write, branch_eq, branch_ne, jump;
    wire [1:0] alu_op;

    integer erros = 0;
    integer testes = 0;

    control_unit dut (
        .opcode(opcode),
        .reg_dst(reg_dst), .alu_src(alu_src), .mem_to_reg(mem_to_reg),
        .reg_write(reg_write), .mem_read(mem_read), .mem_write(mem_write),
        .branch_eq(branch_eq), .branch_ne(branch_ne), .jump(jump),
        .alu_op(alu_op)
    );

    // Instancia parametrizada: os 7 opcodes DIFERENTES do padrao
    reg  [5:0] opcode_p;
    wire       reg_dst_p, mem_to_reg_p, reg_write_p, mem_read_p, mem_write_p, jump_p;
    wire [1:0] alu_op_p;
    control_unit #(
        .OPC_RTYPE(6'b111111), .OPC_ADDI(6'b111110), .OPC_LW(6'b110000), .OPC_SW(6'b110001),
        .OPC_BEQ(6'b110010), .OPC_BNE(6'b110011), .OPC_J(6'b010101)
    ) dut_p (
        .opcode(opcode_p),
        .reg_dst(reg_dst_p), .alu_src(), .mem_to_reg(mem_to_reg_p),
        .reg_write(reg_write_p), .mem_read(mem_read_p), .mem_write(mem_write_p),
        .branch_eq(), .branch_ne(), .jump(jump_p),
        .alu_op(alu_op_p)
    );

    task check_p;
        input [5:0]  op;
        input [8*48-1:0] nome;
        input reg_dst_e, mem_to_reg_e, reg_write_e, mem_read_e, mem_write_e, jump_e;
        input [1:0] alu_op_e;
        begin
            opcode_p = op;
            #1;
            testes = testes + 1;
            if (reg_dst_p !== reg_dst_e || mem_to_reg_p !== mem_to_reg_e ||
                reg_write_p !== reg_write_e || mem_read_p !== mem_read_e ||
                mem_write_p !== mem_write_e || jump_p !== jump_e || alu_op_p !== alu_op_e) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: reg_dst=%b mem_to_reg=%b reg_write=%b mem_read=%b mem_write=%b jump=%b alu_op=%b",
                         nome, reg_dst_p, mem_to_reg_p, reg_write_p, mem_read_p, mem_write_p, jump_p, alu_op_p);
            end else begin
                $display("OK     [%0s]", nome);
            end
        end
    endtask

    task check;
        input [5:0]  op;
        input [8*10-1:0] nome;
        input reg_dst_e, alu_src_e, mem_to_reg_e, reg_write_e, mem_read_e,
              mem_write_e, branch_eq_e, branch_ne_e, jump_e;
        input [1:0] alu_op_e;
        begin
            opcode = op;
            #1;
            testes = testes + 1;
            if (reg_dst !== reg_dst_e || alu_src !== alu_src_e ||
                mem_to_reg !== mem_to_reg_e || reg_write !== reg_write_e ||
                mem_read !== mem_read_e || mem_write !== mem_write_e ||
                branch_eq !== branch_eq_e || branch_ne !== branch_ne_e ||
                jump !== jump_e || alu_op !== alu_op_e) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: reg_dst=%b alu_src=%b mem_to_reg=%b reg_write=%b mem_read=%b mem_write=%b branch_eq=%b branch_ne=%b jump=%b alu_op=%b",
                         nome, reg_dst, alu_src, mem_to_reg, reg_write, mem_read, mem_write, branch_eq, branch_ne, jump, alu_op);
            end else begin
                $display("OK     [%0s]", nome);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_control_unit.vcd");
        $dumpvars(0, tb_control_unit);

        $display("=== Testbench Unidade de Controle ===");

        //              opcode    nome    rd  as  m2r rw  mr  mw  beq bne jmp aluop
        check(6'b000000, "R-type",  1'b1,1'b0,1'b0,1'b1,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b10);
        check(6'b001000, "addi",    1'b0,1'b1,1'b0,1'b1,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check(6'b100011, "lw",      1'b0,1'b1,1'b1,1'b1,1'b1,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check(6'b101011, "sw",      1'b0,1'b1,1'b0,1'b0,1'b0,1'b1,1'b0,1'b0,1'b0, 2'b00);
        check(6'b000100, "beq",     1'b0,1'b0,1'b0,1'b0,1'b0,1'b0,1'b1,1'b0,1'b0, 2'b01);
        check(6'b000101, "bne",     1'b0,1'b0,1'b0,1'b0,1'b0,1'b0,1'b0,1'b1,1'b0, 2'b01);
        check(6'b000010, "j",       1'b0,1'b0,1'b0,1'b0,1'b0,1'b0,1'b0,1'b0,1'b1, 2'b00);

        // Teste de Opcode Invalido (Garante robustez se o processador ler lixo)
        opcode = 6'b111111; 
        #1;
        testes = testes + 1;
        if (reg_write !== 1'b0 || mem_write !== 1'b0 || mem_read !== 1'b0) begin
            erros = erros + 1;
            $display("FALHOU [Opcode Invalido]: Sinais de escrita/leitura ativados incorretamente");
        end else begin
            $display("OK     [Opcode Invalido]");
        end

        // ---- Parametros de opcode (dut_p: R-type=3F addi=3E lw=30 sw=31 beq=32 bne=33 j=15)
        //               opcode    nome                                  rd  m2r rw  mr  mw  jmp aluop
        check_p(6'b111111, "param: novo opcode do R-type e' R-type",    1'b1,1'b0,1'b1,1'b0,1'b0,1'b0, 2'b10);
        check_p(6'b111110, "param: novo opcode do addi e' addi",        1'b0,1'b0,1'b1,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b110000, "param: novo opcode do lw e' lw",            1'b0,1'b1,1'b1,1'b1,1'b0,1'b0, 2'b00);
        check_p(6'b110001, "param: novo opcode do sw e' sw",            1'b0,1'b0,1'b0,1'b0,1'b1,1'b0, 2'b00);
        check_p(6'b110010, "param: novo opcode do beq e' beq",          1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b01);
        check_p(6'b110011, "param: novo opcode do bne e' bne",          1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b01);
        check_p(6'b010101, "param: novo opcode do j e' j",              1'b0,1'b0,1'b0,1'b0,1'b0,1'b1, 2'b00);
        // opcodes ANTIGOS (padrao MIPS) nao podem mais ser reconhecidos
        check_p(6'b000000, "param: opcode antigo do R-type nao vale",   1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b001000, "param: opcode antigo do addi nao vale",     1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b100011, "param: opcode antigo do lw nao vale",       1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b101011, "param: opcode antigo do sw nao vale",       1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b000100, "param: opcode antigo do beq nao vale",      1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b000101, "param: opcode antigo do bne nao vale",      1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);
        check_p(6'b000010, "param: opcode antigo do j nao vale",        1'b0,1'b0,1'b0,1'b0,1'b0,1'b0, 2'b00);

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
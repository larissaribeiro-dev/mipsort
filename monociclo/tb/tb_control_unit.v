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

// Verifica os sinais de controle gerados para cada opcode suportado.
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

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
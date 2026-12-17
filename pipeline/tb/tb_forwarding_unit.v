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
// Arquivo: tb/tb_forwarding_unit.v
//=============================================================================

// Testa os casos de EX hazard, MEM hazard, prioridade entre os dois, e
// o caso sem hazard nenhum.
`timescale 1ns/1ps

module tb_forwarding_unit;

    parameter REG_ADDR_WIDTH = 5;

    reg  [REG_ADDR_WIDTH-1:0] id_ex_rs, id_ex_rt, ex_mem_rd, mem_wb_rd;
    reg                       ex_mem_reg_write, mem_wb_reg_write;
    wire [1:0]                forward_a, forward_b;

    integer erros = 0, testes = 0;

    forwarding_unit #(.REG_ADDR_WIDTH(REG_ADDR_WIDTH)) dut (
        .id_ex_rs(id_ex_rs), .id_ex_rt(id_ex_rt),
        .ex_mem_rd(ex_mem_rd), .ex_mem_reg_write(ex_mem_reg_write),
        .mem_wb_rd(mem_wb_rd), .mem_wb_reg_write(mem_wb_reg_write),
        .forward_a(forward_a), .forward_b(forward_b)
    );

    task check;
        input [1:0] fa_esperado, fb_esperado;
        input [8*30-1:0] nome;
        begin
            #1;
            testes = testes + 1;
            if (forward_a !== fa_esperado || forward_b !== fb_esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: forward_a=%b forward_b=%b (esperado a=%b b=%b)",
                           nome, forward_a, forward_b, fa_esperado, fb_esperado);
            end else begin
                $display("OK     [%0s]: forward_a=%b forward_b=%b", nome, forward_a, forward_b);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_forwarding_unit.vcd");
        $dumpvars(0, tb_forwarding_unit);

        $display("=== Testbench Forwarding Unit ===");

        // Sem hazard nenhum
        id_ex_rs = 5; id_ex_rt = 6;
        ex_mem_rd = 10; ex_mem_reg_write = 1;
        mem_wb_rd = 11; mem_wb_reg_write = 1;
        check(2'b00, 2'b00, "sem hazard");

        // EX hazard no rs
        id_ex_rs = 8; id_ex_rt = 6;
        ex_mem_rd = 8; ex_mem_reg_write = 1;
        mem_wb_rd = 11; mem_wb_reg_write = 1;
        check(2'b10, 2'b00, "EX hazard no rs");

        // EX hazard no rt
        id_ex_rs = 5; id_ex_rt = 9;
        ex_mem_rd = 9; ex_mem_reg_write = 1;
        mem_wb_rd = 11; mem_wb_reg_write = 1;
        check(2'b00, 2'b10, "EX hazard no rt");

        // MEM hazard no rs (EX/MEM nao escreve nesse registrador)
        id_ex_rs = 8; id_ex_rt = 6;
        ex_mem_rd = 3; ex_mem_reg_write = 1;
        mem_wb_rd = 8; mem_wb_reg_write = 1;
        check(2'b01, 2'b00, "MEM hazard no rs");

        // Prioridade: EX/MEM e MEM/WB apontam pro mesmo registrador -> EX/MEM vence
        id_ex_rs = 8; id_ex_rt = 6;
        ex_mem_rd = 8; ex_mem_reg_write = 1;
        mem_wb_rd = 8; mem_wb_reg_write = 1;
        check(2'b10, 2'b00, "prioridade EX/MEM sobre MEM/WB");

        // RegWrite=0 nao deve gerar forwarding, mesmo com registrador batendo
        id_ex_rs = 8; id_ex_rt = 6;
        ex_mem_rd = 8; ex_mem_reg_write = 0;
        mem_wb_rd = 11; mem_wb_reg_write = 1;
        check(2'b00, 2'b00, "sem forwarding quando reg_write=0");

        // Registrador $0 nunca gera forwarding
        id_ex_rs = 0; id_ex_rt = 6;
        ex_mem_rd = 0; ex_mem_reg_write = 1;
        mem_wb_rd = 11; mem_wb_reg_write = 1;
        check(2'b00, 2'b00, "$0 nunca gera forwarding");

        // MEM hazard no rt
        id_ex_rs = 5; id_ex_rt = 9;
        ex_mem_rd = 3; ex_mem_reg_write = 1;
        mem_wb_rd = 9; mem_wb_reg_write = 1;
        check(2'b00, 2'b01, "MEM hazard no rt");

        // Prioridade EX/MEM sobre MEM/WB tambem no rt
        id_ex_rs = 5; id_ex_rt = 9;
        ex_mem_rd = 9; ex_mem_reg_write = 1;
        mem_wb_rd = 9; mem_wb_reg_write = 1;
        check(2'b00, 2'b10, "prioridade EX/MEM no rt");

        // Os dois operandos vindo de estagios diferentes
        id_ex_rs = 5; id_ex_rt = 9;
        ex_mem_rd = 9; ex_mem_reg_write = 1;
        mem_wb_rd = 5; mem_wb_reg_write = 1;
        check(2'b01, 2'b10, "rs de MEM/WB e rt de EX/MEM");

        // MEM/WB com reg_write=0 (ex.: sw) nao gera forwarding, rs e rt
        id_ex_rs = 8; id_ex_rt = 8;
        ex_mem_rd = 3; ex_mem_reg_write = 1;
        mem_wb_rd = 8; mem_wb_reg_write = 0;
        check(2'b00, 2'b00, "MEM/WB sem reg_write");

        // EX/MEM com reg_write=0 nao gera forwarding no rt
        id_ex_rs = 5; id_ex_rt = 9;
        ex_mem_rd = 9; ex_mem_reg_write = 0;
        mem_wb_rd = 3; mem_wb_reg_write = 1;
        check(2'b00, 2'b00, "EX/MEM sem reg_write (rt)");

        // $0 tambem nunca gera forwarding vindo de MEM/WB nem no rt
        id_ex_rs = 0; id_ex_rt = 0;
        ex_mem_rd = 3; ex_mem_reg_write = 1;
        mem_wb_rd = 0; mem_wb_reg_write = 1;
        check(2'b00, 2'b00, "$0 de MEM/WB nao encaminha");
        id_ex_rs = 0; id_ex_rt = 0;
        ex_mem_rd = 0; ex_mem_reg_write = 1;
        mem_wb_rd = 3; mem_wb_reg_write = 1;
        check(2'b00, 2'b00, "$0 de EX/MEM nao encaminha (rt)");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0) $display("TODOS OS TESTES PASSARAM"); else $display("%0d TESTE(S) FALHARAM", erros);
        $finish;
    end

endmodule

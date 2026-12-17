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
// Arquivo: tb/tb_if_id_register.v
//=============================================================================

// Testa latch normal, stall (segura o valor) e flush (vira NOP).
`timescale 1ns/1ps

module tb_if_id_register;

    parameter WIDTH = 32;

    reg              clk = 0;
    reg              reset, stall, flush;
    reg  [WIDTH-1:0] pc_plus4_in, instruction_in;
    wire [WIDTH-1:0] pc_plus4_out, instruction_out;

    integer erros = 0;
    integer testes = 0;

    if_id_register #(.WIDTH(WIDTH)) dut (
        .clk(clk), .reset(reset), .stall(stall), .flush(flush),
        .pc_plus4_in(pc_plus4_in), .instruction_in(instruction_in),
        .pc_plus4_out(pc_plus4_out), .instruction_out(instruction_out)
    );

    always #5 clk = ~clk;

    task check;
        input [WIDTH-1:0] instr_esperada;
        input [8*20-1:0]  nome;
        begin
            testes = testes + 1;
            if (instruction_out !== instr_esperada) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: instruction_out=%h (esperado=%h)", nome, instruction_out, instr_esperada);
            end else begin
                $display("OK     [%0s]: instruction_out=%h", nome, instruction_out);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_if_id_register.vcd");
        $dumpvars(0, tb_if_id_register);

        $display("=== Testbench IF/ID Register ===");
        reset = 1; stall = 0; flush = 0; pc_plus4_in = 0; instruction_in = 0;
        @(posedge clk); #1;
        reset = 0;

        // Latch normal
        pc_plus4_in = 32'd4; instruction_in = 32'hAAAA1111;
        @(posedge clk); #1;
        check(32'hAAAA1111, "latch normal");

        // Stall: mesmo mudando a entrada, a saida deve permanecer igual
        pc_plus4_in = 32'd8; instruction_in = 32'hBBBB2222;
        stall = 1;
        @(posedge clk); #1;
        check(32'hAAAA1111, "stall segura instrucao anterior");
        stall = 0;

        // Flush: instrucao vira NOP (tudo zero)
        flush = 1;
        @(posedge clk); #1;
        check(32'h00000000, "flush vira NOP");
        flush = 0;

        // Volta ao normal apos flush
        pc_plus4_in = 32'd12; instruction_in = 32'hCCCC3333;
        @(posedge clk); #1;
        check(32'hCCCC3333, "latch normal apos flush");

        // pc_plus4 acompanha a instrucao no latch normal
        pc_plus4_in = 32'd16; instruction_in = 32'hDDDD4444;
        @(posedge clk); #1;
        testes = testes + 1;
        if (pc_plus4_out !== 32'd16) begin
            erros = erros + 1;
            $display("FALHOU [pc_plus4 no latch]: %0d (esperado=16)", pc_plus4_out);
        end else begin
            $display("OK     [pc_plus4 no latch]: %0d", pc_plus4_out);
        end

        // Stall segura tambem o pc_plus4
        pc_plus4_in = 32'd20; instruction_in = 32'hEEEE5555;
        stall = 1;
        @(posedge clk); #1;
        testes = testes + 1;
        if (pc_plus4_out !== 32'd16 || instruction_out !== 32'hDDDD4444) begin
            erros = erros + 1;
            $display("FALHOU [stall segura pc_plus4]: pc=%0d instr=%h (esperado 16 e dddd4444)", pc_plus4_out, instruction_out);
        end else begin
            $display("OK     [stall segura pc_plus4]: pc=%0d instr=%h", pc_plus4_out, instruction_out);
        end

        // Stall e flush juntos: flush ganha (vira NOP)
        flush = 1;
        @(posedge clk); #1;
        check(32'h00000000, "stall+flush: flush ganha");
        flush = 0; stall = 0;

        // Reset limpa a instrucao
        pc_plus4_in = 32'd24; instruction_in = 32'h12345678;
        @(posedge clk); #1;
        reset = 1;
        @(posedge clk); #1;
        reset = 0;
        check(32'h00000000, "reset vira NOP");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule

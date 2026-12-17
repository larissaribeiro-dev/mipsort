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
// Arquivo: tb/tb_sign_extend.v
//=============================================================================

// Testa o extensor de sinal com duas configuracoes de largura (16->32, que
// e' a usada no processador, e 8->16, so' para provar a parametrizacao).
// Casos: positivo, negativo, maior positivo, menor negativo e zero.
`timescale 1ns/1ps

module tb_sign_extend;

    reg  [15:0] in_a;
    wire [31:0] out_a;
    reg  [7:0]  in_b;
    wire [15:0] out_b;

    integer erros = 0;
    integer testes = 0;

    sign_extend #(.IN_WIDTH(16), .OUT_WIDTH(32)) dut_16_32 (.in(in_a), .out(out_a));
    sign_extend #(.IN_WIDTH(8),  .OUT_WIDTH(16)) dut_8_16  (.in(in_b), .out(out_b));

    task check_16_32;
        input [15:0] entrada;
        input [31:0] esperado;
        input [8*30-1:0] nome;
        begin
            in_a = entrada;
            #1;
            testes = testes + 1;
            if (out_a !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [16->32 %0s]: in=%h out=%h (esperado=%h)", nome, entrada, out_a, esperado);
            end else begin
                $display("OK     [16->32 %0s]: in=%h out=%h", nome, entrada, out_a);
            end
        end
    endtask

    task check_8_16;
        input [7:0]  entrada;
        input [15:0] esperado;
        input [8*30-1:0] nome;
        begin
            in_b = entrada;
            #1;
            testes = testes + 1;
            if (out_b !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [8->16 %0s]: in=%h out=%h (esperado=%h)", nome, entrada, out_b, esperado);
            end else begin
                $display("OK     [8->16 %0s]: in=%h out=%h", nome, entrada, out_b);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_sign_extend.vcd");
        $dumpvars(0, tb_sign_extend);

        $display("=== Testbench Extensor de Sinal ===");

        check_16_32(16'h0004, 32'h00000004, "positivo (+4)");
        check_16_32(16'hFFFC, 32'hFFFFFFFC, "negativo (-4)");
        check_16_32(16'h7FFF, 32'h00007FFF, "maior positivo");
        check_16_32(16'h8000, 32'hFFFF8000, "menor negativo");
        check_16_32(16'h0000, 32'h00000000, "zero");

        check_8_16(8'h05, 16'h0005, "positivo (+5)");
        check_8_16(8'hFB, 16'hFFFB, "negativo (-5)");
        check_8_16(8'h80, 16'hFF80, "menor negativo");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule

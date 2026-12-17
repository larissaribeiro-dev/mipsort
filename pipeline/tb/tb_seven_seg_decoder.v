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
// Arquivo: tb/tb_seven_seg_decoder.v
// Testa os 16 valores possiveis (0-F) do decodificador de 7 segmentos,
// conferindo contra os codigos esperados (ativo em nivel baixo,
// seg[6:0] = {g,f,e,d,c,b,a}).
//=============================================================================

`timescale 1ns/1ps

module tb_seven_seg_decoder;
    reg  [3:0] value;
    wire [6:0] seg;

    integer erros = 0;
    integer testes = 0;
    integer i;

    // Codigo esperado para cada digito (mesma tabela de rtl/seven_seg_decoder.v)
    reg [6:0] esperado [0:15];

    seven_seg_decoder dut (
        .value(value),
        .seg(seg)
    );

    task check_digit;
        input [3:0] v;
        begin
            value = v;
            #10;
            testes = testes + 1;
            if (seg !== esperado[v]) begin
                erros = erros + 1;
                $display("FALHOU [digito %0h]: seg=%b (esperado=%b)", v, seg, esperado[v]);
            end else begin
                $display("OK     [digito %0h]: seg=%b", v, seg);
            end
        end
    endtask

    initial begin
        $dumpfile("sim/tb_seven_seg_decoder.vcd");
        $dumpvars(0, tb_seven_seg_decoder);

        esperado[0]  = 7'h40; esperado[1]  = 7'h79; esperado[2]  = 7'h24;
        esperado[3]  = 7'h30; esperado[4]  = 7'h19; esperado[5]  = 7'h12;
        esperado[6]  = 7'h02; esperado[7]  = 7'h78; esperado[8]  = 7'h00;
        esperado[9]  = 7'h10; esperado[10] = 7'h08; esperado[11] = 7'h03;
        esperado[12] = 7'h46; esperado[13] = 7'h21; esperado[14] = 7'h06;
        esperado[15] = 7'h0E;

        $display("=== Testbench Decodificador de 7 Segmentos (16 digitos) ===");
        for (i = 0; i < 16; i = i + 1)
            check_digit(i[3:0]);

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end
endmodule

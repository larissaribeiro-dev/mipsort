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
// Arquivo: tb/tb_register_file_monociclo.v
// Testa escrita/leitura basica, reset, $0 fixo em zero, leitura dupla, e o
// caso mais importante para o relatorio: escrita e leitura no MESMO ciclo
// no MESMO registrador deve devolver o valor ANTIGO (sem bypass
// write-first) - ver o cabecalho de rtl/register_file_monociclo.v para o
// motivo (evita o laco combinacional que travava a simulacao do sort()).
//=============================================================================

`timescale 1ns/1ps

module tb_register_file_monociclo;
    reg clk = 0;
    reg reset;
    reg [4:0] read_reg1, read_reg2, write_reg;
    reg [31:0] write_data;
    reg reg_write;
    wire [31:0] read_data1, read_data2;

    integer erros = 0;
    integer testes = 0;

    register_file_monociclo #(.WIDTH(32), .REG_ADDR_WIDTH(5)) dut (
        .clk(clk), .reset(reset),
        .read_reg1(read_reg1), .read_reg2(read_reg2),
        .write_reg(write_reg), .write_data(write_data),
        .reg_write(reg_write),
        .read_data1(read_data1), .read_data2(read_data2)
    );

    always #5 clk = ~clk;

    task check1;
        input [31:0] esperado;
        input [8*64-1:0] nome;
        begin
            testes = testes + 1;
            if (read_data1 !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: read_data1=%0h (esperado=%0h)", nome, read_data1, esperado);
            end else begin
                $display("OK     [%0s]: read_data1=%0h", nome, read_data1);
            end
        end
    endtask

    initial begin
        $dumpfile("sim/tb_register_file_monociclo.vcd");
        $dumpvars(0, tb_register_file_monociclo);

        $display("=== Testando Register File ===");
        reset = 1; reg_write = 0; read_reg1 = 0; read_reg2 = 0; write_reg = 0; write_data = 0;
        #15 reset = 0;

        // Escrita normal
        @(negedge clk);
        reg_write = 1; write_reg = 5; write_data = 32'hDEADBEEF;
        @(negedge clk);
        reg_write = 0;

        read_reg1 = 5;
        #1;
        check1(32'hDEADBEEF, "Escrita e Leitura normais");

        // Teste de Reset (Garante que os dados sao limpos)
        @(negedge clk);
        reset = 1;
        @(negedge clk);
        reset = 0;
        read_reg1 = 5;
        #1;
        check1(32'h0, "Reset zerou os registradores");

        // $0 sempre fixo em zero, mesmo tentando escrever nele
        @(negedge clk);
        reg_write = 1; write_reg = 0; write_data = 32'hCAFECAFE;
        @(negedge clk);
        reg_write = 0;
        read_reg1 = 0;
        #1;
        check1(32'h0, "$0 fixo em zero mesmo apos tentativa de escrita");

        // Escreve 123 no registrador 9 e confirma leitura no ciclo seguinte
        @(negedge clk);
        reg_write = 1; write_reg = 9; write_data = 32'd123;
        @(negedge clk);
        reg_write = 0;
        read_reg1 = 9;
        #1;
        check1(32'd123, "leitura normal apos escrita anterior");

        // *** Caso critico: escrita e leitura do MESMO registrador no
        // MESMO ciclo. Sem bypass write-first, a leitura deve continuar
        // mostrando o valor ANTIGO (123) ate a proxima borda de clock
        // efetivar a escrita - exatamente o comportamento que resolveu o
        // laco combinacional em instrucoes como "addi $s1, $s1, -1".
        write_reg = 9; write_data = 32'd999; reg_write = 1;
        #1;
        check1(32'd123, "sem write-first: leitura ve o valor antigo no mesmo ciclo");

        @(negedge clk);
        reg_write = 0;
        #1;
        check1(32'd999, "apos a borda de clock, o valor novo passa a valer");

        // Duas leituras simultaneas de registradores diferentes
        @(negedge clk);
        reg_write = 1; write_reg = 10; write_data = 32'd7;
        @(negedge clk);
        reg_write = 1; write_reg = 11; write_data = 32'd8;
        @(negedge clk);
        reg_write = 0;
        read_reg1 = 10; read_reg2 = 11;
        #1;
        testes = testes + 1;
        if (read_data1 !== 32'd7 || read_data2 !== 32'd8) begin
            erros = erros + 1;
            $display("FALHOU [leitura dupla]: rd1=%0d rd2=%0d (esperado 7 e 8)", read_data1, read_data2);
        end else begin
            $display("OK     [leitura dupla]: rd1=%0d rd2=%0d", read_data1, read_data2);
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end
endmodule

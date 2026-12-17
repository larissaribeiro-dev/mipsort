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
// Arquivo: tb/tb_register_file.v
//=============================================================================

// Testa escrita/leitura basica, registrador $0 fixo em zero, e o caso de
// escrita e leitura no mesmo ciclo no mesmo registrador (write-first).
`timescale 1ns/1ps

module tb_register_file;

    parameter WIDTH = 32;
    parameter REG_ADDR_WIDTH = 5;

    reg                       clk = 0;
    reg                       reset;
    reg  [REG_ADDR_WIDTH-1:0] read_reg1, read_reg2, write_reg;
    reg                       reg_write;
    reg  [WIDTH-1:0]          write_data;
    wire [WIDTH-1:0]          read_data1, read_data2;

    integer erros = 0;
    integer testes = 0;

    register_file #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) dut (
        .clk(clk), .reset(reset),
        .read_reg1(read_reg1), .read_reg2(read_reg2),
        .read_data1(read_data1), .read_data2(read_data2),
        .reg_write(reg_write), .write_reg(write_reg), .write_data(write_data)
    );

    always #5 clk = ~clk;

    task check_read1;
        input [WIDTH-1:0] esperado;
        input [8*40-1:0]  nome;
        begin
            testes = testes + 1;
            if (read_data1 !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: read_data1=%0d (esperado=%0d)", nome, read_data1, esperado);
            end else begin
                $display("OK     [%0s]: read_data1=%0d", nome, read_data1);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_register_file.vcd");
        $dumpvars(0, tb_register_file);

        $display("=== Testbench Banco de Registradores ===");
        reset = 1; reg_write = 0; write_reg = 0; write_data = 0;
        read_reg1 = 0; read_reg2 = 0;
        @(posedge clk); #1;
        reset = 0;

        // $0 sempre zero, mesmo tentando escrever nele
        reg_write = 1; write_reg = 0; write_data = 32'hDEADBEEF;
        @(posedge clk); #1;
        reg_write = 0;
        read_reg1 = 0;
        check_read1(32'd0, "$0 fixo em zero");

        // Escreve no registrador 5 e le no proximo ciclo
        reg_write = 1; write_reg = 5; write_data = 32'd123;
        @(posedge clk); #1;
        reg_write = 0;
        read_reg1 = 5;
        #1; // aguarda propagacao combinacional apos mudar o endereco de leitura
        check_read1(32'd123, "leitura normal apos escrita");

        // Escrita e leitura no MESMO ciclo, mesmo registrador (write-first)
        write_reg = 5; write_data = 32'd999; reg_write = 1;
        read_reg1 = 5;
        #1; // leitura combinacional deve refletir o novo valor imediatamente
        check_read1(32'd999, "write-first (mesmo ciclo)");
        @(posedge clk); #1;
        reg_write = 0;

        // Duas leituras simultaneas de registradores diferentes
        reg_write = 1; write_reg = 10; write_data = 32'd7;
        @(posedge clk); #1;
        reg_write = 1; write_reg = 11; write_data = 32'd8;
        @(posedge clk); #1;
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

        // Porta 2: leitura normal e write-first (mesmo ciclo)
        reg_write = 1; write_reg = 12; write_data = 32'd55;
        read_reg2 = 12;
        #1;
        testes = testes + 1;
        if (read_data2 !== 32'd55) begin
            erros = erros + 1;
            $display("FALHOU [write-first porta 2]: rd2=%0d (esperado=55)", read_data2);
        end else begin
            $display("OK     [write-first porta 2]: rd2=%0d", read_data2);
        end
        @(posedge clk); #1;
        reg_write = 0;

        // Escrever em $0 com leitura de $0 no MESMO ciclo: as duas portas devem dar 0
        reg_write = 1; write_reg = 0; write_data = 32'hFFFFFFFF;
        read_reg1 = 0; read_reg2 = 0;
        #1;
        testes = testes + 1;
        if (read_data1 !== 32'd0 || read_data2 !== 32'd0) begin
            erros = erros + 1;
            $display("FALHOU [$0 no mesmo ciclo]: rd1=%h rd2=%h (esperado 0 e 0)", read_data1, read_data2);
        end else begin
            $display("OK     [$0 no mesmo ciclo]: rd1=%h rd2=%h", read_data1, read_data2);
        end
        @(posedge clk); #1;
        reg_write = 0;

        // O registrador 0 do banco nunca e' escrito de fato
        testes = testes + 1;
        if (dut.regs[0] !== 32'd0) begin
            erros = erros + 1;
            $display("FALHOU [regs[0]]: %h (esperado=0)", dut.regs[0]);
        end else begin
            $display("OK     [regs[0]]: continua 0");
        end

        // reg_write = 0: nada e' escrito, mesmo com write_reg/write_data validos
        reg_write = 0; write_reg = 20; write_data = 32'd77;
        @(posedge clk); #1;
        read_reg1 = 20;
        #1;
        check_read1(32'd0, "sem reg_write nao escreve");

        // Reset zera os registradores
        reset = 1;
        @(posedge clk); #1;
        reset = 0;
        read_reg1 = 5; read_reg2 = 10;
        #1;
        testes = testes + 1;
        if (read_data1 !== 32'd0 || read_data2 !== 32'd0) begin
            erros = erros + 1;
            $display("FALHOU [reset]: rd1=%0d rd2=%0d (esperado 0 e 0)", read_data1, read_data2);
        end else begin
            $display("OK     [reset zera os registradores]");
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule

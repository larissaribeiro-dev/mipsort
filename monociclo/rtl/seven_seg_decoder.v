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
// Arquivo: rtl/seven_seg_decoder.v
//=============================================================================

// Decodificador de 4 bits (0-F) para display de 7 segmentos.
// Saida ativa em nivel baixo (0 = segmento aceso) - e' assim que os
// displays HEX0..HEX5 da DE10-Lite funcionam. seg[6:0] = {g,f,e,d,c,b,a},
// na ordem que a documentacao da placa usa pros pinos de cada display.
//
// Modulo generico (nao depende de nada especifico da placa) - so' e'
// usado, neste projeto, dentro do wrapper de10lite_top_monociclo.v.

module seven_seg_decoder (
    input  wire [3:0] value,
    output reg  [6:0] seg
);

    always @(*) begin
        case (value)
            4'h0: seg = 7'h40;
            4'h1: seg = 7'h79;
            4'h2: seg = 7'h24;
            4'h3: seg = 7'h30;
            4'h4: seg = 7'h19;
            4'h5: seg = 7'h12;
            4'h6: seg = 7'h02;
            4'h7: seg = 7'h78;
            4'h8: seg = 7'h00;
            4'h9: seg = 7'h10;
            4'hA: seg = 7'h08;
            4'hB: seg = 7'h03;
            4'hC: seg = 7'h46;
            4'hD: seg = 7'h21;
            4'hE: seg = 7'h06;
            4'hF: seg = 7'h0E;
            default: seg = 7'h7F; // apagado (todos os segmentos desligados)
        endcase
    end

endmodule

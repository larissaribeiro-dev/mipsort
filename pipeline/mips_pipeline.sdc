# Restricoes de tempo - clock de 50 MHz da DE10-Lite
create_clock -name clk50 -period 20.000 [get_ports MAX10_CLK1_50]

# Clock derivado que alimenta o processador: divisor dentro de
# de10lite_top_pipeline.v (registrador clk_cpu). Com CPU_CLK_HZ = 25 o
# fator e' 50 MHz / 25 Hz = 2_000_000 (periodo 40 ms).
# Se mudar CPU_CLK_HZ no RTL, mude o -divide_by aqui
# (= 2 x (25_000_000 / CPU_CLK_HZ), divisao inteira).
# Precisa ser declarado explicitamente porque nao vem de
# um pino nem de uma PLL - e' um toggle flip-flop simples no RTL. Sem isso
# o Quartus nao sabe a que velocidade o datapath do processador precisa
# fechar timing.
create_generated_clock -name clk_cpu -source [get_ports MAX10_CLK1_50] \
    -divide_by 2000000 [get_registers {*clk_cpu*}]

derive_clock_uncertainty

# clk50 (debounce/idx) e clk_cpu (processador) nao trocam dado por caminho
# sincrono registrador-a-registrador: o unico ponto de contato e' o
# debug_addr/debug_data, que e' uma leitura combinacional (sem registrador)
# dentro da memoria de dados, e so' muda a cada ~21 ms (debounce do botao) -
# infinitamente mais devagar que qualquer um dos dois clocks. Declarar os
# dois grupos como assincronos entre si evita que o Quartus tente (e falhe)
# analisar timing setup/hold entre os dois dominios, que nao faz sentido
# fisico aqui.
set_clock_groups -asynchronous -group {clk50} -group {clk_cpu}

# Botoes e displays sao lentos/assincronos em relacao aos dois clocks
set_false_path -from [get_ports {KEY[*]}]
set_false_path -to   [get_ports {HEX0[*] HEX1[*]}]

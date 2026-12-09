library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity divisor_frecuencia is
    generic(
        CICLOS : integer := 1_000_000  -- Ciclos para el perÃƒÂ­odo
    );
    port(
        clk    : in  std_logic;
        reset  : in  std_logic;
        enable : out std_logic  -- Pulso cada CICLOS
    );
end entity divisor_frecuencia;

architecture rtl of divisor_frecuencia is
    signal contador : integer range 0 to CICLOS-1 := 0;
begin

    process(clk, reset)
    begin
        if reset = '1' then
            contador <= 0;
            enable <= '0';
        elsif rising_edge(clk) then
            if contador < CICLOS - 1 then
                contador <= contador + 1;
                enable <= '0';
            else
                contador <= 0;
                enable <= '1';  -- Pulso de 1 ciclo
            end if;
        end if;
    end process;

end architecture rtl;

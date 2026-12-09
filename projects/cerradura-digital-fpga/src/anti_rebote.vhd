library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity anti_rebote is
    generic(
        CICLOS_ESPERA : integer := 2_500_000  -- 50ms a 50MHz
    );
    port(
        clk           : in  std_logic;
        reset         : in  std_logic;
        entrada       : in  std_logic;  -- SeÃƒÂ±al con rebotes
        salida_valida : out std_logic;  -- Pulso cuando es vÃƒÂ¡lida
        salida_lista  : out std_logic   -- '1' mientras estÃƒÂ¡ presionada
    );
end entity anti_rebote;

architecture rtl of anti_rebote is
    signal entrada_previa : std_logic := '0';
    signal contador       : integer range 0 to CICLOS_ESPERA := 0;
    signal lista_interna  : std_logic := '0';
begin

    salida_lista <= lista_interna;

    process(clk, reset)
    begin
        if reset = '1' then
            entrada_previa <= '0';
            contador <= 0;
            salida_valida <= '0';
            lista_interna <= '0';
            
        elsif rising_edge(clk) then
            
            entrada_previa <= entrada;
            salida_valida <= '0';
            
            -- Detectar flanco de subida
            if entrada = '1' and entrada_previa = '0' then
                contador <= CICLOS_ESPERA;
            elsif contador > 0 then
                contador <= contador - 1;
                if contador = 1 then
                    salida_valida <= '1';  -- Pulso de validaciÃƒÂ³n
                    lista_interna <= '1';
                end if;
            end if;
            
            -- Limpiar cuando se suelta
            if entrada = '0' then
                lista_interna <= '0';
            end if;
            
        end if;
    end process;

end architecture rtl;

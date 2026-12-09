library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity teclado_matricial is
    port(
        clk              : in  std_logic;
        reset            : in  std_logic;
        columnas         : in  std_logic_vector(3 downto 0);  -- Entrada desde teclado
        filas            : out std_logic_vector(3 downto 0);  -- Salida al teclado
        codigo_tecla     : out std_logic_vector(3 downto 0);  -- CÃƒÂ³digo de tecla detectada
        tecla_presionada : out std_logic;  -- '1' cuando hay tecla presionada
        tecla_valida     : out std_logic;  -- Pulso cuando tecla es vÃƒÂ¡lida
        tecla_lista      : out std_logic   -- '1' mientras tecla estÃƒÂ¡ siendo presionada
    );
end entity teclado_matricial;

architecture rtl of teclado_matricial is

    -- ==================== COMPONENTES ====================
    component divisor_frecuencia is
        generic(CICLOS : integer := 1_000_000);
        port(
            clk    : in  std_logic;
            reset  : in  std_logic;
            enable : out std_logic
        );
    end component;

    component anti_rebote is
        generic(CICLOS_ESPERA : integer := 2_500_000);
        port(
            clk           : in  std_logic;
            reset         : in  std_logic;
            entrada       : in  std_logic;
            salida_valida : out std_logic;
            salida_lista  : out std_logic
        );
    end component;

    -- ==================== CONSTANTES ====================
    constant CICLOS_POR_FILA : integer := 2_000_000;  -- 20ms por fila
    constant PUNTO_LECTURA   : integer := 800_000;    -- 80% del ciclo
    
    -- ==================== SEÃƒâ€˜ALES ====================
    signal enable_barrido : std_logic;
    signal fila_actual    : unsigned(1 downto 0) := "00";
    signal contador_scan  : integer range 0 to CICLOS_POR_FILA-1 := 0;
    
    -- SincronizaciÃƒÂ³n
    signal col_sync1 : std_logic_vector(3 downto 0) := (others => '1');
    signal col_sync2 : std_logic_vector(3 downto 0) := (others => '1');
    
    -- DetecciÃƒÂ³n
    signal codigo_temp              : std_logic_vector(3 downto 0) := (others => '0');
    signal tecla_detectada_en_ciclo : std_logic := '0';
    signal tecla_presionada_interna : std_logic := '0';

begin

    tecla_presionada <= tecla_presionada_interna;

    -- ==================== INSTANCIA: ANTI-REBOTE ====================
    inst_antirebote: anti_rebote
        generic map(
            CICLOS_ESPERA => 2_500_000  -- 50ms
        )
        port map(
            clk           => clk,
            reset         => reset,
            entrada       => tecla_presionada_interna,
            salida_valida => tecla_valida,
            salida_lista  => tecla_lista
        );

    -- ==================== PROCESO: BARRIDO Y DETECCIÃƒâ€œN ====================
    process(clk, reset)
        variable col_idx : integer range 0 to 3;
    begin
        if reset = '1' then
            fila_actual <= "00";
            contador_scan <= 0;
            col_sync1 <= (others => '1');
            col_sync2 <= (others => '1');
            tecla_detectada_en_ciclo <= '0';
            tecla_presionada_interna <= '0';
            codigo_tecla <= (others => '0');
            
        elsif rising_edge(clk) then
            
            -- SincronizaciÃƒÂ³n doble
            col_sync1 <= columnas;
            col_sync2 <= col_sync1;
            
            -- Contador de barrido
            if contador_scan < CICLOS_POR_FILA-1 then
                contador_scan <= contador_scan + 1;
            else
                contador_scan <= 0;
                
                -- Al completar ciclo completo (despuÃƒÂ©s de F3)
                if fila_actual = "11" then
                    if tecla_detectada_en_ciclo = '1' then
                        codigo_tecla <= codigo_temp;
                        tecla_presionada_interna <= '1';
                    else
                        tecla_presionada_interna <= '0';
                    end if;
                    tecla_detectada_en_ciclo <= '0';
                end if;
                
                fila_actual <= fila_actual + 1;
            end if;
            
            -- CORREGIDO: Activar UNA fila a la vez (INVERTIDO para hardware)
            case fila_actual is
                when "00"   => filas <= "1110";  -- F3: *,0,#,D (pero se lee como F0)
                when "01"   => filas <= "1101";  -- F2: 7,8,9,C (pero se lee como F1)
                when "10"   => filas <= "1011";  -- F1: 4,5,6,B (pero se lee como F2)
                when others => filas <= "0111";  -- F0: 1,2,3,A (pero se lee como F3)
            end case;
            
            -- DETECTAR al 80% del ciclo
            if contador_scan = PUNTO_LECTURA then
                
                if col_sync2 /= "1111" then
                    tecla_detectada_en_ciclo <= '1';
                    
                    -- Determinar columna (las columnas estaban bien originalmente)
                    if    col_sync2(0) = '0' then col_idx := 0;
                    elsif col_sync2(1) = '0' then col_idx := 1;
                    elsif col_sync2(2) = '0' then col_idx := 2;
                    elsif col_sync2(3) = '0' then col_idx := 3;
                    else col_idx := 0;
                    end if;
                    
                    -- Decodificar tecla
                    case fila_actual is
                        when "00" =>  -- F0: 1,2,3,A
                            case col_idx is
                                when 0 => codigo_temp <= x"1";
                                when 1 => codigo_temp <= x"2";
                                when 2 => codigo_temp <= x"3";
                                when 3 => codigo_temp <= x"A";
                                when others => null;
                            end case;
                        
                        when "01" =>  -- F1: 4,5,6,B
                            case col_idx is
                                when 0 => codigo_temp <= x"4";
                                when 1 => codigo_temp <= x"5";
                                when 2 => codigo_temp <= x"6";
                                when 3 => codigo_temp <= x"B";
                                when others => null;
                            end case;
                        
                        when "10" =>  -- F2: 7,8,9,C
                            case col_idx is
                                when 0 => codigo_temp <= x"7";
                                when 1 => codigo_temp <= x"8";
                                when 2 => codigo_temp <= x"9";
                                when 3 => codigo_temp <= x"C";
                                when others => null;
                            end case;
                        
                        when others =>  -- F3: *,0,#,D
                            case col_idx is
                                when 0 => codigo_temp <= x"E";  
                                when 1 => codigo_temp <= x"0";  
                                when 2 => codigo_temp <= x"F";  
                                when 3 => codigo_temp <= x"D";
                                when others => null;
                            end case;
                    end case;
                end if;
            end if;
            
        end if;
    end process;

end architecture rtl;

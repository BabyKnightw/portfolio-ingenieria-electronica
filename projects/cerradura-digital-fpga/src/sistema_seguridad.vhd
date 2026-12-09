library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sistema_seguridad is
    port(
        clk          : in  std_logic;
        reset        : in  std_logic;
        columnas     : in  std_logic_vector(3 downto 0);
        filas        : out std_logic_vector(3 downto 0);
        led_correcto : out std_logic;
        led_error    : out std_logic_vector(2 downto 0);
        led_edicion  : out std_logic;
        abrir_celda  : out std_logic_vector(2 downto 0)
    );
end entity sistema_seguridad;

architecture rtl of sistema_seguridad is

    -- ==================== COMPONENTE: TECLADO ====================
    component teclado_matricial is
        port(
            clk              : in  std_logic;
            reset            : in  std_logic;
            columnas         : in  std_logic_vector(3 downto 0);
            filas            : out std_logic_vector(3 downto 0);
            codigo_tecla     : out std_logic_vector(3 downto 0);
            tecla_presionada : out std_logic;
            tecla_valida     : out std_logic;
            tecla_lista      : out std_logic
        );
    end component;

    -- ==================== CONSTANTES ====================
    constant CICLOS_ABIERTO  : integer := 50_000_000;   -- 1 segundo
    constant CICLOS_PARPADEO : integer := 25_000_000;   -- 0.5 segundos
    constant LONGITUD_CLAVE  : integer := 3;
    constant CLAVE_INICIAL   : std_logic_vector(11 downto 0) := x"123";
    
    -- ==================== TIPOS ====================
    type tipo_estado is (
        REPOSO,
        INGRESANDO_CLAVE,
        ESPERANDO_CELDA,
        CELDA_ABIERTA,
        CAMBIO_CLAVE_VIEJA,
        CAMBIO_CLAVE_NUEVA,
        CLAVE_CAMBIADA,
        BLOQUEADO
    );
    
    -- ==================== SEÃ‘ALES DEL TECLADO ====================
    signal codigo_tecla     : std_logic_vector(3 downto 0);
    signal tecla_presionada : std_logic;
    signal tecla_valida     : std_logic;
    signal tecla_lista      : std_logic;
    
    -- ==================== MÃQUINA DE ESTADOS ====================
    signal estado           : tipo_estado := REPOSO;
    signal clave_guardada   : std_logic_vector(11 downto 0) := CLAVE_INICIAL;
    signal clave_temporal   : std_logic_vector(11 downto 0) := (others => '0');
    signal clave_nueva      : std_logic_vector(11 downto 0) := (others => '0');
    signal contador_digitos : integer range 0 to LONGITUD_CLAVE := 0;
    signal temporizador     : integer := 0;
    signal contador_errores : integer range 0 to 3 := 0;
    
    -- Parpadeo LED ediciÃ³n
    signal contador_parpadeo    : integer := 0;
    signal led_edicion_parpadeo : std_logic := '1';
    
    -- ==================== SALIDAS INTERNAS ====================
    signal s_led_correcto : std_logic := '1';
    signal s_led_edicion  : std_logic := '1';
    signal s_led_error    : std_logic_vector(2 downto 0) := (others => '1');
    signal s_abrir_celda  : std_logic_vector(2 downto 0) := (others => '1');

begin

    -- Invertir salidas (LEDs activo BAJO)
    led_correcto <= not s_led_correcto;
    led_edicion  <= not s_led_edicion;
    led_error    <= not s_led_error;
    abrir_celda  <= not s_abrir_celda;

    -- ==================== INSTANCIA: TECLADO ====================
    inst_teclado: teclado_matricial
        port map(
            clk              => clk,
            reset            => reset,
            columnas         => columnas,
            filas            => filas,
            codigo_tecla     => codigo_tecla,
            tecla_presionada => tecla_presionada,
            tecla_valida     => tecla_valida,
            tecla_lista      => tecla_lista
        );

    -- ==================== PROCESO: PARPADEO LED EDICIÃ“N ====================
    process(clk, reset)
    begin
        if reset = '1' then
            contador_parpadeo <= 0;
            led_edicion_parpadeo <= '1';
            s_led_edicion <= '1';
            
        elsif rising_edge(clk) then
            
            if estado = CAMBIO_CLAVE_VIEJA or estado = CAMBIO_CLAVE_NUEVA then
                
                if contador_parpadeo < CICLOS_PARPADEO then
                    contador_parpadeo <= contador_parpadeo + 1;
                else
                    contador_parpadeo <= 0;
                    led_edicion_parpadeo <= not led_edicion_parpadeo;
                end if;
                
                s_led_edicion <= led_edicion_parpadeo;
                
            else
                contador_parpadeo <= 0;
                led_edicion_parpadeo <= '1';
                s_led_edicion <= '1';
            end if;
            
        end if;
    end process;

    -- ==================== PROCESO: MÃQUINA DE ESTADOS ====================
    process(clk, reset)
    begin
        if reset = '1' then
            estado <= REPOSO;
            clave_guardada <= CLAVE_INICIAL;
            clave_temporal <= (others => '0');
            clave_nueva <= (others => '0');
            contador_digitos <= 0;
            temporizador <= 0;
            contador_errores <= 0;
            s_led_correcto <= '1';
            s_led_error <= (others => '1');
            s_abrir_celda <= (others => '1');
            
        elsif rising_edge(clk) then
            
            case estado is
                
                when REPOSO =>
                    s_led_correcto <= '1';
                    s_abrir_celda <= (others => '1');
                    contador_digitos <= 0;
                    clave_temporal <= (others => '0');
                    
                    if tecla_valida = '1' then
                        
                        -- * = RESET (restaurar clave inicial)
                        if codigo_tecla = x"E" then
                            contador_errores <= 0;
                            s_led_error <= (others => '1');
                            clave_guardada <= CLAVE_INICIAL;
                        
                        -- # = CAMBIAR CLAVE
                        elsif codigo_tecla = x"F" then
                            if contador_errores < 3 then
                                estado <= CAMBIO_CLAVE_VIEJA;
                                contador_digitos <= 0;
                            end if;
                        
                        -- 0-9 = INGRESAR CLAVE (acepta 0x0 a 0x9)
                        elsif (codigo_tecla >= x"0" and codigo_tecla <= x"9") then
                            if contador_errores < 3 then
                                clave_temporal(3 downto 0) <= codigo_tecla;
                                contador_digitos <= 1;
                                estado <= INGRESANDO_CLAVE;
                            else
                                estado <= BLOQUEADO;
                            end if;
                        end if;
                    end if;
                
                when INGRESANDO_CLAVE =>
                    
                    if tecla_valida = '1' then
                        
                        -- * = CANCELAR
                        if codigo_tecla = x"E" then
                            estado <= REPOSO;
                        
                        -- 0-9 = CONTINUAR (acepta 0x0 a 0x9)
                        elsif (codigo_tecla >= x"0" and codigo_tecla <= x"9") then
                            
                            clave_temporal(contador_digitos*4+3 downto contador_digitos*4) <= codigo_tecla;
                            
                            if contador_digitos = LONGITUD_CLAVE - 1 then
                                
                                if clave_temporal(7 downto 0) & codigo_tecla = clave_guardada then
                                    estado <= ESPERANDO_CELDA;
                                    contador_errores <= 0;
                                    s_led_error <= (others => '1');
                                else
                                    if contador_errores < 2 then
                                        s_led_error(contador_errores) <= '0';
                                        contador_errores <= contador_errores + 1;
                                        estado <= REPOSO;
                                    else
                                        s_led_error <= (others => '0');
                                        contador_errores <= 3;
                                        estado <= BLOQUEADO;
                                    end if;
                                end if;
                                
                            else
                                contador_digitos <= contador_digitos + 1;
                            end if;
                        end if;
                    end if;
                
                when ESPERANDO_CELDA =>
                    
                    if tecla_valida = '1' then
                        
                        if codigo_tecla = x"E" then
                            estado <= REPOSO;
                        
                        elsif codigo_tecla = x"A" then
                            s_abrir_celda(0) <= '0';
                            s_led_correcto <= '0';
                            temporizador <= 0;
                            estado <= CELDA_ABIERTA;
                        
                        elsif codigo_tecla = x"B" then
                            s_abrir_celda(1) <= '0';
                            s_led_correcto <= '0';
                            temporizador <= 0;
                            estado <= CELDA_ABIERTA;
                        
                        elsif codigo_tecla = x"C" then
                            s_abrir_celda(2) <= '0';
                            s_led_correcto <= '0';
                            temporizador <= 0;
                            estado <= CELDA_ABIERTA;
                        end if;
                    end if;
                
                when CELDA_ABIERTA =>
                    
                    if temporizador < CICLOS_ABIERTO then
                        temporizador <= temporizador + 1;
                    else
                        s_led_correcto <= '1';
                        s_abrir_celda <= (others => '1');
                        estado <= REPOSO;
                    end if;
                
                when BLOQUEADO =>
                    s_led_error <= (others => '0');
                    
                    if tecla_valida = '1' and codigo_tecla = x"E" then
                        contador_errores <= 0;
                        s_led_error <= (others => '1');
                        estado <= REPOSO;
                    end if;
                
                when CAMBIO_CLAVE_VIEJA =>
                    
                    if tecla_valida = '1' then
                        
                        if codigo_tecla = x"E" then
                            contador_digitos <= 0;
                            clave_temporal <= (others => '0');
                            estado <= REPOSO;
                        
                        elsif (codigo_tecla >= x"0" and codigo_tecla <= x"9") then
                            
                            clave_temporal(contador_digitos*4+3 downto contador_digitos*4) <= codigo_tecla;
                            
                            if contador_digitos = LONGITUD_CLAVE - 1 then
                                
                                if clave_temporal(7 downto 0) & codigo_tecla = clave_guardada then
                                    contador_digitos <= 0;
                                    clave_temporal <= (others => '0');
                                    clave_nueva <= (others => '0');
                                    estado <= CAMBIO_CLAVE_NUEVA;
                                else
                                    contador_digitos <= 0;
                                    clave_temporal <= (others => '0');
                                    
                                    if contador_errores < 2 then
                                        s_led_error(contador_errores) <= '0';
                                        contador_errores <= contador_errores + 1;
                                    else
                                        s_led_error <= (others => '0');
                                        contador_errores <= 3;
                                    end if;
                                    estado <= REPOSO;
                                end if;
                                
                            else
                                contador_digitos <= contador_digitos + 1;
                            end if;
                        end if;
                    end if;
                
                when CAMBIO_CLAVE_NUEVA =>
                    
                    if tecla_valida = '1' then
                        
                        if codigo_tecla = x"E" then
                            contador_digitos <= 0;
                            clave_temporal <= (others => '0');
                            clave_nueva <= (others => '0');
                            estado <= REPOSO;
                        
                        elsif (codigo_tecla >= x"0" and codigo_tecla <= x"9") then
                            
                            clave_nueva(contador_digitos*4+3 downto contador_digitos*4) <= codigo_tecla;
                            
                            if contador_digitos = LONGITUD_CLAVE - 1 then
                                clave_guardada <= clave_nueva(7 downto 0) & codigo_tecla;
                                contador_digitos <= 0;
                                clave_temporal <= (others => '0');
                                clave_nueva <= (others => '0');
                                estado <= CLAVE_CAMBIADA;
                            else
                                contador_digitos <= contador_digitos + 1;
                            end if;
                        end if;
                    end if;
                
                when CLAVE_CAMBIADA =>
                    if tecla_lista = '0' then
                        estado <= REPOSO;
                    end if;
                
                when others =>
                    estado <= REPOSO;
                    
            end case;
            
        end if;
    end process;

end architecture rtl;

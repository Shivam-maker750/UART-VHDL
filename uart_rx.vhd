library ieee;
use ieee.std_logic_1164.all;

-- 8N1 receiver: two-flop input synchronization and center-of-bit sampling.
-- rx_valid/framing_error are mutually exclusive one-clock pulses.
entity uart_rx is
    generic (CLK_HZ : positive := 100_000_000;
             BAUD   : positive := 115_200);
    port (clk, reset    : in std_logic;
          rx_serial     : in std_logic;
          rx_data       : out std_logic_vector(7 downto 0);
          rx_valid      : out std_logic;
          framing_error : out std_logic);
end entity;

architecture rtl of uart_rx is
    function bit_cycles return positive is
        variable n : natural := CLK_HZ / BAUD;
    begin
        if CLK_HZ mod BAUD >= BAUD/2 + BAUD mod 2 then n:=n+1; end if;
        if n=0 then return 1; end if;
        return n;
    end function;
    constant CLKS_PER_BIT : positive := bit_cycles;
    function half_cycles return positive is
    begin
        if CLKS_PER_BIT<2 then return 1; end if;
        return CLKS_PER_BIT/2;
    end function;
    constant HALF_BIT : positive := half_cycles;
    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
    signal state : state_t := IDLE;
    signal ticks : natural range 0 to CLKS_PER_BIT-1 := 0;
    signal bit_index : natural range 0 to 7 := 0;
    signal shift_data : std_logic_vector(7 downto 0) := (others=>'0');
    signal rx_meta, rx_sync : std_logic := '1';

    -- Common FPGA synthesis hint; board-specific constraints are separate.
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of rx_meta, rx_sync : signal is "TRUE";
begin
    assert CLKS_PER_BIT>=8
        report "Clock must provide at least eight cycles per UART bit"
        severity failure;

    process(clk)
    begin
        if rising_edge(clk) then
            if reset='1' then rx_meta<='1'; rx_sync<='1';
            else rx_meta<=rx_serial; rx_sync<=rx_meta;
            end if;
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            rx_valid<='0';
            framing_error<='0';
            if reset='1' then
                state<=IDLE; ticks<=0; bit_index<=0;
                shift_data<=(others=>'0'); rx_data<=(others=>'0');
            else
                case state is
                    when IDLE =>
                        if rx_sync='0' then
                            ticks<=HALF_BIT-1;
                            state<=START_BIT;
                        end if;

                    when START_BIT =>
                        if ticks=0 then
                            if rx_sync='0' then
                                ticks<=CLKS_PER_BIT-1;
                                bit_index<=0;
                                state<=DATA_BITS;
                            else state<=IDLE; -- reject a short false start
                            end if;
                        else ticks<=ticks-1;
                        end if;

                    when DATA_BITS =>
                        if ticks=0 then
                            shift_data(bit_index)<=rx_sync;
                            ticks<=CLKS_PER_BIT-1;
                            if bit_index=7 then state<=STOP_BIT;
                            else bit_index<=bit_index+1;
                            end if;
                        else ticks<=ticks-1;
                        end if;

                    when STOP_BIT =>
                        if ticks=0 then
                            if rx_sync='1' then
                                rx_data<=shift_data;
                                rx_valid<='1';
                            else framing_error<='1';
                            end if;
                            state<=IDLE;
                        else ticks<=ticks-1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;

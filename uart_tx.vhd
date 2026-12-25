library ieee;
use ieee.std_logic_1164.all;

-- 8N1 transmitter: idle high, start low, eight LSB-first data bits, stop high.
entity uart_tx is
    generic (CLK_HZ : positive := 100_000_000;
             BAUD   : positive := 115_200);
    port (clk, reset  : in std_logic;
          tx_valid    : in std_logic;
          tx_data     : in std_logic_vector(7 downto 0);
          tx_ready    : out std_logic;
          tx_serial   : out std_logic);
end entity;

architecture rtl of uart_tx is
    function bit_cycles return positive is
        variable n : natural := CLK_HZ / BAUD;
    begin
        if CLK_HZ mod BAUD >= BAUD/2 + BAUD mod 2 then n := n+1; end if;
        if n=0 then return 1; end if;
        return n;
    end function;
    constant CLKS_PER_BIT : positive := bit_cycles;
    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
    signal state : state_t := IDLE;
    signal ticks : natural range 0 to CLKS_PER_BIT-1 := 0;
    signal bit_index : natural range 0 to 7 := 0;
    signal buffer_data : std_logic_vector(7 downto 0) := (others=>'0');
    signal serial_reg : std_logic := '1';
begin
    assert CLKS_PER_BIT >= 8
        report "Clock must provide at least eight cycles per UART bit"
        severity failure;
    tx_ready <= '1' when state=IDLE else '0';
    tx_serial <= serial_reg;

    process(clk)
    begin
        if rising_edge(clk) then
            if reset='1' then
                state<=IDLE; ticks<=0; bit_index<=0;
                buffer_data<=(others=>'0'); serial_reg<='1';
            else
                case state is
                    when IDLE =>
                        serial_reg<='1';
                        if tx_valid='1' then
                            buffer_data<=tx_data;
                            serial_reg<='0';
                            ticks<=CLKS_PER_BIT-1;
                            state<=START_BIT;
                        end if;

                    when START_BIT =>
                        if ticks=0 then
                            bit_index<=0;
                            serial_reg<=buffer_data(0);
                            ticks<=CLKS_PER_BIT-1;
                            state<=DATA_BITS;
                        else ticks<=ticks-1;
                        end if;

                    when DATA_BITS =>
                        if ticks=0 then
                            ticks<=CLKS_PER_BIT-1;
                            if bit_index=7 then
                                serial_reg<='1'; state<=STOP_BIT;
                            else
                                bit_index<=bit_index+1;
                                serial_reg<=buffer_data(bit_index+1);
                            end if;
                        else ticks<=ticks-1;
                        end if;

                    when STOP_BIT =>
                        if ticks=0 then state<=IDLE;
                        else ticks<=ticks-1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_uart is
    generic (BAUD : positive := 10_000_000;
             FULL_SWEEP : boolean := true);
end entity;

architecture sim of tb_uart is
    constant CLK_HZ : positive := 100_000_000;
    constant CLK_PERIOD : time := 10 ns;
    constant CLKS_PER_BIT : positive := (CLK_HZ + BAUD/2)/BAUD;
    constant BIT_TIME : time := CLK_PERIOD * CLKS_PER_BIT;
    signal clk, reset, tx_valid : std_logic := '0';
    signal tx_data : std_logic_vector(7 downto 0) := (others=>'0');
    signal tx_ready, tx_serial, rx_valid, framing_error : std_logic;
    signal rx_data : std_logic_vector(7 downto 0);
    signal ext_serial : std_logic := '1';
    signal ext_data : std_logic_vector(7 downto 0);
    signal ext_valid, ext_error : std_logic;
    signal count_valid, count_error : natural := 0;
begin
    clk<=not clk after CLK_PERIOD/2;

    tx: entity work.uart_tx
        generic map(CLK_HZ=>CLK_HZ, BAUD=>BAUD)
        port map(clk,reset,tx_valid,tx_data,tx_ready,tx_serial);
    rx: entity work.uart_rx
        generic map(CLK_HZ=>CLK_HZ, BAUD=>BAUD)
        port map(clk,reset,tx_serial,rx_data,rx_valid,framing_error);
    independent_rx: entity work.uart_rx
        generic map(CLK_HZ=>CLK_HZ, BAUD=>BAUD)
        port map(clk,reset,ext_serial,ext_data,ext_valid,ext_error);

    monitor: process(clk)
    begin
        if rising_edge(clk) then
            if reset='1' then count_valid<=0; count_error<=0;
            else
                if ext_valid='1' then count_valid<=count_valid+1; end if;
                if ext_error='1' then count_error<=count_error+1; end if;
                assert not(ext_valid='1' and ext_error='1') severity failure;
                assert framing_error/='1' report "Unexpected loopback framing error" severity failure;
            end if;
        end if;
    end process;

    stimulus: process
        procedure send_and_check(value : std_logic_vector(7 downto 0)) is
        begin
            -- Handshake only on a ready clock edge.
            wait until falling_edge(clk);
            while tx_ready/='1' loop wait until falling_edge(clk); end loop;
            tx_data<=value; tx_valid<='1';
            wait until rising_edge(clk); wait for 1 ns;
            tx_valid<='0';
            assert tx_ready='0' and tx_serial='0' report "TX start missing" severity failure;
            wait for BIT_TIME/2-1 ns;
            assert tx_serial='0' report "Bad start bit" severity failure;
            for i in 0 to 7 loop
                wait for BIT_TIME;
                assert tx_serial=value(i) report "Incorrect serial bit or bit order" severity failure;
            end loop;
            wait for BIT_TIME;
            assert tx_serial='1' report "Incorrect stop bit" severity failure;
            if rx_valid/='1' then wait until rx_valid='1' for BIT_TIME*2; end if;
            assert rx_valid='1' and rx_data=value report "Loopback data mismatch or timeout" severity failure;
        end procedure;

        procedure external_frame(value : std_logic_vector(7 downto 0);
                                 good_stop : boolean) is
        begin
            -- Deliberately offset from the system clock.
            wait for 3 ns;
            ext_serial<='0'; wait for BIT_TIME;
            for i in 0 to 7 loop
                ext_serial<=value(i); wait for BIT_TIME;
            end loop;
            if good_stop then ext_serial<='1'; else ext_serial<='0'; end if;
            wait for BIT_TIME;
            ext_serial<='1'; wait for BIT_TIME*2;
        end procedure;

        variable before_valid, before_error : natural;
    begin
        reset<='1'; wait for CLK_PERIOD*3; reset<='0';
        wait for CLK_PERIOD*2;
        assert tx_serial='1' and tx_ready='1' severity failure;

        send_and_check(x"96");
        report "PASS: start, LSB-first data, stop and loopback 0x96";
        send_and_check(x"00"); send_and_check(x"FF"); send_and_check(x"A5"); send_and_check(x"5A");
        report "PASS: 00, FF, A5 and 5A patterns";
        if FULL_SWEEP then
            for n in 0 to 255 loop
                send_and_check(std_logic_vector(to_unsigned(n,8)));
            end loop;
            report "PASS: all 256 byte values and sequential handshakes";
        end if;

        wait for BIT_TIME*2;
        before_valid:=count_valid; before_error:=count_error;
        ext_serial<='0'; wait for BIT_TIME/4; ext_serial<='1'; wait for BIT_TIME*2;
        assert count_valid=before_valid and count_error=before_error
            report "False start was not rejected" severity failure;
        report "PASS: short false-start pulse rejected";

        external_frame(x"35",true);
        assert count_valid=before_valid+1 and ext_data=x"35" and count_error=before_error
            report "Independent asynchronous input failed" severity failure;
        report "PASS: independent asynchronous RX frame";

        before_valid:=count_valid; before_error:=count_error;
        external_frame(x"C3",false);
        assert count_error=before_error+1 and count_valid=before_valid
            report "Invalid stop bit not detected" severity failure;
        report "PASS: invalid stop bit flagged, no valid byte";
        external_frame(x"7E",true);
        assert count_valid=before_valid+1 and ext_data=x"7E" and count_error=before_error+1
            report "Receiver failed to recover" severity failure;
        report "PASS: receiver recovers after framing error";

        wait until falling_edge(clk); tx_data<=x"AA";tx_valid<='1';
        wait until rising_edge(clk); wait for 1 ns; tx_valid<='0';
        wait for BIT_TIME*3; reset<='1';
        wait for CLK_PERIOD*2; reset<='0';
        wait for CLK_PERIOD*3;
        assert tx_serial='1' and tx_ready='1' and rx_valid='0' severity failure;
        send_and_check(x"42");
        report "PASS: reset during transmission and restart";
        report "ALL UART TESTS PASSED at BAUD="&integer'image(BAUD);
        finish;
    end process;
end architecture;

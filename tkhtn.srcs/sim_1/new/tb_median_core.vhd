library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_median_core is
end entity tb_median_core;

architecture sim of tb_median_core is
    constant T : time := 10 ns;   -- 100 MHz

    signal clk          : std_logic := '0';
    signal rst_n        : std_logic := '0';
    signal sample_valid : std_logic := '0';
    signal sample_in    : std_logic_vector(7 downto 0) := (others => '0');
    signal median_out   : std_logic_vector(7 downto 0);
    signal result_valid : std_logic;
    signal sample_count : std_logic_vector(31 downto 0);
    signal done         : boolean := false;
begin

    clk <= not clk after T/2 when not done;

    uut : entity work.median_core
        generic map (DATA_W => 8)
        port map (
            clk          => clk,
            rst_n        => rst_n,
            sample_valid => sample_valid,
            sample_in    => sample_in,
            median_out   => median_out,
            result_valid => result_valid,
            sample_count => sample_count
        );

    stim : process
        type int_arr is array (0 to 4) of integer;
        variable m      : int_arr := (others => 0);   -- mo hinh phan mem
        variable cnt    : integer := 0;
        variable errors : integer := 0;
        variable tests  : integer := 0;

        function med(a : int_arr) return integer is
            variable b : int_arr := a;
            variable t : integer;
        begin
            for i in 0 to 3 loop
                for j in 0 to 3 - i loop
                    if b(j) > b(j+1) then
                        t := b(j); b(j) := b(j+1); b(j+1) := t;
                    end if;
                end loop;
            end loop;
            return b(2);
        end function;

        procedure check is
            variable exp_med : integer;
        begin
            tests := tests + 1;
            if unsigned(sample_count) /= to_unsigned(cnt, 32) then
                errors := errors + 1;
                report "SAI sample_count: got " & integer'image(to_integer(unsigned(sample_count)))
                       & " exp " & integer'image(cnt) severity error;
            end if;
            if cnt >= 5 then
                exp_med := med(m);
                if result_valid /= '1' then
                    errors := errors + 1;
                    report "SAI: result_valid phai = 1 (cnt=" & integer'image(cnt) & ")" severity error;
                elsif to_integer(unsigned(median_out)) /= exp_med then
                    errors := errors + 1;
                    report "SAI median: got " & integer'image(to_integer(unsigned(median_out)))
                           & " exp " & integer'image(exp_med) severity error;
                else
                    report "OK  n=" & integer'image(cnt) & "  median=" & integer'image(exp_med);
                end if;
            else
                if result_valid /= '0' then
                    errors := errors + 1;
                    report "SAI: result_valid phai = 0 (cnt=" & integer'image(cnt) & ")" severity error;
                end if;
            end if;
        end procedure;

        procedure push(v : integer) is
        begin
            sample_in    <= std_logic_vector(to_unsigned(v, 8));
            sample_valid <= '1';
            wait until rising_edge(clk);
            sample_valid <= '0';
            wait until rising_edge(clk);
            wait until rising_edge(clk);
            wait until rising_edge(clk);
            -- cap nhat mo hinh
            for k in 4 downto 1 loop
                m(k) := m(k-1);
            end loop;
            m(0) := v;
            cnt := cnt + 1;
            check;
        end procedure;

        procedure do_reset is
        begin
            rst_n <= '0';
            wait until rising_edge(clk);
            wait until rising_edge(clk);
            rst_n <= '1';
            wait until rising_edge(clk);
            m   := (others => 0);
            cnt := 0;
            check;
        end procedure;
    begin
        do_reset;

        report "--- Tang dan";
        push(10); push(20); push(30); push(40); push(50); push(60);

        do_reset;
        report "--- Giam dan";
        push(200); push(150); push(100); push(50); push(0);

        do_reset;
        report "--- Co nhieu dot bien (gai)";
        push(20); push(21); push(95); push(22); push(20); push(21); push(140); push(22);

        do_reset;
        report "--- Trung nhau";
        push(7); push(7); push(7); push(7); push(7);
        push(5); push(5); push(9); push(9); push(5);

        do_reset;
        report "--- Bien 0 va 255";
        push(0); push(255); push(0); push(255); push(0);
        push(255); push(255); push(0); push(0); push(255);

        do_reset;
        report "--- Ngau nhien";
        push(37); push(201); push(13); push(88); push(150); push(66); push(240); push(5);

        report "--- Reset giua chung";
        do_reset;
        push(1); push(2);
        do_reset;
        push(9); push(8); push(7); push(6); push(5);

        report "=== Tong so check: " & integer'image(tests) & ", loi: " & integer'image(errors);
        if errors = 0 then
            report "TEST PASSED";
        else
            report "TEST FAILED" severity failure;
        end if;

        done <= true;
        wait;
    end process;

end architecture sim;
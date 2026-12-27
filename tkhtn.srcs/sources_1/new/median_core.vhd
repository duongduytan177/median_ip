library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Median filter 5 mau, cua so truot, du lieu unsigned.
-- Moi lan sample_valid = '1' (1 xung clock): day mau moi vao cua so.
-- Sau ~2 clock: median_out cap nhat; result_valid = '1' khi da nhan >= 5 mau.
entity median_core is
    generic (
        DATA_W : positive := 8
    );
    port (
        clk          : in  std_logic;
        rst_n        : in  std_logic;                          -- active-low
        sample_valid : in  std_logic;                          -- xung ghi mau moi
        sample_in    : in  std_logic_vector(DATA_W-1 downto 0);
        median_out   : out std_logic_vector(DATA_W-1 downto 0);
        result_valid : out std_logic;
        sample_count : out std_logic_vector(31 downto 0)
    );
end entity median_core;

architecture rtl of median_core is
    type win_t is array (0 to 4) of unsigned(DATA_W-1 downto 0);

    signal win     : win_t := (others => (others => '0'));    -- win(0) moi nhat
    signal med_r   : unsigned(DATA_W-1 downto 0) := (others => '0');
    signal valid_r : std_logic := '0';
    signal cnt     : unsigned(31 downto 0) := (others => '0');

    -- Sap xep 5 so tang dan (bubble sort), lay phan tu thu 3
    function median5(w : win_t) return unsigned is
        variable a : win_t := w;
        variable t : unsigned(DATA_W-1 downto 0);
    begin
        for i in 0 to 3 loop
            for j in 0 to 3 - i loop
                if a(j) > a(j+1) then
                    t      := a(j);
                    a(j)   := a(j+1);
                    a(j+1) := t;
                end if;
            end loop;
        end loop;
        return a(2);
    end function;
begin

    process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                win     <= (others => (others => '0'));
                med_r   <= (others => '0');
                valid_r <= '0';
                cnt     <= (others => '0');
            else
                -- dich cua so khi co mau moi
                if sample_valid = '1' then
                    win(0) <= unsigned(sample_in);
                    for k in 1 to 4 loop
                        win(k) <= win(k-1);
                    end loop;
                    if cnt /= (cnt'range => '1') then
                        cnt <= cnt + 1;
                    end if;
                end if;

                -- trung vi cua cua so hien tai (dang ky)
                med_r <= median5(win);

                if cnt >= 5 then
                    valid_r <= '1';
                else
                    valid_r <= '0';
                end if;
            end if;
        end if;
    end process;

    median_out   <= std_logic_vector(med_r);
    result_valid <= valid_r;
    sample_count <= std_logic_vector(cnt);

end architecture rtl;
entity top is
end entity;

architecture test of top is
begin

    process is
        variable t : time;
        variable i : integer;
    begin
        t := 120 ns;
        i := sec / t;
        report integer'image(i);
        assert i = 8333333;
        wait;
    end process;

end architecture;
